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
	_moving(assets)
	await process_frame
	if failures.is_empty():
		print("FM_RETAIL_NAME_ENTRY_SMOKE_OK · verified v2 assets + six-slot editing + single-submit + aspect-safe frame")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


class Ear extends FMDiscAudio:
	var heard: Array = []
	func cue(key: String) -> void:
		heard.append(CUES[key])


## The page as a player uses it, one field after the other. The buttons, the
## sounds and the pictures were compared with recordings of the original.
func _moving(assets: FMPrivateRetailAssets) -> void:
	var page := FMRetailNameEntry.new()
	page.configure(assets)
	root.add_child(page)
	page.set_process(false)
	var ear := Ear.new()
	page.sound = ear
	var names: Array = []
	page.name_confirmed.connect(func(value: String) -> void: names.append(value))
	seed(60)
	var film := HashingContext.new()
	film.start(HashingContext.HASH_SHA256)
	var run := func(fields: int, watch := false) -> void:
		for field in fields:
			page.advance()
			if watch:
				page._redraw_frame()
				var picture := page.raw_frame()
				picture.convert(Image.FORMAT_RGBA8)
				film.update(picture.get_data())
	page.arrive()
	run.call(48)
	_check(page._box==page.Box.CLOSED, "the box is there before the page")
	run.call(14)
	_check(page._box==page.Box.OPEN and not page.moving(), "the box does not rise")
	page.press("start")
	_check(page._prompt and page._box==page.Box.OPEN, "START closes the box")
	page.press("confirm")
	run.call(14)
	_check(not page._prompt and ear.heard==[11], "the box does not close")
	# The page wraps around, and END and the arrows remember the row.
	for walk in [["u",Vector2i(0,8)],["d",Vector2i(0,0)],["l",Vector2i(13,4)],["l",Vector2i(12,4)],["l",Vector2i(10,0)],["r",Vector2i(12,4)],["r",Vector2i(13,4)],["r",Vector2i(0,0)],
			["d",Vector2i(0,1)],["l",Vector2i(13,4)],["d",Vector2i(12,6)],["r",Vector2i(0,6)],["l",Vector2i(12,6)],["u",Vector2i(12,4)],["l",Vector2i(10,4)],["r",Vector2i(12,4)],["u",Vector2i(12,6)],["l",Vector2i(10,6)],
			["d",Vector2i(10,7)],["r",Vector2i(12,6)],["r",Vector2i(0,7)],["d",Vector2i(0,8)],["d",Vector2i(0,0)]]:
		page.walk({"u":Vector2i.UP,"d":Vector2i.DOWN,"l":Vector2i.LEFT,"r":Vector2i.RIGHT}[walk[0]])
		run.call(7)
		_check(page.moving(), "a step is too short")
		run.call(1)
		_check(page._selection==walk[1] and not page.moving(), "%s leads to %s"%[walk[0],page._selection])
	_check(ear.heard.slice(1)==Array(range(23)).map(func(_i): return 47), "the steps sound wrong")
	ear.heard.clear()
	# A letter flies for eight fields, then the mark moves on.
	page.press("confirm")
	run.call(7)
	_check(page.entered_name().is_empty(), "a letter lands too early")
	run.call(1)
	_check(page.entered_name()=="A" and page.caret_index()==1 and ear.heard==[41,12], "the letter does not land")
	run.call(20,true)
	page.press("cancel")
	run.call(10)
	page.walk(Vector2i.RIGHT)
	run.call(10,true)
	page.press("confirm")
	run.call(9)
	_check(page.entered_name()=="B" and page._pieces.size()==16, "the old letter does not break")
	run.call(34,true)
	_check(page._pieces.is_empty(), "pieces stay in the picture")
	ear.heard.clear()
	page.press("cancel")
	run.call(8)
	page.press("cancel")
	_check(ear.heard==[12,9], "the mark leaves the first letter")
	page.press("start")
	run.call(8)
	ear.heard.clear()
	# END asks. NO comes back, YES gives the name once.
	page.press("confirm")
	run.call(28,true)
	_check(page._asking and page._box==page.Box.OPEN and ear.heard==[48], "END does not ask")
	page.press("cancel")
	page.walk(Vector2i.DOWN)
	page.press("confirm")
	run.call(20,true)
	_check(names.is_empty() and page._box==page.Box.CLOSED and not page._asking and ear.heard==[48,6,7], "NO does not come back")
	page.press("confirm")
	run.call(28)
	page.press("confirm")
	run.call(80,true)
	_check(names==["B"], "YES gives %s"%[names])
	var sum := film.finish().hex_encode()
	_check(sum=="270092b7bd3c37f7bbc3290d234184c1ddb347d5653c7f795ec25cb957be4c2a", "moving pictures changed: "+sum)
	ear.free()
	page.queue_free()


func _frame_hash(editor: FMRetailNameEntry, rgb := false) -> String:
	var frame := editor.raw_frame()
	if frame == null:
		return ""
	frame.convert(Image.FORMAT_RGB8 if rgb else Image.FORMAT_RGBA8)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(frame.get_data())
	return context.finish().hex_encode()
