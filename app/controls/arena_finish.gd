extends RefCounted

# USA motion, keyed by attacker against 009 or 1000+defender against
# 558. Never use the reference outcome to decide a live game. Both the
# pair and the losing side(s) must agree with the completed engine turn.
const Motion := preload("res://controls/arena_motion.gd")
const BANKS := [
	preload("res://controls/finish_bank0.gd").TABLE,
	preload("res://controls/finish_bank1.gd").TABLE,
	preload("res://controls/finish_bank2.gd").TABLE,
	preload("res://controls/finish_bank3.gd").TABLE,
	preload("res://controls/finish_bank4.gd").TABLE,
	preload("res://controls/finish_bank5.gd").TABLE,
	preload("res://controls/finish_bank6.gd").TABLE,
	preload("res://controls/finish_bank7.gd").TABLE,
]
const COUNT := 0
const WINNER := 1
const IMPACT := 2
const RETURN := 3
const RIPOSTE := 4
const FALL := 5
const LIGHT := 6
const VANISH := 7
const ORBIT := 8
const CHEER := 9
const FADE := 11
const DEFENDER_IDLE := 12
const TRACKS := 13
var meta: Array
var _measured_pair := 0
var poses := preload("res://controls/pose_clock.gd").new()
var camera := Motion.new()
var effects := preload("res://controls/strike_fx.gd").new()
var extended := false
const ProjectedFX := preload("res://controls/counter_fx.gd")
var counter := ProjectedFX.new()
var strike := ProjectedFX.new()
const Flare := preload("res://controls/arena_flare.gd")
const TIMING := preload("res://controls/flare_keys.gd").TABLE
var flare: Flare


static func steps(item: Array) -> PackedByteArray:
	var bits: PackedByteArray = item[4].hex_decode()
	var result := PackedByteArray()
	var step := 0
	for i in item[3]:
		step += (bits[i/8]>>(i%8))&1
		result.append(step)
	return result


static func lookup(id: int) -> Array:
	var bank := (id%1000-1)/100
	if id<=0 or bank>=BANKS.size():
		return []
	return BANKS[bank].get(id,[])


const GUARDED := 3
const GUARDS := preload("res://controls/guard_keys.gd").TABLE
const PAIRS := preload("res://controls/matchup_keys.gd").TABLE
var entrance := Motion.new()
var opening: Array = []


func prepare(attacker: int, defender: int, winner: int) -> bool:
	var id := attacker if defender==9 else (1000+defender if attacker==558 else 0)
	var table := GUARDS if winner==GUARDED else PAIRS
	var pair: Array = table.get(attacker*1000+defender,[])
	_measured_pair = 0 if winner==GUARDED else attacker*1000+defender
	fighters = Vector2i(attacker,defender)
	if winner==GUARDED and pair.is_empty():
		return false
	meta = lookup(id) if pair.is_empty() else pair[0]
	if meta.is_empty() or (winner>=0 and meta[WINNER]!=winner):
		return false
	var compressed: String = pair[1] if not pair.is_empty() else ""
	if not poses.decode(id,[meta[TRACKS],meta[TRACKS+1]],meta[COUNT],meta[VANISH],compressed):
		return false
	opening = []
	if not pair.is_empty():
		opening = pair[2]
		if not entrance.decode(pair[3],48+opening[0]+opening[1]+opening[2]):
			return false
	extended = pair.is_empty() and effects.prepare(id,true)
	# In the 558 survey, ribbon projections move with the defending
	# monster's camera. Reconstructed cuts below use the 009 camera.
	if attacker==558 and defender!=9:
		strike.load_ribbons(defender)
	else:
		strike.load_striker(attacker)
	if meta[RETURN]>=0 and not (extended and defender==9):
		counter.load_defender(defender)
	flare = null
	second = null
	if winner==GUARDED:
		return camera.decode(meta[-1],meta[COUNT])
	if TIMING.has(id):
		var entry: Array = TIMING[id]
		flare = Flare.new()
		flare.load_halo(id)
		flare.prepare(entry[0],Vector3(entry[1],0,entry[2]),steps(entry))
	else:
		# Unmeasured flare: project the losing side's emitters in
		# world space; do not borrow another pair's screen-space halo.
		_make_flare(attacker,defender)
	if meta[WINNER]==2:
		# The defender stands where its opponent looks for it.
		_second_flare(Vector3(-28,0,-506),_clock(attacker,defender,2))
	return camera.decode(meta[-1],meta[COUNT])


func _make_flare(attacker: int, defender: int) -> void:
	var duration: int = maxi(96,meta[ORBIT]-meta[VANISH])
	var times := PackedByteArray()
	for t in duration:
		times.append(1+t*95/(duration-1))
	var center := Vector3(-28,0,-506) if meta[WINNER]==0 else Vector3(27,0,505)
	flare = Flare.new()
	flare.prepare(attacker*1000+defender,center,times)


var composed := false
# Where the flames around 009 burn, for each of the two.
var flames := []
const Director := preload("res://controls/battle_director.gd")
const Lags := preload("res://controls/battle_lags.gd")
const Loads := preload("res://controls/battle_loads.gd")
# A load holds up the step after the one that it was measured with; the
# first one, which gets the effect ready, holds up its own.
const LEAD := 1
const Shield := preload("res://controls/arena_shield.gd")
# After the last step of a battle the arena takes this long to go dark.
const OUTRO := 26
# The arena's own light, as it is while no effect changes it.
const DAYLIGHT := [42,27,84,55,126,84,3,168]
# The step of the battle that each tick shows, from the launch on, and
# the tick of the attack effect that belongs to it.
var passes := PackedInt32Array()
# The field of the duel, the steps before the entrance, and where the
# panorama stands with each step from then on.
const Stage := preload("res://controls/arena_stage.gd")
var terrain := 0
var arrival := 0
var holds := []
var _skies := PackedInt32Array()
var cues := PackedInt32Array()
# Clip, time, entry clip and entry time of both monsters at each tick.
var stances := PackedInt32Array()
const STANCE := 8
# Steps that the shield has been up and has left, and the defender's middle.
var guards := PackedInt32Array()
var shield: Shield
# Cameras of the recordings that the attack effects were taken from.
var strike_view: Motion
var counter_view: Motion
var counter_from := 0
# Where the middle of 009 and of 558 was in them, and how far from there
# this battle's own two monsters are.
const REFERENCE_DEFENDER := Vector3(0,-302,-528)
const REFERENCE_ATTACKER := Vector3(9,-295,508)
const Aim := preload("res://controls/effect_aim.gd")
const Rules := preload("res://controls/aim_rules.gd")
## How the effects of the strike and of the reply follow the opponent.
var rules := [Rules.ARENA,Rules.ARENA]
var _off_defender := Vector3.ZERO
var _off_attacker := Vector3.ZERO
# The middles of both monsters after each step of the director.
var _middles: Array[Vector3] = []
# And how much room they take up, as the effects are told.
var _rooms: Array[Vector3] = []
# A tie: the defender goes after the attacker, by its own lights.
var second: Flare


func length() -> int:
	return meta[COUNT]+OUTRO


# The tick to draw, that of the effect track, and 1 once the defender's
# own track runs. A busy picture shows an earlier one again.
func shown(t: int) -> Vector3i:
	var cut: int = meta[RETURN]
	var reply := cut>=0 and t>=cut
	if composed:
		var fx := counter if reply else strike
		var cue := cues[clampi(t,0,cues.size()-1)]
		var wanted := fx.display_tick(cue)
		if wanted<cue:
			while t>(cut if reply else 0) and cues[t]>wanted:
				t -= 1
		return Vector3i(t,wanted,int(reply))
	if reply:
		t = cut+counter.display_tick(t-cut)
		return Vector3i(t,t-cut,1)
	if t<(meta[FALL] if meta[WINNER]==GUARDED else meta[LIGHT]) or cut>=0:
		t = strike.display_tick(t)
	return Vector3i(t,t,0)


# Each sound once as its marker goes by, again when a clip starts over.
func sounds(rig: FMMonsterRig, slot: int, result: Array) -> void:
	var before := -1.0
	var shown := -1
	for t in meta[COUNT]:
		var i: int = t*STANCE+4*slot
		var clip := stances[i]
		var age := stances[i+1]/16.0
		if t==0:
			before = age-1
		elif clip!=shown or age+1<before:
			before = -1.0 if age<=1 else age-1
		shown = clip
		for cue in rig.sounds:
			if cue[0]==clip and before<cue[1] and age>=cue[1]:
				result.append([t,slot,cue[2]])
		before = age


# How the packets of this tick have to be moved, or null. They belong to
# the attacker's recording, or to the defender's once it strikes back. What
# strikes a monster goes along with its middle, step by step.
func aim(tick: int, reply: bool, view: Transform3D, shown := -1) -> Aim:
	if not composed:
		return null
	var from := counter_view if reply else strike_view
	var row := (tick+counter_from if reply else tick)*32
	if not from or row<0 or row>=from.keys.size():
		return null
	var there := _view_at(tick+counter_from if reply else tick,from)
	var result := Aim.new()
	var track := counter if reply else strike
	var known: bool = track.placed(tick)
	var near := _off_attacker if reply else Vector3.ZERO
	var far := Vector3.ZERO if reply else _off_defender
	var rule: int = rules[int(reply)]
	result.facing = rule>=Rules.FACING
	match rule:
		Rules.SCREEN:
			if not known:
				return null
			near = Vector3.ZERO
			far = near
		Rules.ARENA,Rules.FACING:
			near = Vector3.ZERO
			far = near
		Rules.WHOLE:
			near += far
			far = near
	var moved := result.prepare(there,view,near,far)
	if known:
		var step := track.step_of(tick)
		for ago in maxi(1,step):
			var here := _middles[clampi(2*(passes[maxi(shown,0)]+1-ago),0,_middles.size()-2)+int(not reply)]
			result.drifts.append(here-track.middle(step-1-ago))
			moved = moved or result.drifts[-1]!=Vector3.ZERO
		if track.box!=Vector3.ZERO:
			result.room = _rooms[clampi(2*(passes[maxi(shown,0)]+1-step),0,_rooms.size()-2)+int(not reply)]-track.box
			moved = moved or result.room!=Vector3.ZERO
	return result if moved else null


# Steps the shield has been up and has left, and where it stands.
func ward(t: int) -> PackedInt32Array:
	var i := clampi(t,0,guards.size()/5-1)*5
	return guards.slice(i,i+5)


# Work out a battle that has no recording of its own. The attack effects
# of both cards are known; the director decides everything between them.
func prepare_live(rigs: Array, winner: int, lead: Motion, ages: Vector2i, seed := 0) -> bool:
	if winner<0 or winner>GUARDED or rigs.size()!=2:
		return false
	var a: int = rigs[0].model_id
	var b: int = rigs[1].model_id
	var left := lookup(a)
	var right := lookup(1000+b)
	if left.is_empty() or right.is_empty():
		return false
	# Some low-attack defenders lost to 558 before they could move. Their
	# second survey against 072 has the counter.
	if right[RETURN]<0:
		right = PAIRS.get(72000+b,[[]])[0]
		if right.is_empty() and winner in [1,2]:
			return false
	_measured_pair = 0
	fighters = Vector2i(a,b)
	composed = true
	rules = [Rules.of(a,false),Rules.of(b,true)]
	# The first strike of 558 was measured against every defender.
	var source := left
	if a==558 and b!=9:
		strike.load_ribbons(b)
		source = lookup(1000+b)
	else:
		strike.load_striker(a)
		strike.load_places(a)
	strike_view = Motion.new()
	if not strike_view.decode(source[-1],source[COUNT]):
		return false
	var answer := winner in [1,2]
	if answer:
		counter.load_defender(b)
		counter.load_places(b)
		counter_view = Motion.new()
		counter_from = right[RETURN]
		if not counter_view.decode(right[-1],right[COUNT]):
			return false
	return _direct(rigs,winner,lead,ages,seed)


func _direct(rigs: Array, winner: int, lead: Motion, ages: Vector2i, seed: int) -> bool:
	var director := Director.new()
	director.prepare(rigs,winner,seed)
	director.open(ages)
	var views := []
	_skies.clear()
	var scroll: int = Stage.TURNED_DARK if terrain==Stage.DARKNESS else Stage.TURNED
	_middles.clear()
	_rooms.clear()
	var poses_at := PackedInt32Array()
	var wards := PackedInt32Array()
	var falls := [Vector3i.ZERO,Vector3i.ZERO]
	var extra := OUTRO+1
	var last := PackedInt32Array()
	while extra>0 and director.tick<6000:
		if director.phase>=40:
			extra -= 1
		var yaw := director.camera.yaw
		director.advance()
		var view := director.camera.view()
		scroll = Stage.turned(scroll,director.camera.yaw-yaw,terrain)
		_skies.append_array([scroll,Stage.row_of(director.camera.pitch)])
		if not view.is_empty():
			last = view
		views.append(last)
		for model in director.fighters:
			_middles.append(Vector3(model.center))
			_rooms.append(Vector3(model.size.max(model.fixed)))
			poses_at.append_array([model.clip-1,model.time,model.entry_clip-1,model.entry_time])
		if winner==GUARDED:
			var middle := director.fighters[1].center
			wards.append_array([director.shield_step,director.shield_left,middle.x,middle.y,middle.z])
		if director.entered.get(12,-1)==director.tick and fighters.y!=9 and fighters.x!=558:
			_off_defender = Vector3(director.fighters[1].center)-REFERENCE_DEFENDER
		if director.entered.get(16,-1)==director.tick and fighters.x!=558:
			_off_attacker = Vector3(director.fighters[0].center)-REFERENCE_ATTACKER
		if director.entered.get(22,-1)==director.tick:
			falls[0] = director.fighters[1 if winner==0 else 0].center
		if director.entered.get(26,-1)==director.tick:
			falls[1] = director.fighters[1].center
	var at := director.entered
	if not at.has(40):
		return false
	shield = director.shield
	# From steps to ticks: once as if nothing held the original up, which
	# gives the pictures to measure, and then as long as those take it.
	var lit := _clock(fighters.x,fighters.y,winner)
	var late := PackedByteArray()
	late.resize(views.size())
	_lay_out(at,winner,lit,late,views,poses_at,wards)
	if _pace(rigs,at,late):
		_lay_out(at,winner,lit,late,views,poses_at,wards)
	for slot in 2:
		_mark(slot)
	_open(director,views,lead,ages)
	flare = null
	second = null
	if winner!=GUARDED:
		flare = Flare.new()
		flare.prepare(fighters.x*1000+fighters.y,Vector3(falls[0].x,0,falls[0].z),lit)
	if winner==2:
		_second_flare(falls[1],lit)
	return true


# `late` has the fields beyond two that the original stays with each step.
# Battles against 009 and those of 558 run as they were recorded instead.
# "cues" is the tick of the recording of the effect that shows the same step.
func _lay_out(at: Dictionary, winner: int, lit: PackedByteArray, late: PackedByteArray, views: Array, poses_at: PackedInt32Array, wards: PackedInt32Array) -> void:
	passes.clear()
	cues.clear()
	var ticks := {}
	var struck := fighters.y==9 or fighters.x==558
	var answered := fighters.x==558
	var strikes := {} if fighters.x==558 and fighters.y!=9 else Lags.STRIKES
	var strike_ticks := Lags.first_ticks(strikes,fighters.x,views.size())
	var reply_ticks := Lags.first_ticks(Lags.COUNTERS,fighters.y,views.size())
	var strike_end: int = at.get(14,at.get(20,at.get(30,0)))
	var next: int = at[12]
	var owed := 0
	while next<views.size():
		var tick := passes.size()
		for stage in at:
			if at[stage]==next and not ticks.has(stage):
				ticks[stage] = tick
		var held := owed>0
		if tick>0 and not held:
			if struck and next<=strike_end:
				held = Lags.held(strikes,fighters.x,tick)
			elif answered and at.has(16) and next>at[16] and next<=at[20]:
				held = Lags.held(Lags.COUNTERS,fighters.y,tick-ticks[16])
			elif at.has(22) and next>at[22] and next<=at[23]:
				held = _still(lit,tick-ticks[22])
			elif winner==2 and next>at[26] and next<=at[27]:
				held = _still(lit,tick-ticks[26])
		var step: int = passes[-1] if held else next
		passes.append(step)
		if not at.has(16) or step<at[16]:
			cues.append(tick if struck else maxi(0,strike_ticks[step-at[12]]+Lags.later(Lags.STRIKES_LATER,fighters.x,step-at[12])))
		else:
			cues.append(tick-ticks[16] if answered else maxi(0,reply_ticks[step-at[16]]+Lags.later(Lags.COUNTERS_LATER,fighters.y,step-at[16])))
		if owed>0:
			owed -= 2
		elif not held:
			owed += late[step]
			next += 1
	meta = [ticks[40],winner,ticks[13],ticks.get(16,-1),ticks.get(17,-1),ticks.get(20,ticks.get(30,-1)),
			ticks.get(21,ticks.get(31,-1)),ticks.get(22,-1),ticks.get(23,ticks.get(32,-1)),ticks.get(24,-1),
			ticks.get(25,-1),ticks.get(26,ticks.get(33,-1)),0,[],[]]
	stances.resize(passes.size()*STANCE)
	guards.resize(passes.size()*5 if winner==GUARDED else 0)
	var rows := PackedByteArray()
	rows.resize(passes.size()*32)
	var dark := false
	for tick in passes.size():
		var from: int = passes[tick]
		for i in STANCE:
			stances[tick*STANCE+i] = poses_at[from*STANCE+i]
		for i in (5 if winner==GUARDED else 0):
			guards[tick*5+i] = wards[from*5+i]
		_write_view(rows,tick,views[from])
		# An effect that darkened the arena brings the day back in its own
		# time, also when the attack itself is over.
		var light: Motion
		var index := cues[tick]
		if from<strike_end or dark and not (at.has(16) and from>=at[16]):
			light = strike_view
		elif at.has(16) and from>=at[16] and (from<at[20] or dark):
			light = counter_view
			index += counter_from
		dark = false
		if light and index<light.frames:
			for i in 8:
				rows[tick*32+24+i] = light.keys[index*32+24+i]
				dark = dark or light.keys[index*32+24+i]!=DAYLIGHT[i]
	camera.keys = rows
	camera.frames = passes.size()
	camera.sky.clear()
	for step in passes:
		_note_sky(camera,step,arrival+step-at[6])


# How long the original stays with the steps of the strike and of the reply.
func _pace(rigs: Array, at: Dictionary, late: PackedByteArray) -> bool:
	var loads := Loads.new()
	var changed := false
	for reply in [false,true]:
		if fighters.x==558 or (not reply and fighters.y==9) or (reply and not at.has(16)):
			continue
		var from: int = at[16 if reply else 12]
		var to: int = at[20] if reply else at.get(14,at.get(20,at.get(30,0)))
		var tick: int = meta[RETURN] if reply else 0
		var seen := func(step: int) -> float: return drawn(rigs,reply,tick+step,loads)
		var extra := Loads.extra(fighters.y if reply else fighters.x,fighters.x if reply else fighters.y,reply,to-from+LEAD,seen,terrain)
		for i in extra.size():
			late[from+maxi(0,i-LEAD)] += extra[i]
			changed = changed or extra[i]>0
	return changed


# What the lights of an attack and its target take to draw, by the rule.
func drawn(rigs: Array, reply: bool, tick: int, loads: Loads) -> float:
	var other := 0 if reply else 1
	var track := counter if reply else strike
	var view := _view_at(tick)
	var cue := track.display_tick(cues[tick])
	sample(rigs[other],other,tick)
	var time := loads.lights(track,cue,aim(cue,reply,view,tick))+Loads.monster(rigs[other],view)
	if other<flames.size() and not flames[other].is_empty():
		time += Loads.flames(flames[other],rigs[other].bones[1].origin,passes[tick]-passes[0]+5*other,view)
	return time


func _view_at(tick: int, path := camera) -> Transform3D:
	var row := tick*32
	var view := Transform3D()
	for col in 3:
		for line in 3:
			view.basis[col][line] = path.keys.decode_s16(row+2*(3*line+col))/4096.0
		view.origin[col] = path.keys.decode_s16(row+18+2*col)
	return view


func _note_sky(path: Motion, step: int, since: int) -> void:
	path.sky.append_array([_skies[2*step],_skies[2*step+1],since])


static func _write_view(rows: PackedByteArray, tick: int, view: PackedInt32Array) -> void:
	for i in 12:
		rows.encode_s16(tick*32+2*i,view[i])
	for i in 8:
		rows[tick*32+24+i] = DAYLIGHT[i]


# The entrance as it was recorded, and the way from it to the attack.
func _open(director: Director, views: Array, lead: Motion, ages: Vector2i) -> void:
	var at := director.entered
	var start: int = at[6]
	opening = [at[7]-start,at[9]-at[7],at[12]-at[9]+1,ages.x,0]
	var period: int = director.fighters[1].length(Director.Fighter.IDLE)/16
	opening[4] = posmod(ages.y+opening[0]+opening[1],period)
	var count: int = 48+at[12]-start+1
	var rows := lead.keys.slice(0,32*48)
	rows.resize(count*32)
	for tick in range(48,count):
		_write_view(rows,tick,views[start+tick-48])
	entrance.keys = rows
	entrance.frames = count
	entrance.sky.clear()
	for tick in count:
		var held := holds.filter(func(hold): return tick<=hold).size()
		_note_sky(entrance,start+maxi(tick-48,0),arrival+tick-48+held)


# The steps of the lights around a loser. While the most of them are
# up, the original needs three fields for a step in place of two. Where
# that begins differs from battle to battle; this is the middle of 274.
static func _clock(attacker: int, defender: int, winner: int) -> PackedByteArray:
	var id := attacker if defender==9 and winner==0 else (1000+defender if attacker==558 and winner!=0 else 0)
	if TIMING.has(id):
		return steps(TIMING[id])
	var result := PackedByteArray()
	var step := 0
	for tick in 109:
		if tick<38 or tick>77 or (tick-38)%3:
			step += 1
		result.append(step)
	return result


static func _still(clock: PackedByteArray, tick: int) -> bool:
	return tick>0 and tick<clock.size() and clock[tick]==clock[tick-1]


func _second_flare(middle: Vector3, clock: PackedByteArray) -> void:
	second = Flare.new()
	second.prepare(fighters.y*1000+fighters.x,Vector3(middle.x,0,middle.z),clock)


# Where each clip starts, in the format of the recorded battles.
func _mark(slot: int) -> void:
	var track := []
	var shown := -1 if slot==0 else FMMonsterRig.IDLE
	for tick in meta[COUNT]:
		var i: int = tick*STANCE+4*slot
		var clip := stances[i]
		if clip!=shown and not (slot==0 and tick==0 and clip==FMMonsterRig.IDLE):
			track.append_array([tick,clip,maxi(0,stances[i+3]/16) if stances[i+3]>=0 else -1])
			shown = clip
	meta[TRACKS+slot] = track


# Pose queue intervals relative to the first return command. The
# camera and the projected particles keep their own display clock.
const RETURN_LAG := {374:Vector2i(0,248),494:Vector2i(0,203),719:Vector2i(88,225)}

# USA phase 12; resolve the independently queued pose, not the camera,
# shadow-history index, particle age, sound or simulation clock. A missed
# table swap can hold a rig even while the other rig is still moving.
# These spans belong only to the measured pair, never a composed duel.
func _return_pose(slot: int, t: int) -> int:
	if t<meta[RETURN] or t>=meta[LIGHT]:
		return t
	match _measured_pair:
		558009:
			if t<441 or t in [443,446]:
				return t-1
		558494:
			if (slot==0 and t<524) or t in [527,530,533,536,537] or (slot==1 and t in [631,635,639,640]):
				return t-1
		558119:
			if slot==0:
				# The target stays frozen through the middle of this spell.
				if t>=584 and t<655:
					return 584
				if (t>=419 and t<432) or (t>=437 and t<441) or (t>=447 and t<455) or (t>=460 and t<477) or (t>=490 and t<584 and (t-490)%3==0):
					return t-1
		72366:
			if (t>=398 and t<460) or (t>=353 and t<398 and (t-353)%3==0 and (t!=368 or slot==1)):
				return t-1
			if (t>=462 and t<=492 and t%3==0) or (slot==1 and t==469):
				return t-1
			if t>=543 and t%3==0 and (t<=582 if slot==0 else t in [558,561,564,567,582,585,591]):
				return t-1
		72017:
			# The early stages of a held draw can expose temporary
			# transforms. Use the preceding complete pose, not the
			# transient multi-tick jumps in the live joint buffer.
			if t in [419,422,445,448,451,464,465,466,467,468,469,472,475,478,480,482,484,486,488]:
				return t-1
	return t


# Pot the Trick's spell fades the opposing model with the same colour
# level as the defeat dissolve (USA RAM 0xf3a00, one actor = 0xe20). At
# zero neither the model nor its shadow is submitted, which is also why
# the measured pose stops there. All six surveyed matchups do it at the
# same step of the spell and stay at zero for 140 fields. First tick
# from the start of the attack or of the return, tick when the model is
# back, level per tick (0..128).
const VEILER := 119
const VEIL_ATTACK := [94,228,"7e7c7a78767472706e6c6a68666462605e5c5a58565452504e4c4a48464442403f3d3b39373533312f2d2b29272523211f1d1b19171513110f0d0b0907050301"]
const VEIL_RETURN := [97,263,"7e7c7a7a78787674747270706e6c6a6a686666646462605e5e5c5c5a58585654545250504e4c4c4a48484644444240403f3d3d3b39393735353331312f2d2d2b29292725252321211f1d1d1b19191715151311110f0d0d0b090907050503010100"]
var fighters := Vector2i.ZERO


func veil(slot: int, t: int) -> int:
	var item: Array
	if slot==1 and fighters.x==VEILER and (meta[RETURN]<0 or t<meta[RETURN]):
		item = VEIL_ATTACK
	elif slot==0 and fighters.y==VEILER and meta[RETURN]>=0:
		item = VEIL_RETURN
		t -= meta[RETURN]
	if item.is_empty() or t<item[0] or t>=item[1]:
		return -1
	var levels: String = item[2]
	var at: int = 2*(t-item[0])
	return levels.substr(at,2).hex_to_int() if at<levels.length() else 0


# Each change consists of an absolute tick, a clip index and the idle
# age on entry. The same pose is reproducible after a seek or skipped frame.
# The last command before this one that reached the screen.
func _shown_before(slot: int, track: Array, j: int) -> int:
	j -= 3
	while j>=0 and (not poses.starts[slot].has(j) or (j>=3 and track[j+1]==FMMonsterRig.IDLE and track[j+3]-track[j]==1 and track[j-2]==FMMonsterRig.DEFEAT)):
		j -= 3
	return j


## The step of the original that a tick shows, counted from the attack on.
func step(t: int) -> int:
	return passes[mini(t,passes.size()-1)]-passes[0] if composed else t


func sample(rig: FMMonsterRig, slot: int, t: int) -> void:
	if composed:
		var i := clampi(t,0,stances.size()/STANCE-1)*STANCE+4*slot
		rig.sample(stances[i],stances[i+1]/16.0,stances[i+3]/16.0,stances[i+2],slot==1,{},-1,Transform3D.IDENTITY,true)
		return
	if _measured_pair and meta[RETURN]>=0:
		t = _return_pose(slot,t)
	if slot==1 and meta[RETURN]>=0 and RETURN_LAG.has(rig.model_id):
		var delay: Vector2i = RETURN_LAG[rig.model_id]
		var offset := t-int(meta[RETURN])
		if offset>=delay.x and offset<delay.y:
			t -= 1
	var track: Array = meta[TRACKS+slot]
	var j := track.size()-3
	while j>=0 and track[j]>t:
		j -= 3
	var clip: int = track[j+1] if j>=0 else FMMonsterRig.IDLE
	# A delayed first command can leave the attacker idling for a
	# frame. Use its own entry pose, not the defender's idle age.
	if j<0 and slot==0:
		rig.sample(clip,maxi(0,track[2]+t-track[0]+1))
		return
	var age: int = t-track[j] if j>=0 else t
	var entry := poses.age(slot,j,-1)
	var position := poses.age(slot,j,age)
	# A rapid flurry keeps the idle pose latched before the first
	# impact, even across the tiny idle commands between swings.
	if slot==1 and track.size()>=9 and track[1]==FMMonsterRig.HIT and track[7]==FMMonsterRig.HIT:
		var rapid: bool = track[6]-track[3]<=2
		if rapid and clip==FMMonsterRig.HIT and poses.starts[slot].has(0):
			if position==0:
				rig.sample(FMMonsterRig.IDLE,entry if j==0 else 1.0,-1,FMMonsterRig.IDLE,true)
			else:
				rig.sample(clip,position,maxf(0,poses.age(slot,0,-1)-1),FMMonsterRig.IDLE,true)
			return
		if clip==FMMonsterRig.IDLE and j>=3 and j+3<track.size() and track[j-2]==FMMonsterRig.HIT and poses.starts[slot].has(j-3):
			var last := poses.last_pose(slot,j-3)
			if rapid and position==0 and track[j+3]-track[j]<=2:
				rig.sample(FMMonsterRig.HIT,last+1,track[2],FMMonsterRig.IDLE,true)
				return
			# Longer interruptions blend back from the outgoing hit.
			# Two ticks before the next command the idle keys take over.
			if not rapid and poses.age(slot,j,0)==1 and t<track[j+3]-2 and last<rig.lengths[FMMonsterRig.HIT]-2:
				rig.sample(clip,position,maxf(0,last-1),FMMonsterRig.HIT,true,{},-1,Transform3D.IDENTITY,true)
				return
	# At a command change the pending transform can still be the
	# last one computed by the outgoing clip. Do not shift the
	# interpolation origin of the incoming clip along with it.
	if age==0 and j<0:
		rig.sample(FMMonsterRig.IDLE,fposmod(position+1,maxi(1,rig.lengths[FMMonsterRig.IDLE])),-1,FMMonsterRig.IDLE,true)
		return
	if age==0 and position==0:
		if entry>=0 and clip in [FMMonsterRig.ATTACK,FMMonsterRig.VICTORY,FMMonsterRig.DEFEAT]:
			rig.sample(FMMonsterRig.IDLE,fposmod(entry+1,maxi(1,rig.lengths[FMMonsterRig.IDLE])),-1,FMMonsterRig.IDLE,slot==1)
			return
		# Repeated zero is the outgoing pose then the first idle frame.
		var exiting := clip==FMMonsterRig.IDLE and poses.age(slot,j,1)==0
		if j>=3 and poses.starts[slot].has(j-3) and (exiting or (clip==FMMonsterRig.DEFEAT and entry<0)):
			rig.sample(track[j-2],poses.last_pose(slot,j-3)+1,-1,FMMonsterRig.IDLE,slot==1)
			return
		if clip==FMMonsterRig.DEFEAT and entry<0 and j>=6 and not poses.starts[slot].has(j-3) and track[j-5]==clip and poses.starts[slot].has(j-6):
			# Struck again half way down. The empty idle command
			# between the two falls still shows its second pose.
			rig.sample(FMMonsterRig.IDLE,1.0,-1,FMMonsterRig.IDLE,slot==1)
			return
	var prior := FMMonsterRig.IDLE
	if clip==FMMonsterRig.DEFEAT:
		# On a cut to defeat the hit may not have reached its last
		# key. Skip commands too short to show between the two poses.
		var brief: bool = j>=6 and track[j-2]==FMMonsterRig.IDLE and track[j]-track[j-3]==1 and track[j-5]==FMMonsterRig.DEFEAT
		if (entry<0 or brief) and j>=3:
			var source := _shown_before(slot,track,j)
			var direct := source==j-3
			# A blow that lands during a fall starts it again from the
			# pose before the first one, not from half way down.
			while source>=0 and track[source+1]==FMMonsterRig.DEFEAT:
				direct = false
				if poses.age(slot,source,-1)>=0:
					break
				source = _shown_before(slot,track,source)
			if source>=0 and track[source+1]==FMMonsterRig.DEFEAT:
				entry = poses.age(slot,source,-1)
			elif source>=0:
				prior = track[source+1]
				entry = poses.last_pose(slot,source)
				# If defeat begins at age one, its source was latched
				# one tick before the prior channel's last sample.
				if direct and poses.age(slot,j,0)==1:
					entry = maxf(0,entry-1)
		position = minf(position,maxi(0,rig.lengths[clip]-1))
	# An impact exactly at the idle loop boundary backs up one half tick.
	if clip==FMMonsterRig.HIT and position==0 and entry>0 and entry==rig.lengths[FMMonsterRig.IDLE]:
		entry -= 0.5
	rig.sample(clip,position,entry,prior,slot==1)
