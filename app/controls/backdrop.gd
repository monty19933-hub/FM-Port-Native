class_name FMBackdrop
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#080d18"))
	var glow_a := Color("#163449")
	glow_a.a = 0.32
	var glow_b := Color("#342839")
	glow_b.a = 0.22
	draw_circle(Vector2(size.x * 0.82, size.y * 0.12), 360.0, glow_a)
	draw_circle(Vector2(size.x * 0.14, size.y * 0.92), 300.0, glow_b)
	var grid := Color("#263146")
	grid.a = 0.16
	for x in range(0, int(size.x) + 1, 48):
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 1.0)
	for y in range(0, int(size.y) + 1, 48):
		draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

