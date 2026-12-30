class_name FMVersusScreen
extends FMDuelScreen

## Two players at one table. The picture always belongs to the player whose
## turn it is, and only that player's controller works. The engine decides
## what is legal; this screen only remembers which space a card lies on.
signal quit

const Table := preload("res://controls/versus_raster.gd")
const IMPACT := preload("res://controls/card_impact.gd")
const REPEAT := [24,4]
## Fields for one space: one of rest, then eight steps.
const STEP := 9
const ACROSS := [2,10,18,25,33,42,50,57,65,73,81,88,96,104,112,119,128,136,144,151,159,167,175,182,190,198,206,213,222,230,238,245,253]
const DOWNWARD := [52,59,67,75,82,89,96,104,111]
const STANDING := ["hand","quit","lift","flip","turn","lower","zone","place","mount","guardian","table","target","raised","card","card_out","fade"]
## The magic, trap and equip cards whose use shows nothing but the card.
const PLAIN := ["set_magic","terrain","dark_hole","raigeki","equip","equip_miss","recover","burn","spell","ritual_miss","discard_trap","trap","fake_trap","decoy_trap"]
const KIND_EQUIP := 23
const DECK := 40
## The sound of a card on the table, from the start of its scene.
const LANDED := 52

var pads := FMTwoPads.new()
var open_cards := false
var mover := 0
## What the engine last said, before any card was hidden.
var facts := {}
## Per player, the space of each monster in the engine's order.
var spaces := [[],[]]
## Per player, back row cards that were laid face up: space -> card.
var laid := [{},{}]
## Column and row on the screen. Rows: 1 the own cards, 0 the own monsters,
## -1 the monsters and -2 the cards of the other player, where a duel begins.
var cursors: Array[Vector2i] = [Vector2i(0,-2),Vector2i(0,-2)]
## Per player, the column the cross-hairs were left in, whether they chose a
## target or the monster for an equip card.
var sights: Array[int] = [0,0]
var cursor := Vector2i.ZERO
var heading := Vector2i.ZERO
var slide := 0
var clock := 0.0
## The clock when the frame, and the arrows beside it, came into view.
var framed_at := 0
var framed := false
var sides_at := -1
## Fields the hand's pointer has been visible so far.
var dots := 0
var aimed := 0
var raised := -1
var equipping := -1
var shown := {}
var shown_from := ""
var holding := {}
var revision := 0
var fading := Callable()
var spin := false
var backwards := false
var arrows_at := 0
var _lowering := false
## Where the question whether to quit was asked: "hand" or "table".
var asked_from := "hand"
## Life points that still run, by player, and the clock they started to be
## seen from. New ones: the field of the coming clips and the value.
var running := {}
var running_at := 0
## Clips are under way, and the count goes by them.
var carried := false
var changes := {}


func configure(cache: String, hidden: bool) -> bool:
	name = "VersusTable"
	raster = Table.new()
	cache_dir = cache
	open_cards = not hidden
	return raster.open(cache) and FMTableViews.ready()


# ---- What the players may see.

static func bare(card: Dictionary) -> Dictionary:
	var copy := card.duplicate()
	for mark in ["hidden","deck_number","veiled","turned","laid_open"]:
		copy.erase(mark)
	return copy


## Whether a player's cards lie open during the own turn.
func _shows(_owner: int) -> bool:
	return open_cards


func _covered(card: Dictionary, number: int, owner: int) -> Dictionary:
	var copy := card.duplicate()
	if not _shows(owner):
		copy.hidden = true
		copy.deck_number = number
	return copy


## Both players as the raster wants them, the one in turn first.
func dress(view: Dictionary) -> Array:
	var players := []
	for side in 2:
		var from: Dictionary = view.players[side]
		var player := from.duplicate()
		var owner := int(from.index)
		player.hand = []
		var cards: Array = from.get("hand",[])
		for i in cards.size():
			player.hand.append(_covered(cards[i],int(from.hand_numbers[i]) if i<from.hand_numbers.size() else 0,owner))
		player.field = []
		for i in from.field.size():
			var item: Dictionary = from.field[i].duplicate()
			item.slot = spaces[owner][i] if i<spaces[owner].size() else i
			item.card = item.card.duplicate()
			item.card.guardian = item.guardian
			if item.get("face_down",false):
				item.card.deck_number = 0 if _shows(owner) else int(from.field_numbers[i])
				if side==1 or not _shows(owner):
					item.card.veiled = true
			player.field.append(item)
		player.back_row = []
		for i in from.back_row.size():
			var card: Variant = from.back_row[i]
			if card==null:
				player.back_row.append(null)
			elif laid[owner].has(i):
				var face: Dictionary = laid[owner][i].duplicate()
				face.laid_open = true
				player.back_row.append(face)
			elif side==0:
				player.back_row.append(_covered(card,int(from.back_numbers[i]),owner))
			else:
				player.back_row.append({"hidden":true,"deck_number":0 if _shows(owner) else int(from.back_numbers[i])})
		# Player 2 draws a first hand when that turn begins.
		if int(view.turn)<=1 and side==1:
			player.deck_remaining = DECK
		players.append(player)
	return players


func _take(payload: Dictionary) -> void:
	facts = payload.state
	mover = int(facts.viewer)
	actions = payload.legal_actions
	state = facts.duplicate()
	state.players = dress(facts)
	state.chains = payload.get("chains",[])
	state.mounts = payload.get("mounts",[])
	state.active_player = 0
	raster.mover = mover
	raster.terrain = int(facts.terrain)
	revision += 1


# ---- Following the cards from space to space.

func _free(owner: int) -> int:
	for i in 5:
		if not spaces[owner].has(i):
			return i
	return 4


func _walk(events: Array, id: String, view: Dictionary) -> void:
	var names := [[],[]]
	for player in facts.players:
		names[int(player.index)] = player.field.map(func(item): return item.card.id)
	var parts := id.split(":")
	for e in events:
		var owner: int = mover if int(e.actor)==0 else 1-mover
		var detail := str(e.get("detail",""))
		var row: Array = spaces[owner]
		if e.type=="card_played":
			if detail=="field_chain":
				if int(e.value)<row.size():
					names[owner][int(e.value)] = e.card_id
			elif detail=="ritual_summon":
				var at := clampi(int(e.value),0,row.size())
				row.insert(at,_free(owner))
				names[owner].insert(at,e.card_id)
			elif not detail in PLAIN and not detail in ["chain_magic","ritual"]:
				row.append(cursor.x if owner==mover and not row.has(cursor.x) else _free(owner))
				names[owner].append(e.card_id)
		elif e.type=="monster_destroyed":
			var at := -1
			if detail in ["trap","sacrifice","material"]:
				at = int(e.value)
			elif parts[0]=="attack":
				at = int(parts[1 if owner==mover else 2])
			if at<0 or at>=row.size() or names[owner][at]!=e.card_id:
				at = names[owner].find(e.card_id)
			if at>=0:
				row.remove_at(at)
				names[owner].remove_at(at)
	# The engine has the last word about how many monsters there are.
	for player in view.players:
		var owner := int(player.index)
		while spaces[owner].size()>player.field.size():
			spaces[owner].pop_back()
		while spaces[owner].size()<player.field.size():
			spaces[owner].append(_free(owner))
		for slot in player.back_row.size():
			if player.back_row[slot]==null:
				laid[owner].erase(slot)


func _monster(space: int, side := 0) -> Dictionary:
	for item in state.players[side].field:
		if int(item.slot)==space:
			return item
	return {}


func _index(space: int, side := 0) -> int:
	return spaces[mover if side==0 else 1-mover].find(space)


func _legal(type: String, source: int, target := -2) -> Dictionary:
	for option in actions:
		if option.type==type and int(option.source)==source and (target==-2 or int(option.target)==target):
			return option
	return {}


# ---- Scenes.

func _scene(scene: String, more := {}) -> Dictionary:
	var clip := {"kind":"table","scene":scene,"mover":mover,"terrain":int(facts.get("terrain",0)),"players":state.players}
	clip.merge(more,true)
	clip.length = Table.length_of(clip)
	return clip


# A button is heard at once, but the scenes do not all begin equally soon.
# The computer needs no button: its own pauses count the fields.
var _held := 0
var _goes_on := false
var _next := Callable()

func _by_hand() -> bool:
	return true


func _soon(fields: int, what: Callable) -> void:
	if _by_hand():
		_held = fields
		_next = what
	else:
		what.call()


# The scenes that begin a field sooner than the others.
var _sooner := false

func _at_once(id: String) -> void:
	_sooner = _by_hand()
	_ask(id)
	_sooner = false


func _run(list: Array, done: Callable) -> void:
	clips.assign(list)
	finished = done
	_enter("animation")


func begin(payload: Dictionary) -> void:
	spaces = [[],[]]
	laid = [{},{}]
	running.clear()
	changes.clear()
	_take(payload)
	var players: Array = state.players.duplicate()
	players[0] = players[0].duplicate()
	_run([_scene("opening",{"players":players,"cues":_deal(Table.OPENED+15,players[0].hand.size())})],_wait)


static func _deal(first: int, count: int) -> Array:
	return range(count).map(func(i): return [first+8*i,"approach"])


# The next choice belongs to the player in turn.
func _wait() -> void:
	_stop_entrance()
	clips.clear()
	marked.clear()
	merge_steps.clear()
	candidates.clear()
	raster.faces.clear()
	result = {}
	selected = 0
	raised = -1
	equipping = -1
	slide = 0
	heading = Vector2i.ZERO
	state.erase("lifted")
	holding.clear()
	shown = {}
	if is_visible_in_tree():
		grab_focus()
	cursor = cursors[mover]
	if facts.played:
		_enter("table")
	else:
		# The pointer begins anew with every turn. A player's was there a
		# field before the buttons work.
		if phase not in STANDING:
			dots = int(_by_hand())
		_enter("hand")


## The engine accepted an action. Shows what happened, then calls `done`.
func show_answer(payload: Dictionary, id: String, done: Callable) -> void:
	play_events(payload,id,func():
		_take(payload)
		done.call())


func wait() -> void:
	_wait()


# Hands a move to the engine.
func _ask(id: String) -> void:
	submit.emit(id)


## The same view from the other seat.
static func turned_view(view: Dictionary) -> Dictionary:
	var copy := view.duplicate()
	copy.players = [view.players[1],view.players[0]]
	copy.viewer = 1-int(view.viewer)
	return copy


func _prepare_chain(field: int) -> bool:
	if not super(field):
		return false
	for step in merge_steps:
		step.first = bare(step.first)
		step.next = bare(step.next)
		if not _turns_in_flight():
			# The cards have turned over before they start to fly.
			step.covered = false
	if field>=0:
		merge_order[0] = -int(spaces[mover][field])-1
	return true


# The base class has read the events into plain clips by now. Here they get
# their places on this table and the camera moves in between.
func _stage(payload: Dictionary, id: String) -> void:
	var before: Array = state.players
	var parts := id.split(":")
	var rows: Array = spaces.duplicate(true)
	_walk(payload.events,id,payload.state)
	var view: Dictionary = payload.state
	if parts[0]=="end" and int(view.viewer)==mover:
		view = turned_view(view)
	var dressed := dress(view)
	var after: Array = dressed if int(view.viewer)==mover else [dressed[1],dressed[0]]
	var list: Array[Dictionary] = []
	var landed := cursor
	match parts[0]:
		"end":
			var hand: int = view.players[0].hand.size()
			var drawn := hand
			if int(view.turn)>2:
				drawn = clampi(int(facts.players[1].deck_remaining)-int(view.players[0].deck_remaining),0,hand)
			cursors[mover] = cursor
			var early := 0 if Table.laden(before) else 7
			var turning := {"early":early,"after":dressed,"drawn":drawn,"card":_strip_card(),"far":cursor.y<0,"cues":_deal(Table.LATE+Table.DEALS-5-early,drawn)}
			if phase=="table":
				var seen := _view()
				turning.frame = seen.frame
				if seen.sides:
					turning.arrow_at = seen.arrow
			list.append(_scene("around",turning))
			clips.assign(list+_ending(payload,dressed,1-mover))
			return
		"position":
			var item := _monster(cursor.x)
			list.append(_scene("twist",{"slot":cursor.x,"card":item.card,"back":item.get("face_down",false),"defending":item.get("defending",false),"cues":_turn_sounds()}))
		"place":
			var card: Dictionary = before[0].hand[int(parts[1])]
			if face_up:
				laid[mover][int(parts[2])] = bare(card)
				after = dress(view)
			landed = Vector2i(int(parts[2]),1)
			list.append(_scene("lay",{"row_id":Table.BACK,"slot":landed.x,"index":int(parts[1]),"card":card,"face":bare(card),"back":not face_up,
				"before":before,"players":after,"cues":[[53+Table._calm(before)+LANDED,"summon"]]}))
			list[-1].merge(_resting(int(parts[1])))
	var strike := {}
	var struck := false
	var over := winner_of(payload)>=0
	if parts[0]=="attack":
		strike = _strike_scene(rows,int(parts[1]),int(parts[2]))
		landed = Vector2i(strike.slot,0)
	var models := false
	for i in clips.size():
		var clip: Dictionary = clips[i]
		match clip.kind:
			"battle":
				if not struck:
					list.append(strike)
				struck = true
				_dress_battle(clip,strike,before,after,rows)
				list.append(clip)
				if clip.revealed>=0 and not over:
					list.append(_scene("settle",{"slot":clip.revealed,"card":_at(after,clip.revealed).card,"players":after}))
			"model":
				if not struck:
					strike.shut = strike.length
					strike.length += Table.SHUT
					list.append(strike)
				struck = true
				models = true
				list.append(clip)
			"summon":
				var slot: int = spaces[mover][mini(int(clip.slot),spaces[mover].size()-1)]
				landed = Vector2i(slot,0)
				var face: Dictionary = _at(after,slot).get("card",clip.card)
				# A card nobody saw yet shows its face when it lies there.
				var card: Dictionary = before[0].hand[int(parts[1])] if parts[0] in ["play","set"] else face
				list.append(_scene("summon",{"slot":slot,"card":card,"face":face,"back":clip.back,"landing":true,"players":after,"cues":[[LANDED,"summon"]]}))
				if clip.has("start"):
					list[-1].start = clip.start
			"merge":
				clip.start = FMMergeShow.FLIGHT
				list.append(clip)
			"magic":
				var detail: String = clip.get("detail","")
				if clip.has("attack"):
					# A trap answers the attack before the blow falls.
					struck = true
					list.append_array(_answer_scenes(strike,clip,before,after,rows,over))
				elif detail=="trap" and not list.is_empty() and list[-1].has("landing"):
					_weaken(list[-1],int(clip.slot))
				elif detail=="trap":
					pass
				elif detail=="equip" and equipping>=0:
					var mounted := _at(after,cursor.x)
					list.append({"kind":"merge","length":merge_duration,"start":FMMergeShow.FLIGHT})
					list.append(_scene("summon",{"slot":cursor.x,"card":mounted.card,"back":false,"landing":true,"players":after,"start":RISEN,"cues":[[LANDED,"summon"]]}))
				else:
					list.append(_use_scene(clip.card,parts,after,view,list,detail,_sprung(i)))
			_:
				list.append(clip)
	if models and not over:
		list.append(_scene("down",{"players":after}))
	if equipping>=0:
		landed = Vector2i(equipping,1)
		equipping = -1
	cursor = landed
	cursors[mover] = landed
	clips.assign(list+_ending(payload,after,mover))
	_count_life(after)


# The space of the trap that turns the next card around, or -1.
func _sprung(i: int) -> int:
	return int(clips[i+1].slot) if i+1<clips.size() and clips[i+1].get("detail","")=="trap" else -1


# The camera goes to the trap and back, then both cards open and one burns.
func _answer_scenes(strike: Dictionary, trap: Dictionary, before: Array, after: Array, rows: Array, over: bool) -> Array:
	var decoy: bool = trap.detail=="decoy_trap"
	var place := [1,Table.BACK,int(trap.slot)]
	var show := FMSpellShow.spring(place[2])
	strike.scene = "trap"
	strike.show = show
	strike.shown = [strike.shown[0],bare(trap.card)]
	strike.cues = show.cues.map(func(cue): return [Table.LEAD+Table.SPRUNG+int(cue[0]),cue[1]])
	strike.length = Table.length_of(strike)
	var fire := {"kind":"battle","cards":[strike.card,trap.card],"lost":[not decoy,decoy],"actor":0,"seed":trap.attack.seed,
		"damage":0,"returned":false,"hud":trap.attack.hud,"defending":false}
	IMPACT.plan_trap(fire)
	_dress_battle(fire,strike,before,after,rows)
	fire.lifted.append(place)
	var list := [strike,fire]
	if fire.revealed>=0 and not over:
		list.append(_scene("settle",{"slot":fire.revealed,"card":_at(after,fire.revealed).card,"players":after}))
	return list


# A trap turns an equip card around once the monster has landed.
func _weaken(landing: Dictionary, slot: int) -> void:
	landing.show = FMSpellShow.spring(slot,landing.slot)
	landing.cues += landing.show.cues.map(func(cue): return [55+int(cue[0]),cue[1]])
	landing.length = Table.length_of(landing)


# ---- Life points take their time to reach a new value. They run on
# whatever is on the screen meanwhile.

func _count_life(after: Array) -> void:
	var past := 0
	var from := -1
	for clip in clips:
		if clip.kind in ["battle","model"] and from<0:
			from = past+(int(clip.hits[0].at) if clip.kind=="battle" else 0)-6
		elif clip.has("counts"):
			from = past+int(clip.counts)
		past += _lasts(clip)
	for side in 2:
		var goal := int(after[side].life_points)
		if goal!=int(state.players[side].life_points):
			changes[Table.seat(side,mover)] = [int(state.players[side].life_points),[maxi(0,from),goal]]


static func _lasts(clip: Dictionary) -> int:
	if clip.kind=="battle":
		return int(clip.length)-IMPACT.held(clip,int(clip.length))
	return (int(clip.length)-int(clip.get("start",0)))*(2 if clip.kind=="model" else 1)


# Every clip knows what the counters show while it runs.
func _spread_life() -> void:
	if clips[0].has("tally"):
		return
	var since := 0 if carried else int(clock)-running_at
	carried = true
	var all := {}
	for player in running:
		all[player] = Table.later(running[player],since)
	for player in changes:
		all[player] = (all[player] if all.has(player) else [changes[player][0]])+[changes[player][1]]
	changes.clear()
	var past := 0
	for clip in clips:
		clip.tally = {}
		for player in all:
			clip.tally[player] = Table.later(all[player],past-int(clip.get("start",0)))
		past += _lasts(clip)
	running = {}
	for player in all:
		running[player] = Table.later(all[player],past)


func _seen_life() -> int:
	var now := int(clock)-running_at
	for player in running.keys():
		if Table.counted(running[player],now-1)==int(running[player][-1][1]):
			running.erase(player)
	return now


func _strip_card() -> Dictionary:
	return _under_cursor() if phase in ["table","animation"] else {}


static func _at(players: Array, space: int, side := 0) -> Dictionary:
	for item in players[side].field:
		if int(item.slot)==space:
			return item
	return {}


func _strike_scene(rows: Array, source: int, target: int) -> Dictionary:
	var own: Dictionary = state.players[0].field[source]
	var other: Dictionary = state.players[1].field[target] if target>=0 else {}
	var slot: int = rows[mover][source]
	var facing: int = rows[1-mover][target] if target>=0 else -1
	return _scene("strike",{"slot":slot,"target":facing,"column":4-facing if target>=0 else cursor.x,
		"card":own.card,"other":other.get("card",{}),
		"fighters":[own.card,other.get("card",{})],
		"backs":[own.get("face_down",false),other.get("face_down",false)],
		"shown":[bare(own.card),bare(other.card) if target>=0 else {}],
		"defending":other.get("defending",false)})


func hushed() -> bool:
	return phase=="animation" and not clips.is_empty() and clips[0].has("shut") and tick>=int(clips[0].shut)+Table.HUSHED


func _dress_battle(clip: Dictionary, strike: Dictionary, before: Array, after: Array, _rows: Array) -> void:
	clip.mover = mover
	clip.terrain = int(facts.terrain)
	clip.players = before
	clip.after = after
	clip.lifted = [[0,Table.MONSTERS,strike.slot]]
	if strike.target>=0:
		clip.lifted.append([1,Table.MONSTERS,strike.target])
	clip.cards = clip.cards.map(func(card): return bare(card))
	clip.revealed = -1
	clip.fighter = strike.card
	if strike.backs[0] and not _at(after,strike.slot).is_empty():
		clip.revealed = strike.slot
	else:
		# The cross-hairs come back a little after the light does. A
		# survivor turns face up in the meantime.
		clip.length += 6
	for cue in clip.cues:
		cue[0] -= FMSpellShow.EAR-1


func _use_scene(card: Dictionary, parts: PackedStringArray, after: Array, view: Dictionary, list: Array, detail := "", snare := -1) -> Dictionary:
	var clip := {"card":card,"shown":card,"after":after,"to":"over" if cursor.y<0 else "field"}
	if int(view.terrain)!=int(facts.terrain):
		clip.next_terrain = int(view.terrain)
	if not list.is_empty():
		# The result of a combination waits where it was made, then opens.
		clip.from = "cut"
		clip.at = Vector2i(int(merge_steps[-1].end),FMMergeShow.PLACE.y)
		clip.skip = 53
	elif parts[0]=="activate":
		clip.from = "back"
		clip.slot = int(parts[1])
		clip.card = shown if not shown.is_empty() else card
		clip.merge(_brought_up(clip.slot),true)
	else:
		clip.from = "hand"
		clip.index = int(parts[1]) if parts.size()>1 and parts[0]=="cast" else selected
		clip.card = state.players[0].hand[clip.index]
		clip.merge(_held_up(clip.index))
	var skip: int = clip.get("skip",26 if clip.from=="hand" else 0)
	clip.show = FMSpellShow.plan(FMSpellShow.effect_of(card,detail,int(view.terrain)),state.players,after,snare)
	var first: int = Table.FADES+int(clip.show.linger)-skip
	clip.cues = clip.show.cues.map(func(cue): return [first+int(cue[0]),cue[1]])
	clip.cues.sort_custom(func(a,b): return a[0]<b[0])
	clip.counts = first+int(clip.show.camera)-2
	return _scene("use",clip)


# Where a card of the hand is before it is used, and where it lies while a
# space is chosen, if that is not the usual place.
func _held_up(_index_in_hand: int) -> Dictionary:
	return {}


func _resting(_index_in_hand: int) -> Dictionary:
	return {}


# Whether the cards of a combination turn over on their way. With another
# player at the table they are shown first.
func _turns_in_flight() -> bool:
	return false


# How a card of the back row gets to the middle, if it is not there yet.
func _brought_up(_slot: int) -> Dictionary:
	return {}


# The equip card of the back row that is being used, as the table shows it.
func _equip() -> Dictionary:
	var card: Variant = state.players[0].back_row[equipping]
	return card if card!=null else {}


# An equip card from the back row joins its monster like a fusion.
func _mount(index: int) -> void:
	var item: Dictionary = state.players[0].field[index]
	var monster := bare(item.card)
	monster.cover = item.card
	var equip := bare(facts.players[0].back_row[equipping])
	equip.cover = state.players[0].back_row[equipping]
	merge_steps[0].first = equip
	merge_steps[0].next = monster
	merge_steps[0].result = bare(result)
	merge_order[1] = -cursor.x-1
	state.lifted = [[0,Table.MONSTERS,cursor.x],[0,Table.BACK,equipping]]
	var fetch := _scene("fetch",{"slot":cursor.x,"equip_slot":equipping,"monster":monster,"monster_back":item.get("face_down",false),"equip":equip,"told":_equip(),"under":item.card,
		"equip_back":not _equip().get("laid_open",false),"flying":_turns_in_flight()})
	merge_steps[0].covered = fetch.flying and fetch.equip_back
	merge_steps[0].next_covered = fetch.flying and fetch.monster_back
	if _names_star():
		choice = 0
		_run([fetch],_enter.bind("merging"))
		return
	_run([fetch],func():
		phase = "zone"
		_ask(candidates[0].id))


# Whose button sends the letters away.
func _leads(winner: int) -> int:
	return winner


# The letters stay until the winner has seen enough.
func _hurry(player: int, button: String) -> bool:
	if phase!="animation" or clips[0].get("scene","")!="victory" or player!=_leads(clips[0].winner):
		return false
	var span := Table.parting(clips[0])
	if button in ["cross","circle","square"] and tick>=span.x and tick<span.y-1:
		elapsed += span.y-1-tick
		tick = span.y-1
	return true


## 0 or 1 once the duel is decided, -1 before.
static func winner_of(payload: Dictionary) -> int:
	var view: Dictionary = payload.state
	if view.get("winner")==null:
		return -1
	return int(view.players[int(view.winner)].index)


func _ending(payload: Dictionary, players: Array, seat: int) -> Array[Dictionary]:
	var last: Array[Dictionary] = []
	var winner := winner_of(payload)
	if winner<0:
		return last
	var bright := true
	for clip in clips:
		if clip.kind=="battle":
			clip.length = clip.cut
			bright = false
	last.append(_scene("victory",{"winner":winner,"players":players,"bright":bright,"mover":seat}))
	return last


# ---- Pictures.

func _view() -> Dictionary:
	var v := {"phase":phase,"mover":mover,"terrain":int(facts.terrain),"players":state.players,"tick":int(clock)-framed_at,"dots":dots,"age":tick,"clock":int(clock),
		"tally_at":_seen_life(),"tally":running,"selected":selected,"card":_strip_facts(),"marks":marked,"arrows":-1,"turning":-1,"choice":choice,"face_up":face_up,"back":not face_up}
	match phase:
		"lift":
			v.arrows = tick-13
			v.card = result
		"lower":
			v.age = tick-1
			v.card = result
		"flip":
			v.arrows = int(clock)-arrows_at
			v.turning = tick
			v.card = result
			v.backwards = backwards
			if _lowering:
				v.face_up = true
		"turn":
			v.arrows = int(clock)-arrows_at
			v.card = result
		"zone","place","mount":
			v.frame = Vector2i(_column(),53)
			v.under = _placed()
			v.card = _equip() if phase=="mount" else _named()
			v.slot = equipping
			v.since = int(clock)-aimed
			v.merge(_resting(selected))
		"guardian":
			v.card = result
			v.stars = FMDuelRaster.stars(result)
			v.lifted = state.get("lifted",[])
		"table":
			var row: int = DOWNWARD[clampi(8*(cursor.y if cursor.y>=0 else cursor.y+2)+heading.y*clampi(slide-1,0,8),0,8)]
			v.across = 0 if cursor.y>=0 else 16
			if _crosses():
				v.across = absi(v.across-clampi(slide-1,0,16))
				row = Table.CROSSED[v.across]
			v.frame = Vector2i(_column(),row)
			v.sides = sides_at>=0
			v.arrow = int(clock)-sides_at
		"target":
			v.slot = raised
			v.card = _monster(raised).get("card",{})
			v.under = _monster(4-cursor.x,1).get("card",{})
			v.frame = Vector2i(_column(),53)
			v.since = int(clock)-aimed
		"raised":
			v.slot = raised
			v.card = shown
			v.turning = tick if spin else -1
			v.backwards = backwards
			v.arrows = int(clock)-arrows_at
	return v


func _column() -> int:
	return ACROSS[clampi(8*cursor.x+heading.x*maxi(0,slide-1),0,32)]


func _crosses() -> bool:
	return cursor.y+heading.y+cursor.y==-1 and heading.y!=0


func _under_cursor() -> Dictionary:
	var side := int(cursor.y<0)
	var slot := 4-cursor.x if side else cursor.x
	if cursor.y in [0,-1]:
		return _monster(slot,side).get("card",{})
	var card: Variant = state.players[side].back_row[slot]
	return card if card!=null else {}


func _placed() -> Dictionary:
	if phase=="place" and result_row()==Table.BACK:
		var card: Variant = state.players[0].back_row[cursor.x]
		return card if card!=null else {}
	return _monster(cursor.x).get("card",{})


func _real_placed() -> Dictionary:
	var us: Dictionary = facts.players[0]
	if phase!="mount" and result_row()==Table.BACK:
		return us.back_row[cursor.x] if us.back_row[cursor.x]!=null else {}
	var index := _index(cursor.x)
	return us.field[index].card if index>=0 else {}


func _strip_facts() -> Dictionary:
	match phase:
		"hand": return state.players[0].hand[selected] if selected<state.players[0].hand.size() else {}
		"table": return _under_cursor()
	return {}


func _may_turn() -> bool:
	return cursor.y==0 and not _legal("position",_index(cursor.x)).is_empty()


# Names what the still part of the picture depends on.
func _still_key(v: Dictionary) -> String:
	if phase in ["lift","lower","flip","turn","hand"]:
		return "hand %d"%revision
	if phase=="guardian":
		return "guardian %d %s"%[revision,v.lifted]
	return "%s %d %d %d %d"%[phase,revision,raised,int(phase=="place" and result_row()==Table.BACK),v.get("across",0)]


func _picture() -> Image:
	if phase in ["card","card_out"]:
		_card_page(bare(shown))
		return raster.image()
	var now := phase
	if phase in ["quit","fade"]:
		phase = asked_from
	var v := _still_view()
	if now=="quit":
		v.asked = choice
	phase = now
	var img: Image = raster.standing(v)
	if phase=="fade":
		FMPageFade.apply(raster,tick,true)
		img = raster.image()
	return img


func _still_view() -> Dictionary:
	var v := _view()
	if phase in ["zone","place","mount"]:
		v.phase = "mount" if phase=="mount" else ("zone" if result_row()==Table.BACK else "place")
	v.still = _still_key(v)
	return v


# The large card comes in over the picture it was opened from.
func _card_page(card: Dictionary) -> void:
	var now := phase
	phase = shown_from
	raster.standing(_still_view())
	phase = now
	if phase=="card" or tick<_closes:
		FMCardTurn.opening(raster,card,_card_step())
	else:
		FMCardTurn.closing(raster,card,(tick-_closes)/2)


## The large card appears four fields after the button and turns over once it
## has rested. The page works in steps of two fields, so an odd field makes it
## rest two longer, and a button between two steps counts from the next one.
const APPEARS := 4
const TURNS := 36
var _turns := TURNS
var _closes := 0
var _opened := 0

func _card_step() -> int:
	if phase=="card_out":
		return FMCardTurn.SETTLED
	if tick<APPEARS:
		return 0
	if tick<_turns:
		return mini(tick/2,FMCardTurn.TURN)
	return mini(FMCardTurn.TURN+1+(tick-_turns)/2,FMCardTurn.SETTLED)


## Whether the large card can be put away.
func card_rests() -> bool:
	return phase=="card" and tick>=_turns+2*(FMCardTurn.SETTLED-FMCardTurn.TURN-1)


func _refresh() -> void:
	if not is_visible_in_tree() or state.is_empty():
		return
	if phase in STANDING:
		_drawn = int(clock)
		_dirty = false
		FMHdView.put(self,_picture())
		_shown_tick = tick
		return
	raster.tally = clips[0].get("tally",{}) if phase=="animation" else running
	raster.tally_at = tick if phase=="animation" else _seen_life()
	super()


func _exit_tree() -> void:
	super()
	raster.rest()
	FMCardTurn.finish()


func _enter(next: String) -> void:
	if next=="animation" and _sooner and not clips[0].has("start"):
		clips[0].start = 1
	_sooner = false
	_held = 0
	_goes_on = false
	if next in ["place","zone","table","mount","target"]:
		if not framed:
			framed_at = int(clock)
		framed = true
		if next!="table":
			sides_at = -1
		elif phase=="animation":
			sides_at = int(clock) if sides_at>=0 and _may_turn() else -1
	if next=="animation" and clips[0].kind=="table":
		clips[0].beat = int(clock)-framed_at
		clips[0].dots = dots
		clips[0].arrow = int(clock)-sides_at
		dots += Table.pointed(clips[0])
		framed = clips[0].scene in ["twist","aim","unaim","climb","descend"]
		if clips[0].scene!="twist":
			sides_at = -1
		clips[0].aimed = 1 if clips[0].scene in ["aim","climb"] else int(clock)-aimed
	if next=="animation":
		_spread_life()
	elif carried:
		carried = false
		running_at = int(clock)
	if next=="flip" and _lowering:
		# The card only turns back on its way down.
		var speaker := sound
		sound = null
		super(next)
		sound = speaker
	else:
		super(next)
	if next in ["hand","table"]:
		raster.warm(["place","far","aim","strike","field","turn","trap"])


# The cards have already come together when they begin to combine.
func _first_field() -> int:
	return FMMergeShow.FLIGHT if phase=="merging" else super()


func _merge_clip() -> Dictionary:
	var clip := super()
	clip.tally = raster.tally
	clip.tally_since = raster.tally_at-tick
	return clip


# ---- Time.

func _process(delta: float) -> void:
	if not is_visible_in_tree() or state.is_empty():
		return
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	if not phase in STANDING:
		super(delta)
		return
	elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	var now := mini(int(elapsed),tick+4)
	elapsed = minf(elapsed,now+1.0)
	if now==tick:
		return
	for i in now-tick:
		tick += 1
		var old := phase
		_advance()
		if phase!=old or not phase in STANDING:
			return
	if _moving():
		_refresh()


# Drawing takes most of a field, so nothing is drawn that did not change.
func _moving() -> bool:
	if not running.is_empty():
		return true
	match phase:
		"hand": return _dirty or dots%4==0
		"zone","place": return _dirty or slide>0 or dots%4==0 or _passed(6,framed_at)
		"table": return _dirty or slide>0 or _passed(6,framed_at) or sides_at>=0 and (int(clock)-sides_at)%36 in [0,8,16,24]
		"mount","target": return _dirty or slide>0 or _passed(6,framed_at) or _passed(6,aimed)
		"turn": return _dirty or _passed(5,arrows_at)
		"raised": return _dirty or spin or _passed(5,arrows_at)
		"card": return tick<=_turns+2*(FMCardTurn.SETTLED-FMCardTurn.TURN)
	return true


func _passed(fields: int, since := 0) -> bool:
	return (int(clock)-since)/fields!=(_drawn-since)/fields


var _drawn := 0
var _dirty := false


# The signs of the two shoulder buttons, beside a monster that may turn.
func _show_sides() -> void:
	var turns := _may_turn()
	if turns!=(sides_at>=0):
		sides_at = int(clock) if turns else -1
		_dirty = true


func _arrive() -> void:
	if not _strikes():
		_cue("move")
	cursor += heading
	slide = 0
	heading = Vector2i.ZERO
	_dirty = true
	if phase=="table":
		_show_sides()
	elif phase=="mount":
		sights[mover] = cursor.x


# The step that ends in an attack on a monster makes no sound of its own.
func _strikes() -> bool:
	return false


# What is heard when a monster is turned.
func _turn_sounds() -> Array:
	return [[0,"flip"]]


func _advance() -> void:
	if phase in ["hand","zone","place"] or phase=="quit" and asked_from=="hand":
		dots += 1
	if _held>0:
		_held -= 1
		if _held==0:
			_next.call()
			return
	if phase=="table" and slide==0:
		_show_sides()
	for button in holding.keys():
		holding[button] += 1
		if phase=="hand" and holding[button]>=REPEAT[0] and (int(holding[button])-REPEAT[0])%REPEAT[1]==0 and button in ["left","right"]:
			_press(button)
	if slide>0:
		slide += 1
		# Up and down take a field more, and the way across is twice as long.
		if slide>=(18 if _crosses() else STEP+absi(heading.y)):
			_arrive()
			_goes_on = true
	elif _goes_on:
		# A held direction takes the next step one field after the last.
		_goes_on = false
		for button in ["left","right","up","down"]:
			if holding.has(button) and _move(button):
				break
	match phase:
		"lift":
			if tick>=FMDuelRaster.LIFT.size():
				# The arrows came with the card and keep their pace.
				arrows_at = int(clock)-1
				backwards = false
				_enter("turn" if face_up else "flip")
		"flip":
			if tick>=(7 if _lowering else FMDuelRaster.FLIP.size()):
				_enter("lower" if _lowering else "turn")
				_lowering = false
		"lower":
			if tick>=14:
				dots += 2
				_enter("hand")
		"raised":
			if spin and tick>=7:
				spin = false
				_dirty = true
		"card":
			if tick==2:
				_cue("inspect")
		"card_out":
			if tick==_closes-APPEARS:
				_cue("inspect")
			if tick>=_closes+2*FMCardTurn.CLOSED:
				# What blinks went on behind the card, in its steps of two.
				var odd := _opened&1
				dots += int(clock)-_opened-1+odd
				framed_at += 1-odd
				_enter(shown_from)
		"fade":
			if tick>=FMPageFade.FIELDS:
				tick = FMPageFade.FIELDS
				var done := fading
				fading = Callable()
				if done.is_valid():
					done.call()


# ---- Buttons.

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or state.is_empty() or not FMTwoPads.uses(event):
		return
	get_viewport().set_input_as_handled()
	for change in pads.feed(event):
		handle(change[0],change[1],change[2])


func _gui_input(_event: InputEvent) -> void:
	pass


## A button of one of the two controllers went down or up.
func handle(player: int, button: String, pressed: bool) -> void:
	if pressed and _hurry(player,button):
		return
	if player!=mover:
		return
	if not pressed:
		holding.erase(button)
		return
	holding[button] = 0
	if _goes_on and button in ["left","right","up","down"]:
		return
	if phase in STANDING and _held==0:
		_press(button)


func _cue(id: String) -> void:
	if sound:
		sound.cue(id)


func _refuse() -> void:
	_cue("error")


## The engine did not accept the last choice. Nothing has changed.
func refuse() -> void:
	_refuse()
	_wait()


func _move(button: String) -> bool:
	var way: Vector2i = {"left":Vector2i.LEFT,"right":Vector2i.RIGHT,"up":Vector2i.UP,"down":Vector2i.DOWN}[button]
	if way.y!=0 and phase!="table":
		return false
	var to := cursor+way
	if to.x<0 or to.x>4 or to.y<-2 or to.y>1:
		return false
	heading = way
	slide = 1
	return true


func _press(button: String) -> void:
	var direction := button in ["left","right","up","down"]
	if button=="square" and phase!="target":
		# Only the choice of a target tells the two buttons apart.
		button = "cross"
	match phase:
		"hand": _press_hand(button)
		"quit":
			if button in ["up","down"]:
				if choice!=int(button=="down"):
					choice = int(button=="down")
					_cue("move")
			elif button=="cross" and choice==0:
				_cue("ok")
				_soon(4,_enter.bind(asked_from))
			elif button=="cross":
				_cue("ok")
				fading = func(): quit.emit()
				_enter("fade")
		"turn":
			if button in ["left","right"]:
				_soon(1,func():
					face_up = not face_up
					backwards = button=="right"
					_enter("flip"))
			elif button=="circle":
				_cue("cancel")
				backwards = false
				if face_up:
					_enter("lower")
				else:
					_soon(1,func():
						_lowering = true
						_enter("flip"))
			elif button=="cross":
				_choose()
		"zone","place","mount":
			if slide>0:
				return
			if direction:
				_move(button)
			elif button=="cross":
				_place()
			elif button=="triangle":
				var there := _real_placed()
				if not there.is_empty():
					_look(there)
			elif button=="circle":
				if phase=="mount":
					# Neither way back from the monsters makes a sound.
					_run([_scene("descend",{"slot":equipping,"column":cursor.x,"card":_equip(),"under":_placed()})],func():
						cursor = Vector2i(equipping,1)
						equipping = -1
						_enter("table"))
				else:
					_cue("cancel")
					_leave()
		"guardian":
			if button in ["up","down"]:
				if choice!=int(button=="down"):
					choice = int(button=="down")
					_cue("move")
			elif button=="cross":
				_cue("ok")
				_name_star()
		"table": _press_table(button)
		"target":
			if slide>0:
				return
			if button in ["left","right"]:
				_move(button)
			elif button=="circle":
				sights[mover] = cursor.x
				_soon(1,_look_back)
			elif button in ["cross","square"]:
				_strike_at(button=="square")
		"raised": _press_raised(button)
		"card":
			if button=="circle" and card_rests():
				_closes = APPEARS+((int(clock)-_opened)&1)
				if _closes==APPEARS:
					_cue("inspect")
				_enter("card_out")


func _press_hand(button: String) -> void:
	var hand: Array = state.players[0].hand
	match button:
		"left","right":
			var next := selected+(1 if button=="right" else -1)
			if next>=0 and next<hand.size():
				selected = next
				_dirty = true
				_cue("move")
		"up":
			if not marked.has(selected) and not hand.is_empty():
				marked.append(selected)
				_dirty = true
				_cue("mark")
		"down","circle":
			if marked.has(selected):
				marked.erase(selected)
				_dirty = true
				_cue("mark")
		"triangle":
			if selected<hand.size():
				_look(facts.players[0].hand[selected])
		"select": _ask_quit()
		"cross":
			if hand.is_empty() or marked.size()==1:
				return
			if marked.size()>=2:
				_cue("ok")
				result = {}
				face_up = true
				_soon(1,_approach)
			else:
				_cue("ok")
				result = hand[selected]
				# A magic card is meant to be used, anything else is hidden.
				face_up = _kind(facts.players[0].hand[selected])>=20 and _kind(facts.players[0].hand[selected])!=21
				_enter("lift")


func _ask_quit() -> void:
	asked_from = phase
	choice = 0
	_cue("page")
	_enter("quit")


static func _kind(card: Dictionary) -> int:
	return FMDuelRaster.type_index(card)


func _look(card: Dictionary) -> void:
	shown = card
	shown_from = phase
	_opened = int(clock)
	_turns = TURNS+2*(_opened&1)
	_enter("card")


# Which row the raised card goes to.
func result_row() -> int:
	if marked.size()>=2:
		return Table.MONSTERS
	var kind := _kind(facts.players[0].hand[selected])
	if kind<20 or kind==KIND_EQUIP and face_up:
		return Table.MONSTERS
	return Table.BACK


# The raised card was accepted: use it at once, or look for a space.
func _choose() -> void:
	var card: Dictionary = facts.players[0].hand[selected]
	var kind := _kind(card)
	if face_up and kind in [20,22]:
		candidates = actions.filter(func(a): return a.type=="cast" and int(a.source)==selected)
		if candidates.is_empty():
			_refuse()
			return
		_cue("ok")
		if not _ritual(card):
			_at_once(candidates[0].id)
		return
	_cue("ok")
	_soon(1,_approach)


func _ritual(card: Dictionary) -> bool:
	var summoned := str(candidates[0].get("ritual_result",""))
	if summoned.is_empty():
		return false
	result = _battle_definition(summoned)
	face_up = true
	choice = 0
	_start_ritual(card)
	return true


# The first free space.
func _seek() -> void:
	var row := result_row()
	cursor = Vector2i(4,0)
	for i in range(4,-1,-1):
		if row==Table.BACK and state.players[0].back_row[i]==null or row==Table.MONSTERS and not spaces[mover].has(i):
			cursor.x = i


# Whose name is told while a space is chosen. Of several marked cards it is
# the one the pointer was left at.
func _named() -> Dictionary:
	return state.players[0].hand[selected] if marked.size()>=2 else result


func _approach() -> void:
	_seek()
	var choose := {"row":"zone" if result_row()==Table.BACK else "place","index":selected,"card":_named(),"back":not face_up,"marks":marked.duplicate()}
	if marked.is_empty():
		choose.merge(_resting(selected))
		choose.cues = _chosen()
	_run([_scene("choose",choose)],_enter.bind("place"))


# What is heard while a chosen card leaves the hand.
func _chosen() -> Array:
	return []


func _leave() -> void:
	var row := result_row()
	_run([_scene("leave",{"row":"zone" if row==Table.BACK else "place","index":selected,"card":_named(),"back":not face_up,"marks":marked.duplicate()})],func():
		cursor = cursors[mover]
		if marked.is_empty():
			arrows_at = int(clock)-1
			_enter("turn")
		else:
			_enter("hand"))


func _place() -> void:
	if phase=="mount":
		var index := _index(cursor.x)
		if index<0 or not _read_mount(-equipping-11,index):
			_refuse()
			return
		_cue("ok")
		_soon(1,_mount.bind(index))
		return
	if result_row()==Table.BACK:
		var set_down := _legal("set_magic",selected,cursor.x)
		if set_down.is_empty():
			_refuse()
			return
		_cue("ok")
		_soon(1,_ask.bind(set_down.id))
		return
	var target := _index(cursor.x)
	if target<0 and marked.size()<2:
		candidates = actions.filter(func(a): return a.type=="play" and int(a.source)==selected)
		if candidates.is_empty():
			_refuse()
			return
		_cue("ok")
		choice = 0
		_soon(1,func():
			_run([_scene("put",{"slot":cursor.x,"index":selected,"card":result,"back":not face_up,"before":state.players})],_enter.bind("guardian")))
		return
	var back := not face_up and marked.is_empty()
	if target<0 and state.players[0].field.size()>=5 or not _prepare_chain(target):
		face_up = not back
		notice = ""
		_refuse()
		return
	_cue("ok")
	_soon(1,_combine_at.bind(target,back))


# Everything that takes part moves together, then turns its face up.
func _combine_at(target: int, covered: bool) -> void:
	var item: Dictionary = state.players[0].field[target] if target>=0 else {}
	var order: Array = merge_order.slice(1) if target>=0 else merge_order.duplicate()
	var cards := order.map(func(i):
		var card := bare(facts.players[0].hand[i])
		card.cover = state.players[0].hand[i]
		return card)
	var more := {"slot":cursor.x if target>=0 else -1,"space":cursor.x,"index":selected,"order":order,"cards":cards,"back":covered,
		"marks":marked.duplicate(),"card":state.players[0].hand[selected],"under":item.get("card",{}),"flying":_turns_in_flight()}
	merge_steps[0].next_covered = more.flying and covered
	if target>=0:
		more.monster = bare(item.card)
		more.monster.cover = item.card
		more.monster_back = item.get("face_down",false)
		state.lifted = [[0,Table.MONSTERS,cursor.x]]
	if marked.is_empty():
		more.merge(_resting(selected))
	var gather := _scene("gather",more)
	if not _names_star():
		# The effect or the summon follows by itself.
		_run([gather],func():
			phase = "zone"
			_ask(candidates[0].id))
		return
	choice = 0
	_run([gather],_enter.bind("merging"))


func _name_star() -> void:
	var id := str(candidates[mini(choice,candidates.size()-1)].id)
	_at_once("set:"+id.trim_prefix("play:") if not face_up and id.begins_with("play:") else id)


func _press_table(button: String) -> void:
	if slide>0:
		return
	match button:
		"left","right","up","down": _move(button)
		"l1","r1":
			if cursor.y!=0:
				return
			var turn := _legal("position",_index(cursor.x)) if _index(cursor.x)>=0 else {}
			if not turn.is_empty():
				_at_once(turn.id)
		"select": _ask_quit()
		"triangle":
			var card := _real_under_cursor()
			if not card.is_empty():
				_look(card)
		"start":
			for option in actions:
				if option.type=="end_turn":
					_cue("page")
					_at_once(option.id)
					return
		"cross":
			if cursor.y<0:
				_refuse()
			elif cursor.y==0:
				_take_aim()
			else:
				_raise()


func _real_under_cursor() -> Dictionary:
	if cursor.y<0:
		# Nobody looks at a card the other player keeps hidden.
		var item := _monster(4-cursor.x,1)
		if cursor.y==-1:
			return {} if item.get("face_down",false) else item.get("card",{})
		var other := _under_cursor()
		return other if other.get("laid_open",false) else {}
	if cursor.y==1:
		var card: Variant = facts.players[0].back_row[cursor.x]
		return card if card!=null else {}
	var index := _index(cursor.x)
	return facts.players[0].field[index].card if index>=0 else {}


func _take_aim() -> void:
	var index := _index(cursor.x)
	if index<0 or _legal("attack",index).is_empty():
		_refuse()
		return
	_cue("ok")
	raised = cursor.x
	_soon(2,_aim)


func _aim() -> void:
	aimed = int(clock)-1
	var column := sights[mover]
	_run([_scene("aim",{"slot":raised,"column":column,"card":_monster(raised).card})],func():
		cursor = Vector2i(column,0)
		_enter("target"))


func _look_back() -> void:
	_run([_scene("unaim",{"slot":raised,"column":cursor.x,"card":_monster(raised).card,"other":_monster(4-cursor.x,1).get("card",{})})],func():
		cursor = Vector2i(raised,0)
		cursors[mover] = cursor
		raised = -1
		_enter("table"))


func _strike_at(models: bool) -> void:
	var enemies: Array = state.players[1].field
	var target := _index(4-cursor.x,1) if not enemies.is_empty() else -1
	var attack := _legal("attack",_index(raised),target)
	if attack.is_empty():
		_refuse()
		return
	_cue("ok")
	sights[mover] = cursor.x
	_soon(1,func():
		square_attack = attack.id if models else ""
		_ask(attack.id)
		square_attack = "")


func _raise() -> void:
	var card := _real_under_cursor()
	if card.is_empty():
		_refuse()
		return
	if _kind(card)==KIND_EQUIP:
		if state.players[0].field.is_empty():
			_refuse()
			return
		_cue("ok")
		equipping = cursor.x
		_soon(1,func():
			aimed = int(clock)-1
			cursor = Vector2i(sights[mover],0)
			_run([_scene("climb",{"slot":equipping,"column":cursor.x,"card":_equip()})],_enter.bind("mount")))
		return
	_cue("ok")
	raised = cursor.x
	shown = _under_cursor()
	face_up = true
	spin = false
	_soon(1,func():
		arrows_at = int(clock)+14
		_run([_scene("reveal",{"slot":raised,"card":shown,"open":laid[mover].has(raised)})],_enter.bind("raised")))


func _press_raised(button: String) -> void:
	match button:
		"left","right":
			if spin:
				return
			_soon(1,func():
				face_up = not face_up
				backwards = button=="right"
				spin = true
				tick = 0
				_dirty = true)
		"circle": _put_back()
		"cross":
			if not face_up:
				_put_back()
				return
			candidates = actions.filter(func(a): return a.type=="activate" and int(a.source)==raised)
			if candidates.is_empty():
				_refuse()
				return
			_cue("ok")
			if not _ritual(facts.players[0].back_row[raised]):
				_ask(candidates[0].id)


func _put_back() -> void:
	_cue("cancel")
	_run([_scene("unreveal",{"slot":raised,"card":shown,"open":laid[mover].has(raised),"shown":face_up})],func():
		raised = -1
		_enter("table"))
