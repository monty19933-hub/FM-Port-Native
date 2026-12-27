class_name FMTwoPads
extends RefCounted

## Both PlayStation controllers for the two-player modes. The first
## controller belongs to player 1 and the second one to player 2. Both
## players can also share one keyboard.
const KEYS := {
	KEY_UP:[0,"up"], KEY_DOWN:[0,"down"], KEY_LEFT:[0,"left"], KEY_RIGHT:[0,"right"],
	KEY_X:[0,"cross"], KEY_ENTER:[0,"cross"], KEY_KP_ENTER:[0,"cross"],
	KEY_Z:[0,"circle"], KEY_ESCAPE:[0,"circle"], KEY_BACKSPACE:[0,"circle"],
	KEY_S:[0,"triangle"], KEY_A:[0,"square"],
	KEY_Q:[0,"l1"], KEY_W:[0,"r1"], KEY_PAGEUP:[0,"l1"], KEY_PAGEDOWN:[0,"r1"],
	KEY_1:[0,"l2"], KEY_2:[0,"r2"], KEY_HOME:[0,"l2"], KEY_END:[0,"r2"],
	KEY_E:[0,"start"], KEY_SPACE:[0,"start"], KEY_TAB:[0,"select"],
	KEY_I:[1,"up"], KEY_K:[1,"down"], KEY_J:[1,"left"], KEY_L:[1,"right"],
	KEY_H:[1,"cross"], KEY_G:[1,"circle"], KEY_Y:[1,"triangle"], KEY_T:[1,"square"],
	KEY_U:[1,"l1"], KEY_O:[1,"r1"], KEY_7:[1,"l2"], KEY_8:[1,"r2"],
	KEY_P:[1,"start"], KEY_BRACKETRIGHT:[1,"select"],
}
const BUTTONS := {
	JOY_BUTTON_DPAD_UP:"up", JOY_BUTTON_DPAD_DOWN:"down", JOY_BUTTON_DPAD_LEFT:"left", JOY_BUTTON_DPAD_RIGHT:"right",
	JOY_BUTTON_A:"cross", JOY_BUTTON_B:"circle", JOY_BUTTON_X:"square", JOY_BUTTON_Y:"triangle",
	JOY_BUTTON_LEFT_SHOULDER:"l1", JOY_BUTTON_RIGHT_SHOULDER:"r1",
	JOY_BUTTON_START:"start", JOY_BUTTON_BACK:"select",
}
const HELP := "Player 1: arrow keys, X, Z, S, A, Q/W, 1/2, Space, Tab.\nPlayer 2: I J K L, H, G, Y, T, U/O, 7/8, P, ]. Tab or ] leaves a duel.\nOr use two controllers."

## Buttons each player holds right now.
var held: Array[Dictionary] = [{},{}]
var _sticks := {}
## Lets a test name the player for a controller.
static var seats := {}


func seat(device: int) -> int:
	if seats.has(device):
		return seats[device]
	var order := Input.get_connected_joypads()
	order.sort()
	return clampi(order.find(device),0,1)


## Returns [player, button, pressed] for each change.
func feed(event: InputEvent) -> Array:
	var changes := []
	if event is InputEventKey:
		if event.is_echo():
			return []
		var key: int = event.keycode if event.keycode else event.physical_keycode
		if KEYS.has(key):
			changes.append([KEYS[key][0],KEYS[key][1],event.pressed])
	elif event is InputEventJoypadButton:
		if BUTTONS.has(event.button_index):
			changes.append([seat(event.device),BUTTONS[event.button_index],event.pressed])
	elif event is InputEventJoypadMotion:
		var pair := []
		match event.axis:
			JOY_AXIS_LEFT_X: pair = ["left","right"]
			JOY_AXIS_LEFT_Y: pair = ["up","down"]
			JOY_AXIS_TRIGGER_LEFT: pair = ["","l2"]
			JOY_AXIS_TRIGGER_RIGHT: pair = ["","r2"]
		for i in pair.size():
			var id := Vector3i(event.device,event.axis,i)
			var level: float = event.axis_value*(1 if i else -1)
			var down: bool = level>(0.35 if _sticks.get(id,false) else 0.6)
			if pair[i]!="" and down!=_sticks.get(id,false):
				_sticks[id] = down
				changes.append([seat(event.device),pair[i],down])
	for change in changes:
		if change[2]:
			held[change[0]][change[1]] = true
		else:
			held[change[0]].erase(change[1])
	return changes


func release() -> void:
	held = [{},{}]
	_sticks.clear()


static func uses(event: InputEvent) -> bool:
	return event is InputEventKey and KEYS.has(event.keycode) or event is InputEventJoypadButton or event is InputEventJoypadMotion
