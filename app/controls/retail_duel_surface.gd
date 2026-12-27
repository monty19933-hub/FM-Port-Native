class_name FMRetailDuelSurface
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, Color("#020203"))
	if size.x <= 0.0 or size.y <= 0.0:
		return

	# The current private cache does not yet contain the retail board atlas. This
	# deterministic native geometry follows the observed black/gold composition
	# without baking any retail screenshot or extracted texture into the app.
	var far_left := Vector2(size.x * 0.27, size.y * 0.18)
	var far_right := Vector2(size.x * 0.73, size.y * 0.18)
	var near_right := Vector2(size.x * 0.94, size.y * 0.68)
	var near_left := Vector2(size.x * 0.06, size.y * 0.68)
	var field := PackedVector2Array([far_left, far_right, near_right, near_left])
	draw_colored_polygon(field, Color("#8f671f"))

	var inner := PackedVector2Array([
		Vector2(size.x * 0.285, size.y * 0.195),
		Vector2(size.x * 0.715, size.y * 0.195),
		Vector2(size.x * 0.905, size.y * 0.655),
		Vector2(size.x * 0.095, size.y * 0.655)
	])
	draw_colored_polygon(inner, Color("#c79a3b"))

	var warm := Color("#6a4515")
	var bright := Color("#e1bc62")
	for row in 7:
		var t := float(row) / 6.0
		var curved := t * t
		var left := far_left.lerp(near_left, curved)
		var right := far_right.lerp(near_right, curved)
		draw_line(left, right, warm, 2.0)
		if row < 6:
			var stripe_t := clampf(curved + 0.018, 0.0, 1.0)
			draw_line(far_left.lerp(near_left, stripe_t), far_right.lerp(near_right, stripe_t), bright.darkened(0.2), 1.0)
	for column in 6:
		var t := float(column) / 5.0
		draw_line(far_left.lerp(far_right, t), near_left.lerp(near_right, t), warm, 2.0)

	# Small geometric motifs keep the surface readable at native resolution and
	# echo the retail field's carved layout without claiming decoded glyphs.
	var motif := Color("#6d4c1d9a")
	for row in 3:
		for column in 5:
			var center := Vector2(size.x * (0.30 + 0.10 * column), size.y * (0.25 + 0.105 * row))
			var radius := size.y * (0.012 + 0.004 * row)
			var diamond := PackedVector2Array([
				center + Vector2(0, -radius), center + Vector2(radius, 0),
				center + Vector2(0, radius), center + Vector2(-radius, 0)
			])
			draw_polyline(diamond, motif, 1.0, true)

	var stone_top := size.y * 0.895
	draw_rect(Rect2(0, stone_top, size.x, size.y - stone_top), Color("#302d25"))
	for index in 18:
		var x := float(index) * size.x / 18.0
		var tone := Color("#6b6552") if index % 2 == 0 else Color("#4d493c")
		draw_line(Vector2(x, stone_top), Vector2(x + size.x * 0.035, size.y), tone, 2.0)
	draw_line(Vector2(0, stone_top), Vector2(size.x, stone_top), Color("#a99b6b"), 3.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
