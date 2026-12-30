extends RefCounted

## Plays at the duel table with buttons only, the way a person does. Every
## move is a legal choice of the engine, carried out on the screen.
const RATE := FMRetailTitleScreen.PRESENTATION_FRAME_RATE
var table: FMVersusScreen
var rng := RandomNumberGenerator.new()
## What went wrong.
var problems := PackedStringArray()
## Ends each scene without going through its fields.
var quick := false
## Fields that pass unseen between two looks at the table.
var stride := 3
## Called with each scene that begins.
var watch := Callable()
## Whether nobody plays at the table any more.
var gone := func() -> bool: return false
## How many of the next attacks on a monster are to be seen in 3D.
var battles := 0
## The choices the screen has asked for since the last move.
var asked := []


func sit(at: FMVersusScreen) -> void:
	table = at
	asked.clear()
	at.submit.connect(func(id: String) -> void: asked.append(id))


func check(ok: bool, message: String) -> bool:
	if not ok:
		problems.append(message)
	return ok


# ---- Time and buttons.

func waits() -> bool:
	if gone.call() or not is_instance_valid(table):
		return true
	var t := table
	if t.phase=="over":
		return not t.locked()
	# A button takes a few fields to take effect.
	return not t.locked() and t._held==0 and not t._goes_on and t.slide==0 and (t.phase in ["hand","turn","zone","place","mount","guardian","table","target","quit"]
		or t.phase=="raised" and not t.spin or t.card_rests())


# Long scenes are sampled, not watched.
func settle() -> void:
	var last := {}
	for n in 20000:
		if waits():
			return
		var t := table
		if quick and t.busy():
			t.skip()
			continue
		if t.phase=="animation":
			var clip: Dictionary = t.clips[0]
			if clip!=last:
				last = clip
				if watch.is_valid():
					watch.call(clip)
			t.elapsed = maxf(t.elapsed,int(clip.length)-1.0 if clip.has("length") else 1e4)
		elif t.phase=="merging":
			t.elapsed = maxf(t.elapsed,t.merge_duration-1.0)
		elif t.phase=="ritual":
			if last.get("kind","")!="ritual":
				last = {"kind":"ritual"}
				if watch.is_valid():
					watch.call(last)
			t.elapsed = 1e4
		else:
			t.elapsed += stride
		t._process(1.0/RATE)
	check(false,"nothing happens any more in "+table.phase)


func press(button: String, player := -1) -> void:
	if not is_instance_valid(table):
		return
	table.handle(table.mover if player<0 else player,button,true)
	if is_instance_valid(table):
		table.handle(table.mover if player<0 else player,button,false)
	settle()


func to_column(space: int) -> void:
	for n in 5:
		if table.cursor.x==space:
			return
		press("right" if table.cursor.x<space else "left")


func to_card(index: int) -> void:
	for n in 5:
		if table.selected==index:
			return
		press("right" if table.selected<index else "left")


func to_table(space: int, row: int) -> void:
	to_column(space)
	for n in 3:
		if table.cursor.y==row:
			return
		press("down" if table.cursor.y<row else "up")


func turn_to(front: bool) -> void:
	if table.face_up!=front:
		press(["left","right"][rng.randi()%2])


func star(id: String) -> void:
	if not check(table.phase=="guardian","no guardian star asked for %s, but %s"%[id,table.phase]):
		return
	var wanted := id.get_slice(":",id.get_slice_count(":")-1)
	if not str(table.candidates[0].id).ends_with(":"+wanted):
		press("down")
	press("cross")


func free_space() -> int:
	var spaces := range(5).filter(func(i: int) -> bool: return not table.spaces[table.mover].has(i))
	return spaces[rng.randi()%spaces.size()]


func _kind(index: int) -> int:
	return FMDuelRaster.type_index(table.facts.players[0].hand[index])


## Carries out one legal action.
func perform(id: String) -> void:
	var t := table
	var p := id.split(":")
	asked.clear()
	match p[0]:
		"play","set":
			to_card(int(p[1]))
			press("cross")
			turn_to(p[0]=="play")
			press("cross")
			to_column(free_space())
			press("cross")
			star(id)
		"place":
			to_card(int(p[1]))
			press("cross")
			if _kind(int(p[1]))!=21:
				turn_to(false)
			press("cross")
			to_column(int(p[2]))
			press("cross")
		"cast":
			to_card(int(p[1]))
			press("cross")
			turn_to(true)
			press("cross")
			if asked.is_empty() and t.phase=="mount":
				to_column(int(t.spaces[t.mover][int(p[2])]))
				press("cross")
			if asked.is_empty() and t.phase=="guardian":
				star(id)
		"chain","field":
			var order := p[1] if p[0]=="chain" else p[2]
			if order.length()>1:
				for digit in order:
					to_card(int(digit)-1)
					press("up")
			else:
				to_card(int(order)-1)
			press("cross")
			if t.phase=="turn":
				turn_to(_kind(int(order)-1)==23)
				press("cross")
			to_column(free_space() if p[0]=="chain" else int(t.spaces[t.mover][int(p[1])]))
			press("cross")
			if not id.ends_with(":none") and asked.is_empty():
				star(id)
		"activate":
			to_table(int(p[1]),1)
			press("cross")
			if t.phase=="mount":
				to_column(int(t.spaces[t.mover][int(p[2])]))
			press("cross")
			if asked.is_empty() and t.phase=="guardian":
				star(id)
		"attack":
			to_table(int(t.spaces[t.mover][int(p[1])]),0)
			press("cross")
			if int(p[2])>=0:
				to_column(4-int(t.spaces[1-t.mover][int(p[2])]))
				if battles>0:
					battles -= 1
					press("square")
					return
			press("cross")
		"position":
			to_table(int(t.spaces[t.mover][int(p[1])]),0)
			press("l1")
		"end":
			press("start")


## What the player in turn may do, with a liking for combinations.
func choices() -> Array:
	var list := []
	if table.facts.played:
		for a in table.actions:
			if a.type=="activate" and int(a.target)>=0 and FMDuelRaster.type_index(table.facts.players[0].back_row[int(a.source)])!=23:
				continue
			list.append(a.id)
		# Otherwise most turns would end at once.
		if list.size()>1 and rng.randf()<0.75:
			list.erase("end")
	else:
		for a in table.actions:
			# An equip card without a monster can only be laid down.
			# A trap is laid down with either side up.
			var equip: bool = a.type=="cast" and FMDuelRaster.type_index(table.facts.players[0].hand[int(a.source)]) in [21,23]
			if a.type in ["play","set_magic"] or a.type=="cast" and int(a.target)<0 and not equip:
				list.append(a.id)
				if a.type=="play":
					list.append("set:"+str(a.id).trim_prefix("play:"))
		# A single magic or trap card never joins a monster.
		var chains: Array = table.state.chains.filter(func(c: Array) -> bool:
			return int(c[0])>9 or not FMDuelRaster.type_index(table.facts.players[0].hand[int(c[0])-1]) in [20,21,22])
		var special: Array = chains.filter(func(c: Array) -> bool: return str(c[2]).begins_with("field:") or str(c[5]) in ["recipe","equip"]).map(func(c: Array) -> String: return c[2])
		if special.is_empty() or rng.randf()<0.3:
			special = chains.map(func(c: Array) -> String: return c[2])
		if not special.is_empty() and rng.randf()<0.45:
			list = special
		if table.spaces[table.mover].size()==5:
			list = list.filter(func(i: String) -> bool: return not (i.begins_with("play") or i.begins_with("set") or i.begins_with("chain")))
	return list
