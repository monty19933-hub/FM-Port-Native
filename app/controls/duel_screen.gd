class_name FMDuelScreen
extends TextureRect

## Presentation only. The bridge is the sole authority for legal actions,
## saves and outcomes. No action is submitted on an animation timeout.
signal command_mode(enabled: bool)
signal selected_card(index: int)
signal submit(id: String)
signal close_model
signal score_changed

var raster := FMBattleRaster.new()
var arena := FMMonsterArena.new()
const EntranceQueue := preload("res://controls/arena_queue.gd")
const RITUAL := preload("res://controls/ritual_raster.gd")
const RITUAL_AUDIO := [[4,"vanish"],[104,"altar"],[361,"materialize"]]
var entrance_queue: EntranceQueue
var cache_dir := ""
var square_attack := ""
var preview_track := FMMonsterRig.SUMMON
var preview_from := ""
var preview_clip := {}
var gallery := false
var clips: Array[Dictionary] = []
var finished := Callable()
var lookup: Callable
var sound: FMDiscAudio
var state: Dictionary
var actions: Array
var phase := ""
var selected := 0
var marked: Array[int] = []
var merge_steps: Array[Dictionary] = []
var merge_duration := 0
var merge_order: Array[int] = []
## The field of a summon in which the card has flown out of the hand view.
const RISEN := 20
var magic_slot := -1
var selected_zone := 0
var initial_face_up := false
var choice := 0
var face_up := false
var tick := 0
var elapsed := 0.0
var opened_at := 0
var candidates: Array = []
var result: Dictionary = {}
var notice := ""
var notice_until := 0


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL


func _stop_entrance() -> void:
	if entrance_queue:
		entrance_queue.finish()
		entrance_queue = null


func _exit_tree() -> void:
	_stop_entrance()


func _survey(sequence: Array[Dictionary]) -> void:
	var lengths := arena.directions()
	if lengths.x==0:
		return
	sequence[0].survey = -arena.lead()
	sequence[0].lead = arena.lead()+FMMonsterArena.INTRO+arena.opening_shift
	sequence[0].length = sequence[0].lead+lengths.x
	sequence[1].lead = lengths.y
	sequence[1].survey = sequence[0].survey+sequence[0].length
	sequence[1].length = lengths.y+lengths.z
	sequence[2].survey = sequence[1].survey+sequence[1].length
	sequence[0].cues = []
	sequence[1].cues = []
	for e in _entrance_cues(lengths,sequence[2].survey):
		var clip := sequence[int(e[0]>=sequence[1].survey)]
		clip.cues.append([e[0]-clip.survey,e[1],e[2]])


# The SPU hears the off-camera model too. Both idle clocks continue
# across the pan, reset after their own summon, and stop at contact.
func _entrance_cues(lengths: Vector3i, stop: int) -> Array:
	var cues := [[79,-3,0]]
	for i in 10:
		cues.append([arena.first_flame+9*i,-2,int(i==0)])
	for slot in arena.rigs.size():
		var rig := arena.rigs[slot]
		var begin := FMMonsterArena.INTRO+arena.opening_shift+(lengths.x+lengths.y if slot else 0)
		var first := FMMonsterArena.INTRO+arena.opening_shift-(1 if slot else 48)
		var entry := arena.summon_entry(slot)
		var period := maxi(1,rig.lengths[FMMonsterRig.IDLE])
		var end := begin+rig.lengths[FMMonsterRig.SUMMON]
		for mark in rig.sounds:
			var age := int(mark[1])
			if mark[0]==FMMonsterRig.SUMMON and age<end-begin:
				cues.append([begin+age,slot,mark[2]])
			elif mark[0]==FMMonsterRig.IDLE and age<period:
				var prev := -1
				for t in range(first,begin):
					var local := posmod(arena.reveal_age(slot,t-begin,entry),period)
					if local==age and prev!=local:
						cues.append([t,slot,mark[2]])
					prev = local
				for t in range(end+age,stop,period):
					cues.append([t,slot,mark[2]])
	cues.sort_custom(func(a,b):return a[0]<b[0])
	return cues


# A worker may only have completed an earlier frame. Keep a small
# catch-up window but never play a cue for an image still in flight.
var _shown_tick := -1


func _queued(index: int) -> Image:
	if entrance_queue.threads.is_empty() and not entrance_queue.rituals.is_empty():
		var args := entrance_queue.ritual_args
		return entrance_queue.rituals[0].render_ritual(args[0],args[1],args[2],index)
	var img := entrance_queue.present(index)
	if img:
		tick -= index-entrance_queue.presented_index
	else:
		tick = _shown_tick
	elapsed = minf(elapsed,tick+4.0)
	return img


func _directed_image(index: int, contact := false) -> Image:
	if index in [0,-arena.lead()] and not entrance_queue:
		entrance_queue = EntranceQueue.new()
		entrance_queue.begin(arena,cache_dir,false,true,index)
	if entrance_queue:
		if tick>0 and index<entrance_queue.first_needed+8 and not entrance_queue.threads.is_empty():
			return _queued(index)
		var img: Image = entrance_queue.take(index)
		if img:
			return img
	return arena.contact(tick) if contact else arena.directed(index)


func _intro_image(pan: bool, shot := -1) -> Image:
	var key: int = shot if shot>=0 else (tick+FMMonsterArena.INTRO if pan else tick)
	if not pan and tick==0 and not entrance_queue:
		entrance_queue = EntranceQueue.new()
		entrance_queue.begin(arena,cache_dir,shot>=0)
	var img: Image
	if entrance_queue:
		if shot>=0 and tick>0 and key<entrance_queue.first_needed+8 and not entrance_queue.threads.is_empty():
			return _queued(key)
		img = entrance_queue.take(key)
	if img==null:
		if shot>=arena.shot_start:
			img = arena.shot(shot)
		elif not pan:
			img = arena.frame(0,FMMonsterRig.SUMMON,tick-FMMonsterArena.INTRO)
		elif tick<FMMonsterArena.PAN.size():
			img = arena.cross_arena(tick)
		else:
			img = arena.frame(1,FMMonsterRig.SUMMON,tick-FMMonsterArena.PAN.size())
	return img


var merge_from := 0

# The light over combining cards takes long to draw. The first picture is
# made here, the others by the drawing threads.
func _merging() -> Image:
	if entrance_queue:
		if not entrance_queue.threads.is_empty():
			return _queued(tick)
	else:
		merge_from = tick
		entrance_queue = EntranceQueue.new()
		entrance_queue.begin_merge(raster,_merge_clip(),tick)
	return raster.merge(state,merge_order,merge_steps,tick,merge_duration)


func _merge_clip() -> Dictionary:
	return {"kind":"merge","length":merge_duration,"state":state,"order":merge_order,"steps":merge_steps}


func _merge_cues() -> Array:
	var cues := []
	for step in merge_steps:
		for cue in step.cues:
			if cue[0]>merge_from:
				cues.append(cue)
	cues.sort_custom(func(a,b): return a[0]<b[0])
	return cues


func _joining() -> bool:
	return phase=="merging" or (phase=="animation" and clips[0].kind=="merge")


func sync(view: Dictionary, legal: Array, index: int) -> void:
	finished = Callable()
	var opening: bool = state.is_empty() and int(view.turn)<=1 and view.players[0].field.is_empty()
	state = view
	actions = legal
	resume_hand(index)
	if opening:
		_enter("deal")


func resume_hand(index: int) -> void:
	_stop_entrance()
	square_attack = ""
	arena.rigs.clear()
	clips.clear()
	raster.faces.clear()
	marked.clear()
	merge_steps.clear()
	candidates.clear()
	result = {}
	selected = index
	magic_slot = -1
	choice = 0
	notice = ""
	if is_visible_in_tree():
		grab_focus()
	var can_play: bool = not state.get("chains",[]).is_empty() or actions.any(func(a: Dictionary): return a.type in ["play","fuse","cast","set_magic"])
	if not can_play and state.players[0].field.is_empty() and _browse_magic():
		return
	_enter("field" if not can_play and not state.players[0].field.is_empty() else "hand")


func settle() -> void:
	_enter("hand")


## Something is still being shown. Nobody may act or leave meanwhile.
func busy() -> bool:
	return phase=="animation"


## An answer of the engine is being shown; the next action has to wait.
func locked() -> bool:
	return busy()


## Shows the end of everything under way at once.
func skip() -> void:
	while busy():
		_next_clip()


func _battle_definition(id: String) -> Dictionary:
	var base: Dictionary = lookup.call(id)
	var stats: Array = state.get("field_stats",{}).get(id,[])
	if stats.size()!=2 or base.is_empty():
		return base
	var card := base.duplicate()
	card.printed_attack = base.attack
	card.printed_defense = base.defense
	card.attack = int(stats[0])
	card.defense = int(stats[1])
	return card


# Build a presentation-only timeline from accepted events. The engine already
# committed the result; the animation never writes a profile or plays a move.
func play_events(payload: Dictionary, input_id: String, done: Callable) -> void:
	var request_models := input_id==square_attack and input_id.begins_with("attack:")
	square_attack = ""
	if not visible or state.is_empty():
		done.call()
		return
	var fields := [state.players[0].field.duplicate(),state.players[1].field.duplicate()]
	var hud := []
	for p in state.players:
		hud.append({"life_points":int(p.get("life_points",8000)),"deck_remaining":int(p.get("deck_remaining",35))})
	var attacks := [input_id] if input_id.begins_with("attack:") else []
	for action in payload.get("opponent_actions",[]):
		if action.type=="attack":
			attacks.append(action.id)
	var attack := {}
	var ceremonies := [{},{}]
	for e in payload.get("events",[]):
		var actor := int(e.actor)
		var detail := str(e.get("detail",""))
		var other := 1-actor
		match e.type:
			"cards_drawn":
				hud[actor].deck_remaining = maxi(0,int(hud[actor].deck_remaining)-int(e.value))
			"position_changed":
				var slot := int(e.value)
				if slot>=0 and slot<fields[actor].size():
					fields[actor][slot] = fields[actor][slot].duplicate()
					fields[actor][slot].defending = detail=="defense"
			"card_played":
				var card: Dictionary = _battle_definition(e.card_id)
				if detail=="chain_magic":
					# A special result without a guardian was committed at
					# zone confirmation. Never submit from a timer.
					if actor==0 and phase=="zone" and not merge_steps.is_empty():
						clips.append({"kind":"merge","length":merge_duration})
					continue
				if actor==0 and detail in ["chain","field_chain"] and result.get("id","")==e.card_id:
					card = result
				if detail=="ritual":
					# Player confirmation has already shown this ceremony.
					# Opponent and programmatic plays arrive as a source,
					# three sacrifices, then the actual summoned monster.
					if actor!=0 or phase!="guardian":
						ceremonies[actor] = card
					attack = {}
					continue
				if detail=="equip_miss" and actor==0 and phase=="guardian":
					# The monster lies down again under its new star.
					clips.append({"kind":"summon","card":result,"slot":int(e.value),"back":false,"length":76})
					continue
				if detail in ["set_magic","terrain","dark_hole","raigeki","equip","equip_miss",
						"recover","burn","spell","ritual_miss","discard_trap","trap","fake_trap","decoy_trap"]:
					if detail=="fake_trap" and not attack.is_empty():
						clips.insert(clips.size()-1,{"kind":"magic","card":card,"length":88})
						continue
					var answered := {}
					if detail in ["trap","decoy_trap"] and not attack.is_empty() and not clips.is_empty():
						# The attack was interrupted before the battle.
						answered = clips.pop_back()
					attack = {}
					if detail!="set_magic" and not card.is_empty():
						clips.append({"kind":"magic","card":card,"detail":detail,"slot":int(e.value),"length":88})
						if not answered.is_empty():
							clips[-1].attack = answered
					continue
				var replace := detail=="field_chain"
				if detail=="ritual_summon":
					var pos := clampi(int(e.value),0,fields[actor].size())
					fields[actor].insert(pos,{"card":card})
					if not ceremonies[actor].is_empty() and not card.is_empty():
						clips.append({"kind":"ritual","source":ceremonies[actor],"card":card,
							"actor":actor,"length":RITUAL.MOTION.FRAMES})
						ceremonies[actor] = {}
					if actor==0:
						clips.append({"kind":"summon","card":card,"slot":pos,"back":false,"length":76})
					continue
				if (replace or detail=="chain") and actor==0 and phase=="zone" and not merge_steps.is_empty():
					# Committed at zone confirmation: there was no star to name.
					clips.append({"kind":"merge","length":merge_duration})
				var slot: int = int(e.value) if replace else fields[actor].size()
				if actor==0 and not card.is_empty():
					clips.append({"kind":"summon","card":card,"slot":slot,"back":not face_up,"length":76})
					if clips.size()>1 and clips[-2].kind=="merge":
						# It has left the hand view already.
						clips[-1].start = RISEN
				if replace:
					fields[actor][slot] = {"card":card}
				else:
					fields[actor].append({"card":card})
			"attack_declared":
				attack = {}
				if attacks.is_empty():
					continue
				var id := str(attacks.pop_front())
				var target := int(id.get_slice(":",2))
				var cards := [{},{}]
				# From the player's perspective the opponent occupies the left.
				var source := int(id.get_slice(":",1))
				cards[other] = fields[actor][source].card if source>=0 and source<fields[actor].size() else _battle_definition(e.card_id)
				if target>=0 and target<fields[other].size():
					cards[actor] = fields[other][target].card
				attack = {"kind":"battle","cards":cards,"lost":[target<0 and actor==0,target<0 and actor==1],"actor":actor,"seed":int(e.get("battle_seed",0)),"damage":0,"returned":false}
				attack.hud = hud.duplicate(true)
				if e.has("star"):
					attack.star = e.star
					attack.star_defends = e.star_defends
				attack.defending = target>=0 and target<fields[other].size() and fields[other][target].get("defending",false)
				if request_models and actor==0 and target>=0 and arena.prepare(cache_dir,[_number(cards[1]),_number(cards[0])],_field()):
					attack.models = true
				clips.append(attack)
			"life_points_changed":
				hud[actor].life_points = clampi(int(hud[actor].life_points)+int(e.value),0,9999)
				if not attack.is_empty() and detail in ["direct_attack","battle_damage"]:
					attack.hud[actor].life_points = hud[actor].life_points
					attack.damage = absi(int(e.value))
					attack.returned = actor==attack.actor
			"monster_destroyed":
				if detail in ["trap","sacrifice","material"] and int(e.value)>=0 and int(e.value)<fields[actor].size():
					fields[actor].remove_at(int(e.value))
					continue
				if not attack.is_empty():
					attack.lost[1-actor] = true
				for i in fields[actor].size():
					if fields[actor][i].card.get("id","")==e.card_id:
						fields[actor].remove_at(i)
						break
	# Wait for all destruction events before staging the duel. The raster's
	# left/right slots are reversed relative to the arena's actor slots.
	for i in clips.size():
		var battle := clips[i]
		if not battle.get("models",false):
			if battle.kind=="battle":
				# The arena uses player slots, the two-card cut uses attack order.
				if battle.actor==0:
					battle.cards.reverse()
					battle.lost.reverse()
				if battle.cards[1].is_empty():
					battle.lost[1] = false
				FMBattleRaster.IMPACT.plan(battle)
			continue
		var sequence: Array[Dictionary] = []
		var timing: Vector3i = TIMING.FIRST[arena.rigs[0].model_id]
		var entrance := _model_clip(0,FMMonsterRig.SUMMON)
		entrance.length = maxi(entrance.length,entrance.lead+timing.x-FMMonsterArena.PAN.size())
		sequence.append(entrance)
		var defender := _model_clip(1,FMMonsterRig.SUMMON)
		defender.length += FMMonsterArena.PAN.size()-defender.lead+timing.y
		defender.lead = FMMonsterArena.PAN.size()
		defender.pan = true
		sequence.append(defender)
		sequence.append(_strike(0,battle.lost[0] and not battle.lost[1]))
		if battle.lost[1] and not battle.lost[0]:
			sequence.append(_strike(1))
		for slot in 2:
			if battle.lost[1-slot]:
				sequence.append(_model_clip(slot,FMMonsterRig.DEFEAT))
		if battle.lost[0]!=battle.lost[1]:
			var winner := 0 if battle.lost[0] else 1
			sequence.append(_model_clip(winner,FMMonsterRig.VICTORY))
		var outcome := 2 if battle.lost[0] and battle.lost[1] else (0 if battle.lost[0] else 1)
		if not (battle.lost[0] or battle.lost[1]):
			outcome = Finish.GUARDED
		if not _finish_sequence(sequence,outcome,int(battle.get("seed",0))):
			_survey(sequence)
		# Square substitutes the arena for the card cut. Returning to
		# the field must not repeat the attack, LP hit or sound.
		clips.remove_at(i)
		for j in sequence.size():
			clips.insert(i+j,sequence[j])
		break
	_stage(payload,input_id)
	if clips.is_empty():
		done.call()
		return
	finished = done
	_enter("animation")


# For a table with a camera of its own.
func _stage(_payload: Dictionary, _input_id: String) -> void:
	pass


# Whether the music of the table is on its way out before a battle in 3D.
func hushed() -> bool:
	return false


# The terrain that a battle in 3D takes place on.
func _field() -> int:
	return clampi(int(state.get("terrain",0)),0,6)


static func _number(card: Dictionary) -> int:
	var id := str(card.get("id",""))
	return int(id.get_slice(":",1)) if id.begins_with("retail:") else 0


func _model_clip(slot: int, track: int) -> Dictionary:
	var lead := FMMonsterArena.INTRO if track==FMMonsterRig.SUMMON else 0
	var length := maxi(1,arena.rigs[slot].lengths[track])
	if track==FMMonsterRig.DEFEAT:
		length += FMMonsterArena.DISSOLVE
	return {"kind":"model","slot":slot,"track":track,"lead":lead,"length":lead+length}


const TIMING := preload("res://controls/monster_timings.gd")


func _strike(slot: int, won := false) -> Dictionary:
	var clip := _model_clip(slot,FMMonsterRig.ATTACK)
	var reaction := _model_clip(1-slot,FMMonsterRig.HIT)
	var id := arena.rigs[slot].model_id
	var first: Vector3i = TIMING.FIRST[id]
	var impact := absi(first.z)
	if won and first.z<0:
		clip.length = impact
		clip.cut = impact
		return clip
	clip.cut = int({558:79,9:85}.get(id,impact))
	reaction.lead = impact
	clip.reaction = reaction
	clip.length = maxi(clip.length,impact+reaction.length)
	return clip


func _preview() -> void:
	if gallery:
		close_model.emit()
		return
	if phase=="target":
		_inspect()
	elif phase=="preview":
		_enter(preview_from)
	elif phase in ["hand","inspect"] and selected<state.players[0].hand.size():
		if not arena.prepare(cache_dir,[_number(state.players[0].hand[selected])]):
			_say("No 3D model for this card")
			return
		preview_from = phase
		preview_track = FMMonsterRig.SUMMON
		_enter("preview")


func _measured_times(sequence: Array[Dictionary]) -> void:
	var starts := [0,358,631,956,1194,1484,arena.shot_end]
	if not arena.dragon_pair:
		sequence[2].reaction.lead = 64
	else:
		starts = [0,448,727,1006,1337,arena.shot_end]
		sequence[0].lead = 271
		sequence[2].reaction.lead = 165
	for j in sequence.size():
		sequence[j].shot = starts[j]
		sequence[j].length = starts[j+1]-starts[j]
	_measured_cues(sequence)


const Finish := preload("res://controls/arena_finish.gd")


# Emit once on a forward crossing of the sound marker. A recoil
# can approach the same marker more than once, and idles wrap.
func _motion_cues(slot: int, cues: Array) -> void:
	var path := arena.finale
	var marks := path.meta
	var track: Array = marks[Finish.TRACKS+slot]
	var rig := arena.rigs[slot]
	if path.composed:
		path.sounds(rig,slot,cues)
		return
	for j in range(-3*slot,track.size(),3):
		var motion: int = track[j+1] if j>=0 else FMMonsterRig.IDLE
		var start: int = track[j] if j>=0 else 0
		var stop: int = track[j+3] if j+3<track.size() else marks[Finish.COUNT]
		var markers := rig.sounds.filter(func(c):return c[0]==motion)
		if markers.is_empty():
			continue
		var prev := -1.0
		for t in range(start,stop):
			var age := float(t-start)
			if path.poses.starts[slot].has(j):
				age = path.poses.age(slot,j,t-start)
			elif motion in [FMMonsterRig.IDLE,FMMonsterRig.HIT,FMMonsterRig.GUARD]:
				age = fposmod(age,maxi(1,rig.lengths[motion]))
			if age+1<prev or (j<0 and t==start):
				prev = age-1.0
			for cue in markers:
				if prev<cue[1] and age>=cue[1]:
					cues.append([t,slot,cue[2]])
			prev = age


func _finish_sequence(sequence: Array[Dictionary], winner: int, seed := 0) -> bool:
	if not arena.prepare_live(winner,seed):
		return false
	_survey(sequence)
	var marks: Array = arena.finale.meta
	var attack: Dictionary = sequence[2]
	attack.finish = true
	attack.length = arena.finale.length()
	attack.cues = []
	for slot in 2:
		_motion_cues(slot,attack.cues)
	if marks[Finish.VANISH]>=0 and arena.finale.flare:
		_pillars(attack.cues,marks[Finish.VANISH],arena.finale.flare.clock)
	if arena.finale.second:
		_pillars(attack.cues,marks[Finish.FADE],arena.finale.second.clock)
	attack.cues.sort_custom(func(a,b):return a[0]<b[0])
	sequence.resize(3)
	return true


func show_pair(cache: String, id: int, defend: bool) -> bool:
	return show_matchup(cache,[558,id] if defend else [id,9],-1)


func show_matchup(cache: String, pair: Array, winner: int) -> bool:
	cache_dir = cache
	if (pair==[558,9] and winner in [-1,1]) or (pair==[1,9] and winner in [-1,0]):
		return show_battle(cache,pair[0]==1)
	if not arena.prepare(cache,pair):
		return false
	gallery = true
	state = {"gallery":true}
	clips.assign([_model_clip(0,FMMonsterRig.SUMMON),_model_clip(1,FMMonsterRig.SUMMON),_strike(0)])
	clips[1].pan = true
	if not _finish_sequence(clips,winner):
		return false
	finished = func(): close_model.emit()
	_enter("animation")
	return true


func show_battle(cache: String, dragon := false) -> bool:
	cache_dir = cache
	if not arena.prepare(cache,[1 if dragon else 558,9]) or not arena.measured_pair:
		return false
	gallery = true
	state = {"gallery":true}
	clips.assign([_model_clip(0,FMMonsterRig.SUMMON),_model_clip(1,FMMonsterRig.SUMMON),
			_strike(0),_strike(1),_model_clip(0,FMMonsterRig.DEFEAT)])
	if dragon:
		clips[3] = _model_clip(1,FMMonsterRig.DEFEAT)
		clips[4] = _model_clip(0,FMMonsterRig.VICTORY)
	else:
		clips.append(_model_clip(1,FMMonsterRig.VICTORY))
	clips[1].pan = true
	clips[1].lead = FMMonsterArena.PAN.size()
	_measured_times(clips)
	finished = func(): close_model.emit()
	_enter("animation")
	return true


func show_model(cache: String, card: Dictionary) -> bool:
	cache_dir = cache
	if not arena.prepare(cache,[_number(card)]):
		return false
	gallery = true
	state = {"gallery":true}
	_enter("preview")
	return true


func show_ritual(cache: String, source: Dictionary, monster: Dictionary) -> bool:
	if monster.is_empty() or not raster.open(cache):
		return false
	cache_dir = cache
	gallery = true
	state = {"gallery":true,"players":[{"life_points":8000},{"life_points":8000,"deck_remaining":40}]}
	result = monster
	_start_ritual(source)
	return true


func _start_ritual(source: Dictionary) -> void:
	_enter("ritual")
	_begin_ceremony(state,source,result)


func _begin_ceremony(view: Dictionary, source: Dictionary, summoned: Dictionary) -> void:
	var first := RITUAL.new()
	first.wa = raster.wa
	first.pixels.resize(76800)
	texture = ImageTexture.create_from_image(first.render_ritual(view,source,summoned,0))
	entrance_queue = EntranceQueue.new()
	entrance_queue.begin_ritual(raster.wa,view,source,summoned)
	_present_audio()


func _finish_ritual() -> void:
	_stop_entrance()
	if gallery:
		close_model.emit()
	else:
		_enter("guardian")


# SPU voices 20–23, aligned to the two independently timed showcases.
const POT_AUDIO := [[79,"circle"],[133,"flames"],[277,0,0],[307,0,0],[423,1,1],
	[673,0,7],[697,1,4],[1029,1,2],[1038,0,2],[1213,0,3],[1295,"vanish"],[1515,1,6]]
const DRAGON_AUDIO := [[77,"circle"],[135,"flames"],[256,0,4],[271,0,0],
	[281,0,4],[306,0,4],[329,0,4],[356,0,4],[387,0,4],[427,0,4],[487,0,4],
	[513,1,1],[547,0,4],[607,0,4],[667,0,4],[737,0,4],[766,0,4],[797,0,4],
	[807,0,9],[827,0,4],[859,0,4],[886,0,4],[893,1,4],[897,0,6],[916,0,4],
	[945,0,4],[976,0,4],[1016,0,4],[1056,1,5],[1077,0,4],[1137,0,4],[1160,1,0],
	[1177,"vanish"],[1197,0,4],[1272,0,4],[1332,0,4],[1337,0,0],[1346,0,4],
	[1375,0,4],[1404,0,4],[1422,0,4],[1440,0,4],[1477,0,4],[1537,0,4]]


# Each new pillar resets the same voice. Use the effect clock, not
# wall time: held frames must neither add pulses nor skip the last one.
static func _pillars(cues: Array, base: int, clock: PackedByteArray) -> void:
	var step := 1
	for t in clock.size():
		if clock[t]>=step:
			cues.append([base+t,-1,int(step==1)])
			step += 2
			if step>63:
				break


func _measured_cues(sequence: Array[Dictionary]) -> void:
	var cues := []
	for e in (DRAGON_AUDIO if arena.dragon_pair else POT_AUDIO):
		if e.size()==3:
			cues.append(e)
		elif e[1]=="vanish":
			if arena.dragon_pair:
				# This take holds the light two steps later than the
				# general 001 vs 009 recording.
				for i in 32:
					cues.append([e[0]+2*i+maxi(0,i-19),-1,int(i==0)])
			else:
				_pillars(cues,e[0],Finish.steps(Finish.TIMING[558]))
		elif e[1]=="flames":
			for i in 10:
				cues.append([e[0]+9*i,-2,int(i==0)])
		else:
			cues.append([e[0],-3,0])
	for clip in sequence:
		clip.cues = []
		for e in cues:
			var local: int = e[0]-clip.shot
			if local>=0 and local<clip.length:
				clip.cues.append([local,e[1],e[2]])
		clip.cues.sort_custom(func(a,b):return a[0]<b[0])


func _voice(slot: int, index: int) -> void:
	var rig := arena.rigs[slot]
	var sample := rig.sample_audio(index)
	if sample:
		var rule := rig.sample_rule(index)
		sound.play_sample(sample,rig.sample_level(index),64+96*slot+index,rule.x,rule.y)


func _model_sound(clip: Dictionary, old: int) -> void:
	if not sound or sound.muted:
		return
	if clip.has("cues"):
		for e in clip.cues:
			if old<e[0] and tick>=e[0] and e[0]<clip.length:
				match e[1]:
					-3: sound.cue("circle")
					-2: sound.cue("flames")
					-1: sound.cue("vanish")
					_: _voice(e[1],e[2])
		return
	if clip.has("reaction"):
		_model_sound(clip.reaction,old)
	if clip.track==FMMonsterRig.SUMMON and not clip.has("pan"):
		if old<79 and tick>=79:
			sound.cue("circle")
		var fire := 135 if clip.lead==271 else 133
		for i in 10:
			if old<fire+9*i and tick>=fire+9*i:
				sound.cue("flames")
	var rig := arena.rigs[clip.slot]
	for cue in rig.sounds:
		if cue[0]==clip.track and old-clip.lead<cue[1] and tick-clip.lead>=cue[1]:
			_voice(clip.slot,cue[2])


func _next_clip(natural := false) -> void:
	var previous := clips.pop_front() as Dictionary
	if not clips.is_empty():
		var carry := fposmod(elapsed,1.0) if natural else 0.0
		if (previous.kind=="model")!=(clips[0].kind=="model"):
			carry *= 2.0 if previous.kind=="model" else 0.5
		_enter("animation")
		elapsed += carry
		if natural:
			opened_at = 0
		return
	_stop_entrance()
	var done := finished
	finished = Callable()
	phase = ""
	raster.faces.clear()
	done.call()


func _first_field() -> int:
	return int(clips[0].get("start",0)) if phase=="animation" else 0


func _enter(next: String) -> void:
	if next!="animation" or not (clips[0].get("pan",false) or clips[0].get("shot",0)>0 or clips[0].get("survey",0)>0):
		_stop_entrance()
	if sound and next in ["flip","inspect","deal"]:
		sound.cue(next)
	phase = next
	_shown_tick = -1
	if not gallery:
		score_changed.emit()
	tick = _first_field()
	elapsed = tick
	opened_at = 0
	if phase=="preview":
		preview_clip = _model_clip(0,preview_track)
		if preview_track==FMMonsterRig.SUMMON and is_zero_approx(arena.angle):
			var lengths := arena.directions()
			if lengths.x>0:
				preview_clip.lead += arena.opening_shift
				preview_clip.length = preview_clip.lead+lengths.x
				preview_clip.cues = _entrance_cues(lengths,preview_clip.length)
	elif phase=="animation" and clips[0].kind=="ritual":
		var view := state.duplicate()
		view.active_player = clips[0].actor
		_begin_ceremony(view,clips[0].source,clips[0].card)
		opened_at = Time.get_ticks_usec()
		return
	_refresh()
	if phase in ["animation","preview"]:
		opened_at = Time.get_ticks_usec()


func _refresh() -> void:
	if not is_visible_in_tree() or state.is_empty() or phase=="ritual":
		return
	var img: Image
	if phase=="preview":
		if preview_track==FMMonsterRig.SUMMON and is_zero_approx(arena.angle) and arena.directions().x>0:
			img = _directed_image(tick)
		elif preview_track==FMMonsterRig.SUMMON and tick<FMMonsterArena.INTRO:
			img = _intro_image(false)
		else:
			_stop_entrance()
			img = arena.frame(0,preview_track,tick-_model_clip(0,preview_track).lead)
	elif phase=="merging":
		img = _merging()
	elif phase=="animation":
		var clip := clips[0]
		if clip.kind=="ritual":
			return
		if clip.kind=="model":
			if clip.has("survey") and clip.track==FMMonsterRig.SUMMON:
				img = _directed_image(clip.survey+tick)
			elif clip.has("finish") or (clip.has("survey") and tick<mini(clip.cut,arena.focus[0].info[2])):
				img = _directed_image(clip.survey+tick,true)
			elif clip.has("shot"):
				img = _intro_image(clip.shot>0,clip.shot+tick)
			elif clip.track==FMMonsterRig.SUMMON and tick-clip.lead>=arena.rigs[clip.slot].lengths[FMMonsterRig.SUMMON]:
				var rig := arena.rigs[clip.slot]
				var age: int = tick-clip.lead-rig.lengths[FMMonsterRig.SUMMON]
				img = arena.frame(clip.slot,FMMonsterRig.IDLE,age%maxi(1,rig.lengths[FMMonsterRig.IDLE]))
			elif clip.track==FMMonsterRig.SUMMON and (tick<clip.lead or clip.has("pan")):
				img = _intro_image(clip.get("pan",false))
			elif clip.has("cut"):
				img = arena.strike(clip.slot,tick,clip.cut,clip.reaction.lead if clip.has("reaction") else clip.cut)
			else:
				img = arena.frame(clip.slot,clip.track,tick-clip.lead)
		elif clip.kind=="merge":
			img = _merging()
		elif clip.kind=="magic":
			img = raster.magic(state,clip.card,tick)
		elif clip.kind=="summon":
			img = raster.summon(state,clip.card,clip.slot,tick,clip.back)
		else:
			if tick==_first_field():
				raster.terrain = clampi(int(state.get("terrain",0)),0,6)
				img = raster.clash(clip,tick)
				entrance_queue = EntranceQueue.new()
				entrance_queue.begin_battle(raster,clip,tick)
			elif entrance_queue and not entrance_queue.threads.is_empty():
				img = _queued(tick)
			else:
				img = raster.clash(clip,tick)
	else:
		img = raster.render(state,selected,phase,tick,choice,face_up,marked,result)
	if not img:
		return
	if not notice.is_empty():
		raster.text(notice,12,62,37)
		img = raster.image()
	FMHdView.put(self,img)
	_present_audio()


func refresh_graphics() -> void:
	_refresh()


func _present_audio() -> void:
	var old := _shown_tick
	if tick<=old:
		return
	_shown_tick = tick
	if not sound or sound.muted:
		return
	if phase=="preview":
		_model_sound(preview_clip,old)
	elif phase=="ritual" or (phase=="animation" and clips[0].kind=="ritual"):
		for event in RITUAL_AUDIO:
			if old<event[0] and tick>=event[0]:
				sound.cue(event[1])
	elif _joining():
		for mark in _merge_cues():
			if old<mark[0] and tick>=mark[0]:
				sound.cue(mark[1])
	elif phase=="animation":
		var clip := clips[0]
		if clip.kind=="model":
			_model_sound(clip,old)
		elif clip.kind in ["battle","table"]:
			for mark in clip.get("cues",[]):
				if old<mark[0] and tick>=mark[0]:
					sound.cue(mark[1])
		elif clip.kind in ["summon","magic"] and old<30 and tick>=30:
			sound.cue("summon")


# Crossing a cue is a presentation boundary, including the last field
# before a cut. Don't collapse several SPU starts into one late frame.
# Keep fractional time and a bounded catch-up budget; _queued may still
# hold us *before* the marker until its matching image is available.
func _cue_boundary(requested: int) -> int:
	if not sound or sound.muted or requested<=_shown_tick+1:
		return requested
	var marks: Array
	if phase=="ritual" or (phase=="animation" and clips[0].kind=="ritual"):
		marks = RITUAL_AUDIO
	elif phase=="preview":
		marks = preview_clip.get("cues",[])
	elif _joining():
		marks = _merge_cues()
	elif phase=="animation":
		marks = clips[0].get("cues",[])
		if clips[0].kind in ["summon","magic"] and _shown_tick<30 and requested>30:
			return 30
	else:
		return requested
	for mark in marks:
		if mark[0]>_shown_tick:
			return mini(requested,mark[0])
	return requested


func _process(delta: float) -> void:
	if not is_visible_in_tree() or state.is_empty():
		return
	if gallery and phase.is_empty():
		# A battle from the library is over. There is no table behind it.
		return
	if opened_at>0:
		# The engine's next steps also cover the slow frame before a battle
		# and the time spent loading it. Neither is part of the battle.
		var now := Time.get_ticks_usec()
		var since := (now-opened_at)/1000000.0
		opened_at = 0
		if delta==get_process_delta_time() and since<delta:
			delta = since
			opened_at = now
	# MODEL commands count down 16 units every second vertical blank,
	# unlike the 2D UI which uses a 60 Hz timebase.
	var model: bool = phase=="preview" or (phase=="animation" and clips[0].kind=="model")
	elapsed += delta * FMRetailTitleScreen.PRESENTATION_FRAME_RATE * (0.5 if model else 1.0)
	var old := tick
	var quiet := hushed()
	var requested := int(elapsed)
	# At ~30 Hz a queued model can recover between display refreshes.
	# Consume short backlogs in sequence, retaining fractional time.
	# Allow a larger initial gap for starting the worker pool. A slow
	# renderer or long hitch still catches up at the next audio boundary.
	if model and entrance_queue and _shown_tick>=0:
		var gap := requested-_shown_tick
		if gap>1 and gap<=(8 if _shown_tick==0 else 4):
			requested = _shown_tick+1
	tick = _cue_boundary(requested)
	elapsed = minf(elapsed,tick+4.0)
	if tick == old:
		return
	if hushed()!=quiet:
		score_changed.emit()
	if phase=="ritual" or (phase=="animation" and clips[0].kind=="ritual"):
		if tick>=RITUAL.MOTION.FRAMES:
			if phase=="animation":
				_next_clip(true)
			else:
				_finish_ritual()
			return
		if entrance_queue:
			var frame := _queued(tick)
			if frame:
				FMHdView.put(self,frame)
				_present_audio()
		return
	if _joining():
		if tick>=merge_duration:
			if phase=="animation":
				_next_clip()
			else:
				_finish_merge()
		else:
			_refresh()
		return
	if phase=="preview":
		if tick>=preview_clip.length:
			preview_track = FMMonsterRig.IDLE
			_enter("preview")
		else:
			_refresh()
		return
	if phase=="animation":
		var clip := clips[0]
		if tick>=clip.length:
			_next_clip(true)
		else:
			_refresh()
		return
	if not notice.is_empty() and Time.get_ticks_msec()>=notice_until:
		notice = ""
		_refresh()
	if phase=="deal" and tick>=65:
		settle()
	elif phase=="lift" and tick>=FMDuelRaster.LIFT.size():
		_enter("flip")
	elif phase=="flip" and tick>=FMDuelRaster.FLIP.size():
		_enter("turn")
	elif phase in ["deal","lift","flip"] or (phase!="inspect" and old/4!=tick/4):
		_refresh()


func _say(message: String) -> void:
	notice = message
	notice_until = Time.get_ticks_msec()+1600
	_refresh()


func _select(index: int) -> void:
	if state.players[0].hand.is_empty():
		return
	selected = posmod(index,state.players[0].hand.size())
	selected_card.emit(selected)
	_refresh()


func _browse_magic() -> bool:
	var back: Array = state.players[0].get("back_row",[])
	for slot in back.size():
		if back[slot]!=null:
			choice = slot
			_enter("back_row")
			return true
	return false


func _use_magic(slot: int) -> void:
	magic_slot = slot
	var mode := "activate" if slot>=0 else ("cast" if face_up else "set_magic")
	var source := slot if slot>=0 else selected
	candidates = actions.filter(func(a: Dictionary): return a.type==mode and int(a.source)==source)
	if candidates.is_empty():
		_say("Back row full" if mode=="set_magic" else "No target")
		return
	var ritual: String = candidates[0].get("ritual_result","")
	if not ritual.is_empty():
		result = _battle_definition(ritual)
		choice = 0
		face_up = true
		_start_ritual(state.players[0].hand[selected] if slot<0 else state.players[0].back_row[slot])
		return
	if int(candidates[0].target)<0:
		submit.emit(candidates[0].id)
		return
	choice = int(candidates[0].target)
	_enter("place_magic" if mode=="set_magic" else "equip")


func _play() -> void:
	if marked.size()>=2:
		choice = state.players[0].field.size()%5
		if state.players[0].field.size()==5 or _prepare_chain(-1):
			initial_face_up = true
			_enter("zone")
		return
	if not marked.is_empty():
		_say("Mark another card with Up")
		return
	if actions.any(func(a: Dictionary): return a.type in ["cast","set_magic"] and int(a.source)==selected):
		result = state.players[0].hand[selected]
		face_up = result.get("kind","")!="trap"
		_enter("lift")
		return
	candidates = actions.filter(func(a: Dictionary):return a.type=="play" and int(a.source)==selected)
	if candidates.is_empty() and state.get("chains",[]).is_empty():
		_say("Cannot play this card")
		return
	result = state.players[0].hand[selected]
	face_up = false
	_enter("lift")


# What these cards make on that field, once for each star it may take.
func _read_outcome(list: String, order: int, field: int) -> bool:
	candidates.clear()
	for item in state.get(list,[]):
		if int(item[0])==order and (int(item[3]) if item.size()>3 else -1)==field:
			candidates.append({"id":item[2],"card_id":item[1],"chain":true,"target":field,
				"bonus":int(item[4]) if item.size()>4 else 0,
				"step":item[5] if item.size()>5 else "",
				"kept":item.size()>7 and item[7],
				"ritual_result":item[6] if item.size()>6 else ""})
	if candidates.is_empty():
		return false
	result = _battle_definition(candidates[0].card_id)
	var bonus: int = candidates[0].bonus
	if bonus!=0:
		result = result.duplicate()
		result.attack = clampi(int(result.attack)+bonus,0,9999)
		result.defense = clampi(int(result.defense)+bonus,0,9999)
	return true


# Chance in a scene comes from the state of the duel, so that a scene that is
# drawn again looks the same.
func _moment() -> int:
	var sum := int(state.get("turn",0))
	for player in state.get("players",[]):
		sum = sum*31+int(player.get("life_points",0))*64+int(player.get("deck_remaining",0))
	return sum


# An equip card meets a monster of its owner. The card lies first.
func _read_mount(place: int, field: int) -> bool:
	if not _read_outcome("mounts",place,field):
		return false
	var us: Dictionary = state.players[0]
	var step: String = candidates[0].step
	merge_steps.assign([{"first":us.back_row[-place-11] if place<-10 else us.hand[-place-1],"next":us.field[field].card,
		"result":result,"success":step!="retain","retain":false,"equip":step=="equip"}])
	merge_order.assign([place,-field-1])
	merge_duration = FMMergeShow.plan(merge_steps,FMMergeShow.Tail.STAR if _names_star() else
		(FMMergeShow.Tail.RISE if candidates[0].kept else FMMergeShow.Tail.NONE),_moment())
	face_up = true
	return true


func _prepare_chain(field: int) -> bool:
	var hand: Array = state.players[0].hand
	var order := 0
	merge_order.assign(marked if marked.size()>=2 else [selected])
	var prev: Dictionary = state.players[0].field[field].card if field>=0 else hand[merge_order[0]]
	merge_steps.clear()
	for i in merge_order.size():
		var slot := merge_order[i]
		order = order*10+slot+1
		if i==0 and field<0:
			continue
		if not _read_outcome("chains",order,field):
			_say("Cannot combine these cards")
			return false
		var step: String = candidates[0].step
		var success: bool = (step in ["recipe","equip"]) if step!="" else result.id!=hand[slot].id
		merge_steps.append({"first":prev,"next":hand[slot],"result":result,"success":success,"retain":step=="retain","equip":step=="equip"})
		prev = result
	merge_duration = FMMergeShow.plan(merge_steps,FMMergeShow.Tail.STAR if _names_star() else
		(FMMergeShow.Tail.RISE if candidates[0].get("kept",false) else FMMergeShow.Tail.NONE),_moment())
	if field>=0:
		merge_steps[0].covered = state.players[0].field[field].get("face_down",false)
		merge_order.push_front(-field-1)
	face_up = true
	return true


func _is_mount() -> bool:
	return not merge_order.is_empty() and merge_order.size()==2 and merge_order[1]<0 and candidates.any(func(option): return option.get("chain",false))


# A monster that only received equipment keeps its star, and a spell has none.
func _names_star() -> bool:
	if candidates[0].get("kept",false):
		return false
	return FMDuelRaster.type_index(result)<20 or not str(candidates[0].get("ritual_result","")).is_empty()


func _finish_merge() -> void:
	var ritual: String = candidates[0].ritual_result
	if ritual.is_empty():
		_enter("guardian")
		return
	var source := result
	result = _battle_definition(ritual)
	_start_ritual(source)


func _attack() -> void:
	if int(state.players[0].get("attack_lock",0))>0:
		_say("Attack sealed: %d"%int(state.players[0].attack_lock))
		return
	candidates = actions.filter(func(a: Dictionary): return a.type=="attack" and int(a.source)==choice)
	if candidates.is_empty():
		_say("Cannot attack")
		return
	if int(candidates[0].target)<0:
		submit.emit(candidates[0].id)
		return
	choice = 0
	_enter("target")


func _accept() -> void:
	if phase=="ritual":
		_finish_ritual()
		return
	if phase=="animation":
		_next_clip()
		return
	if sound:
		sound.cue("ok")
	match phase:
		"deal": settle()
		"preview":
			preview_track = FMMonsterRig.ATTACK
			_enter("preview")
		"hand": _play()
		"inspect": _enter("hand")
		"place_magic","equip":
			var fitting := candidates.filter(func(option): return int(option.target)==choice)
			if fitting.is_empty():
				_say("Occupied")
			elif fitting.size()>1 and _read_mount(-magic_slot-11 if magic_slot>=0 else -selected-1,choice):
				# The card does not fit, or it makes another monster.
				selected_zone = choice
				choice = 0
				_enter("merging")
			else:
				submit.emit(fitting[0].id)
		"back_row": _use_magic(choice)
		"turn":
			if result.get("kind","monster")!="monster":
				_use_magic(-1)
				return
			initial_face_up = face_up
			choice = state.players[0].field.size()%5
			_enter("zone")
		"zone":
			selected_zone = choice
			var occupied: bool = choice<state.players[0].field.size()
			if occupied or marked.size()>=2:
				if not _prepare_chain(choice if occupied else -1):
					return
				if not _names_star():
					submit.emit(candidates[0].id)
					return
				choice = 0
				_enter("merging")
			else:
				candidates = actions.filter(func(a: Dictionary):return a.type=="play" and int(a.source)==selected)
				if candidates.is_empty():
					_say("Cannot play this card")
					return
				result = state.players[0].hand[selected]
				face_up = initial_face_up
				choice = 0
				_enter("guardian")
		"merging": _finish_merge()
		"guardian":
			var id := str(candidates[choice].id)
			submit.emit("set:"+id.trim_prefix("play:") if not face_up and id.begins_with("play:") else id)
		"target": submit.emit(candidates[choice].id)
		"field": _attack()


func _back() -> void:
	if phase=="ritual":
		_finish_ritual()
		return
	if gallery and phase=="animation":
		close_model.emit()
		return
	if phase=="animation":
		_next_clip()
		return
	match phase:
		"preview": _preview()
		"hand":
			if not marked.is_empty():
				marked.clear()
				_refresh()
			elif not state.players[0].field.is_empty():
				choice = 0
				_enter("field")
			elif not _browse_magic():
				command_mode.emit(true)
		"back_row": _enter("hand")
		"place_magic","equip":
			if magic_slot>=0:
				choice = magic_slot
				_enter("back_row")
			else:
				_enter("turn")
		"guardian":
			if not candidates.is_empty() and not candidates[0].get("chain",false) and not str(candidates[0].get("ritual_result","")).is_empty():
				if magic_slot>=0:
					choice = magic_slot
					_enter("back_row")
				else:
					result = state.players[0].hand[selected]
					_enter("turn")
				return
			if _is_mount():
				var target := selected_zone
				_use_magic(magic_slot)
				choice = target
				return
			face_up = initial_face_up
			choice = selected_zone
			_enter("zone")
		"merging": _finish_merge()
		"zone": _enter("hand" if marked.size()>=2 else "turn")
		"target":
			choice = int(candidates[0].source)
			_enter("field")
		_: _enter("hand")


func _direction(dx: int, dy: int) -> void:
	if phase=="animation":
		return
	if sound:
		sound.cue("mark" if phase=="hand" and dy<0 else "move")
	var step := dx if dx else dy
	match phase:
		"preview":
			if dx:
				arena.angle += dx*PI/12
				_stop_entrance()
				_refresh()
			else:
				preview_track = FMMonsterRig.SUMMON if dy<0 else FMMonsterRig.HIT
				_enter("preview")
		"hand","inspect":
			if dx!=0:
				_select(selected+dx)
			elif phase=="hand" and not state.players[0].hand.is_empty():
				if dy<0 and not marked.has(selected):
					marked.append(selected)
				elif dy>0:
					marked.erase(selected)
				_refresh()
		"turn":
			face_up = not face_up
			_enter("flip")
		"zone":
			choice = posmod(choice+step,mini(5,state.players[0].field.size()+1))
			_refresh()
		"guardian","target":
			choice = posmod(choice+step,candidates.size())
			_refresh()
		"back_row","place_magic":
			if phase=="back_row" and dy<0 and not state.players[0].field.is_empty():
				choice = mini(choice,state.players[0].field.size()-1)
				_enter("field")
			else:
				choice = posmod(choice+step,5)
				_refresh()
		"field","equip":
			if phase=="field" and dy>0 and _browse_magic():
				return
			choice = posmod(choice+step,state.players[0].field.size())
			_refresh()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or state.is_empty() or event is InputEventJoypadMotion or not event.is_pressed() or event.is_echo():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	var pad := int(event.button_index) if event is InputEventJoypadButton else -1
	var action := ""
	if key==KEY_X or event.is_action_pressed("ui_accept"):
		action = "accept"
	elif key in [KEY_Z,KEY_C] or pad==JOY_BUTTON_B:
		action = "back"
	elif key in [KEY_I,KEY_S] or pad==JOY_BUTTON_X:
		action = "inspect"
	elif key==KEY_3 or pad==JOY_BUTTON_RIGHT_SHOULDER:
		action = "preview"
	elif phase=="field" and (key==KEY_D or pad==JOY_BUTTON_Y):
		action = "position"
	elif key==KEY_E or pad in [JOY_BUTTON_Y,JOY_BUTTON_BACK]:
		action = "end"
	else:
		for dir in ["left","right","up","down"]:
			if event.is_action_pressed("ui_"+dir):
				action = dir
	if action=="":
		return
	get_viewport().set_input_as_handled()
	notice = ""
	match action:
		"accept": _accept()
		"back": _back()
		"left": _direction(-1,0)
		"right": _direction(1,0)
		"up": _direction(0,-1)
		"down": _direction(0,1)
		"inspect": _inspect()
		"preview": _preview()
		"position":
			for option in actions:
				if option.type=="position" and int(option.source)==choice:
					submit.emit(option.id)
					return
			_say("Cannot change position")
		"end":
			if phase in ["hand","field","back_row"]:
				for a in actions:
					if a.type=="end_turn":
						submit.emit(a.id)
						return


func _inspect() -> void:
	if phase=="target":
		square_attack = candidates[choice].id
		submit.emit(square_attack)
		square_attack = ""
	elif phase=="preview":
		_preview()
	elif phase=="inspect":
		_enter("hand")
	elif phase=="hand" and not state.players[0].hand.is_empty():
		_enter("inspect")


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or state.is_empty():
		return
	var pt: Vector2 = event.position/size*Vector2(320,240)
	if phase=="hand" and pt.y>=142 and pt.y<206 and pt.x>=14:
		var index := int(pt.x-14)/60
		if index>=state.players[0].hand.size():
			return
		if index!=selected:
			_select(index)
			if event.button_index==MOUSE_BUTTON_LEFT:
				return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		if phase in ["hand","inspect"]:
			_inspect()
		else:
			_back()
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if phase=="guardian" and pt.y>=126 and pt.y<158:
			choice = mini(int(pt.y-126)/16,candidates.size()-1)
		elif phase=="turn" and (pt.x<134 or pt.x>186):
			_direction(1,0)
			return
		elif phase=="hand" and pt.y<142:
			command_mode.emit(true)
			return
		elif phase=="zone" and pt.y>=42 and pt.y<120:
			choice = clampi(int(pt.x)/63,0,mini(4,state.players[0].field.size()))
		elif phase in ["place_magic","back_row"]:
			choice = clampi(int(pt.x)/63,0,4)
		elif phase in ["field","target","equip"]:
			var count: int = state.players[0].field.size() if phase!="target" else candidates.size()
			choice = clampi(int(pt.x)/63,0,count-1)
		_accept()
