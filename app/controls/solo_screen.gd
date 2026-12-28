class_name FMSoloScreen
extends FMVersusScreen

## A duel against the computer at the same table. Its turn is seen from its
## own seat, but its cards stay covered until they lie on the table. It
## presses the same buttons as a player, each after the pause of the original.

const PERSON := 0
const COMPUTER := 1
## On the table: from the first sight of its cursor to the first thought.
const LOOKS := 3
## Fields the computer waits before it moves the hand's pointer for the first
## time, before each further step, and before it raises the last marked card.
const READS := 8
const NEXT := 6
const SURE := 2
## A card it uses stays up a little longer than a player's.
const SHOWS := 20
## From the arrival on a monster until it attacks, and until the first step of
## the cross-hairs.
const STRIKES := 4
## The same for one that just stood up for it.
const RISES := 2
const AIMS := 2

## The computer's turn: what it did, one move after the other, the one that
## is being shown, and what follows.
var moves: Array = []
var at := 0
var last := {}
var _done := Callable()
## Buttons the computer is about to press: [fields to wait, button or call].
var keys: Array = []
## The space of a monster that was just laid down, and whether one stood up.
var _turned := -1
var _stood := false
## Cards the computer is through with this turn: [row, space].
var spent: Array = []
## The last move whose cards were followed to their spaces. -1 is the player's.
var _followed := -2


func configure(cache: String, _hidden := false) -> bool:
	if not super(cache,false):
		return false
	name = "DiscDuelScreen"
	raster.single = true
	return true


func _shows(owner: int) -> bool:
	return owner==PERSON


func busy() -> bool:
	return phase in ["animation","ritual","merging"] or _done.is_valid()


func locked() -> bool:
	return _done.is_valid()


# ---- The program hands over a position.

func sync(view: Dictionary, legal: Array, index: int) -> void:
	finished = Callable()
	var fresh := state.is_empty()
	var payload := {"state":view,"legal_actions":legal,"chains":view.get("chains",[]),"mounts":view.get("mounts",[])}
	view.viewer = int(view.get("viewer",PERSON))
	keys.clear()
	spent.clear()
	if view.get("winner")==null and fresh and int(view.turn)<=1 and _untouched(view):
		begin(payload)
		return
	_match_spaces(view)
	_take(payload)
	if view.get("winner")!=null:
		phase = "over"
		return
	_wait()
	if index!=selected:
		selected_card.emit(selected)


static func _untouched(view: Dictionary) -> bool:
	return not view.get("played",false) and view.players.all(func(player):
		return player.field.is_empty() and player.get("back_row",[]).all(func(card): return card==null))


# A duel that was saved does not say which space its monsters lay on.
func _match_spaces(view: Dictionary) -> void:
	for player in view.players:
		var owner := int(player.index)
		while spaces[owner].size()>player.field.size():
			spaces[owner].pop_back()
		while spaces[owner].size()<player.field.size():
			spaces[owner].append(_free(owner))


func resume_hand(index: int) -> void:
	if busy() or phase=="over":
		return
	square_attack = ""
	arena.rigs.clear()
	_wait()
	if phase=="hand":
		selected = clampi(index,0,maxi(0,state.players[0].hand.size()-1))
		_dirty = true


## Ends whatever is only being shown, up to the player's next choice.
func skip() -> void:
	keys.clear()
	if phase=="merging":
		_finish_merge()
	if phase=="ritual":
		_finish_ritual()
	if _done.is_valid():
		_stop_entrance()
		clips.clear()
		merge_steps.clear()
		finished = Callable()
		# The cards still have to be followed to their spaces.
		if _followed>=at:
			at += 1
		while at<moves.size():
			_take(moves[at])
			_follow(moves[at].id,moves[at].events)
			at += 1
		_finish()
		return
	while phase=="animation" and not clips.is_empty():
		_next_clip()


func settle() -> void:
	skip()
	if not state.is_empty() and phase!="over":
		_wait()


# ---- One answer of the engine: the player's move, then the computer's turn.

func play_events(payload: Dictionary, input_id: String, done: Callable) -> void:
	if _done.is_valid():
		super(payload,input_id,done)
		return
	var table: Dictionary = payload.get("table",{})
	if table.is_empty() or state.is_empty():
		square_attack = ""
		done.call()
		return
	moves = table.steps
	_given_up.clear()
	for action in payload.get("opponent_actions",[]):
		_given_up.append(str(action.id if action is Dictionary else action).begins_with("cpu-replace"))
	at = -1
	_followed = -2
	last = {"state":table.state,"legal_actions":[],"chains":[],"mounts":[]}
	_done = done
	if not visible:
		# Chosen from the list of commands, where nothing is shown.
		square_attack = ""
		_follow(input_id,table.events)
		skip()
		return
	super({"events":table.events,"state":_following()},input_id,_go_on)


# The position after the move that is being shown.
func _following() -> Dictionary:
	return moves[at+1].state if at+1<moves.size() else last.state


func _go_on() -> void:
	at += 1
	if at>=moves.size():
		_finish()
		return
	_take(moves[at])
	_wait()


func _finish() -> void:
	var done := _done
	_done = Callable()
	moves = []
	keys.clear()
	spent.clear()
	_take(last)
	phase = "over" if last.state.get("winner")!=null else ""
	done.call()


# Follows a move that nobody watches.
func _follow(id: String, events: Array) -> void:
	var parts := id.split(":")
	cursor = cursors[mover]
	var row := _row_of(parts)
	if row>=0:
		cursor = Vector2i(_goal(parts,row),int(row==Table.BACK))
	_walk(events,id,_following())
	if parts[0]!="end":
		cursors[mover] = cursor


func _walk(events: Array, id: String, view: Dictionary) -> void:
	super(events,id,view)
	_followed = at


func dress(view: Dictionary) -> Array:
	var players := super(view)
	for player in players:
		if int(player.index)==COMPUTER:
			_tire(player)
	return players


func _tire(player: Dictionary) -> void:
	for place in spent:
		if place[0]==Table.MONSTERS:
			for item in player.field:
				if int(item.slot)==place[1]:
					item.has_attacked = true
		elif player.back_row[place[1]]!=null:
			player.back_row[place[1]].spent = true


# ---- The computer at the buttons.

func _enter(next: String) -> void:
	super(next)
	if mover==COMPUTER and _done.is_valid() and at<moves.size() and at>=0:
		_plan()


func _advance() -> void:
	var before := phase
	super()
	if phase!=before or keys.is_empty():
		return
	keys[0][0] -= 1
	if keys[0][0]>0:
		return
	while keys.size()>1 and keys[0][1] is Callable and keys[1][0]<=0:
		(keys.pop_front()[1] as Callable).call()
	var key: Variant = keys.pop_front()[1]
	if slide>=STEP-1:
		_arrive()
	if key is Callable:
		key.call()
	else:
		_press(key)


func _plan() -> void:
	if not phase in ["hand","place","mount","table","target","raised"]:
		return
	keys.clear()
	var parts: PackedStringArray = str(moves[at].id).split(":")
	match phase:
		"hand": _plan_hand(_cards_of(parts))
		"place": _plan_place(_goal(parts,_row_of(parts)))
		"table": _plan_table(parts)
		"target": _plan_target(parts)
		"mount": _plan_mount(parts)
		"raised": keys.append([1,"cross"])


# The places in the hand of the cards a move takes, in their order.
static func _cards_of(parts: PackedStringArray) -> Array[int]:
	var list: Array[int] = []
	match parts[0]:
		"chain": list.assign(Array(parts[1].split("")).map(func(digit): return int(digit)-1))
		"field": list.assign(Array(parts[2].split("")).map(func(digit): return int(digit)-1))
		"cpu-replace-chain": list.assign(Array(parts[1].split("")).map(func(digit): return int(digit)-1))
		"play","set","cast","place","cpu-replace": list.append(int(parts[1]))
	return list


# The row a move of the hand goes to, or -1.
static func _row_of(parts: PackedStringArray) -> int:
	if parts[0]=="place":
		return Table.BACK
	return Table.MONSTERS if parts[0] in ["play","set","chain","field","cpu-replace","cpu-replace-chain"] else -1


# The space it goes to.
func _goal(parts: PackedStringArray, row: int) -> int:
	if row==Table.BACK:
		return int(parts[2])
	var target := _target_of(parts)
	return spaces[mover][target] if target>=0 else _free(mover)


# The monster that a card of the hand is put on, in the engine's order.
static func _target_of(parts: PackedStringArray) -> int:
	match parts[0]:
		"field": return int(parts[1])
		"cpu-replace","cpu-replace-chain": return int(parts[2])
	return -1


func _plan_hand(cards: Array[int]) -> void:
	var wait := READS
	var place := selected
	for card in cards:
		for i in absi(card-place):
			keys.append([wait,"right" if card>place else "left"])
			wait = NEXT
		place = card
		if cards.size()>1:
			keys.append([wait,"up"])
			wait = NEXT
	# A single card is taken a field after it could have moved on.
	keys.append([SURE if cards.size()>1 else wait+1,"cross"])


func _plan_place(goal: int) -> void:
	var way := goal-cursor.x
	for i in absi(way):
		keys.append([STEP if i else 1,"right" if way>0 else "left"])
	keys.append([STEP if way else 1,"cross"])


# First it considers cards that turn out to stay where they are, then it acts.
# Times count from the first field of this phase. The computer is quicker
# than a player: it acts in the field in which the cursor arrives.
func _plan_table(parts: PackedStringArray) -> void:
	var spot := cursor
	var now := LOOKS
	var over := 0
	var times := []
	if _turned>=0:
		# A monster that changed to defense is done for this turn.
		times.append([1,_done_with.bind(Table.MONSTERS,_turned)])
		now = 4
		over = 1
	for look in moves[at].get("looks",[]):
		var back := int(look[0])==1
		var space: int = int(look[1]) if back else spaces[COMPUTER][int(look[1])]
		now = _walk_keys(times,now,spot,Vector2i(space,int(back)))
		spot = Vector2i(space,int(back))
		if int(look[2])==2:
			now += 1
		times.append([now,_done_with.bind(Table.BACK if back else Table.MONSTERS,space)])
		over = now
		now += 3
	_turned = -1
	match parts[0]:
		"end": times.append([over,"start"])
		"position":
			var space: int = spaces[COMPUTER][int(parts[1])]
			now = _walk_keys(times,now,spot,Vector2i(space,0))
			var stands: bool = not _monster(space).get("defending",false)
			times.append([now,func():
				if stands:
					_turned = space
				else:
					_stood = true
				_press("l1")])
		"attack":
			now = _walk_keys(times,now,spot,Vector2i(spaces[COMPUTER][int(parts[1])],0))
			times.append([RISES if _stood else now+STRIKES,"cross"])
			_stood = false
		"activate":
			now = _walk_keys(times,now,spot,Vector2i(int(parts[1]),1))
			times.append([now+3,"cross"])
	var past := -1
	for entry in times:
		keys.append([int(entry[0])-past,entry[1]])
		past = int(entry[0])


# Up or down first. Returns when the pointer has arrived.
func _walk_keys(times: Array, now: int, from: Vector2i, to: Vector2i) -> int:
	var free := now+1
	while from!=to:
		var way := Vector2i(0,signi(to.y-from.y)) if from.y!=to.y else Vector2i(signi(to.x-from.x),0)
		var takes := 8 if way.y==0 else 17 if from.y+from.y+way.y==-1 else 9
		times.append([free,{Vector2i.UP:"up",Vector2i.DOWN:"down",Vector2i.LEFT:"left",Vector2i.RIGHT:"right"}[way]])
		now = free+takes
		free = now+1
		from += way
	return now


func _done_with(row: int, space: int) -> void:
	if not [row,space] in spent:
		spent.append([row,space])
	_tire(state.players[0])
	revision += 1
	_dirty = true


# The cross-hairs on their way to the monster that is attacked. They go to
# the middle when there is none.
func _plan_target(parts: PackedStringArray) -> void:
	_aim_keys(4-int(spaces[PERSON][int(parts[2])]) if int(parts[2])>=0 else 2)


func _plan_mount(parts: PackedStringArray) -> void:
	_aim_keys(spaces[COMPUTER][int(parts[2])])


func _aim_keys(goal: int) -> void:
	var way := goal-cursor.x
	for i in absi(way):
		keys.append([STEP if i else AIMS,"right" if way>0 else "left"])
	keys.append([STEP if way else AIMS,"cross"])


# ---- What it lays down keeps its secret until it lies there.

func _place() -> void:
	if mover!=COMPUTER or phase=="mount":
		super()
		return
	var parts: PackedStringArray = str(moves[at].id).split(":")
	if parts[0] in ["set","play"]:
		_cue("ok")
		_ask(moves[at].id)
	elif parts[0] in ["chain","field"]:
		var target := _index(cursor.x)
		if _prepare_chain(target):
			_cue("ok")
			_combine_at(target,marked.is_empty())
	else:
		super()


# Before the computer puts a card over a monster of its own on a full field,
# it stops to think. Only the engine's own name for the move tells them from
# other combinations.
const PONDERS := 18
var _given_up: Array[bool] = []
var _pondered := false

func _combine_at(target: int, covered: bool) -> void:
	if not _by_hand() and phase=="place" and not _pondered and at<_given_up.size() and _given_up[at]:
		_pondered = true
		keys.append([PONDERS,_combine_at.bind(target,covered)])
		return
	_pondered = false
	super(target,covered)


# One field before the attack begins its target covers the cross-hairs.
func _view() -> Dictionary:
	var v := super()
	if _strikes():
		var other := _monster(4-cursor.x,1)
		if not other.is_empty():
			v.struck = [other.card,other.get("face_down",false),other.get("defending",false),cursor.x]
	return v


func _strikes() -> bool:
	return mover==COMPUTER and phase=="target" and keys.size()<2 and (keys.is_empty() or keys[0][0]<=1) and not state.players[1].field.is_empty()


func _moving() -> bool:
	return super() or _strikes()


# It lays its card down after a look at it, and turns its monsters silently.
func _chosen() -> Array:
	return [] if mover!=COMPUTER or face_up else [[17,"flip"]]


func _turn_sounds() -> Array:
	return super() if mover!=COMPUTER else []


# Only what the computer combines has to be shown to somebody first.
func _turns_in_flight() -> bool:
	return mover!=COMPUTER


func _names_star() -> bool:
	return mover!=COMPUTER and super()


func _prepare_chain(field: int) -> bool:
	if not super(field):
		return false
	if mover==COMPUTER:
		merge_duration = FMMergeShow.plan(merge_steps,FMMergeShow.Tail.RISE if _kind(result)<20 else FMMergeShow.Tail.NONE,_moment())
		merge_steps[-1].slot = cursor.x
	return true


func _ritual(card: Dictionary) -> bool:
	return mover!=COMPUTER and super(card)


func _resting(index: int) -> Dictionary:
	return {"rest":Table.laid_back(index)} if mover==COMPUTER else {}


func _held_up(index: int) -> Dictionary:
	return {"at":Table.held(index),"skip":SHOWS} if mover==COMPUTER else {}


func _brought_up(slot: int) -> Dictionary:
	if mover!=COMPUTER:
		return {}
	return {"card":state.players[0].back_row[slot],"open":laid[mover].has(slot),"comes":true,"skip":0}


# Nobody turns the card over before it is used.
func _raise() -> void:
	if mover!=COMPUTER or int(str(moves[at].id).get_slice(":",2))>=0:
		super()
		return
	_cue("ok")
	face_up = true
	_ask(moves[at].id)


func _seek() -> void:
	super()
	# With no space left the search starts at the first one.
	if mover==COMPUTER and result_row()==Table.MONSTERS and spaces[COMPUTER].size()>=5:
		cursor.x = 0


func _press_hand(button: String) -> void:
	var before := selected
	if mover==COMPUTER and button=="cross" and marked.is_empty():
		_cue("ok")
		result = state.players[0].hand[selected]
		face_up = str(moves[at].id).begins_with("cast:")
		if face_up:
			_run([_scene("raise",{"index":selected,"card":result})],func():
				phase = "turn"
				_ask(moves[at].id))
		else:
			_approach()
		return
	super(button)
	if selected!=before and mover==PERSON:
		selected_card.emit(selected)


func result_row() -> int:
	if mover==COMPUTER:
		return Table.BACK if str(moves[at].id).begins_with("place:") else Table.MONSTERS
	return super()


func _stage(payload: Dictionary, id: String) -> void:
	var before: Array = state.players
	var from := selected
	super(payload,id)
	if mover!=COMPUTER or not id.get_slice(":",0) in ["set","play"]:
		return
	for i in clips.size():
		if clips[i].get("scene","")=="summon":
			var put := {"slot":clips[i].slot,"index":from,"card":clips[i].card,"back":clips[i].back,"before":before}
			put.merge(_resting(from))
			clips.insert(i,_scene("put",put))
			return


func _ending(payload: Dictionary, players: Array, seat: int) -> Array[Dictionary]:
	var list := super(payload,players,seat)
	for clip in list:
		clip.letters = "win" if clip.winner==PERSON else "lose"
		clip.length = Table.length_of(clip)
	return list


# ---- Buttons.

## Keys of the earlier table that the keyboard for two players uses otherwise.
const ALSO := {KEY_C:"circle",KEY_I:"triangle",KEY_D:"l1",KEY_3:"r2"}


func _input(event: InputEvent) -> void:
	if phase=="over" or not is_visible_in_tree() or state.is_empty():
		return
	if event is InputEventKey:
		var key: int = event.keycode if event.keycode else event.physical_keycode
		var button := str(ALSO.get(key,FMTwoPads.KEYS[key][1] if FMTwoPads.KEYS.has(key) and FMTwoPads.KEYS[key][0]==PERSON else ""))
		if button=="" or event.alt_pressed or event.meta_pressed or event.ctrl_pressed:
			return
		get_viewport().set_input_as_handled()
		if not event.is_echo():
			handle(PERSON,button,event.pressed)
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		for change in pads.feed(event):
			handle(PERSON,change[1],change[2])


func handle(player: int, button: String, pressed: bool) -> void:
	if player!=PERSON:
		return
	if pressed and _extra(button):
		return
	if button=="select":
		return
	if phase=="target" and button=="triangle":
		button = "square"
	if pressed and mover==PERSON and not _done.is_valid():
		keys.clear()
	if pressed and _hurry(player,button):
		return
	if mover==COMPUTER or _done.is_valid() and phase!="animation":
		holding.clear()
		return
	super(player,button,pressed)


# What this program adds: the list of commands, a look at a monster's model,
# and an end for scenes in 3D.
func _extra(button: String) -> bool:
	if phase=="preview":
		match button:
			"left","right": _direction(1 if button=="right" else -1,0)
			"up","down": _direction(0,1 if button=="down" else -1)
			"cross","square": _accept()
			_: _preview()
		return true
	if phase=="ritual" and button in ["cross","circle"]:
		_finish_ritual()
		return true
	if phase=="animation" and clips[0].kind in ["model","ritual"] and button in ["cross","circle"]:
		_next_clip()
		return true
	if busy() or mover!=PERSON:
		return false
	if button=="select" and phase in ["hand","table"]:
		command_mode.emit(true)
		return true
	if button=="r2" and phase=="hand" and selected<facts.players[0].hand.size():
		_preview()
		return true
	return false


func _say(_message: String) -> void:
	_refuse()


# A click on something that is chosen confirms it, any other one goes there.
func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or state.is_empty() or busy() or mover!=PERSON:
		return
	var left: bool = event.button_index==MOUSE_BUTTON_LEFT
	if not left and event.button_index!=MOUSE_BUTTON_RIGHT:
		return
	accept_event()
	var spot: Vector2 = event.position/size*Vector2(320,240)
	var column := clampi((int(spot.x)-2)/63,0,4)
	match phase:
		"hand":
			if spot.y<142:
				if left:
					command_mode.emit(true)
				return
			var index := int(spot.x-14)/60
			if spot.y>=206 or spot.x<14 or index>=state.players[0].hand.size():
				return
			if index!=selected:
				_tap("right" if index>selected else "left",absi(index-selected))
			elif left:
				_tap("cross")
			if not left:
				_tap("triangle")
		"turn","raised":
			_tap("circle" if not left else "cross" if spot.x>=134 and spot.x<=186 else "right")
		"guardian":
			if left and spot.y>=126 and spot.y<158:
				var row := int(spot.y-126)/16
				if row!=choice:
					_tap("down" if row else "up")
				_tap("cross")
		"zone","place","mount","target","table":
			if slide>0 or not keys.is_empty():
				return
			if not left:
				_tap("triangle" if phase=="table" else "circle")
				return
			var to := Vector2i(column,cursor.y)
			if phase=="table":
				# The view shows one side; its edges lead to the other one.
				var far := cursor.y<0
				to.y = int(spot.y>=113)-(2 if far else 0)
				if spot.y<54 and not far:
					to.y = -1
				elif spot.y>=172 and far:
					to.y = 0
			var way := to-cursor
			var waits := 1
			for i in absi(way.y):
				var row := cursor.y+i*signi(way.y)
				keys.append([waits,"down" if way.y>0 else "up"])
				waits = 18 if row+row+signi(way.y)==-1 else STEP
			for i in absi(way.x):
				keys.append([waits,"right" if way.x>0 else "left"])
				waits = STEP
			if way==Vector2i.ZERO:
				_tap("cross")
		"card","preview","quit": _tap("circle")


func _tap(button: String, times := 1) -> void:
	for i in times:
		handle(PERSON,button,true)
		handle(PERSON,button,false)


func _leads(_winner: int) -> int:
	return PERSON


func _by_hand() -> bool:
	return mover!=COMPUTER or not _done.is_valid()


func _ask(id: String) -> void:
	if _by_hand():
		super(id)
		return
	var move: Dictionary = moves[at]
	if move.id!=id and not id.begins_with(str(move.id).get_slice(":",0)):
		push_warning("The computer meant %s, not %s"%[move.id,id])
	keys.clear()
	super.play_events({"events":move.events,"state":_following()},move.id,_go_on)
