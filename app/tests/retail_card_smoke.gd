extends SceneTree

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _run() -> void:
	# Exercise uniform illustration fitting at representative thumbnail/full
	# slots, including a smaller-than-native host; artwork must never stretch.
	for dimensions: Vector2 in [Vector2(40, 32), Vector2(102, 96)]:
		for bounds: Rect2 in [Rect2(2, 3, 90, 78), Rect2(20, 70, 242, 178), Rect2(1, 1, 19, 13)]:
			var fitted := FMRetailCardView.fitted_artwork_rect(bounds, dimensions)
			_check(absf(fitted.size.x / fitted.size.y - dimensions.x / dimensions.y) < 0.00001, "illustration aspect ratio changed")
			_check(bounds.grow(1.0).encloses(fitted), "illustration escaped its slot")
	_check(FMRetailBitmapFont.fit_line("ABCDEFGHIJK", 64) == "ABCDE...", "bitmap clipping is not cell-aligned")
	_check(FMRetailBitmapFont.glyph_source("A") == Rect2(0, 24, 8, 12), "traced A glyph moved")
	_check(FMRetailBitmapFont.glyph_source("?") == Rect2(112, 12, 8, 12), "traced fallback glyph moved")
	var normalized_pixels := Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, PackedByteArray([25, 230, 255, 0]))
	var displayed_pixels := FMRetailCardView.psx_display_image(normalized_pixels)
	_check(displayed_pixels.get_data() == PackedByteArray([24, 231, 255, 0]), "PS1 five-bit display expansion or alpha changed")
	_check(normalized_pixels.get_data() == PackedByteArray([25, 230, 255, 0]), "PS1 display conversion mutated the cached source image")

	var card_view := FMRetailCardView.new()
	card_view.configure({"name": "Input test", "guardian_star_1": {"name": "Sun"}}, "", FMRetailCardView.DisplayMode.HAND, 3)
	root.add_child(card_view)
	await process_frame
	_check(str(card_view.call("_guardian_name")) == "Sun", "catalog guardian metadata was not normalized")
	var activations := []
	card_view.card_selected.connect(func(index: int) -> void: activations.append(index))
	var controller_accept := InputEventAction.new()
	controller_accept.action = "ui_accept"
	controller_accept.pressed = true
	card_view.call("_gui_input", controller_accept)
	_check(activations == [3], "controller confirmation did not select the hand card once")
	var repeated_key := InputEventKey.new()
	repeated_key.pressed = true
	repeated_key.echo = true
	repeated_key.keycode = KEY_ENTER
	card_view.call("_gui_input", repeated_key)
	_check(activations == [3], "key repeat caused an extra card selection")
	card_view.configure({"name": "Field test", "guardian_primary": "moon"}, "", FMRetailCardView.DisplayMode.FIELD)
	card_view.call("_gui_input", controller_accept)
	_check(activations == [3], "a field card accepted hand-card input")
	_check(str(card_view.call("_guardian_name")) == "moon", "bridge guardian metadata was not normalized")

	var cache_root := OS.get_environment("FM_IMPORT_CACHE")
	if not cache_root.is_empty():
		var service := FMPrivateRetailAssets.new()
		_check(bool(service.open(cache_root).get("ok", false)), "private retail UI assets failed validation")
		var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(cache_root.path_join("catalog/cards.json")))
		_check(typeof(catalog) == TYPE_DICTIONARY, "retail catalog is unreadable")
		if typeof(catalog) == TYPE_DICTIONARY:
			var cards: Array = catalog.get("cards", [])
			_check(cards.size() == 722, "exact catalog is incomplete")
			for value: Dictionary in cards:
				card_view.configure(value, cache_root, FMRetailCardView.DisplayMode.FULL, -1, service)
				_check(card_view.artwork != null and card_view.artwork.get_size() == Vector2(102, 96), "full illustration dimensions changed for " + str(value.get("id", "")))
				_check(card_view.source_status() == "disc-printed-duel-face" and card_view.printed_face.get_size()==Vector2(140,196), "printed retail face was unavailable")
				var line_count := str(value.get("description", "")).split("\n").size()
				_check(float(card_view.call("_description_height")) - 14 >= line_count * 12, "retail description was clipped for " + str(value.get("id", "")))
				for character in str(value.get("name", "")) + str(value.get("description", "")):
					if character not in [" ", "\n", "\r"]:
						_check(FMRetailBitmapFont.glyph_source(character).size != Vector2.ZERO, "unmapped retail glyph " + character)
	card_view.queue_free()
	await process_frame
	if failures.is_empty():
		print("FM_RETAIL_CARD_SMOKE_OK · source aspect + bitmap text + controller input + complete descriptions")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
