class_name FMRetailBitmapFont
extends RefCounted

## Draws the verified 8x12 glyph cells from the private WA_MRG font page.
## Glyph locations are shared with the traced story-dialogue font. This is
## glyph provenance only; callers still own their screen layout and colors.
const GLYPH_SIZE := Vector2i(8, 12)


static func glyph_source(character: String) -> Rect2:
	if character.is_empty() or character == " ":
		return Rect2()
	var code := character.unicode_at(0)
	var column := -1
	var row := -1
	if code >= 33 and code <= 48:
		column = code - 33
		row = 0
	elif code >= 49 and code <= 63:
		column = code - 49
		row = 1
	elif code >= 65 and code <= 80:
		column = code - 65
		row = 2
	elif code >= 81 and code <= 90:
		column = code - 81
		row = 3
	elif code >= 96 and code <= 111:
		column = code - 96
		row = 4
	elif code >= 112 and code <= 122:
		column = code - 112
		row = 5
	if column < 0:
		return Rect2()
	return Rect2(column * GLYPH_SIZE.x, row * GLYPH_SIZE.y, GLYPH_SIZE.x, GLYPH_SIZE.y)


static func fit_line(value: String, maximum_width: float, pixel_scale: int = 1) -> String:
	var capacity := maxi(0, floori(maximum_width / float(GLYPH_SIZE.x * maxi(1, pixel_scale))))
	if value.length() <= capacity:
		return value
	if capacity <= 3:
		return value.left(capacity)
	return value.left(capacity - 3) + "..."


static func draw_line(target: CanvasItem, texture: Texture2D, value: String, bounds: Rect2, pixel_scale: int = 1, color: Color = Color.WHITE, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if texture == null or bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	var scale_value := maxi(1, pixel_scale)
	var glyph_size := Vector2(GLYPH_SIZE) * scale_value
	if glyph_size.y > bounds.size.y:
		return
	var text := fit_line(value, bounds.size.x, scale_value)
	var width := text.length() * glyph_size.x
	var origin := bounds.position
	if alignment == HORIZONTAL_ALIGNMENT_CENTER:
		origin.x += (bounds.size.x - width) * 0.5
	elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		origin.x += bounds.size.x - width
	origin.y += (bounds.size.y - glyph_size.y) * 0.5
	origin = origin.floor()
	for character in text:
		if character != " ":
			var source := glyph_source(character)
			# Unsupported text must remain visible rather than silently vanish.
			if source.size == Vector2.ZERO:
				source = glyph_source("?")
			target.draw_texture_rect_region(texture, Rect2(origin, glyph_size), source, color)
		origin.x += glyph_size.x
