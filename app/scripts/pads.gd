extends Node

## Controllers everywhere outside the duel table, TRADE and the memory cards,
## which read theirs through FMTwoPads. Every connected controller works.
##
## Godot binds only the directions of a controller to its interface actions.
## Cross and Circle are added here. The stick becomes a direction button that
## is pressed once, and a held direction repeats like a held arrow key.
const BINDINGS := {
	"ui_accept":JOY_BUTTON_A, "ui_cancel":JOY_BUTTON_B, "ui_close_dialog":JOY_BUTTON_B,
	"ui_page_up":JOY_BUTTON_LEFT_SHOULDER, "ui_page_down":JOY_BUTTON_RIGHT_SHOULDER,
}
const ARROWS := {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}
const STICK := {
	JOY_AXIS_LEFT_X:[JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT],
	JOY_AXIS_LEFT_Y:[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN],
}
const PUSH := 0.6
const LET_GO := 0.35
## The deck list of the original waits 16 fields and then moves every fourth.
const WAIT := 16/60.0
const EVERY := 4/60.0

var _devices := {}
var _pushed := {} # Vector2i(device, direction button) of a stick
var _held := -1
var _left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in BINDINGS:
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = BINDINGS[action]
		if InputMap.has_action(action) and not InputMap.action_has_event(action,event):
			InputMap.action_add_event(action,event)
	for device in Input.get_connected_joypads():
		_devices[device] = true
	Input.joy_connection_changed.connect(func(device: int, connected: bool) -> void:
		if connected:
			_devices[device] = true
		else:
			_devices.erase(device))


# Autoloads come last here: screens that read the stick themselves have
# taken it already. The others only ever see the direction buttons.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_devices[event.device] = true
	elif event is InputEventJoypadMotion:
		_devices[event.device] = true
		get_viewport().set_input_as_handled()
		if STICK.has(event.axis):
			for side in 2:
				var id := Vector2i(event.device,STICK[event.axis][side])
				var level: float = event.axis_value*(1 if side else -1)
				_stick(id,level>(LET_GO if _pushed.has(id) else PUSH))


func _stick(id: Vector2i, down: bool) -> void:
	if down==_pushed.has(id):
		return
	if down:
		_pushed[id] = true
	else:
		_pushed.erase(id)
	var event := InputEventJoypadButton.new()
	event.device = id.x
	event.button_index = id.y as JoyButton
	event.pressed = down
	get_tree().root.push_input.call_deferred(event)


func _process(delta: float) -> void:
	# A duel may have seen the stick return instead of this node.
	for id: Vector2i in _pushed.keys():
		var axis := JOY_AXIS_LEFT_X if id.y in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT] else JOY_AXIS_LEFT_Y
		if absf(Input.get_joy_axis(id.x,axis))<LET_GO:
			_stick(id,false)
	var now := _direction()
	if now!=_held:
		_held = now
		_left = WAIT
	elif now>=0:
		_left -= delta
		if _left<=0:
			_left += maxf(EVERY,delta)
			var event := InputEventKey.new()
			event.keycode = ARROWS[now]
			event.physical_keycode = ARROWS[now]
			event.pressed = true
			event.echo = true
			get_tree().root.push_input(event)


# The one direction that is held, on any controller.
func _direction() -> int:
	var found := -1
	for device: int in _devices:
		for axis: int in STICK:
			var level := Input.get_joy_axis(device,axis as JoyAxis)
			for side in 2:
				if Input.is_joy_button_pressed(device,STICK[axis][side]) or level*(1 if side else -1)>PUSH:
					if found>=0 and found!=STICK[axis][side]:
						return -1
					found = STICK[axis][side]
	return found
