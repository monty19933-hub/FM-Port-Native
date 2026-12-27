class_name FMRetailNameEntry
extends Control

## The name of a new campaign, drawn like the original page: the cursor glides
## from letter to letter, a chosen letter flies to its place, and a stone box
## asks before the name is taken. Positions and timing come from the drawing
## lists of the supplied game, all pictures from the private import.
##
## The page moves by itself once somebody uses it. The plain functions, such
## as insert_character(), act at once.
signal name_confirmed(profile_name: String)
signal canceled

const LOGICAL_SIZE := Vector2i(320, 240)
const MAX_NAME_LENGTH := 6
const ROWS := ["ABCDEFGHIJK", "LMNOPQRSTUV", "WXYZ       ", "abcdefghijk", "lmnopqrstuv", "wxyz       ", "0123456789 ", "+-*/&$%!?.:", "           "]
const REQUIRED_ASSETS := ["name-entry-background-left", "name-entry-background-right", "name-entry-cursor", "retail-font-orange", "retail-font-page"]
const WALL := [[256,0xf7f800,0],[192,0xf6f800,192],[128,0xf6f800,128],[64,0xf6f800,64],[0,0xf6f800,0]]
const WALL_INK := 0xf8fe00
const CARET := 0xf87800
const CARET_INK := 0xf8f800
const ORANGE := 0xb610a0
const YELLOW := 0xb61020
const STONE := 0xf2b800
const STONE_INK := 0xf33800
# The three stops at the right, and what they look like: x, y, first column.
const LEFT_ARROW := Vector2i(12,4)
const RIGHT_ARROW := Vector2i(13,4)
const END := Vector2i(12,6)
const SIGNS := {LEFT_ARROW:[[262,96,176]],RIGHT_ARROW:[[282,96,192]],END:[[264,132,224],[280,132,240]]}
# END shrinks as one word: left and right edges of both halves.
const NARROW := [[265,280,280,294],[267,280,280,293],[268,280,280,292],[270,281,280,290],[272,281,280,289]]
const INSET := [0,1,1,2,3]
## Fields: a cursor move, a flight, a caret step, and the push of a key.
const GLIDE := 8
const CARET_STEP := 6
const PUSH := 11
const GHOSTS := 16
## Fields from END to the box, and from an answer to what follows it.
const DECIDE := 14
const ANSWER := 4
# The text needs this long to fade.
const FADE := 17
const RISING := [226,217,208,199,191,183,176,170,164,160,157,155]
const FALLING := [154,155,157,160,164,169,175,182,190,199,208,217,226]
const RESTING := 154
const ICON := [[16,64],[16,48],[32,48],[16,48]]
const ICON_STEP := 9
## A held button acts again after this long, and then this often.
const HOLD := 23
const AGAIN := 4
enum Box { CLOSED, RISING, OPEN, FALLING }

var sound: FMDiscAudio
var raster := FMDuelRaster.new()
var _assets: FMPrivateRetailAssets
var _wall := PackedInt32Array()
var _plate := PackedInt32Array()
var _frame: Image
var _display: TextureRect
var _slots := "      "
var _caret := 0
var _selection := Vector2i.ZERO
## The row to come back to from END and the arrows.
var _row := 0
var _prompt := true
var _valid := false
var _submitted := false
# What moves: fields since it began, or -1.
var _clock := 0.0
var _fields := 0
var _glide := -1
var _glide_from := Vector2i.ZERO
var _glide_half := 9
var _flight := -1
var _flying := ""
var _flown := 0
var _flight_to := 0
# The letters a flight replaced, in 16 falling pieces each.
var _pieces: Array[Dictionary] = []
# What earlier flights left behind when the next letter leaves early.
var _trails: Array[Dictionary] = []
var _step := -1
var _step_from := 0
var _push := -1
var _pushed := Vector2i.ZERO
var _pushed_from := Vector2i.ZERO
var _wait := -1
var _box := Box.OPEN
var _box_age := 0
var _icon := ICON_STEP
var _asking := false
var _answer := 0
var _answered := -1
var _arrival := -1
var _leaving := -1
var _pad := FMHeldPad.new()
var _held := ""
var _held_for := 0
var _next := ""
# What was pressed since the last field.
var _pressed := ""
var _way_pressed := Vector2i.ZERO


func configure(assets: FMPrivateRetailAssets) -> void:
	_assets = assets
	if is_inside_tree():
		_build()


func _ready() -> void:
	name = "RetailNameEntry"
	custom_minimum_size = Vector2(320, 240)
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit)
	_build()
	grab_focus()


func content_valid() -> bool:
	return _valid


func entered_name() -> String:
	return _slots.strip_edges()


func caret_index() -> int:
	return _caret


func raw_frame() -> Image:
	return _frame.duplicate() if _frame != null else null


## Let the page fade in. The box with the request follows, unless a name has
## already been entered.
func arrive() -> void:
	settle()
	_arrival = 0
	if not _asking:
		_box = Box.CLOSED
	_redraw_frame()


## Finish everything that moves.
func settle() -> void:
	if _flight>=0:
		_place_letter()
	_glide = -1
	_step = -1
	_push = -1
	_wait = -1
	_arrival = -1
	_leaving = -1
	_answered = -1
	_flown = 0
	_pieces.clear()
	_trails.clear()
	_next = ""
	_pressed = ""
	_way_pressed = Vector2i.ZERO
	if _box==Box.RISING:
		_box = Box.OPEN
	elif _box==Box.FALLING:
		_close_box()
	elif _box==Box.CLOSED and _prompt:
		_box = Box.OPEN


## Whether something still happens that ignores the buttons, or is about to.
func moving() -> bool:
	return _pressed!="" or _way_pressed!=Vector2i.ZERO or _next!="" or _busy()


func _busy() -> bool:
	return _glide>=0 or _flight>=0 or _step>=0 or _wait>=0 or _answered>=0 or _arrival>=0 or _leaving>=0 or _box in [Box.RISING,Box.FALLING]


func dismiss_prompt() -> void:
	settle()
	_close_box()
	_redraw_frame()


func _close_box() -> void:
	_box = Box.CLOSED
	_prompt = false
	_asking = false


func insert_character(character: String) -> void:
	if _submitted or character.length() != 1 or (character != " " and large_glyph(character).size == Vector2i.ZERO):
		return
	settle()
	_slots = _slots.left(_caret) + character + _slots.substr(_caret + 1)
	_caret = mini(_caret + 1, MAX_NAME_LENGTH - 1)
	_redraw_frame()


func move_caret(delta: int) -> void:
	settle()
	_caret = clampi(_caret + delta, 0, MAX_NAME_LENGTH - 1)
	_redraw_frame()


func select_end() -> void:
	settle()
	_select(END)
	_redraw_frame()


func activate_selection() -> void:
	if not _valid or _submitted:
		return
	settle()
	if _prompt:
		dismiss_prompt()
	elif _selection == END:
		if not entered_name().is_empty():
			_submitted = true
			name_confirmed.emit(entered_name())
	elif _selection.x >= 12:
		move_caret(-1 if _selection.x == 12 else 1)
	else:
		insert_character(ROWS[_selection.y][_selection.x])


## The name goes back to the player.
func resume_editing() -> void:
	settle()
	_submitted = false
	_close_box()
	_redraw_frame()
	grab_focus()


func move_selection(delta: Vector2i) -> void:
	if _prompt or _submitted:
		return
	settle()
	_select(neighbor(_selection,delta))
	_redraw_frame()


## Where the cursor goes from a stop. The arrows belong to the upper five rows
## and END to the lower four.
func neighbor(from: Vector2i, way: Vector2i) -> Vector2i:
	if from.x >= 12:
		if way.y:
			return LEFT_ARROW if from==END else END
		if way.x<0:
			return LEFT_ARROW if from==RIGHT_ARROW else Vector2i(10,_row)
		return RIGHT_ARROW if from==LEFT_ARROW else Vector2i(0,_row)
	var to := from+way
	if to.x>10:
		return LEFT_ARROW if from.y<5 else END
	if to.x<0:
		return RIGHT_ARROW if from.y<5 else END
	return Vector2i(to.x,posmod(to.y,ROWS.size()))


func _select(stop: Vector2i) -> void:
	if stop.x<12:
		_row = stop.y
	elif _selection.x>=12 and stop!=_selection and END in [stop,_selection]:
		_row = stop.y
	_selection = stop


static func center(stop: Vector2i) -> Vector2i:
	if stop==END:
		return Vector2i(280,140)
	if stop.x>=12:
		return Vector2i(270+(stop.x-12)*20,104)
	return Vector2i(30+stop.x*20,32+stop.y*18)


# --- one field after the other

func _process(delta: float) -> void:
	if not _valid or not is_visible_in_tree():
		return
	_clock += minf(delta,0.1)*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	var redraw := false
	while _clock>=1:
		_clock -= 1
		redraw = advance() or redraw
	if redraw:
		_redraw_frame()


func _cue(key: String) -> void:
	if sound:
		sound.cue(key)


## Returns whether the picture changes.
func advance() -> bool:
	_fields += 1
	_icon += 1
	var changed := _busy() or _flown>0 or _push>=0 or _pieces.size()>0 or _trails.size()>0
	_fall()
	for trail in _trails:
		trail.now += 1
	_trails = _trails.filter(func(trail: Dictionary) -> bool: return trail.now<GLIDE+GHOSTS)
	if _arrival>=0:
		_arrival += 1
		if _arrival>=FMPageFade.FIELDS+3:
			_arrival = -1
			if _prompt:
				_open_box()
		return true
	if _leaving>=0:
		_leaving += 1
		if _leaving>=FMPageFade.FIELDS:
			_leaving = -1
			_submitted = true
			name_confirmed.emit(entered_name())
			return false
		return true
	if _glide>=0:
		_glide += 1
		if _glide>=GLIDE:
			_glide = -1
	if _flown>0:
		_flown += 1
		if _flown>=GLIDE+GHOSTS:
			_flown = 0
	if _step>=0:
		_step += 1
		if _step>CARET_STEP:
			_step = -1
	if _flight>=0:
		_flight += 1
		if _flight>=GLIDE:
			_place_letter()
	if _push>=0:
		_push += 1
		if _push>=PUSH:
			_push = -1
	if _wait>=0:
		_wait += 1
		if _wait==DECIDE-1:
			if entered_name().is_empty():
				_cue("error")
				_wait = -1
			else:
				_cue("confirm")
		elif _wait>=DECIDE:
			_wait = -1
			_asking = true
			_answer = 0
			_open_box()
	elif _box==Box.RISING or _box==Box.FALLING:
		_box_age += 1
		if _box_age>=(RISING if _box==Box.RISING else FALLING).size():
			if _box==Box.RISING:
				_box = Box.OPEN
			else:
				_close_box()
	if _answered>=0:
		_answered += 1
		if _answer==0:
			if _answered>=ANSWER+FADE:
				_answered = -1
				_leaving = 0
		elif _answered>=ANSWER:
			_answered = -1
			_box = Box.FALLING
			_box_age = 0
	_repeat()
	# The highlight and the arrow of an open box never rest.
	return changed or _busy() or _box!=Box.CLOSED


func _open_box() -> void:
	_box = Box.RISING
	_box_age = 0
	_icon = 0


func _place_letter() -> void:
	_flight = -1
	if _slots[_caret]!=" ":
		_shatter(_slots[_caret],Vector2i(112+16*_caret,204))
	_slots = _slots.left(_caret)+_flying+_slots.substr(_caret+1)
	if _caret<MAX_NAME_LENGTH-1:
		_slide(1)


## Positions and speeds are in 256ths of a pixel.
func _shatter(letter: String, at: Vector2i) -> void:
	for i in 16:
		_pieces.append({"letter":letter,"part":Vector2i(i%4,i/4),"at":(at+Vector2i(i%4,i/4)*4)*256+Vector2i(128,128),
			"speed":Vector2i(randi_range(-256,255),randi_range(-320,63)),"age":0})


func _fall() -> void:
	for piece in _pieces:
		piece.age += 1
		piece.at += piece.speed
		var side: int = piece.speed.x
		piece.speed = Vector2i(signi(side)*maxi(0,absi(side)-8),piece.speed.y+64)
	_pieces = _pieces.filter(func(piece: Dictionary) -> bool: return piece.at.y<240*256)


func _slide(by: int) -> void:
	_cue("summon")
	_step_from = _caret
	_caret += by
	_step = 1


## What is held acts again as soon as nothing moves.
func _repeat() -> void:
	var button := _pressed
	var way := _way_pressed
	_pressed = ""
	_way_pressed = Vector2i.ZERO
	if _held and not button:
		_held_for += 1
	if _busy() or _submitted:
		return
	if button:
		press(button)
	elif way!=Vector2i.ZERO:
		walk(way)
	elif _next:
		button = _next
		_next = ""
		press(button)
	elif _held and _held_for>=HOLD and (_held_for-HOLD)%AGAIN==0:
		press(_held)
	elif _pad.held()!=Vector2i.ZERO and _box==Box.CLOSED:
		walk(_pad.held())


## A direction. It is lost while something moves, as in the original.
func walk(way: Vector2i) -> void:
	if _busy() or _submitted:
		return
	if _box==Box.OPEN:
		if _asking and way.y and clampi(_answer+way.y,0,1)!=_answer:
			_answer += way.y
			_cue("move")
			_redraw_frame()
		return
	_go(neighbor(_selection,way))


func _go(to: Vector2i) -> void:
	_glide_from = center(_selection)
	_glide_half = 19 if _selection==END else 9
	_select(to)
	_glide = 0
	_cue("mark")


## "confirm", "cancel" or "start".
func press(button: String) -> void:
	if _busy() or _submitted or not _valid:
		return
	if _box==Box.OPEN:
		if _asking:
			if button=="confirm":
				_cue("ok")
				_answered = 0
		elif button!="start":
			_cue("flip")
			_box = Box.FALLING
			_box_age = 0
		return
	match button:
		"start":
			_go(END)
		"cancel":
			_move_caret_to(_caret-1)
		"confirm":
			_push = 0
			_pushed = _selection
			if _selection==END:
				_wait = 0
			elif _selection.x>=12:
				_move_caret_to(_caret+(-1 if _selection==LEFT_ARROW else 1))
			else:
				_cue("type")
				if _flown>0:
					_trails.append({"letter":_flying,"from":_pushed_from,"to":_flight_to,"now":_flown})
				_pushed_from = _selection
				_flying = ROWS[_selection.y][_selection.x]
				_flight = 0
				_flight_to = _caret
				_flown = 1


func _move_caret_to(to: int) -> void:
	if to<0 or to>=MAX_NAME_LENGTH:
		_cue("error")
		return
	_slide(to-_caret)
	_redraw_frame()


# --- input

static func _button(event: InputEvent) -> String:
	if event is InputEventKey:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER: return "start"
			KEY_X, KEY_SPACE: return "confirm"
			KEY_Z, KEY_BACKSPACE: return "cancel"
	if event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_START:
			return "start"
		if event.button_index==JOY_BUTTON_X:
			return "confirm"
	if event.is_action("ui_accept"):
		return "confirm"
	if event.is_action("ui_cancel"):
		return "cancel"
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _valid or _submitted:
		return
	if event is InputEventKey and event.echo:
		return
	var screen := get_viewport() # A name can lead to another page at once.
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		canceled.emit() # Desktop escape hatch, not a claimed retail button.
		screen.set_input_as_handled()
		return
	var way := _pad.feed(event)
	var button := _button(event)
	if way!=Vector2i.ZERO:
		_way_pressed = way
	elif button and event.is_pressed():
		_held = button
		_held_for = 0
		_pressed = button
	elif button:
		if _held==button:
			_held = ""
		return
	else:
		return
	screen.set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not _valid or _submitted or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var rect := _frame_rect()
	if not rect.has_point(event.position):
		return
	accept_event()
	if moving():
		return
	var point: Vector2 = (event.position - rect.position) * Vector2(LOGICAL_SIZE) / rect.size
	if _box==Box.OPEN:
		if not _asking:
			press("confirm")
		elif Rect2(16,RESTING+32,288,24).has_point(point):
			walk(Vector2i(0,-1 if point.y<RESTING+44 else 1))
			press("confirm")
		return
	var to := Vector2i(-1,0)
	if Rect2(260, 130, 40, 20).has_point(point):
		to = END
	elif Rect2(260, 94, 40, 20).has_point(point):
		to = LEFT_ARROW if point.x < 280 else RIGHT_ARROW
	elif Rect2(20, 22, 220, 162).has_point(point):
		to = Vector2i(clampi(int((point.x - 20) / 20), 0, 10), clampi(int((point.y - 22) / 18), 0, 8))
	if to.x<0:
		return
	if to==_selection:
		press("confirm")
	else:
		_go(to)
		_next = "confirm"


# --- the picture

func _build() -> void:
	_valid = false
	_wall = PackedInt32Array()
	if _assets == null:
		return
	for id in REQUIRED_ASSETS:
		if not _assets.has_asset(id):
			return
	if not raster.open(_assets.cache_root()):
		return
	if _display == null:
		_display = TextureRect.new()
		_display.name = "NameEntryFramebuffer"
		_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_display.stretch_mode = TextureRect.STRETCH_SCALE
		_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_display)
	_valid = true
	_redraw_frame()
	_fit()


func _draw_wall() -> void:
	raster.clear()
	for part in WALL:
		raster._sprite(part[1],WALL_INK,part[0],0,part[2],0,64,240,true,64)


func _draw_keys() -> void:
	for row in ROWS.size():
		for column in ROWS[row].length():
			if _push<1 or _pushed!=Vector2i(column,row):
				_letter(ROWS[row][column],Vector2i(22+20*column,24+18*row))
	for stop in SIGNS:
		if _push<1 or _pushed!=stop:
			for part in SIGNS[stop]:
				raster._sprite(raster.FONT,ORANGE,part[0],part[1],part[2],120,16,16)
	if _push>=1:
		_draw_push()


func _letter(character: String, at: Vector2i, shade := 128, glowing := false) -> void:
	var cell := large_glyph(character)
	if cell.has_area():
		raster._sprite(raster.FONT,raster.TEXT,at.x,at.y,cell.position.x,cell.position.y,16,16,false,shade,false,false,128,glowing,glowing)


## The key that was pushed becomes smaller and comes back.
func _draw_push() -> void:
	var size := mini(_push-1,10-_push)
	var keys: Array = []
	if _pushed.x<12:
		var cell := large_glyph(ROWS[_pushed.y][_pushed.x])
		if not cell.has_area():
			return
		keys = [[22+20*_pushed.x,24+18*_pushed.y,cell.position.x,cell.position.y,raster.TEXT]]
	else:
		for part in SIGNS[_pushed]:
			keys.append([part[0],part[1],part[2],120,ORANGE])
	for i in keys.size():
		var key: Array = keys[i]
		var inset: int = INSET[size]
		var left: int = key[0]+inset
		var right: int = key[0]+15-inset
		if _pushed==END:
			left = NARROW[size][i*2]
			right = NARROW[size][i*2+1]
		raster.squeezed(raster.FONT,key[4],Rect2i(left,key[1]+inset,right-left,15-2*inset),Vector2i(key[2],key[3]))


static func _way(from: Vector2i, to: Vector2i, step: int, steps: int) -> Vector2i:
	return from+Vector2i(floori(float((to.x-from.x)*step)/steps+0.5),floori(float((to.y-from.y)*step)/steps+0.5))


func _redraw_frame() -> void:
	if not _valid:
		return
	if _wall.is_empty() or raster.lost(_wall):
		_draw_wall()
		_wall = raster.keep()
		_plate = PackedInt32Array()
	# A flying letter passes behind the others.
	var flying: bool = _flown>0 and not _flying.is_empty() or _trails.size()>0
	if flying or _push>=1:
		raster.bring(_wall)
		if flying:
			_draw_flight()
		_draw_keys()
	else:
		if _plate.is_empty() or raster.lost(_plate):
			raster.bring(_wall)
			_draw_keys()
			_plate = raster.keep()
		raster.bring(_plate)
	for piece in _pieces:
		if piece.age>0:
			var cell: Vector2i = large_glyph(piece.letter).position+piece.part*4
			raster._sprite(raster.FONT,raster.TEXT,piece.at.x>>8,piece.at.y>>8,cell.x,cell.y,4,4)
	for index in MAX_NAME_LENGTH:
		_letter(_slots[index],Vector2i(112+index*16,204))
	var caret_x := 107+_caret*16
	if _step>=0:
		caret_x = _way(Vector2i(107+_step_from*16,0),Vector2i(caret_x,0),mini(_step,CARET_STEP),CARET_STEP).x
	raster._sprite(CARET,CARET_INK,caret_x,199,144,128,32,32,false,128,false,false,128,true)
	_draw_cursor()
	if _box!=Box.CLOSED:
		_draw_box()
	if _arrival>=0:
		FMPageFade.apply(raster,mini(_arrival,FMPageFade.FIELDS),false)
	elif _leaving>=0:
		FMPageFade.apply(raster,_leaving,true)
	_frame = raster.image()
	FMHdView.put(_display,_frame)


func _draw_flight() -> void:
	for trail in _trails:
		_draw_trail(trail.letter,trail.from,trail.to,trail.now)
	if _flown>0 and _flying:
		_draw_trail(_flying,_pushed_from,_flight_to,_flown)
		if _flight>=0:
			_fly(_flying,_path(_pushed_from,_flight_to,_flight+1),128,false)


static func _path(from: Vector2i, slot: int, step: int) -> Vector2i:
	return _way(Vector2i(22,24)+Vector2i(20,18)*from,Vector2i(112+slot*16,204),step,GLIDE)


func _draw_trail(letter: String, from: Vector2i, slot: int, now: int) -> void:
	for k in range(1,GLIDE):
		if k<now:
			var shade := 96-6*(now-k)
			if shade>0:
				_fly(letter,_path(from,slot,k),shade,true)


## A blank flies as an empty square.
func _fly(letter: String, at: Vector2i, shade: int, glowing: bool) -> void:
	if letter==" ":
		raster._sprite(CARET,CARET_INK,at.x,at.y,128,128,16,16,false,shade,false,false,128,glowing,glowing)
	else:
		_letter(letter,at,shade,glowing)


func _draw_cursor() -> void:
	var at := center(_selection)
	var half := 19 if _selection==END else 9
	if _glide>=0:
		at = _way(_glide_from-Vector2i(_glide_half,0),at-Vector2i(half,0),_glide,GLIDE)
		# The width changes by whole pixels, and gets the rest at the end.
		half = _glide_half+_glide*((half-_glide_half)/GLIDE)
		at.x += half
	_beam(at+Vector2i(half-3,0),Vector2i(320,at.y),255,0)
	_beam(at-Vector2i(half-3,0),Vector2i(0,at.y),255,0)
	_beam(at+Vector2i(0,6),Vector2i(at.x,192),255,0)
	_beam(at-Vector2i(0,6),Vector2i(at.x,0),255,0)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var corner := at+Vector2i(sx*half,sy*9)
			_beam(at+Vector2i(sx*half,sy*5),corner,255,255)
			_beam(corner,corner-Vector2i(sx*4,0),255,255)


## A green line of light.
func _beam(from: Vector2i, to: Vector2i, start: int, finish: int) -> void:
	if raster.hd:
		FMHdScreens._glow(raster.hd,Vector2(from),Vector2(to),start,finish)
	var steps := maxi(absi(to.x-from.x),absi(to.y-from.y))
	for index in steps+1:
		var t := float(index)/maxi(1,steps)
		var point := Vector2i(Vector2(from).lerp(Vector2(to),t).round())
		if point.x<0 or point.y<0 or point.x>=320 or point.y>=240:
			continue
		var place := point.y*320+point.x
		var under := raster.pixels[place]
		var dither: int = FMRetailTitleScreen.DITHER_MATRIX[(point.y&3)*4+(point.x&3)]
		var green := mini(31,(under>>5&31)+(clampi(roundi(lerpf(start,finish,t))+dither,0,255)>>3))
		raster.pixels[place] = under&~0x3e0|green<<5


func _draw_box() -> void:
	var top: int = RESTING
	if _box==Box.RISING:
		top = RISING[mini(_box_age,RISING.size()-1)]
	elif _box==Box.FALLING:
		top = FALLING[mini(_box_age,FALLING.size()-1)]
	var down := top-RESTING
	for slot in 2:
		for pair in FMRetailStoryDialogue.FRAME_PALETTE_1 if slot else FMRetailStoryDialogue.FRAME_PALETTE_0:
			var to := Rect2i(pair[0])
			var from := Rect2i(pair[1])
			raster._sprite(STONE,STONE_INK+32*slot,to.position.x,to.position.y+down,from.position.x,from.position.y,from.size.x,from.size.y)
	if not _asking:
		raster.text("Input your NAME!",56,186+down)
		var cell: Array = ICON[(_icon/ICON_STEP)&3]
		raster._sprite(raster.ICON,0xb60880,288,208+down,cell[0],cell[1],16,16)
		return
	var title := _slots.rstrip(" ")
	var faded := _answered-ANSWER if _answer==0 else -1
	if _leaving>=0 or faded>=FADE:
		return
	if faded>0:
		raster.fading_line("Your NAME is ",16,174,faded-3)
		raster.fading_line(title,120,174,faded-3,YELLOW)
		raster.fading_line("-",120+8*title.length(),174,faded-3)
		raster.fading_line("YES",16,186,faded-3)
		raster.fading_line("NO",16,198,faded-3)
		return
	raster.text("Your NAME is ",16,174+down)
	raster.text(title,120,174+down,6,YELLOW)
	raster.text("-",120+8*title.length(),174+down)
	raster.text("YES",16,186+down)
	raster.text("NO",16,198+down)
	if faded==0:
		return
	var phase := _fields&127
	_painter._highlight(raster,16,186+down+12*_answer,288,128+2*mini(phase,127-phase))


var _painter := preload("res://controls/story_shop.gd").new()


func refresh_graphics() -> void:
	if _valid:
		_wall = PackedInt32Array()
		_redraw_frame()


static func large_glyph(character: String) -> Rect2i:
	if character.is_empty() or character == " ":
		return Rect2i()
	var code := character.unicode_at(0)
	var index := -1
	if code >= 33 and code <= 63:
		index = code - 33
	elif code >= 65 and code <= 90:
		index = code - 65 + 32
	elif code >= 96 and code <= 122:
		index = code - 96 + 64
	if index < 0:
		return Rect2i()
	return Rect2i((index % 16) * 16, 72 + (index / 16) * 16, 16, 16)


func _frame_rect() -> Rect2:
	var factor := minf(size.x / 320.0, size.y / 240.0)
	var fitted := Vector2(320, 240) * factor
	return Rect2((size - fitted) * 0.5, fitted)


func _fit() -> void:
	if _display != null:
		var rect := _frame_rect()
		_display.position = rect.position
		_display.size = rect.size
