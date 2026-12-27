class_name FMHeldPad
extends RefCounted

## The direction somebody holds, for pages that decide themselves how fast a
## held direction repeats. Echoes from the system are left out.
const WAYS := {"ui_up":Vector2i.UP,"ui_down":Vector2i.DOWN,"ui_left":Vector2i.LEFT,"ui_right":Vector2i.RIGHT}
var down: Array[Vector2i] = []


## Returns the direction this event presses, or zero.
func feed(event: InputEvent) -> Vector2i:
	for action in WAYS:
		var way: Vector2i = WAYS[action]
		if event.is_action_released(action):
			down.erase(way)
		elif not event.is_echo() and event.is_action_pressed(action) and not way in down:
			down.push_front(way)
			return way
	return Vector2i.ZERO


## The newest direction that is still held, or zero.
func held() -> Vector2i:
	return down[0] if down.size() else Vector2i.ZERO


func drop() -> void:
	down.clear()
