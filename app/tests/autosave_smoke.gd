extends SceneTree

## Finish campaign duels through the real player, then go back to one.
## Uses isolated files only.
var app
var out: String
var slot: String
var failures := 0


func _initialize() -> void:
	out = OS.get_environment("FM_TEST_OUTPUT_DIR")
	if out.is_empty():
		out = OS.get_cache_dir()
	out = out.path_join("autosave-%d"%OS.get_process_id())
	slot = out.path_join("test.fmprofile")
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",slot)
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("AUTOSAVE: "+message)


## Drive one duel to its result with the first legal action each time.
func duel() -> bool:
	for step in 60:
		if app.campaign_state.phase=="duel":
			break
		# Introductions and deck preparation have their own tests.
		app._commit_campaign_choice(app.campaign_state.available_choices[0].id)
	if app.campaign_state.phase!="duel":
		return false
	for step in 400:
		if app.campaign_state.phase!="duel":
			return true
		app.native_table = null
		# A monster may be turned as often as one likes, and nobody attacks in
		# the first turn: turning would go on for ever.
		var useful: Array = app.current_duel.legal_actions.filter(func(a): return not str(a.id).begins_with("position:"))
		app._apply_native_action(useful[0].id)
	return false


func _run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not app._native_ready():
		printerr("AUTOSAVE: native data is not ready")
		quit(1)
		return
	app._start_campaign_values("AUTOSAVE",424242)
	check(app.autosave.entries(slot).is_empty(),"new game made a checkpoint")
	check(duel(),"first duel did not finish")
	var first: Array = app.autosave.entries(slot)
	check(first.size()==1,"expected one checkpoint, got %d"%first.size())
	if first.is_empty():
		quit(1)
		return
	var entry: Dictionary = first[0]
	check(FileAccess.get_file_as_bytes(entry.path)==FileAccess.get_file_as_bytes(slot),"checkpoint differs from the committed save")
	check(int(entry.revision)==int(app.campaign_state.revision),"wrong revision")
	check(app.autosave._toast.visible and app.autosave._label.text=="AUTOSAVED","no notice on the result page")
	check(app.autosave._pending.is_empty(),"notice left pending")
	var before := FileAccess.get_sha256(slot)

	check(duel(),"second duel did not finish")
	check(app.autosave.entries(slot).size()==2,"second duel was not saved")
	var later := FileAccess.get_sha256(slot)
	check(later!=before,"campaign did not advance")

	check(app._restore_autosave(entry),"restore failed")
	check(FileAccess.get_sha256(slot)==before,"restored save is not the checkpoint")
	check(int(app.campaign_state.revision)==int(entry.revision),"restored state was not loaded")
	var kept: Array = app.autosave.entries(slot)
	check(kept.size()==3 and kept[0].label=="Before restoring an autosave" and kept[0].sha256==later,"progress was not kept before the restore")
	check(duel(),"restored campaign cannot continue")

	# A damaged copy must never be offered or reach the live save.
	var live := FileAccess.get_sha256(slot)
	var damaged := FileAccess.open(entry.path,FileAccess.READ_WRITE)
	damaged.seek(40)
	damaged.store_8(0)
	damaged.close()
	check(not app.autosave.restore(entry,slot),"damaged checkpoint was restored")
	check(FileAccess.get_sha256(slot)==live,"live save changed on a failed restore")
	check(app.autosave.entries(slot).all(func(e): return e.path!=entry.path),"damaged checkpoint is listed")

	# Starting over keeps the campaign it replaces.
	app._start_campaign_values("AGAIN",7)
	check(app.autosave.entries(slot)[0].sha256==live,"new game lost the previous campaign")

	# Many in one second, with revisions going down: still newest first.
	for i in FMAutosave.KEEP+3:
		app.autosave.checkpoint(slot,{"label":"fill","revision":99-i})
	check(app.autosave.entries(slot).map(func(e): return int(e.revision))==range(99-FMAutosave.KEEP-2,97),"autosaves are out of order")
	var files := Array(DirAccess.get_files_at(FMAutosave.folder(slot)))
	check(files.filter(func(n): return n.ends_with(".fmprofile")).size()==FMAutosave.KEEP,"old checkpoints were not pruned")
	check(files.size()==2*FMAutosave.KEEP,"stray files left behind")
	check(app.autosave.checkpoint(out.path_join("missing.fmprofile"),{}).is_empty() and not app.autosave.last_error.is_empty(),"missing profile reported success")

	app.autosave.open_list(slot)
	await process_frame
	check(app.autosave.has_node("AutosaveList"),"list did not open")
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		(app.autosave.get_node("AutosaveList") as Window).get_texture().get_image().save_png(out.path_join("list.png"))
	print("FM_AUTOSAVE_FAILED %d"%failures if failures else "FM_AUTOSAVE_OK")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
