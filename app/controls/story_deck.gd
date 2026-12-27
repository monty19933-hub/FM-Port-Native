extends ColorRect

## BUILD DECK: the chest and the deck side by side. Motions, sounds and the
## key repeat follow the original field by field. Leaving with forty cards
## keeps them; the original does not ask either.
signal desktop_requested
## The page is dark. What is behind it may show itself again.
signal closed
const DeckRaster := preload("res://controls/deck_raster.gd")
const Shop := preload("res://controls/story_shop.gd")
enum Screen { LIST, INSPECT, SHORT, NOTICE, OPEN, LEAVE }
const SLIDE := 16
const PAGE := 8
const LEAP := 50
const DARK := 95
const WAIT := 3
const STEPS := 12
const ARROW := [0,2,0,1]
const REPEAT := ["up","down","cross","square","l2","r2"]
var raster := DeckRaster.new()
var painter := Shop.new()
var display := TextureRect.new()
var pads := FMTwoPads.new()
var sound: FMDiscAudio
var mode := Screen.LIST
var before_duel := false
var deck: Array
var trunk: Array
var original: Array
var commit: Callable
var catalog := {}
var owned := {}
var counts := {}
var indices := [[],[]]
var order := [0,0]
var side := 1
var cursor := [0,0]
var start := [0,0]
var bar := [0,0]
var option := 0
## Fields since the page opened and since the mode changed. The marked row
## shines steadily until the page can be used and starts to pulse from there.
var clock := 19
var beat := 98
var since := 0
var due := 0.0
var stall := 0
var sliding := false
var slide := 0
var pages := 0
var flights: Array[Array] = []
var moving := ""
var shade := 0
var box := false
var closing := false
var notice := ""
var short_prompt := ""
var short_choices: PackedStringArray
var held := ""
var repeat_at := 0
var shuffle := RandomNumberGenerator.new()
var shuffled := []
var last_focus: Control


func configure(state: Dictionary, cache: String, cards: Array, lookup: Callable, save: Callable) -> bool:
	if not raster.open(cache):
		return false
	var code := FileAccess.get_file_as_bytes(cache.path_join("files/SLUS_014.11"))
	if code.size()<0x1a0a00 or FileAccess.get_sha256(cache.path_join("files/SLUS_014.11"))!=FMOpeningStory.SLUS_SHA:
		return false
	var text := FMOpeningStory.new()
	short_prompt = text._decode(code,0x1a08aa,"")
	short_choices = text._decode(code,0x1a08cb,"").split("\n")
	text.free()
	if short_choices.size()!=2:
		return false
	name = "CampaignDeck"
	color = Color.BLACK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	commit = save
	shuffle.seed = int(state.get("revision",0))+1
	original = state.equipped_deck.duplicate()
	deck = original.duplicate()
	trunk = state.inventory.duplicate() if state.has("inventory") else state.starting_deck + state.rewards + state.get("purchases",[])
	for id in deck:
		if not id in trunk:
			return false
		trunk.erase(id)
	for card in cards:
		catalog[card.id] = card
	for id in deck+trunk:
		if not catalog.has(id):
			var card: Dictionary = lookup.call(id)
			if card.is_empty():
				return false
			catalog[id] = card
		owned[id] = 1+int(owned.get(id,0))
	var aspect := AspectRatioContainer.new()
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect.ratio = 4.0/3.0
	add_child(aspect)
	display.name = "DeckFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.focus_mode = Control.FOCUS_ALL
	display.gui_input.connect(_pointer)
	aspect.add_child(display)
	_rebuild()
	return true


func _ready() -> void:
	last_focus = get_viewport().gui_get_focus_owner()
	display.grab_focus()
	_enter(Screen.OPEN)
	_draw()
	visibility_changed.connect(func():
		if not visible:
			held = ""
			if is_instance_valid(last_focus) and last_focus.is_visible_in_tree():
				last_focus.grab_focus()
			queue_free()
	)


func _exit_tree() -> void:
	FMCardTurn.finish()


func _key(id: String, column: int) -> Variant:
	var card: Dictionary = catalog[id]
	var number := int(card.get("retail_id",0))
	match column:
		1: return str(card.name).to_lower().replace("-","")
		2: return -maxi(int(card.attack),int(card.defense))*65536-mini(int(card.attack),int(card.defense))
		3: return -int(card.attack)*65536-int(card.defense)
		4: return -int(card.defense)*65536-int(card.attack)
		5: return "%02d%s"%[raster.type_index(card),_key(id,1)]
		6: return -int(owned.get(id,0))
	return number if number>0 else 100000


func _rebuild() -> void:
	counts.clear()
	for id in deck:
		counts[id] = int(counts.get(id,0))+1
	indices[0] = deck.duplicate()
	indices[1] = catalog.keys() if not order[1] else owned.keys()
	for page in 2:
		var column: int = order[page]
		if column==6 and not page:
			# Local order only. Never consume the duel RNG or reorder the save.
			if shuffled.size()!=deck.size():
				shuffled = deck.duplicate()
				for j in range(deck.size()-1,0,-1):
					var k := shuffle.randi_range(0,j)
					var temp: String = shuffled[j]
					shuffled[j] = shuffled[k]
					shuffled[k] = temp
			indices[page] = shuffled
			continue
		var keys := {}
		for id in indices[page]:
			keys[id] = _key(id,column)
		indices[page].sort_custom(func(a,b):
			if keys[a]!=keys[b]:
				return keys[a]<keys[b]
			if column in [2,3,4,6]:
				return _key(a,1)<_key(b,1)
			return a<b)
		cursor[page] = clampi(cursor[page],0,maxi(0,indices[page].size()-1))
		start[page] = clampi(start[page],maxi(0,cursor[page]-7),mini(cursor[page],maxi(0,indices[page].size()-8)))
	_draw()


func _current() -> String:
	return "" if indices[side].is_empty() else indices[side][cursor[side]]


func _cue(id: String) -> void:
	if sound: sound.cue(id)


func _enter(next: Screen) -> void:
	mode = next
	since = 0


## The list answers to buttons only while it stands still.
func _ready_to_move() -> bool:
	return mode==Screen.LIST and not sliding and not pages and moving.is_empty()


func _move(step: int) -> void:
	if mode==Screen.SHORT and not before_duel and box:
		option = 1-option
	elif _ready_to_move():
		var to := clampi(cursor[side]+step,0,maxi(0,indices[side].size()-1))
		if to==cursor[side]:
			return
		cursor[side] = to
		start[side] = clampi(start[side],maxi(0,to-7),to)
	else:
		return
	_cue("move")
	_draw()


## Move the whole list and keep the cursor on its line of the page. At the
## end of the list the cursor goes to the edge instead.
func _shift(rows: int) -> bool:
	var line: int = cursor[side]-start[side]
	var to := clampi(start[side]+rows,0,maxi(0,indices[side].size()-8))
	if to!=start[side]:
		start[side] = to
		cursor[side] = to+line
		return true
	var edge: int = 0 if rows<0 else maxi(0,indices[side].size()-1)
	if cursor[side]==edge:
		return false
	cursor[side] = edge
	pages = 0
	return true


func _turn_page(direction: int) -> void:
	if not _ready_to_move():
		return
	var first: int = start[side]
	if _shift(direction):
		pages = (PAGE-1)*direction if first!=start[side] else 0
		_cue("move")
		_draw()


func _leap(direction: int) -> void:
	if _ready_to_move() and _shift(LEAP*direction):
		_cue("move")
		_draw()


func _notice(text: String) -> void:
	notice = text
	box = true
	_enter(Screen.NOTICE)
	_draw()


## Take the marked card to the other side.
func _transfer(id: String) -> void:
	if side:
		trunk.erase(id)
		deck.append(id)
	else:
		deck.erase(id)
		trunk.append(id)
	_rebuild()


func _accepts(id: String) -> bool:
	if id.is_empty() or not owned.has(id):
		return false
	return not side or (deck.size()<40 and id in trunk and int(counts.get(id,0))<DeckRaster.COPIES)


func _leave() -> void:
	# Before an encounter this starts the duel, in one operation with the deck.
	if deck.size()==40 and (before_duel or deck!=original):
		var message: String = commit.call(deck)
		if not message.is_empty():
			shade = 0
			_notice(message)
			return
	hide()
	closed.emit()


func _exit() -> void:
	held = ""
	if not _ready_to_move():
		return
	option = 0
	if deck.size()==40:
		_enter(Screen.LEAVE)
	else:
		_enter(Screen.SHORT)


func _accept() -> void:
	match mode:
		Screen.SHORT,Screen.NOTICE:
			if not box:
				return
			if mode==Screen.SHORT and not before_duel:
				_cue("ok")
				if option:
					_enter(Screen.LEAVE)
					return
			else:
				_cue("flip")
			held = ""
			box = false
			_enter(Screen.LIST)
			shade = maxi(0,shade-8)
			_draw()
		Screen.LIST:
			if not _ready_to_move():
				return
			var id := _current()
			if not _accepts(id):
				_cue("error")
			elif side and not catalog[id].get("playable",raster.type_index(catalog[id])<20):
				_cue("error")
				_notice("CARD NOT SUPPORTED YET.")
			else:
				_cue("ok")
				moving = id
				# The original needs one more field to sort the list.
				stall = 1


func _rows(page: int) -> Array:
	var rows := []
	for i in range(start[page],mini(indices[page].size(),start[page]+8)):
		var id: String = indices[page][i]
		var n := int(counts.get(id,0))
		rows.append([catalog[id],owned[id]-n,n] if owned.has(id) else [])
	return rows


func _draw(arrow := -1) -> void:
	# At half speed the page also reaches the screen a field later.
	var late := int(mode==Screen.INSPECT and since>1)
	var phase := (beat-late)%64
	var pulse := 128 if mode==Screen.OPEN else 64+2*mini(phase,63-phase)
	if arrow<0:
		arrow = ARROW[int((clock-late)/6)%4]
	raster.clear()
	for page in [1,0]:
		if page!=side and not slide:
			continue
		# The chest leaves to the left and the deck to the right.
		raster.page_x = (-20 if side else 20)*slide
		if page!=side:
			raster.page_x += 320 if side else -320
		raster.draw_list(_rows(page),page==1,start[page],cursor[page],indices[page].size(),deck.size(),trunk.size(),order[page],pulse,arrow,bar[page])
	raster.page_x = 0
	for flight in flights:
		raster.draw_flight(flight[0],flight[1])
	if mode==Screen.INSPECT:
		_draw_card()
	elif shade and (mode!=Screen.LEAVE or since<_fade_start()):
		FMCardTurn.dim(raster,shade)
	if box:
		_draw_box()
	if mode==Screen.OPEN:
		FMPageFade.apply(raster,since,false)
	elif mode==Screen.LEAVE and since>=_fade_start():
		FMPageFade.apply(raster,since-_fade_start(),true,shade)
	FMHdView.put(display,raster.image())


func _fade_start() -> int:
	return 6 if shade else 2


# The page is redrawn at half speed below the card, as on the console.
func _draw_card() -> void:
	var card: Dictionary = catalog[_current()]
	if closing and since>1:
		# The last step already runs at full speed.
		FMCardTurn.closing(raster,card,since/2-2 if since<2*STEPS+1 else STEPS-1,STEPS)
		return
	# The back waits for its picture before it turns.
	var step := FMCardTurn.SETTLED if closing else since/2
	if step>FMCardTurn.TURN and not closing:
		step = clampi(step-WAIT,FMCardTurn.TURN,FMCardTurn.SETTLED)
	if step>1:
		FMCardTurn.opening(raster,card,step,clampi(16*step-24,8,191))


func _draw_box() -> void:
	if mode==Screen.NOTICE:
		painter._shade(raster,48,120,224,32)
		for i in 3:
			raster.text(notice.substr(i*28,28),56,98+12*i)
		return
	if before_duel:
		painter._shade(raster,40,128,240,16)
		raster.text(short_prompt,48,122,26,0xb61020)
		var cell: Array = [[16,64],[16,48],[32,48],[16,48]][int((since-1)/9)%4]
		raster._sprite(raster.ICON,0xb60880,264,120,cell[0],cell[1],16,16)
		return
	painter._shade(raster,48,120,224,32)
	raster.text(short_prompt,56,98,26,0xb61020)
	raster.text(short_choices[0],56,110)
	raster.text(short_choices[1].strip_edges(),56,122)
	painter._highlight(raster,48,110+12*option,224,128+2*mini(beat%128,127-beat%128))


func refresh_graphics() -> void:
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


## One field of the original. False while the picture stands still.
func advance() -> bool:
	if mode!=Screen.OPEN and (mode!=Screen.LEAVE or since<_fade_start()-1):
		beat += 1
	if stall:
		stall -= 1
		return false
	clock += 1
	since += 1
	bar = cursor.duplicate()
	if moving.is_empty():
		for flight in flights:
			flight[1] += 1
	flights = flights.filter(func(flight): return flight[1]<DeckRaster.FLIGHT)
	match mode:
		Screen.OPEN:
			if since>=FMPageFade.FIELDS+3:
				_enter(Screen.LIST)
		Screen.LIST:
			shade = maxi(0,shade-8)
			_advance_list()
		Screen.INSPECT:
			if not closing and since==2:
				_cue("inspect")
			elif closing and since>=2*STEPS+2:
				_enter(Screen.LIST)
		Screen.SHORT,Screen.NOTICE:
			shade = mini(DARK,shade+8)
			if since==1:
				if mode==Screen.SHORT:
					_cue("cancel")
				box = true
		Screen.LEAVE:
			if since==1 and not box:
				_cue("cancel")
			if since==4:
				box = false
			if since>=_fade_start()+FMPageFade.FIELDS:
				_leave()
	# Below a card the original draws every second picture only.
	return mode!=Screen.INSPECT or since%2==0 or closing and since>2*STEPS


func _advance_list() -> void:
	if moving:
		_cue("approach")
		flights.append([bool(side),1])
		_transfer(moving)
		moving = ""
	if sliding:
		slide += 1
		if slide==1:
			_cue("view")
		if slide==SLIDE:
			sliding = false
			slide = 0
			side = 1-side
	if pages:
		var step := signi(pages)
		pages -= step
		var first: int = start[side]
		_shift(step)
		if start[side]==first:
			pages = 0
	elif held in ["l1","r1"]:
		_turn_page(1 if held=="r1" else -1)
	if held in REPEAT and clock>=repeat_at:
		repeat_at = clock+4
		_press(held)


func _sort(column: int) -> void:
	order[side] = posmod(column,7)
	if not side: shuffled.clear()
	_cue("sort")
	_rebuild()


func _change_side() -> void:
	sliding = true
	held = ""


func _inspect() -> void:
	if owned.has(_current()):
		held = ""
		closing = false
		_enter(Screen.INSPECT)


func _close_card() -> void:
	if mode==Screen.INSPECT and not closing and since>=2*(FMCardTurn.SETTLED+WAIT):
		_cue("inspect")
		closing = true
		since = 0


func _press(button: String) -> void:
	match button:
		"up","down": _move(1 if button=="down" else -1)
		"cross": _accept()
		"square":
			if mode==Screen.LIST: _accept()
		"circle":
			if mode==Screen.INSPECT: _close_card()
			else: _exit()
		_:
			if not _ready_to_move():
				return
			match button:
				"left":
					if not side: _change_side()
				"right":
					if side: _change_side()
				"triangle": _inspect()
				"start": _sort(order[side]+1)
				"select": _sort(order[side]-1)
				"l1","r1": _turn_page(1 if button=="r1" else -1)
				"l2","r2": _leap(1 if button=="r2" else -1)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	if key in [KEY_F3,KEY_F4] or not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if key==KEY_F1 and event.pressed and original==deck and not before_duel and _ready_to_move():
		hide()
		desktop_requested.emit()
		return
	for change in pads.feed(event):
		var button: String = change[1]
		if key==KEY_TAB and event.shift_pressed:
			button = "start"
		elif key==KEY_I:
			button = "triangle"
		if not change[2]:
			if button==held: held = ""
			continue
		held = button
		repeat_at = clock+23
		_press(button)


func _pointer(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed: return
	display.accept_event()
	if event.button_index==MOUSE_BUTTON_RIGHT:
		_press("circle")
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_move(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	var pos: Vector2 = event.position/display.size*Vector2(320,240)
	if mode==Screen.SHORT and not before_duel:
		if not Rect2(48,110,224,24).has_point(pos): return
		option = int(pos.y>=122)
		_accept()
	elif mode==Screen.INSPECT:
		_close_card()
	elif mode!=Screen.LIST:
		_accept()
	elif not _ready_to_move():
		return
	elif pos.y<40:
		var col := floori((pos.x-106-side*30)/18)
		if col in range(7):
			_sort(col)
		elif pos.x<66 or pos.x>275:
			_change_side()
	elif pos.y<216:
		var row := int((pos.y-40)/22)
		if row+start[side]>=indices[side].size(): return
		cursor[side] = start[side]+row
		if event.double_click:
			_accept()
		else:
			_draw()
