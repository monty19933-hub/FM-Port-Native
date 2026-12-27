class_name FMSaveBox
extends Control

## LOAD and SAVE on the main menu: a yellow box asks first, then says what it
## does with the memory card. The port reads and writes its file at once, so
## those messages only stay long enough to read them.
signal finished(done: bool)
enum Step { ASK, CHOSEN, ACCESS, AGAIN, AGREED, WORK, TOLD, LEAVE, OVER }
const MESSAGE := 40
## From the press to the next message, after YES and after NO.
const PAUSE := [7,9]
const GOLD := 0xb61020
const Shop = preload("res://controls/story_shop.gd")

## The question. The answer rows are part of the same box. Circle does
## nothing here, as in the original.
class Question extends FMCardBox:
	var ask := ""
	var row := -1
	# The glow never stops, whether a box shows it or not.
	var pulse := int(Time.get_ticks_msec()*0.001*FMRetailTitleScreen.PRESENTATION_FRAME_RATE)%128
	var painter := Shop.new()

	func question(value: String) -> void:
		ask = value
		row = 0
		say([])

	func message_box(text: Array, waits := false) -> void:
		row = -1
		ask = ""
		say(text,waits)

	func tick() -> void:
		super.tick()
		pulse += 1
		if row>=0 and not moving():
			_draw_box()

	func _write(r: FMDuelRaster) -> void:
		super._write(r)
		if row<0 or moving():
			return
		if ask.begins_with("OVERWRITE"):
			r.text(ask,32,82)
		else:
			# The word is gold and its question mark is not.
			r.text(ask.trim_suffix("?"),32,82,99,GOLD)
			r.text("?",32+8*(ask.length()-1),82)
		r.text("YES",40,94)
		r.text("NO",40,106)
		painter._highlight(r,32,94+12*row,256,128+2*mini(pulse%128,127-pulse%128))


var box := Question.new()
var sound: FMDiscAudio
var step := Step.ASK
var saving := false
var done := false
var clock := 0.0
var fields := 0
## Reads or writes the save. Returns "" or what went wrong.
var work: Callable
## There is no save to load.
var empty := false


func configure(cache: String, save: bool, job: Callable) -> bool:
	name = "SaveBox"
	saving = save
	work = job
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	if not box.open(cache):
		return false
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	aspect.add_child(box)
	box.enter([],false,2)
	return true


func _ready() -> void:
	grab_focus()


func _process(delta: float) -> void:
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	while clock>=1 and step!=Step.OVER:
		clock -= 1
		advance()


func advance() -> void:
	box.tick()
	fields += 1
	if box.moving():
		fields = 0
		return
	match step:
		Step.ASK:
			if box.row<0 and fields>=3:
				box.question("SAVE?" if saving else "LOAD?")
		Step.CHOSEN, Step.AGREED:
			if fields<PAUSE[box.row]:
				return
			fields = 0
			if box.row==1:
				_tell("SAVE INCOMPLETE!" if saving else "LOAD INCOMPLETE!")
			elif step==Step.CHOSEN:
				step = Step.ACCESS
				box.message_box(_card("ACCESSING MEMORY CARD"))
			else:
				step = Step.WORK
				box.message_box(_card("SAVING..."))
		Step.ACCESS:
			if fields<MESSAGE:
				return
			fields = 0
			if saving:
				step = Step.AGAIN
				box.question("OVERWRITE?")
			elif empty:
				_tell("NO DATA!")
			else:
				step = Step.WORK
				box.message_box(_card("LOADING..."))
		Step.WORK:
			if fields<MESSAGE:
				return
			var problem: String = work.call()
			done = problem.is_empty()
			if not done:
				_cue("error")
			_tell(("SAVE COMPLETE!" if saving else "LOAD COMPLETE!") if done else problem)
		Step.LEAVE:
			if fields<2:
				return
			step = Step.OVER
			finished.emit(done)


static func _card(value: String) -> Array:
	return [[value,12],["",8],["DO NOT PLUG/UNPLUG MEMORY CARD",12],["IN MEMORY CARD slot 1",12]]


func _tell(value: String) -> void:
	step = Step.TOLD
	fields = 0
	box.message_box(FMCardBox.message(value),true)


func row_ready() -> bool:
	return box.row>=0 and not box.moving()


func _cue(key: String) -> void:
	if sound:
		sound.cue(key)


func press(button: String) -> void:
	if box.moving():
		return
	match step:
		Step.ASK, Step.AGAIN:
			if box.row<0:
				return
			match button:
				"up", "down":
					var next := int(button=="down")
					if next!=box.row:
						box.row = next
						_cue("move")
				"cross", "square":
					_cue("ok")
					step = Step.CHOSEN if step==Step.ASK else Step.AGREED
					fields = 0
		Step.TOLD:
			if button in ["cross","square"]:
				_cue("flip")
				step = Step.LEAVE
				fields = 0
				box.exit(1)


func _gui_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	accept_event()
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			press("circle")
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var frame := Vector2(320,240)*minf(size.x/320,size.y/240)
			var at: Vector2 = (event.position-(size-frame)/2)/frame*Vector2(320,240)
			if box.row>=0 and Rect2(32,94,256,24).has_point(at):
				box.row = int(at.y>=106)
			if box.row<0 or Rect2(32,94,256,24).has_point(at):
				press("cross")
	elif event is InputEventKey and event.echo:
		return
	elif event.is_action_pressed("ui_cancel") or key==KEY_Z:
		press("circle")
	elif event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X:
		press("square")
	elif event.is_action_pressed("ui_accept") or key in [KEY_X,KEY_SPACE]:
		press("cross")
	elif event.is_action_pressed("ui_up") or key==KEY_W:
		press("up")
	elif event.is_action_pressed("ui_down") or key==KEY_S:
		press("down")
