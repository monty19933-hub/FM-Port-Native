class_name FMCardLoader
extends Control

## Main menu, before 2P DUEL and TRADE: asks both players to insert their
## memory cards, then loads one save after the other. The port reads files
## at once, so each message only stays long enough to read it. Only the first
## player's buttons count here.
## Both saves are read and the box is gone.
signal loaded(saves: Array)
signal cancelled
## The box said why this slot could not be used and was dismissed.
signal failed(slot: int)
const MESSAGE := 40
enum Step { ASK, ACCESS, LOADING, REFUSED, LEAVE, LOADED, OVER }

var box := FMCardBox.new()
var pads := FMTwoPads.new()
var sound: FMDiscAudio
var step := Step.ASK
var slot := 1
var saves := []
## Called with 1 or 2. Returns {ok, state} or {ok:false, message}.
var read: Callable
## Called with both saves. Returns the lines of an error, or nothing.
var check: Callable
var after := ""
var clock := 0.0
var fields := 0


func configure(cache: String, reader: Callable, checker: Callable) -> bool:
	name = "MemoryCardLoader"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	read = reader
	check = checker
	if not box.open(cache):
		return false
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	aspect.add_child(box)
	box.enter(FMCardBox.BEGIN,false,1)
	return true


func _process(delta: float) -> void:
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	while clock>=1:
		clock -= 1
		advance()


func advance() -> void:
	box.tick()
	fields += 1
	if box.moving():
		fields = 0
		return
	match step:
		Step.ACCESS:
			if box.move==FMCardBox.Move.GONE:
				box.enter([],false,slot)
				fields = 0
			elif box.lines.is_empty():
				if fields>=3:
					box.say(FMCardBox.ACCESS)
					fields = 0
			elif fields>=MESSAGE:
				step = Step.LOADING
				box.say(FMCardBox.loading(slot))
				fields = 0
		Step.LOADING:
			if fields<MESSAGE:
				return
			var answer: Dictionary = read.call(slot)
			if not answer.get("ok",false):
				_refuse(FMCardBox.message(str(answer.get("message","NO DATA!"))))
				return
			saves.append(answer.state)
			if slot==1:
				box.say(FMCardBox.message("LOAD COMPLETE!"))
				slot = 2
				step = Step.ACCESS
				box.exit()
				return
			var problem: Array = check.call(saves)
			if not problem.is_empty():
				slot = 0
				_refuse(problem)
				return
			box.say(FMCardBox.message("LOAD COMPLETE!"))
			_leave("loaded",0)
		Step.LOADED:
			step = Step.OVER
			loaded.emit(saves)
		Step.LEAVE:
			if after=="loaded":
				step = Step.LOADED
				return
			step = Step.OVER
			match after:
				"cancelled": cancelled.emit()
				"failed": failed.emit(slot)


func _refuse(text: Array) -> void:
	step = Step.REFUSED
	if sound: sound.cue("error")
	box.say(text,true)


func _leave(next: String, pause := 1) -> void:
	after = next
	step = Step.LEAVE
	box.exit(pause)


func press(button: String) -> void:
	if box.moving():
		return
	match step:
		Step.ASK:
			if button=="cross":
				if sound: sound.cue("ok")
				step = Step.ACCESS
				box.exit(1)
			elif button=="circle":
				if sound: sound.cue("cancel")
				_leave("cancelled")
		Step.REFUSED:
			if button in ["cross","square"]:
				if sound: sound.cue("flip")
				_leave("failed")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if FMTwoPads.uses(event):
		get_viewport().set_input_as_handled()
	for change in pads.feed(event):
		if change[2] and change[0]==0:
			press(change[1])


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		if event.button_index==MOUSE_BUTTON_RIGHT:
			press("circle")
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var pos: Vector2 = (event.position-(size-_frame())/2)/_frame()*Vector2(320,240)
			press("circle" if step==Step.ASK and pos.y>=108 and pos.x>=176 else "cross")


func _frame() -> Vector2:
	return Vector2(320,240)*minf(size.x/320,size.y/240)
