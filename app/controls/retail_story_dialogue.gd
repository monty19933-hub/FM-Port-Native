class_name FMRetailStoryDialogue
extends Control

## Exact static story-dialogue overlay traced from the supported SLUS_014.11
## retail GPU command stream. Only the caller-provided text is variable.
const LOGICAL_SIZE := Vector2(320, 240)
const TRACE_LAYOUT_ID := "slus-01411-story-dialogue-gpu-v1"

const FRAME_PALETTE_0 := [
	[Rect2(0, 154, 16, 88), Rect2(0, 0, 16, 88)],
	[Rect2(304, 154, 16, 88), Rect2(16, 0, 16, 88)],
	[Rect2(16, 154, 96, 24), Rect2(32, 0, 96, 24)],
	[Rect2(112, 154, 96, 24), Rect2(32, 24, 96, 24)],
	[Rect2(208, 154, 96, 24), Rect2(32, 48, 96, 24)],
	[Rect2(16, 226, 96, 16), Rect2(32, 72, 96, 16)],
	[Rect2(112, 226, 128, 16), Rect2(0, 88, 128, 16)],
	[Rect2(240, 226, 64, 16), Rect2(0, 104, 64, 16)],
]
const FRAME_PALETTE_1 := [
	[Rect2(8, 169, 128, 64), Rect2(128, 0, 128, 64)],
	[Rect2(136, 169, 128, 64), Rect2(128, 64, 128, 64)],
	[Rect2(264, 169, 48, 64), Rect2(0, 128, 48, 64)],
]
const TEXT_ORIGIN := Vector2(16, 174)
const GLYPH_SIZE := Vector2(8, 12)
const PROMPT_DESTINATION := Rect2(288, 208, 16, 16)
const PROMPT_SOURCE := Rect2(16, 48, 16, 16)

var _assets: FMPrivateRetailAssets
var _lines: PackedStringArray = ["RETAIL UI TRACE VERIFIED", "DISC-DERIVED FRAME + FONT"]
var _show_prompt := true


func configure(asset_service: FMPrivateRetailAssets, lines: PackedStringArray, show_prompt: bool = true) -> void:
	_assets = asset_service
	_lines = lines.duplicate()
	_show_prompt = show_prompt
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, LOGICAL_SIZE.x), maxf(custom_minimum_size.y, LOGICAL_SIZE.y))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, LOGICAL_SIZE.x), maxf(custom_minimum_size.y, LOGICAL_SIZE.y))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	if _assets == null or not _assets.ready():
		return
	var panel_0 := _assets.texture("story-panel-page-palette-0")
	var panel_1 := _assets.texture("story-panel-page-palette-1")
	var font := _assets.texture("retail-font-page")
	var icons := _assets.texture("general-ui-icon-page")
	if panel_0 == null or panel_1 == null or font == null or icons == null:
		return
	var scale_value := Vector2(size.x / LOGICAL_SIZE.x, size.y / LOGICAL_SIZE.y)
	draw_set_transform(Vector2.ZERO, 0.0, scale_value)
	for pair in FRAME_PALETTE_0:
		draw_texture_rect_region(panel_0, pair[0], pair[1])
	for pair in FRAME_PALETTE_1:
		draw_texture_rect_region(panel_1, pair[0], pair[1])
	for line_index in mini(_lines.size(), 3):
		_draw_bitmap_line(font, _lines[line_index], TEXT_ORIGIN + Vector2(0, line_index * GLYPH_SIZE.y))
	if _show_prompt:
		draw_texture_rect_region(icons, PROMPT_DESTINATION, PROMPT_SOURCE)


func _draw_bitmap_line(font: Texture2D, value: String, origin: Vector2) -> void:
	var x := origin.x
	for character in value:
		if x + GLYPH_SIZE.x > 304.0:
			break
		var source := _glyph_source(character)
		if source.size != Vector2.ZERO:
			draw_texture_rect_region(font, Rect2(Vector2(x, origin.y), GLYPH_SIZE), source)
		x += GLYPH_SIZE.x


func _glyph_source(character: String) -> Rect2:
	if character == " ":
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
	if column < 0 or row < 0:
		return Rect2()
	return Rect2(column * GLYPH_SIZE.x, row * GLYPH_SIZE.y, GLYPH_SIZE.x, GLYPH_SIZE.y)
