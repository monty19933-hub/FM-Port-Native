class_name FMRetailCardView
extends Control

signal card_selected(index: int)
signal command_requested

enum DisplayMode {
	HAND,
	FIELD,
	FULL,
}

static var _texture_cache: Dictionary = {}
static var _ui_services: Dictionary = {}
static var _font_display_cache: Dictionary = {}

var card: Dictionary = {}
var cache_root := ""
var display_mode := DisplayMode.HAND
var source_index := -1
var selected := false
var artwork: Texture2D
var _retail_font: Texture2D
var _service: FMPrivateRetailAssets


var printed_face: Texture2D
var _face_list: FMHdList
var _face_region := Rect2()
var _face_view: FMHdView


func configure(values: Dictionary, private_cache_root: String, mode: int, index: int = -1, asset_service: FMPrivateRetailAssets = null) -> void:
	printed_face = null
	_face_list = null
	card = values.duplicate(true)
	cache_root = private_cache_root
	_service = asset_service
	display_mode = mode
	source_index = index
	selected = false
	artwork = _load_artwork()
	_load_retail_font(asset_service)
	if not is_in_group("fm_card_display"):
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match display_mode:
		DisplayMode.HAND:
			custom_minimum_size = Vector2(122, 150)
		DisplayMode.FIELD:
			custom_minimum_size = Vector2(88, 96)
			if card.get("hidden",false):
				var renderer := FMDuelRaster.new()
				if renderer.open(cache_root):
					renderer.clear()
					renderer._small({},0,0,128,true)
					var back := renderer.image()
					printed_face = ImageTexture.create_from_image(back.get_region(Rect2i(0,0,52,60)))
					_remember_face(back,Rect2(0,0,52,60))
		DisplayMode.FULL:
			custom_minimum_size = Vector2(292, 410 + _description_height() - 70)
			if int(card.get("retail_id",0)) in range(1,723):
				var renderer := FMDuelRaster.new()
				if renderer.open(cache_root):
					var front := renderer.face(card)
					printed_face = ImageTexture.create_from_image(front)
					_remember_face(front,Rect2(2,24,140,196))
					custom_minimum_size = Vector2(280,392)
	focus_mode = Control.FOCUS_ALL if display_mode == DisplayMode.HAND and not card.is_empty() else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if focus_mode == Control.FOCUS_ALL else Control.CURSOR_ARROW
	tooltip_text = str(card.get("name", card.get("id", "")))
	_show_face()
	queue_redraw()


func _remember_face(picture: Image, region: Rect2) -> void:
	if picture.has_meta("hd"):
		_face_list = picture.get_meta("hd")
		_face_region = region


## The remastered print covers the original one in the same place.
func _show_face() -> void:
	if _face_view and (not _face_list or not FMHdScreens.active()):
		_face_view.clear()
	if not _face_list or not FMHdScreens.active() or not is_inside_tree():
		return
	if not _face_view:
		_face_view = FMHdView.new()
		add_child(_face_view)
	var bounds := Rect2(2,2,size.x-4,size.y-4) if display_mode==DisplayMode.FIELD else Rect2(Vector2.ZERO,size)
	_face_view.region = _face_region
	_face_view.place = fitted_artwork_rect(bounds,_face_region.size)
	_face_view.present(_face_list)


func refresh_graphics() -> void:
	configure(card,cache_root,display_mode,source_index,_service)


func source_status() -> String:
	if printed_face:
		return "disc-printed-duel-face"
	return "disc-art-and-bitmap-font-provisional-card-layout" if _retail_font != null else "disc-art-provisional-card-layout"


func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if display_mode == DisplayMode.HAND and not card.is_empty() else Control.MOUSE_FILTER_IGNORE
	_show_face()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if card.is_empty() or display_mode != DisplayMode.HAND:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		grab_focus()
		card_selected.emit(source_index)
		accept_event()
	elif not (event is InputEventKey and event.echo) and (event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_X])):
		card_selected.emit(source_index)
		command_requested.emit()
		accept_event()


func _draw() -> void:
	match display_mode:
		DisplayMode.FULL:
			_draw_full_card()
		DisplayMode.FIELD:
			_draw_field_card()
		_:
			_draw_hand_card()


func _draw_hand_card() -> void:
	# Keep the card footprint fixed when selection moves. Only the cursor is
	# selected; resizing the artwork used to visibly distort each hand change.
	var pointer_width := 12.0
	var frame := Rect2(pointer_width, 3, size.x - pointer_width - 3, size.y - 6)
	if selected:
		var pointer_y := frame.position.y + frame.size.y * 0.53
		var pointer := PackedVector2Array([
			Vector2(0, pointer_y - 8), Vector2(pointer_width, pointer_y), Vector2(0, pointer_y + 8)
		])
		draw_colored_polygon(pointer, Color("#e22720"))
	if card.is_empty():
		_draw_empty_slot(frame)
		return
	var frame_color := _frame_color()
	draw_rect(frame, Color("#13110e"))
	draw_rect(frame.grow(-2), frame_color)
	draw_rect(frame.grow(-6), Color("#17120c"))
	var art_rect := Rect2(frame.position + Vector2(8, 8), Vector2(frame.size.x - 16, frame.size.y * 0.57))
	_draw_art(art_rect)
	var kind := _kind()
	if kind == "monster":
		var stats_y := frame.position.y + frame.size.y * 0.69
		_draw_stat_icon(Vector2(frame.position.x + 12, stats_y + 1), true)
		_draw_shadow_text(str(int(card.get("attack", 0))), Rect2(frame.position.x + 27, stats_y - 5, frame.size.x - 32, 18), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		_draw_stat_icon(Vector2(frame.position.x + 12, stats_y + 22), false)
		_draw_shadow_text(str(int(card.get("defense", 0))), Rect2(frame.position.x + 27, stats_y + 16, frame.size.x - 32, 18), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_draw_shadow_text(kind.to_upper(), Rect2(frame.position.x + 6, frame.position.y + frame.size.y * 0.72, frame.size.x - 12, 24), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var guardian := _guardian_name().to_upper()
	_draw_shadow_text(guardian, Rect2(frame.position.x + 5, frame.end.y - 20, frame.size.x - 10, 16), 9, Color("#ded7ae"), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_field_card() -> void:
	var frame := Rect2(2, 2, size.x - 4, size.y - 4)
	if card.get("hidden",false):
		if printed_face:
			draw_texture_rect(printed_face,fitted_artwork_rect(frame,printed_face.get_size()),false)
		else:
			draw_rect(frame,Color("#14110c"))
		return
	if card.is_empty():
		_draw_empty_slot(frame)
		return
	draw_rect(frame, Color("#14110c"))
	draw_rect(frame.grow(-2), _frame_color())
	var art_rect := Rect2(frame.position + Vector2(5, 5), Vector2(frame.size.x - 10, frame.size.y * 0.60))
	_draw_art(art_rect)
	if _kind() == "monster":
		_draw_shadow_text("%d/%d" % [int(card.get("attack", 0)), int(card.get("defense", 0))], Rect2(frame.position.x + 3, frame.end.y - 29, frame.size.x - 6, 12), 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		_draw_shadow_text(_guardian_name().to_upper(), Rect2(frame.position.x + 3, frame.end.y - 15, frame.size.x - 6, 12), 7, Color("#e6d997"), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_draw_shadow_text(_kind().to_upper(), Rect2(frame.position.x + 3, frame.end.y - 22, frame.size.x - 6, 16), 9, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if bool(card.get("has_attacked", false)):
		draw_rect(frame.grow(-1), Color("#1010107a"))


func _draw_full_card() -> void:
	if printed_face:
		draw_texture_rect(printed_face,fitted_artwork_rect(Rect2(Vector2.ZERO,size),printed_face.get_size()),false)
		return
	var frame := Rect2(5, 5, size.x - 10, size.y - 10)
	if card.is_empty():
		_draw_empty_slot(frame)
		return
	var frame_color := _frame_color()
	draw_rect(Rect2(frame.position + Vector2(4, 5), frame.size), Color("#00000088"))
	draw_rect(frame, Color("#2a2110"))
	draw_rect(frame.grow(-3), frame_color)
	draw_rect(frame.grow(-9), _face_color())

	var title_rect := Rect2(frame.position + Vector2(15, 14), Vector2(frame.size.x - 30, 32))
	draw_rect(title_rect, frame_color.darkened(0.35))
	_draw_shadow_text(_ellipsize(str(card.get("name", "Unknown")), title_rect.size.x - 54, 16), title_rect.grow(-5), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	var attribute := _attribute_name().to_upper()
	_draw_shadow_text(attribute.left(5), Rect2(title_rect.end.x - 48, title_rect.position.y + 5, 43, 20), 9, Color("#fff2a5"), HORIZONTAL_ALIGNMENT_RIGHT)

	var level := int(card.get("level", 0))
	var stars_y := frame.position.y + 56
	for index in mini(level, 12):
		var star_x := frame.end.x - 20 - float(index) * 13.0
		draw_circle(Vector2(star_x, stars_y), 5.0, Color("#d63728"))
		draw_circle(Vector2(star_x, stars_y), 2.0, Color("#ffd65a"))

	var art_rect := Rect2(frame.position + Vector2(20, 70), Vector2(frame.size.x - 40, 178))
	draw_rect(art_rect.grow(3), Color("#19130b"))
	_draw_art(art_rect)

	var type_rect := Rect2(frame.position.x + 17, art_rect.end.y + 9, frame.size.x - 34, 24)
	draw_rect(type_rect, frame_color.darkened(0.42))
	_draw_shadow_text(_type_name(), Rect2(type_rect.position + Vector2(4, 4), Vector2(type_rect.size.x - 52, 16)), 12, Color("#fff3c0"), HORIZONTAL_ALIGNMENT_LEFT)
	var number := "MOD" if str(card.get("id", "")).begins_with("mod:") else "#%03d" % int(card.get("retail_id", 0))
	_draw_shadow_text(number, type_rect.grow(-4), 10, Color("#dfc779"), HORIZONTAL_ALIGNMENT_RIGHT)

	var description_rect := Rect2(frame.position.x + 17, type_rect.end.y + 6, frame.size.x - 34, _description_height())
	draw_rect(description_rect, Color("#17130d"))
	_draw_description(str(card.get("description", "")), description_rect.grow(-7))

	var stats_rect := Rect2(frame.position.x + 17, description_rect.end.y + 7, frame.size.x - 34, 32)
	draw_rect(stats_rect, Color("#17130d"))
	if _kind() == "monster":
		_draw_shadow_text("ATK  %04d" % int(card.get("attack", 0)), Rect2(stats_rect.position.x + 6, stats_rect.position.y + 5, stats_rect.size.x * 0.50, 22), 14, Color("#fff1a6"), HORIZONTAL_ALIGNMENT_LEFT)
		_draw_shadow_text("DEF  %04d" % int(card.get("defense", 0)), Rect2(stats_rect.position.x + stats_rect.size.x * 0.50, stats_rect.position.y + 5, stats_rect.size.x * 0.47, 22), 14, Color("#fff1a6"), HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_draw_shadow_text(_kind().to_upper(), stats_rect.grow(-5), 15, Color("#fff1a6"), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_empty_slot(rect: Rect2) -> void:
	draw_rect(rect, Color("#16130d99"))
	draw_rect(rect.grow(-2), Color("#44391f55"), false, 2.0)
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.16
	var diamond := PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)
	])
	draw_polyline(diamond, Color("#8f7b4380"), 1.0, true)


func _draw_art(rect: Rect2) -> void:
	draw_rect(rect, Color("#070707"))
	if artwork != null:
		# Imported art has two distinct, deliberate pixel aspects: 40x32 for
		# thumbnails and 102x96 for full illustrations. Preserve that aspect even
		# while this screen's overall card layout is still provisional.
		draw_texture_rect(artwork, fitted_artwork_rect(rect.grow(-2), artwork.get_size()), false)
	else:
		var center := rect.get_center()
		for ring in 4:
			draw_circle(center, minf(rect.size.x, rect.size.y) * (0.12 + 0.09 * ring), Color(0.55, 0.42, 0.16, 0.18))


static func fitted_artwork_rect(bounds: Rect2, dimensions: Vector2) -> Rect2:
	if dimensions.x <= 0.0 or dimensions.y <= 0.0 or bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return Rect2()
	var fit_scale := minf(bounds.size.x / dimensions.x, bounds.size.y / dimensions.y)
	var fitted_size := dimensions * fit_scale
	return Rect2((bounds.position + (bounds.size - fitted_size) * 0.5).floor(), fitted_size)


func _draw_stat_icon(position: Vector2, sword: bool) -> void:
	if sword:
		draw_line(position + Vector2(0, 9), position + Vector2(9, 0), Color.WHITE, 2.0)
		draw_line(position + Vector2(1, 5), position + Vector2(5, 9), Color.WHITE, 2.0)
	else:
		var shield := PackedVector2Array([
			position + Vector2(1, 1), position + Vector2(9, 1), position + Vector2(8, 8),
			position + Vector2(5, 11), position + Vector2(2, 8), position + Vector2(1, 1)
		])
		draw_polyline(shield, Color.WHITE, 1.5)


func _draw_description(value: String, rect: Rect2) -> void:
	var lines := value.replace("\r", "").split("\n")
	var y := rect.position.y
	for line_value: String in lines:
		if y + 12 > rect.end.y:
			break
		# The source's line breaks and spaces are part of its text layout.
		_draw_shadow_text(line_value, Rect2(rect.position.x, y, rect.size.x, 12), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		y += 12


func _description_height() -> float:
	var lines := str(card.get("description", "")).replace("\r", "").split("\n")
	return maxf(70.0, lines.size() * 12.0 + 14.0)


func _draw_shadow_text(value: String, rect: Rect2, font_size: int, color: Color, alignment: int) -> void:
	if _retail_font != null:
		FMRetailBitmapFont.draw_line(self, _retail_font, value, rect, maxi(1, font_size / FMRetailBitmapFont.GLYPH_SIZE.y), color, alignment)
		return
	var font := ThemeDB.fallback_font
	var baseline := rect.position.y + (rect.size.y + font_size) * 0.5 - 2.0
	draw_string(font, Vector2(rect.position.x + 2, baseline + 2), value, alignment, rect.size.x, font_size, Color("#000000d9"))
	draw_string(font, Vector2(rect.position.x, baseline), value, alignment, rect.size.x, font_size, color)


func _ellipsize(value: String, maximum_width: float, font_size: int) -> String:
	if _retail_font != null:
		return FMRetailBitmapFont.fit_line(value, maximum_width, maxi(1, font_size / FMRetailBitmapFont.GLYPH_SIZE.y))
	var font := ThemeDB.fallback_font
	if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= maximum_width:
		return value
	var result := value
	while result.length() > 1 and font.get_string_size(result + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > maximum_width:
		result = result.left(result.length() - 1)
	return result + "…"


func _load_retail_font(asset_service: FMPrivateRetailAssets) -> void:
	_retail_font = null
	if asset_service != null:
		_retail_font = _font_display_texture(asset_service.texture("retail-font-page"))
		return
	if cache_root.is_empty():
		return
	# A successful service validates the manifest and every page hash. Share it
	# across hand/field cards rather than decoding nine pages for every slot.
	if not _ui_services.has(cache_root):
		var service := FMPrivateRetailAssets.new()
		if not bool(service.open(cache_root).get("ok", false)):
			return
		_ui_services[cache_root] = service
	var verified: FMPrivateRetailAssets = _ui_services[cache_root]
	_retail_font = _font_display_texture(verified.texture("retail-font-page"))


static func _font_display_texture(source: Texture2D) -> Texture2D:
	if source == null:
		return null
	var key := source.get_instance_id()
	if not _font_display_cache.has(key):
		_font_display_cache[key] = ImageTexture.create_from_image(psx_display_image(source.get_image()))
	return _font_display_cache[key]


static func psx_display_image(source: Image) -> Image:
	# Cache PNGs retain their original deterministic normalized 5-bit decode.
	# The retail framebuffer expands those five bits by replication instead;
	# use that display conversion without modifying private cache bytes.
	var image: Image = source.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	for offset in range(0, pixels.size(), 4):
		for channel in 3:
			var color5 := int(pixels[offset + channel]) >> 3
			pixels[offset + channel] = (color5 << 3) | (color5 >> 2)
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, pixels)


func _load_artwork() -> Texture2D:
	if card.get("_workshop_art") is Texture2D:
		return card["_workshop_art"]
	if card.is_empty() or cache_root.is_empty():
		return null
	var remastered := FMHdScreens.artwork(cache_root,int(card.get("retail_id",0)),display_mode==DisplayMode.FULL)
	if remastered:
		return remastered
	var relative := ""
	if display_mode == DisplayMode.FULL:
		relative = str(card.get("full_art", ""))
	else:
		relative = str(card.get("thumbnail", ""))
	var images: Variant = card.get("images", {})
	if relative.is_empty() and typeof(images) == TYPE_DICTIONARY:
		relative = str(images.get("full" if display_mode == DisplayMode.FULL else "thumbnail", ""))
	if relative.is_empty() or relative.is_absolute_path() or ".." in relative or not relative.begins_with("images/"):
		return null
	var path := cache_root.path_join(relative)
	if _texture_cache.has(path):
		return _texture_cache[path]
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	if image.load(path) != OK or image.is_empty():
		return null
	var texture := ImageTexture.create_from_image(psx_display_image(image))
	_texture_cache[path] = texture
	return texture


func _kind() -> String:
	var direct := str(card.get("kind", "")).to_lower()
	if not direct.is_empty():
		return direct
	var type_name := _type_name().to_lower()
	if type_name == "magic" or type_name == "equip":
		return "magic"
	if type_name == "trap":
		return "trap"
	if type_name == "ritual":
		return "ritual"
	return "monster"


func _type_name() -> String:
	var value: Variant = card.get("type", card.get("retail_type", card.get("monster_type", "Unknown")))
	return str(value.get("name", "Unknown")) if typeof(value) == TYPE_DICTIONARY else str(value).capitalize()


func _attribute_name() -> String:
	var value: Variant = card.get("attribute", "N/A")
	return str(value.get("name", "N/A")) if typeof(value) == TYPE_DICTIONARY else str(value)


func _guardian_name() -> String:
	var value: Variant = card.get("guardian_primary", card.get("guardian", card.get("guardian_star_1", "")))
	return str(value.get("name", "")) if typeof(value) == TYPE_DICTIONARY else str(value)


func _frame_color() -> Color:
	match _kind():
		"magic":
			return Color("#3b8a55")
		"trap":
			return Color("#a23b91")
		"ritual":
			return Color("#3f70ae")
		_:
			return Color("#b5943d")


func _face_color() -> Color:
	return _frame_color().lightened(0.26)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_show_face()
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
