class_name FMCardPreview
extends Control

var card_name := "Asterion Wayfinder"
var card_id := "mod:fmport.studio:asterion-wayfinder"
var attack := 1450
var defense := 1200
var level := 4
var attribute := "STARLIGHT"
var artwork_texture: Texture2D


func set_card(values: Dictionary) -> void:
	card_name = str(values.get("name", card_name))
	card_id = str(values.get("id", card_id))
	attack = int(values.get("attack", attack))
	defense = int(values.get("defense", defense))
	level = int(values.get("level", level))
	attribute = str(values.get("attribute", attribute)).to_upper()
	queue_redraw()


func set_artwork_path(path: String) -> void:
	artwork_texture = null
	if not path.is_empty() and FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image != null and not image.is_empty():
			artwork_texture = ImageTexture.create_from_image(image)
	queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(290, 410)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var frame := Rect2(8, 8, size.x - 16, size.y - 16)
	var outer := FMUITheme.box(Color("#202a3a"), 16, Color("#5d6c83"), 2, 0, 0)
	draw_style_box(outer, frame)
	var inner := Rect2(21, 21, size.x - 42, size.y - 42)
	var body := FMUITheme.box(Color("#182638"), 11, Color("#34475e"), 1, 0, 0)
	draw_style_box(body, inner)

	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(34, 55), card_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 68, 20, Color("#f5f7fb"))
	draw_string(font, Vector2(34, 78), attribute, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FMUITheme.MINT)
	draw_string(font, Vector2(size.x - 112, 78), "LEVEL %d" % level, HORIZONTAL_ALIGNMENT_RIGHT, 78, 11, FMUITheme.GOLD)

	var art_rect := Rect2(34, 95, size.x - 68, 190)
	var art_box := FMUITheme.box(Color("#0c1626"), 8, Color("#34485d"), 1, 0, 0)
	draw_style_box(art_box, art_rect)
	if artwork_texture != null:
		draw_texture_rect(artwork_texture, art_rect.grow(-4), false)
	else:
		var center := art_rect.get_center()
		for ring in range(5, 0, -1):
			var ring_color := Color("#68e0c2") if ring % 2 == 0 else Color("#f3b65b")
			ring_color.a = 0.08 + float(5 - ring) * 0.025
			draw_circle(center, float(ring) * 18.0, ring_color)
		var points := PackedVector2Array([
			center + Vector2(0, -62), center + Vector2(16, -18), center + Vector2(62, 0),
			center + Vector2(16, 18), center + Vector2(0, 62), center + Vector2(-16, 18),
			center + Vector2(-62, 0), center + Vector2(-16, -18)
		])
		draw_colored_polygon(points, Color("#68e0c2"))
		draw_circle(center, 20, Color("#f3b65b"))
		draw_circle(center, 8, Color("#f5f7fb"))

	draw_string(font, Vector2(34, 314), "ORIGINAL WORKSHOP SAMPLE", HORIZONTAL_ALIGNMENT_LEFT, size.x - 68, 10, FMUITheme.MUTED)
	draw_string(font, Vector2(34, 342), "ATK  %04d" % attack, HORIZONTAL_ALIGNMENT_LEFT, 100, 17, FMUITheme.INK)
	draw_string(font, Vector2(size.x - 134, 342), "DEF  %04d" % defense, HORIZONTAL_ALIGNMENT_RIGHT, 100, 17, FMUITheme.INK)
	draw_line(Vector2(34, 355), Vector2(size.x - 34, 355), Color("#34475e"), 1.0)
	draw_string(font, Vector2(34, 377), card_id, HORIZONTAL_ALIGNMENT_LEFT, size.x - 68, 10, FMUITheme.MUTED)
