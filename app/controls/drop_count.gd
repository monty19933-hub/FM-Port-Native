extends Control

## New Game: how many cards each won duel brings, 1 to 15. This question is
## not part of the original. It borrows the look of the deck screens.
signal chosen(count: int)
signal canceled
const Raster := preload("res://controls/deck_raster.gd")
const MOST := 15
const ROW := 96
const STEP := 18
const RISE := 8

var raster: FMDuelRaster = Raster.new()
var display := TextureRect.new()
var sound: FMDiscAudio
var count := 1
var _done := false
static var _plate := PackedInt32Array()


func configure(cache: String) -> bool:
	if not raster.open(cache):
		return false
	name = "DropCount"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_ALL
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	display.name = "DropCountFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.gui_input.connect(_pointer)
	aspect.add_child(display)
	return true


func _ready() -> void:
	grab_focus()
	_draw_page()


## The answer could not be used, so ask again.
func resume_editing() -> void:
	_done = false
	grab_focus()


func change(to: int) -> void:
	to = clampi(to,1,MOST)
	if _done or to==count:
		return
	count = to
	if sound:
		sound.cue("move")
	_draw_page()


func accept() -> void:
	if _done:
		return
	_done = true
	if sound:
		sound.cue("ok")
	chosen.emit(count)


func cancel() -> void:
	if _done:
		return
	_done = true
	if sound:
		sound.cue("cancel")
	canceled.emit()


func _centered(value: String, y: int) -> void:
	raster.text(value,160-4*value.length(),y)


func _draw_page() -> void:
	if _plate.is_empty() or raster.lost(_plate):
		raster.clear()
		for y in range(0,240,32):
			for x in range(0,320,32):
				raster._tile(x,y,0,224,32,32,Raster.BASE+128)
		FMCardTurn.dim(raster,72)
		_plate = raster.keep()
	raster.bring(_plate)
	_centered("CARDS FOR EACH WIN",22)
	_centered("How many cards do you receive",48)
	_centered("when you win a duel?",62)
	for i in range(count,MOST):
		raster._small({},_left(i),ROW,48,true)
	for i in count:
		raster._small({},_left(i),ROW-RISE,128,true)
	var digits := str(count)
	for i in digits.length():
		var cell := FMRetailNameEntry.large_glyph(digits[i])
		raster._sprite(raster.FONT,raster.TEXT,160-7*digits.length()+14*i,170,cell.position.x,cell.position.y,16,16)
	for side in 2:
		if count!=(MOST if side else 1):
			raster._sprite(raster.ICON,raster.POINTER,120+64*side,170,96,160,16,16,false,128,false,side==0)
	_centered("You cannot change this later.",194)
	raster._sprite(raster.ICON,0xb60800,84,212,16,128,16,16)
	raster.text("DECIDE",102,214)
	raster._sprite(raster.ICON,0xb60800,180,212,64,128,16,16)
	raster.text("BACK",198,214)
	FMHdView.put(display,raster.image())


func _left(i: int) -> int:
	return 160-(52+STEP*(MOST-1))/2+STEP*i


func refresh_graphics() -> void:
	if is_inside_tree():
		_draw_page()


func _unhandled_input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree() or not event.is_pressed():
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	# An answer can begin the campaign, which removes this page at once.
	var screen := get_viewport()
	if event.is_action_pressed("ui_left",true):
		change(count-1)
	elif event.is_action_pressed("ui_right",true):
		change(count+1)
	elif event.is_action_pressed("ui_down",true):
		change(count-5)
	elif event.is_action_pressed("ui_up",true):
		change(count+5)
	elif event.is_echo():
		return
	elif event.is_action_pressed("ui_cancel") or key in [KEY_Z,KEY_BACKSPACE,KEY_ESCAPE]:
		cancel()
	elif event.is_action_pressed("ui_accept") or key==KEY_X or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START):
		accept()
	else:
		return
	screen.set_input_as_handled()


# The mouse picks a number by its card. The lines at the bottom are buttons.
func _pointer(event: InputEvent) -> void:
	if _done or not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	display.accept_event()
	var frame := Vector2(320,240)*minf(display.size.x/320,display.size.y/240)
	var at: Vector2 = (event.position-(display.size-frame)/2)/frame*Vector2(320,240)
	if at.y>=ROW-RISE and at.y<ROW+60:
		change(clampi(floori((at.x-_left(0))/STEP),0,MOST-1)+1)
	elif at.y>=166 and at.y<190 and at.x>=112 and at.x<208:
		change(count+(1 if at.x>=160 else -1))
	elif at.y>=208 and at.y<232:
		if at.x>=80 and at.x<156:
			accept()
		elif at.x>=176 and at.x<236:
			cancel()
