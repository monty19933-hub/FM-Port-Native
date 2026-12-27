extends SceneTree

## Source-clean real-renderer capture. Requires FM_IMPORT_CACHE and an absolute
## --output-dir outside the project; screenshots contain privately imported art.
## Do not run with --headless: the dummy renderer has no usable framebuffer.

func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	printerr("FM_RETAIL_FRAME_CAPTURE_FAILED: " + message)
	quit(1)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("Use the real renderer, without --headless.")
		return
	var output_dir := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.trim_prefix("--output-dir=").simplify_path()
	var project_dir := ProjectSettings.globalize_path("res://").simplify_path()
	if not output_dir.is_absolute_path() or output_dir == project_dir or output_dir.begins_with(project_dir + "/"):
		_fail("--output-dir must be an absolute private directory outside the source project.")
		return
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Cannot create private output directory.")
		return
	var cache_root := OS.get_environment("FM_IMPORT_CACHE")
	if cache_root.is_empty():
		_fail("Set FM_IMPORT_CACHE to the verified private retail cache.")
		return
	var assets := FMPrivateRetailAssets.new()
	var opened := assets.open(cache_root)
	if not bool(opened.get("ok", false)):
		_fail("Retail cache rejected: " + str(opened))
		return
	var title := FMRetailTitleScreen.new()
	title.configure(assets)
	root.add_child(title)
	title.size = Vector2(320, 240)
	# Phase-match the original comparison frame, not an arbitrary wall-clock
	# instant. Animation itself is tested against the 359-frame GP0 trace.
	title.set_process(false)
	var menu := FMRetailMainMenu.new()
	menu.configure(assets)
	root.add_child(menu)
	menu.size = Vector2(320, 240)
	if not title.content_valid() or not menu.content_valid():
		_fail("Title or main menu is missing required private assets.")
		return
	var frames: Array[Dictionary] = []
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var title_viewport := title.find_child("RetailTitleViewport", true, false) as SubViewport
	frames.append(_save_frame(title_viewport, output_dir, "title-shade-128"))
	var menu_viewport := menu.find_child("RetailMainMenuRawViewport", true, false) as SubViewport
	for index in menu.ORDERED_ACTION_IDS.size():
		if index > 0:
			menu.move_selection(1)
		await process_frame
		await RenderingServer.frame_post_draw
		frames.append(_save_frame(menu_viewport, output_dir, "menu-" + str(menu.ORDERED_ACTION_IDS[index])))
	var editor := FMRetailNameEntry.new()
	editor.configure(assets)
	root.add_child(editor)
	await process_frame
	if not editor.content_valid():
		_fail("Name-entry frame capture requires the v2 private cache.")
		return
	frames.append(_save_image(editor.raw_frame(), output_dir, "name-prompt"))
	editor.dismiss_prompt()
	frames.append(_save_image(editor.raw_frame(), output_dir, "name-empty"))
	for character in "AAAAA":
		editor.insert_character(character)
	editor.move_selection(Vector2i.RIGHT)
	editor.activate_selection()
	frames.append(_save_image(editor.raw_frame(), output_dir, "name-full"))
	editor.move_caret(-1)
	editor.select_end()
	frames.append(_save_image(editor.raw_frame(), output_dir, "name-end"))
	for frame in frames:
		if not bool(frame.get("ok", false)):
			_fail("Framebuffer readback or PNG write failed: " + str(frame))
			return
	var report := {
		"schema": "fm-private-retail-frame-capture-v1",
		"renderer": RenderingServer.get_current_rendering_method(),
		"display_server": DisplayServer.get_name(),
		"godot": Engine.get_version_info().get("string", "unknown"),
		"raw_dimensions": [320, 240],
		"title_prompt_shade": 128,
		"comparison_boundary": "Settled raw framebuffers only; no transition or gameplay parity claim.",
		"frames": frames,
	}
	var report_file := FileAccess.open(output_dir.path_join("capture-report.json"), FileAccess.WRITE)
	if report_file == null:
		_fail("Cannot write capture report.")
		return
	report_file.store_string(JSON.stringify(report, "\t") + "\n")
	report_file.close()
	print("FM_RETAIL_FRAME_CAPTURE_OK: six raw viewports and four name-entry rasters at " + output_dir)
	quit(0)


func _save_frame(viewport: SubViewport, output_dir: String, frame_id: String) -> Dictionary:
	if viewport == null:
		return {"ok": false, "id": frame_id, "error": "Missing raw viewport."}
	return _save_image(viewport.get_texture().get_image(), output_dir, frame_id)


func _save_image(image: Image, output_dir: String, frame_id: String) -> Dictionary:
	if image == null or image.get_size() != Vector2i(320, 240):
		return {"ok": false, "id": frame_id, "error": "Wrong framebuffer size."}
	var filename := frame_id + ".png"
	if image.save_png(output_dir.path_join(filename)) != OK:
		return {"ok": false, "id": frame_id, "error": "PNG write failed."}
	image.convert(Image.FORMAT_RGB8)
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(image.get_data())
	return {"ok": true, "id": frame_id, "file": filename, "pixel_rgb_sha256": hashing.finish().hex_encode()}
