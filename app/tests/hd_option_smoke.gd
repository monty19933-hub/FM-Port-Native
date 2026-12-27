extends SceneTree

## Walks the running application with the Remastered option on. On every
## screen F4 must cover the picture with a display list, and pressing it
## again must bring back exactly the Original window. Needs a renderer.
## FM_HD_PACK selects a texture pack; without one every texture falls back
## to the imported 1x picture, which is enough to check the switch.
var out := OS.get_environment("FM_TEST_OUTPUT_DIR").path_join("hd-option")
var app
var failed := false
var seen := 0


func _initialize() -> void:
	# This check starts a Free Duel, which saves to user://native-saves.
	if not OS.get_user_data_dir().simplify_path().begins_with(OS.get_environment("FM_TEST_OUTPUT_DIR").simplify_path()+"/"):
		printerr("Set HOME to a folder inside FM_TEST_OUTPUT_DIR; this check overwrites the Free Duel save")
		quit(1)
		return
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		printerr("FAIL: ",label)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	app._input(event)


func shot(name: String) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(name+".png"))
	return image


func views() -> Array:
	return app.find_children("*","",true,false).filter(func(n): return n is FMHdView and n.is_visible_in_tree() and n.list and not n.list.ops.is_empty())


func screen(name: String) -> void:
	seen += 1
	paused = true
	app._set_graphics("original")
	var before: Image = await shot(name+"-original")
	check(views().is_empty(),name+": remastered picture left in Original")
	key(KEY_F4)
	check(FMDuelRaster.remaster,name+": F4 did not select Remastered")
	var after: Image = await shot(name+"-remastered")
	check(not views().is_empty(),name+": no remastered picture")
	check(before.get_data()!=after.get_data(),name+": Remastered looks the same")
	key(KEY_F4)
	var again: Image = await shot(name+"-again")
	check(views().is_empty() and before.get_data()==again.get_data(),name+": Original not restored exactly")
	DirAccess.remove_absolute(out.path_join(name+"-again.png"))
	key(KEY_F4)
	paused = false


## A duel opens with a camera flight that is drawn ahead. The switch must
## reach it while it runs. Afterwards the table stands still.
func flight() -> void:
	var table: FMSoloScreen = app.native_table
	for profile in ["original","remastered"]:
		app._set_graphics(profile)
		var waited := 0
		while table.phase=="animation" and views().is_empty()==(profile=="remastered") and waited<60:
			await process_frame
			waited += 1
		check(table.phase=="animation","The flight ended too early to check "+profile)
		check(views().is_empty()==(profile=="original"),"flight: "+profile+" did not arrive")
		print("Flight: %s after %d frames"%[profile,waited])
	var limit := Time.get_ticks_msec()+15000
	while table.phase!="hand" and Time.get_ticks_msec()<limit:
		await process_frame
	check(table.phase=="hand","The hand never came up")
	await wait(0.5)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("FM_HD_PACK").is_empty():
		var pack := out.path_join("pack")
		DirAccess.make_dir_recursive_absolute(pack)
		var file := FileAccess.open(pack.path_join("index.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema":"fm.hd-pack.v1","textures":{"0,-1,-1,0":[]}}))
		file.close()
		OS.set_environment("FM_HD_PACK",pack)
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",out.path_join("option-%d.fmprofile"%OS.get_process_id()))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(app.graphics=="original","Original is not the default")
	await screen("title")
	app._show_retail_main_menu()
	await screen("menu")
	app._show_retail_name_entry()
	# The page comes out of the dark. Both looks are black before that.
	app.find_child("RetailNameEntry",true,false).settle()
	app.find_child("RetailNameEntry",true,false).refresh_graphics()
	await screen("name-prompt")
	app.find_child("RetailNameEntry",true,false).dismiss_prompt()
	app.find_child("RetailNameEntry",true,false).insert_character("K")
	await screen("name")
	app._show_card_library()
	app._select_card(0)
	await screen("library")
	app._start_campaign_values("KAIBA",305419896)
	await wait(0.5)
	await screen("story")
	app._campaign_deck()
	await wait(0.3)
	await screen("deck")
	app.get_node("CampaignDeck").free()
	app._show_title()
	app._start_selected_duel()
	await wait(0.8)
	await flight()
	await screen("duel")
	check(FMDuelRaster.remaster and app.graphics=="remastered","Remastered was not kept")
	var settings := root.get_node("AppSettings") as AppSettingsStore
	check(settings.load_from(settings.settings_path()).graphics_profile=="remastered","Choice not saved")
	app._graphics_options()
	await shot("options")
	app.queue_free()
	# The audio thread lets go of the last sound a moment later.
	await wait(0.2)
	FMHdView.forget()
	FMHdPack.rest()
	if failed:
		printerr("FM_HD_OPTION_FAILED")
		quit(1)
		return
	print("FM_HD_OPTION_OK %d screens"%seen)
	quit()
