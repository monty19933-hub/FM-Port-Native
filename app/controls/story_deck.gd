extends ColorRect

signal desktop_requested
const DeckRaster := preload("res://controls/deck_raster.gd")
const Shop := preload("res://controls/story_shop.gd")
enum Screen { LIST, INSPECT, SHORT, SAVE, NOTICE }
var raster := DeckRaster.new()
var painter := Shop.new()
var display := TextureRect.new()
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
var side := 0
var cursor := [0,0]
var start := [0,0]
var option := 0
var clock := 0.0
var notice := ""
var short_prompt := ""
var short_choices: PackedStringArray
var held := 0
var shuffle := RandomNumberGenerator.new()
var shuffled := []
var repeat_at := 0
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
	visibility_changed.connect(func():
		if not visible:
			held = 0
			if is_instance_valid(last_focus) and last_focus.is_visible_in_tree():
				last_focus.grab_focus()
			queue_free()
	)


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


func _move(step: int) -> void:
	if mode in [Screen.SHORT,Screen.SAVE]:
		option = 1-option
	elif mode==Screen.LIST:
		cursor[side] = clampi(cursor[side]+step,0,maxi(0,indices[side].size()-1))
		start[side] = clampi(start[side],maxi(0,cursor[side]-7),cursor[side])
	else:
		return
	if sound: sound.cue("move")
	_draw()


func _notice(text: String) -> void:
	mode = Screen.NOTICE
	notice = text
	_draw()


func _save() -> void:
	if deck.size()!=40:
		_exit()
		return
	var message: String = commit.call(deck)
	if not message.is_empty():
		_notice(message)
	else:
		hide()


# Before an encounter the last committed deck is the safe discard choice.
# The bridge validates the inventory and starts the duel in one operation.
func _discard() -> void:
	if before_duel:
		var message: String = commit.call(original)
		if not message.is_empty():
			_notice(message)
			return
	hide()


func _exit() -> void:
	held = 0
	option = 0
	if deck.size()!=40:
		mode = Screen.SHORT
	elif deck==original:
		_discard()
		return
	else:
		mode = Screen.SAVE
	_draw()

func _accept() -> void:
	if sound: sound.cue("ok")
	held = 0
	match mode:
		Screen.SHORT:
			if option:
				_discard()
				return
		Screen.SAVE:
			if not option:
				_save()
				return
			_discard()
			return
		Screen.LIST:
			var id := _current()
			if not owned.has(id): return
			if not side:
				deck.erase(id)
				trunk.append(id)
			elif not id in trunk:
				return
			elif not catalog[id].get("playable",raster.type_index(catalog[id])<20):
				_notice("CARD NOT SUPPORTED YET.")
				return
			elif deck.size()>=40:
				_notice("REMOVE A CARD FROM THE DECK.")
				return
			else:
				trunk.erase(id)
				deck.append(id)
			_rebuild()
			return
	mode = Screen.LIST
	_draw()


func _draw(arrow := -1) -> void:
	var rows := []
	for i in range(start[side],mini(indices[side].size(),start[side]+8)):
		var id: String = indices[side][i]
		var n := int(counts.get(id,0))
		rows.append([catalog[id],owned[id]-n,n] if owned.has(id) else [])
	var phase := int(clock)%64
	var pulse := 64+2*mini(phase,63-phase)
	raster.draw_inventory(rows,side==1,start[side],cursor[side],indices[side].size(),deck.size(),trunk.size(),order[side],pulse,int(clock/8)%3 if arrow<0 else arrow)
	if mode!=Screen.LIST:
		var shade := 23 if mode==Screen.INSPECT else 11
		if raster.hd:
			raster.hd.fill(FMHdList.SCREEN,FMDuelRaster.rgb(shade*1057),FMHdList.Blend.SUBTRACT)
		for i in raster.pixels.size():
			raster.pixels[i] = raster._subtract(raster.pixels[i],shade*1057)
		if mode==Screen.INSPECT:
			raster._full(catalog[_current()])
			raster._description(catalog[_current()])
		else:
			painter._shade(raster,48,120,224,32)
			if mode==Screen.NOTICE:
				for i in 3:
					raster.text(notice.substr(i*28,28),48,98+12*i)
			else:
				var short_deck := mode==Screen.SHORT
				raster.text(short_prompt if short_deck else "SAVE DECK?",56,98,26,0xb61020)
				raster.text(short_choices[0] if short_deck else "SAVE",56,110)
				raster.text(short_choices[1].strip_edges() if short_deck else "DISCARD",56,122)
				painter._highlight(raster,48,110+12*option,224,128+2*mini(int(clock)%128,127-int(clock)%128))
	FMHdView.put(display,raster.image())


func refresh_graphics() -> void:
	_draw()


func _process(delta: float) -> void:
	var old := int(clock)
	clock += FMRetailTitleScreen.PRESENTATION_FRAME_RATE*delta
	if held and clock>=repeat_at:
		repeat_at = int(clock)+4
		_move(held)
	elif mode!=Screen.INSPECT and int(clock)!=old:
		_draw()

func _sort(column: int) -> void:
	order[side] = posmod(column,7)
	if not side: shuffled.clear()
	_rebuild()


func _inspect() -> void:
	if owned.has(_current()):
		mode = Screen.INSPECT
		held = 0
		_draw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	var button := int(event.button_index) if event is InputEventJoypadButton else -1
	if key in [KEY_F3,KEY_F4] or (key==KEY_NONE and button<0):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.is_action_released("ui_up") and held==-1 or event.is_action_released("ui_down") and held==1:
		held = 0
	if not event.is_pressed():
		return
	if event.is_action_pressed("ui_cancel") or key==KEY_Z:
		if mode==Screen.LIST:
			_exit()
		else:
			mode = Screen.LIST
			_draw()
	elif event.is_action_pressed("ui_accept") or key==KEY_X:
		_accept()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var step := 1 if event.is_action_pressed("ui_down") else -1
		if mode==Screen.LIST:
			if held==step: return
			held = step
			repeat_at = int(clock)+16
		_move(step)
	elif mode==Screen.LIST:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			held = 0
			side = int(event.is_action_pressed("ui_left"))
			_draw()
		elif key in [KEY_I,KEY_S] or button in [JOY_BUTTON_X,JOY_BUTTON_Y]:
			_inspect()
		elif key==KEY_TAB or button in [JOY_BUTTON_START,JOY_BUTTON_BACK]:
			_sort(order[side]+(-1 if event.is_action_pressed("ui_focus_prev") or button==JOY_BUTTON_BACK else 1))
		elif key in [KEY_PAGEUP,KEY_PAGEDOWN] or button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			_move(-8 if key==KEY_PAGEUP or button==JOY_BUTTON_LEFT_SHOULDER else 8)
		elif key==KEY_F1 and original==deck and not before_duel:
			hide()
			desktop_requested.emit()


func _pointer(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed: return
	display.accept_event()
	if event.button_index==MOUSE_BUTTON_RIGHT:
		if mode==Screen.LIST:
			_exit()
		else:
			mode = Screen.LIST
			_draw()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_move(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	var pos: Vector2 = event.position/display.size*Vector2(320,240)
	if mode in [Screen.SHORT,Screen.SAVE]:
		if not Rect2(48,110,224,24).has_point(pos): return
		option = int(pos.y>=122)
		_accept()
	elif mode!=Screen.LIST:
		_accept()
	elif pos.y<40:
		var col := floori((pos.x-106-side*30)/18)
		if col in range(7):
			_sort(col)
		elif pos.x<66 or pos.x>275:
			side = 1-side
			_draw()
	elif pos.y<216:
		var row := int((pos.y-40)/22)
		if row+start[side]>=indices[side].size(): return
		cursor[side] = start[side]+row
		if event.double_click:
			_accept()
		else:
			_draw()
