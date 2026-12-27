extends ColorRect

## LIBRARY: every card this duelist has ever owned. A magnifier walks over
## 722 cells; a card flies out of its cell, tells about itself and opens the
## room where its monster stands. Timing follows the original field by field.
signal closed
signal desktop_requested
const Raster := preload("res://controls/gallery_raster.gd")
const Room := preload("res://controls/gallery_room.gd")
enum Screen { OPEN, GRID, CARD, BACK, ROOM, LEFT_ROOM, LEAVE }
const STEP := 6
const WRAP := 24
const HIGH := 56
const LOW := 168
## How far the flying card is on the way from its cell to its place.
const PATH := [0.0,0.0052,0.0235,0.0535,0.0945,0.1455,0.2051,0.272,0.3445,0.4208,0.5,
	0.575,0.6513,0.7238,0.7907,0.8504,0.9013,0.9423,0.9739,0.9938,1.0]
const PANEL := [306,292,279,265,252,239,227,215,204,194,184,175,167,160,155,150,146,143,141,140,140]
const PANEL_OUT := [140,141,143,145,149,154,160,167,175,183,193,203,214,226,238,251,264,278,291,305,319]
## The card swings aside while the room opens, and back again.
const SWING := [72,71,69,67,63,60,57,54,51,49,48]
const SWING_BACK := [48,49,51,53,57,60,63,66,69,71,72]
const FLOWN := 23
const TRAIL := 4
const TURN := 45
## The card shows its back again this long after the button.
const TURNED := 17
const FRONT := 61
## The original has read a monster from its disc by then.
const READY := 162
const LETTERS := 5
const REST := 300
var raster := Raster.new()
var room: Room
var display := TextureRect.new()
var pads := FMTwoPads.new()
var sound: FMDiscAudio
var mode := Screen.OPEN
var cards := {}
## Card number less one -> kind of marker, plus 8 while it is still owned.
var found := {}
var column := 0
var row := 0
var side := 0
var spot := Vector2i(6,56)
var from := spot
var goal := spot
var travel := 0
var length := 0
var scroll := 0
var marked := 0
var held := ""
var tapped := ""
var clock := 0
var since := 0
var due := 0.0
var base := PackedInt32Array()
var base_key := []
var trail := []
## How long the card had been out when it was sent back.
var told := 0
var words := []
var panel_layer: FMCardTurn.Layer
var front_layer: FMCardTurn.Layer
var info := {}
var pointer := 0
var yaw := 0
var clip := 0
var tick := 0
var rest := REST
var pause := 0
var first := true
var cache_dir := ""
var task := -1
var prepared := 0
var chance := RandomNumberGenerator.new()
var last_focus: Control


func configure(state: Dictionary, cache: String, catalog: Array) -> bool:
	if not raster.open(cache):
		return false
	cache_dir = cache
	var by_id := {}
	for card in catalog:
		var number := int(card.get("retail_id",0))
		if number>0 and number<=722:
			cards[number-1] = card
			by_id[card.id] = number-1
	if cards.size()!=722:
		return false
	var owned: Array = state.inventory if state.has("inventory") else state.starting_deck+state.rewards+state.get("purchases",[])
	var ever: Array = state.starting_deck+state.rewards+state.get("purchases",[])+state.get("received",[])+owned
	for id in ever:
		if by_id.has(id):
			var index: int = by_id[id]
			found[index] = maxi(0,raster.type_index(cards[index])-19)
	for id in owned:
		if by_id.has(id):
			found[by_id[id]] |= 8
	name = "CardLibrary"
	color = Color.BLACK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var aspect := AspectRatioContainer.new()
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect.ratio = 4.0/3.0
	add_child(aspect)
	display.name = "LibraryFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.focus_mode = Control.FOCUS_ALL
	display.gui_input.connect(_pointer)
	aspect.add_child(display)
	chance.randomize()
	return true


func _ready() -> void:
	last_focus = get_viewport().gui_get_focus_owner()
	display.grab_focus()
	_draw()
	visibility_changed.connect(func():
		if not visible:
			held = ""
			if is_instance_valid(last_focus) and last_focus.is_visible_in_tree():
				last_focus.grab_focus()
			queue_free())


func _exit_tree() -> void:
	_loaded()


func _cue(id: String) -> void:
	if sound: sound.cue(id)


func _enter(next: Screen) -> void:
	mode = next
	since = 0


## The number of the cell below the glass, less one. Past 722 there is none.
func _index() -> int:
	return (row/10*2+side)*100+row%10*10+column


static func _place(col: int, line: int, half: int) -> Vector2i:
	return Vector2i(6+14*col+160*half,56+16*(line%10)+178*(line/10))


## Straight to a card, without the walk. For the mouse and for tests.
func mark(index: int) -> void:
	side = index/100&1
	row = index/200*10+index%100/10
	column = index%10
	goal = _place(column,row,side)
	spot = goal
	travel = 0
	marked = _index()
	scroll = clampi(scroll,maxi(0,spot.y-LOW),spot.y-HIGH)


func _walk(button: String) -> bool:
	var line := row
	var spread := column+10*side
	var fields := STEP
	match button:
		"left","right":
			spread += 1 if button=="right" else -1
			# Past the edge the glass runs back to the row above or below.
			if spread<0 or spread>19:
				line += signi(spread)
				spread = posmod(spread,20)
				fields = WRAP
			if line<0 or line>39:
				return false
		"up": line = maxi(0,row-1)
		"down": line = mini(39,row+1)
		"l1": line = maxi(0,row-10)
		"r1": line = mini(39,row+10)
	if button in ["l1","r1"]:
		fields = 2*absi(line-row)
	column = spread%10
	side = spread/10
	row = line
	from = goal
	goal = _place(column,row,side)
	if goal==from:
		return false
	length = fields
	travel = 1
	return true


func _advance_grid() -> void:
	if travel:
		var step := Vector2i((goal.x-from.x)*65536/length,(goal.y-from.y)*65536/length)
		spot = Vector2i(((from.x<<16)+step.x*travel+32768)>>16,((from.y<<16)+step.y*travel+32768)>>16)
		travel += 1
		if travel>length:
			spot = goal
			travel = 0
			marked = _index()
			_cue("step")
		scroll = clampi(scroll,maxi(0,spot.y-LOW),spot.y-HIGH)
	if not travel:
		# A press can be over before the next field begins.
		var way := held if held else tapped
		tapped = ""
		if way in ["left","right","up","down","l1","r1"]:
			_walk(way)


func _model() -> bool:
	return raster.type_index(info)<20


func _open_card() -> void:
	if mode!=Screen.GRID or travel or not found.has(marked):
		return
	held = ""
	info = cards[marked]
	words = raster.script_of(info)
	panel_layer = null
	front_layer = null
	yaw = -2048
	_enter(Screen.CARD)
	_loaded()
	prepared = 0
	if _model():
		var number := marked+1
		task = WorkerThreadPool.add_task(_load_model.bind(number))


# The monster is read while its card turns over.
func _load_model(number: int) -> void:
	var next := Room.new()
	if next.enter(cache_dir,number):
		room = next
		prepared = number


func _loaded() -> void:
	if task>=0:
		WorkerThreadPool.wait_for_task_completion(task)
	task = -1


func _open_room() -> void:
	if mode!=Screen.CARD or since<READY or not _model():
		return
	_loaded()
	if prepared!=marked+1:
		return
	held = ""
	clip = FMMonsterRig.IDLE
	tick = 0
	rest = REST+1
	pause = 1
	first = true
	room.target.y = room.home
	_enter(Screen.ROOM)


func _press(button: String) -> void:
	match mode:
		Screen.GRID:
			match button:
				"cross": _open_card()
				"circle":
					if not travel:
						held = ""
						_enter(Screen.LEAVE)
				_: tapped = button
		Screen.CARD:
			if button in ["right","cross"]:
				_open_room()
			elif button=="circle" and since>FRONT:
				held = ""
				told = since
				_enter(Screen.BACK)
		Screen.ROOM:
			if button in ["circle","left"] and since>=51:
				held = ""
				_enter(Screen.LEFT_ROOM)


## One field of the original. False while the picture stands still.
func advance() -> bool:
	clock += 1
	since += 1
	match mode:
		Screen.OPEN:
			if since>=FMPageFade.FIELDS+3:
				_enter(Screen.GRID)
		Screen.GRID:
			_fade_trail()
			_advance_grid()
		Screen.CARD:
			yaw += 12
			pointer = pointer+1 if since>READY else 0
			_fade_trail()
			match since:
				3: _cue("lift")
				TURN+1: _cue("turn")
			var k := since-TRAIL
			if k>=0 and k<=20:
				_leave_trail(96*k,192*k,204*k,_on_path(k))
			# A finished card does not change until its arrow turns.
			return since<=READY or since<FRONT+words.size()+Raster.RISEN or _model()
		Screen.BACK:
			_fade_trail()
			match since:
				1: _cue("turn")
				TURNED: _cue("settle")
			var j := since-TURNED-1
			if j>=0 and j<=20:
				_leave_trail(2048+96*j,192*j,4096-204*j,_on_path(j,true))
			if since>=TURNED+21:
				_enter(Screen.GRID)
		Screen.ROOM,Screen.LEFT_ROOM:
			pointer += 1
			if since==1:
				_cue("inspect")
			if mode==Screen.LEFT_ROOM and since>=43:
				mode = Screen.CARD
				since = maxi(READY,FRONT+words.size()+Raster.RISEN)
				pointer = 1
				return true
			# Only every second field has a new picture.
			if since%2:
				if since>1:
					_advance_room()
				return false
			if mode==Screen.ROOM and since==52:
				pointer = 0
		Screen.LEAVE:
			if since>=FMPageFade.FIELDS+2:
				hide()
				closed.emit()
				return false
	return true


## The camera takes a step every two fields, and so does the monster. Its
## first pose lasts a step longer, before and after the first round.
func _advance_room() -> void:
	yaw += 12
	var idle := clip==FMMonsterRig.IDLE
	if pause:
		pause -= 1
	else:
		tick += 1
		if tick>=room.rigs[0].lengths[clip]:
			clip = FMMonsterRig.IDLE
			tick = 0
			if first:
				pause = 1
			first = false
	rest = rest-1 if idle else REST
	if idle and rest<=0:
		clip = FMMonsterRig.VICTORY if chance.randi()&1 else FMMonsterRig.SUMMON
		tick = 0
	room.follow(clip!=FMMonsterRig.IDLE)
	for e in room.rigs[0].sounds:
		if e[0]==clip and e[1]==tick and not pause:
			_voice(e[2])


func _voice(index: int) -> void:
	if sound:
		var rig := room.rigs[0]
		var rule := rig.sample_rule(index)
		sound.play_sample(rig.sample_audio(index),rig.sample_level(index),1000+index,rule.x,rule.y)


static func _flight(field: int) -> int:
	return maxi(0,field-3)


## The console rounds away from the start in the first half, back in the second.
static func _glide(a: int, b: int, step: int) -> int:
	var way := absi(b-a)*float(PATH[clampi(step,0,20)])
	return a+signi(b-a)*(ceili(way) if step<10 else floori(way+0.0001))


func _on_path(step: int, home := false) -> Vector2i:
	var cell := Vector2i(spot.x+8,spot.y-scroll+8)
	var a: Vector2i = Raster.CENTER if home else cell
	var b: Vector2i = cell if home else Raster.CENTER
	return Vector2i(_glide(a.x,b.x,step),_glide(a.y,b.y,step))


func _leave_trail(turn: int, roll: int, scale: int, center: Vector2i) -> void:
	var points := []
	for at in [Vector2i(-70,-98),Vector2i(70,-98),Vector2i(70,98),Vector2i(-70,98)]:
		points.append(Vector2i(Raster.corner(at,turn,roll,scale,center)))
	trail.append([points,0xf0])


func _fade_trail() -> void:
	for t in trail:
		t[1] -= 16
	trail = trail.filter(func(t): return t[1]>0)


func _draw() -> void:
	match mode:
		Screen.CARD: _draw_card()
		Screen.BACK: _draw_back()
		Screen.ROOM,Screen.LEFT_ROOM: _draw_room()
		_:
			_draw_grid()
			if mode==Screen.OPEN:
				FMPageFade.apply(raster,since,false)
			elif mode==Screen.LEAVE and since>1:
				FMPageFade.apply(raster,since-2,true)
	FMHdView.put(display,raster.image())


func _draw_grid(clean := false) -> void:
	# While a card is out, its cell is empty.
	var key := [scroll,marked if since>=3 and mode in [Screen.CARD,Screen.BACK] else -1]
	if base.is_empty() or key!=base_key or raster.lost(base):
		raster.clear()
		raster.grid(found,scroll,key[1])
		base = raster.keep()
		base_key = key
	raster.bring(base)
	raster.cross(Vector2i(spot.x,spot.y-scroll),clock)
	if not clean:
		raster.strip()
		_label()
		_draw_trail()


func _label() -> void:
	raster.label(marked,str(cards[marked].name) if found.has(marked) else "",found.get(marked,0)&8!=0)


func _dark(level: int) -> void:
	if level>=255:
		raster.clear()
	elif level>0:
		_draw_grid(true)
		FMCardTurn.dim(raster,level)
	else:
		_draw_grid(true)


func _draw_card() -> void:
	_dark(clampi(6*(since-1),0,255))
	_draw_trail()
	var k := _flight(since)
	if since>FRONT-1:
		_front()
	elif since>FLOWN:
		raster.card(info,2048+maxi(0,128*(since-TURN)))
	elif k:
		raster.card(info,96*k,192*k,204*k,_on_path(k),true)
	raster.strip()
	_label()
	if k:
		_panel(PANEL[clampi(k-1,0,20)],since)
	if since>=READY and _model():
		raster.arrow(pointer,false)


func _front() -> void:
	if front_layer==null or (FMDuelRaster.remaster and front_layer.list==null):
		front_layer = FMCardTurn.record(raster,func():
			raster.shift = Vector2i(0,-Raster.RAISED)
			raster._full(info)
			raster.shift = Vector2i.ZERO)
	FMCardTurn.lay(raster,front_layer)


## The text panel. Characters fly in one by one from `age` fields after the
## press; without an age all of them are there.
func _panel(x: int, age := 10000) -> void:
	var complete := age>=LETTERS+words.size()+Raster.RISEN
	if panel_layer==null or (FMDuelRaster.remaster and panel_layer.list==null) or panel_layer.get_meta("whole")!=complete:
		panel_layer = FMCardTurn.record(raster,func():
			raster.shift = Vector2i(0,-Raster.RAISED)
			raster.panel()
			if complete:
				_letters(10000)
			raster.shift = Vector2i.ZERO)
		panel_layer.set_meta("whole",complete)
	FMCardTurn.lay(raster,panel_layer,140-x)
	if not complete:
		raster.shift = Vector2i(x-140,-Raster.RAISED)
		_letters(age)
		raster.shift = Vector2i.ZERO


func _letters(age: int) -> void:
	# Letters on their way cover the ones that have arrived.
	for i in range(mini(words.size()-1,age-LETTERS),-1,-1):
		var w: Array = words[i]
		if not w.is_empty():
			raster.rise(w[0],w[1],w[2],w[3],w[4],w[5],w[6],w[7],age-LETTERS-i)


func _draw_back() -> void:
	var j := since-TURNED
	_dark(255 if j<0 else clampi(243-12*j,0,255))
	if j<=0:
		raster.card(info,128*(since-1))
	elif j<=20:
		raster.card(info,2048+96*j,192*j,4096-204*j,_on_path(j,true),true)
	raster.strip()
	_label()
	_draw_trail()
	if j<21:
		_panel(PANEL_OUT[clampi(j,0,20)],told+since)


func _draw_trail() -> void:
	for t in trail:
		raster.outline(t[0],t[1])


func _draw_room() -> void:
	var g := maxi(1,since/2*2-1)
	var opening := mode==Screen.ROOM
	var level := 0
	var i := 10
	if opening:
		level = 255 if g<3 else clampi(243-12*(g-3),0,255)
		i = clampi((g-3)/2,0,10)
	else:
		level = clampi(24+12*(g-3),0,255)
		i = clampi((g-3)/2,0,10)
	if level<255:
		room.view(yaw,g-1 if opening else Room.GROWTH,clip,tick)
		raster.pixels = room.pixels
		raster.hd = room.hd
		FMCardTurn.dim(raster,level)
	else:
		raster.clear()
	var turned := i if opening else 10-i
	if opening and g<3:
		_front()
	else:
		_swung(turned,SWING[i] if opening else SWING_BACK[i])
	raster.strip()
	_label()
	if opening:
		if g<45:
			_panel(PANEL_OUT[clampi((g-3)/2,0,20)])
	elif g>=5:
		_panel(PANEL[mini(20,(g-5)/2)])
	raster.arrow(pointer,g>50 or not opening)


## The card beside the open room does not move for a long time.
var swung := {}


func _swung(i: int, x: int) -> void:
	var key := [marked,i,x,FMDuelRaster.remaster]
	if not swung.has(key):
		if swung.size()>40:
			swung.clear()
		swung[key] = FMCardTurn.record(raster,raster.card.bind(info,-64*i,0,4096,Vector2i(x,Raster.CENTER.y)))
	FMCardTurn.lay(raster,swung[key])


func refresh_graphics() -> void:
	base = PackedInt32Array()
	panel_layer = null
	front_layer = null
	_draw()


func _process(delta: float) -> void:
	due += FMRetailTitleScreen.PRESENTATION_FRAME_RATE*delta
	var fields := int(due)
	due -= fields
	var changed := false
	for i in mini(fields,8):
		if visible:
			changed = advance() or changed
	if changed and visible:
		_draw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	if key in [KEY_F3,KEY_F4] or not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if key==KEY_F1 and event.pressed and mode==Screen.GRID:
		hide()
		desktop_requested.emit()
		return
	for change in pads.feed(event):
		var button: String = change[1]
		if not change[2]:
			if button==held: held = ""
			continue
		held = button
		_press(button)


func _pointer(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	display.accept_event()
	if event.button_index==MOUSE_BUTTON_RIGHT:
		_press("circle")
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if mode==Screen.GRID and not travel:
			_walk("up" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "down")
	elif event.button_index==MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position/display.size*Vector2(320,240)
		match mode:
			Screen.GRID:
				var half := int(pos.x>=160)
				var y := int(pos.y)+scroll-58
				var col := floori((pos.x-8-160*half)/14)
				if travel or pos.y>=198 or y<0 or y%178>=160 or y/178>3 or col<0 or col>9:
					return
				var index := (y/178*2+half)*100+y%178/16*10+col
				if index==marked:
					_open_card()
				else:
					mark(index)
					_cue("step")
					_draw()
			Screen.CARD:
				_press("right" if pos.x>=280 and pos.y>=190 and _model() else "circle")
			Screen.ROOM:
				_press("circle")
