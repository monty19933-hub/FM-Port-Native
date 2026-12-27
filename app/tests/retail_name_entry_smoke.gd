extends SceneTree

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _run() -> void:
	_check(FMRetailNameEntry.large_glyph("A") == Rect2i(0, 104, 16, 16), "large A source moved")
	_check(FMRetailNameEntry.large_glyph("0") == Rect2i(240, 72, 16, 16), "large zero source moved")
	_check(FMRetailNameEntry.large_glyph("z") == Rect2i(160, 152, 16, 16), "large z source moved")
	_check(FMRetailNameEntry.large_glyph("龍").size == Vector2i.ZERO, "unsupported glyph accepted")
	var assets := FMPrivateRetailAssets.new()
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	if cache.is_empty():
		print("FM_RETAIL_NAME_ENTRY_SMOKE_SKIPPED · no private cache supplied")
		quit(0)
		return
	var status := assets.open(cache)
	_check(bool(status.get("name_entry_ready", false)), "strict v2 name assets unavailable")
	var editor := FMRetailNameEntry.new()
	editor.configure(assets)
	root.add_child(editor)
	await process_frame
	_check(editor.content_valid(), "name editor failed to build")
	# Hashes are raw RGBA8 from the original GPU dump's displayed VRAM.
	# Hashes/coordinates are source-clean; the reference pixels stay private.
	_check(_frame_hash(editor) == "b6af9348209fdfdefdbe5cf748bc97a0920aa09f39b447146ae6dd151ed1864f", "name prompt differs from original framebuffer")
	var submitted: Array = []
	editor.name_confirmed.connect(func(value: String) -> void: submitted.append(value))
	editor.activate_selection()
	_check(editor.entered_name().is_empty(), "prompt dismissal entered an unwanted A")
	_check(_frame_hash(editor) == "e547cc2be9daf6540dc58bf297c1e7b60edaa3d44403e39c532a2fc9e864ce92", "blank editor differs from original framebuffer")
	for character in "AAAAA":
		editor.insert_character(character)
	editor.move_selection(Vector2i.RIGHT)
	editor.activate_selection()
	_check(editor.entered_name() == "AAAAAB" and _frame_hash(editor, true) == "52e688535ea6386128fe5aea3b104518818b436241bcf029df44d357aaa0caa5", "selected B with six letters differs from GPU capture")
	editor.move_caret(-1)
	editor.select_end()
	_check(_frame_hash(editor, true) == "233a1449851df1712a68e64d5c73fae6917c20bd736d113f742719b7eab78f57", "END with caret in fifth slot differs from GPU capture")
	editor.move_caret(-5)
	for character in "      ":
		editor.insert_character(character)
	editor.move_caret(-5)
	editor.select_end()
	editor.move_selection(Vector2i.UP)
	editor.move_selection(Vector2i.RIGHT)
	_check(editor.get("_selection") == Vector2i(13, 4), "right arrow could not be selected")
	editor.move_selection(Vector2i.LEFT)
	_check(editor.get("_selection") == Vector2i(12, 4), "Left from right-arrow should select adjacent left-arrow")
	editor.select_end()
	editor.activate_selection()
	_check(submitted.is_empty(), "blank name was submitted")
	for character in "ABCDEF":
		editor.insert_character(character)
	_check(editor.entered_name() == "ABCDEF" and editor.caret_index() == 5, "retail six-slot editor limit diverged")
	editor.insert_character("G")
	_check(editor.entered_name() == "ABCDEG", "last slot should replace, not append")
	editor.move_caret(-1)
	_check(editor.entered_name() == "ABCDEG" and editor.caret_index() == 4, "Circle should move left without deleting")
	editor.insert_character("z")
	_check(editor.entered_name() == "ABCDzG", "caret replacement did not preserve trailing slot")
	editor.insert_character("龍")
	_check(editor.entered_name() == "ABCDzG", "unsupported native glyph changed name")
	for dimensions in [Vector2(320, 240), Vector2(640, 480), Vector2(1440, 900), Vector2(640, 900)]:
		editor.size = dimensions
		var fit: Rect2 = editor.call("_frame_rect")
		_check(absf(fit.size.x / fit.size.y - 4.0 / 3.0) < 0.0001, "name screen stretched")
		_check(Rect2(Vector2.ZERO, dimensions).encloses(fit), "name screen overflowed")
	_check(editor.raw_frame() != null and editor.raw_frame().get_size() == Vector2i(320, 240), "raw screen dimensions changed")
	editor.activate_selection()
	editor.activate_selection()
	_check(submitted == ["ABCDzG"], "END should submit once until canceled/resumed")
	editor.resume_editing()
	editor.move_caret(-5)
	editor.insert_character("Z")
	_check(editor.entered_name() == "ZBCDzG", "overwrite confirmation cancellation prevented further edits")
	editor.queue_free()
	await process_frame
	if failures.is_empty():
		print("FM_RETAIL_NAME_ENTRY_SMOKE_OK · verified v2 assets + six-slot editing + single-submit + aspect-safe frame")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _frame_hash(editor: FMRetailNameEntry, rgb := false) -> String:
	var frame := editor.raw_frame()
	if frame == null:
		return ""
	frame.convert(Image.FORMAT_RGB8 if rgb else Image.FORMAT_RGBA8)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(frame.get_data())
	return context.finish().hex_encode()
