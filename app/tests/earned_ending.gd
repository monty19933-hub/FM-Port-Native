extends SceneTree

## fmcore_journey --ending generates a winning final duel from earned
## inventory. No game data or saves are included in the project.
var app
var session: String
var expected: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("FM_TEST_OUTPUT_DIR")
	var fixture := OS.get_environment("FM_EARNED_FIXTURE")
	if out.is_empty() or fixture.is_empty():
		quit(1)
		return
	out = out.path_join("ending-%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(out)!=OK:
		quit(1)
		return
	session = out.path_join("test.fmprofile")
	expected = FileAccess.get_sha256(fixture.path_join("end.fmprofile"))
	if expected.is_empty() or DirAccess.copy_absolute(fixture.path_join("start.fmprofile"),session)!=OK:
		quit(1)
		return
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",session)
	OS.set_environment("FM_TEST_OUTPUT_DIR",out)
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	app = load("res://main.tscn").instantiate()
	# Its own test covers the fades and walks between the pages.
	app.story_steps = false
	root.add_child(app)
	await process_frame
	app.sound.muted = true
	app._open_studio()
	if app.studio or not app.has_node("StudioMessage"):
		printerr("Card Studio was open before the ending")
		quit(1)
		return
	app.get_node("StudioMessage").confirmed.emit()
	await process_frame
	app._continue_campaign()
	await process_frame
	var moves := FileAccess.get_file_as_string(fixture.path_join("actions.txt")).split("\n",false)
	var ok := await _play(moves)
	if ok:
		print("FM_EARNED_OK · ",moves.size()," actions · ",expected)
	else:
		printerr("Earned ending diverged at revision ",app.campaign_state.get("revision"))
	app.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)


func _play(moves: PackedStringArray) -> bool:
	if moves.is_empty() or not app.native_table or app.campaign_state.node.id!="native:story-v2:match38":
		return false
	for action in moves:
		var rev: int = app.campaign_state.revision
		app._apply_native_action(action)
		# Exercise the normal bridge and result handoff, skipping animation.
		if app.native_table:
			app.native_table.skip()
		# The winning action also resolves the reward in the same write.
		if rev+1+int(app.campaign_state.phase=="reward")!=app.campaign_state.revision:
			return false
		await process_frame
	if app.campaign_state.phase!="reward" or app.campaign_state.completed_duels!=30:
		return false
	var scenes := []
	for _page in 120:
		await process_frame
		var credits = app.find_child("EndingFramebuffer",true,false)
		if credits:
			if scenes!=["result","epilogue"] or app.campaign_state.phase!="complete":
				return false
			return await _credits(credits)
		var story = app.find_child("OpeningStory",true,false)
		if not story or story.locked:
			return false
		if not scenes.has(story.scene_id):
			scenes.append(story.scene_id)
		story._accept()
	return false


func _credits(credits: Node) -> bool:
	if credits.rows.size()!=153 or credits.rigs.size()!=13:
		return false
	credits._present(254)
	await process_frame
	credits._process(190.0)
	if credits.tick!=credits.LENGTH-1:
		return false
	var confirm := InputEventKey.new()
	confirm.pressed = true
	confirm.keycode = KEY_ENTER
	credits._gui_input(confirm)
	await process_frame
	if not app.find_child("NativeExactRetailTitleScreen",true,false) or FileAccess.get_sha256(session)!=expected:
		return false
	# The first ending opens Card Studio and says so, once.
	var news = app.get_node_or_null("StudioMessage")
	if not news or not root.get_node("AppSettings").data.campaign_beaten:
		return false
	news.confirmed.emit()
	await process_frame
	app._open_studio()
	if not app.studio or not app.studio.visible:
		return false
	app.studio.closed.emit()
	app._continue_campaign()
	await process_frame
	var story = app.find_child("OpeningStory",true,false)
	if not story or story.scene_id!="epilogue":
		return false
	for _page in 48:
		if story.locked:
			break
		story._accept()
	return app.find_child("EndingFramebuffer",true,false)!=null and FileAccess.get_sha256(session)==expected
