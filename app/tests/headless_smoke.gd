extends SceneTree

const EXPECTED_HASH := "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c"

const Player := preload("res://tests/table_player.gd")

var failures: PackedStringArray = []
var retail_lifecycle_ran := false
var campaign_smoke_path := ""
var smoke_directory := ""
var previous_campaign_file := ""
var previous_settings_file := ""


func _initialize() -> void:
	previous_campaign_file = OS.get_environment("FM_NATIVE_CAMPAIGN_FILE")
	previous_settings_file = OS.get_environment("FM_SETTINGS_FILE")
	smoke_directory = OS.get_environment("FM_TEST_OUTPUT_DIR")
	if smoke_directory.is_empty():
		smoke_directory = OS.get_cache_dir().path_join("fm-port-ui-smoke-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(smoke_directory)
	if previous_settings_file.is_empty():
		OS.set_environment("FM_SETTINGS_FILE", smoke_directory.path_join("settings.json"))
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _check_opening_actions(host: VBoxContainer, actions: Array, slot: int) -> void:
	var expected := PackedStringArray()
	var actual := PackedStringArray()
	var plays := 0
	for action in actions:
		if action.type == "play" and int(action.source) == slot:
			plays += 1
			expected.append(action.id)
		elif action.type == "fuse" and slot in [int(action.source), int(action.target)]:
			expected.append(action.id)
		elif action.type == "end_turn":
			expected.append(action.id)
	if host != null:
		for button in host.get_children():
			actual.append(str(button.get_meta("action_id", "")))
	_check(plays == 2 and expected.has("end") and actual == expected, "slot %d: guardian, fusion or end-turn actions differ from fmcore" % slot)


func _is_retail_card_view(node: Node) -> bool:
	if node == null:
		return false
	var script: Script = node.get_script()
	return script != null and script.get_global_name() == "FMRetailCardView"


## One press on the name page, which listens once per field.
func _press(editor: FMRetailNameEntry, event: InputEventAction) -> void:
	editor.call("_unhandled_input", event)
	editor.advance()
	var up := event.duplicate() as InputEventAction
	up.pressed = false
	editor.call("_unhandled_input", up)


func _let(editor: FMRetailNameEntry, fields: int) -> void:
	for field in fields:
		editor.advance()


func _overwrite_dialog(app: Node) -> ConfirmationDialog:
	for child in app.get_children():
		if child is ConfirmationDialog and child.title == "Replace native campaign?":
			return child
	return null


func _check_retail_new_game_flow(app: Node, native_bridge: FMNativeBridge, cache_dir: String) -> void:
	var baseline := native_bridge.new_campaign(cache_dir, "BASELN", 424242, campaign_smoke_path)
	_check(bool(baseline.get("ok", false)), "could not prepare existing save for retail New Game regression")
	if not bool(baseline.get("ok", false)):
		return
	var baseline_hash := FileAccess.get_sha256(campaign_smoke_path)
	var settings := root.get_node("AppSettings")
	var previous_values: Dictionary = settings.get("data").duplicate(true)
	var test_values := previous_values.duplicate(true)
	test_values["campaign_seed"] = 305419896
	settings.set("data", test_values)
	app.call("_show_retail_main_menu")
	await process_frame
	var menu := app.find_child("NativeRetailMainMenu", true, false) as FMRetailMainMenu
	_check(menu != null, "retail New Game regression has no main menu")
	if menu == null:
		settings.set("data", previous_values)
		return
	# Dispatch through the actual viewport, not a direct method call: a menu
	# accept must be consumed before the newly created editor receives input.
	menu.grab_focus()
	var menu_accept := InputEventKey.new()
	menu_accept.keycode = KEY_ENTER
	menu_accept.pressed = true
	Input.parse_input_event(menu_accept)
	await process_frame
	menu_accept.pressed = false
	Input.parse_input_event(menu_accept)
	for field in 90:
		if app.find_child("RetailNameEntry", true, false) != null:
			break
		await create_timer(0.02).timeout
	var editor := app.find_child("RetailNameEntry", true, false) as FMRetailNameEntry
	_check(editor != null and editor.content_valid(), "retail NEW GAME did not open the verified name editor")
	_check(app.find_child("NativeNewGameScreen", true, false) == null, "retail NEW GAME still opens the developer profile form")
	if editor == null or not editor.content_valid():
		settings.set("data", previous_values)
		return
	_check(bool(editor.get("_prompt")), "menu confirmation leaked into and dismissed the name prompt")
	_check(editor.entered_name().is_empty(), "menu confirmation leaked an initial name character")
	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	_check(editor.moving(), "the name page does not open by itself")
	_press(editor, accept)
	_check(bool(editor.get("_prompt")), "the box can be closed before it is there")
	_let(editor, 70)
	_press(editor, accept)
	_let(editor, 20)
	_check(not bool(editor.get("_prompt")) and editor.entered_name().is_empty(), "name prompt confirmation also entered a character")
	var right := InputEventAction.new()
	right.action = "ui_right"
	right.pressed = true
	for index in 6:
		if index > 0:
			_press(editor, right)
			_let(editor, 10)
		_press(editor, accept)
		_let(editor, 18)
	_check(editor.entered_name() == "ABCDEF", "retail grid input did not fill the six name slots")
	editor.select_end()
	editor.activate_selection()
	await process_frame
	# How many cards each win brings. Going back keeps the name.
	var count := app.find_child("DropCount", true, false)
	_check(count != null and not editor.visible and _overwrite_dialog(app) == null, "the name did not lead to the cards for each win")
	if count == null:
		settings.set("data", previous_values)
		return
	_check(count.count == 1, "New Game did not suggest one card for each win")
	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	count.call("_unhandled_input", back)
	await process_frame
	_check(app.find_child("DropCount", true, false) == null and editor.visible and editor.entered_name() == "ABCDEF", "Circle did not lead back to the name")
	editor.activate_selection()
	await process_frame
	count = app.find_child("DropCount", true, false)
	var left := InputEventAction.new()
	left.action = "ui_left"
	left.pressed = true
	count.call("_unhandled_input", left)
	_check(count.count == 1, "fewer than one card could be chosen")
	for index in 20:
		count.call("_unhandled_input", right)
	_check(count.count == 15, "more than 15 cards could be chosen")
	for index in 13:
		count.call("_unhandled_input", left)
	count.call("_unhandled_input", accept)
	await process_frame
	var overwrite := _overwrite_dialog(app)
	_check(overwrite != null, "retail END replaced an existing save without confirmation")
	_check(FileAccess.get_sha256(campaign_smoke_path) == baseline_hash, "opening overwrite confirmation changed the existing save")
	if overwrite != null:
		overwrite.canceled.emit()
		await process_frame
		_check(FileAccess.get_sha256(campaign_smoke_path) == baseline_hash, "canceling retail overwrite damaged the existing save")
		_check(is_instance_valid(editor) and editor.entered_name() == "ABCDEF", "overwrite cancellation discarded the entered name")
		_check(is_instance_valid(count) and count.count == 2, "overwrite cancellation discarded the cards for each win")
		count.call("_unhandled_input", accept)
		await process_frame
		overwrite = _overwrite_dialog(app)
		_check(overwrite != null, "name editor remained locked after canceling overwrite")
		if overwrite != null:
			overwrite.confirmed.emit()
			await process_frame
			var created: Dictionary = app.get("campaign_state")
			_check(bool(created.get("ok", false)) and str(created.get("profile_name", "")) == "ABCDEF", "retail name did not reach the native campaign")
			_check(int(created.get("seed", -1)) == 305419896, "retail name entry changed the configured deterministic seed")
			_check(int(created.get("drops", -1)) == 2, "the cards for each win did not reach the native campaign")
			var reference_path := smoke_directory.path_join("name-entry-reference.fmprofile")
			var reference := native_bridge.new_campaign(cache_dir, "ABCDEF", 305419896, reference_path,true,2)
			_check(bool(reference.get("ok", false)), "could not build direct native reference for retail name entry")
			if bool(reference.get("ok", false)):
				_check(FileAccess.get_file_as_bytes(campaign_smoke_path) == FileAccess.get_file_as_bytes(reference_path), "retail name UI changed deterministic campaign save bytes")
			if FileAccess.file_exists(reference_path):
				DirAccess.remove_absolute(reference_path)
			# The page darkens before the story opens.
			for field in 90:
				if app.find_child("OpeningStory",true,false):
					break
				await create_timer(0.02).timeout
			await _opening_flow(app,native_bridge,cache_dir)
	settings.set("data", previous_values)


func _opening_flow(app: Node, native_bridge: FMNativeBridge, cache_dir: String) -> void:
	var route := ["prologue","simon","listen1","escape","city","teana","goodbye","v1","v2","v3","return","teana-next","again1","again2","again3","return","ready1"]
	var spoke_again := false
	for scene in route:
		var story := app.find_child("OpeningStory",true,false) as FMOpeningStory
		if not story or story.scene_id!=scene:
			_check(false,"Lost story route at "+scene)
			return
		if scene=="teana":
			_check(story.pages[0].contains("ABCDEF"),"Name interpolation failed")
			app.call("_continue_campaign")
			await process_frame
			story = app.find_child("OpeningStory",true,false) as FMOpeningStory
			_check(story!=null and story.scene_id==scene,"Campaign did not resume at Teana")
		if scene=="prologue":
			_check(story.prologue!=null,"New Game skipped the prologue")
			for _press in 16:
				if story.locked:
					break
				story._accept()
			await process_frame
			continue
		for i in story.pages.size()-1:
			story.shown = 999
			story._accept()
		story.shown = 999
		if scene=="city":
			_check(story.city!=null and story.selected==1,"Missing city map")
			for key in [KEY_RIGHT,KEY_DOWN,KEY_LEFT,KEY_LEFT]:
				var arrow := InputEventKey.new()
				arrow.keycode = key
				arrow.pressed = true
				story._unhandled_input(arrow)
				story._process(12.0/FMRetailTitleScreen.PRESENTATION_FRAME_RATE)
			_check(story.selected==0,"City directional route failed")
		if scene in ["simon","teana","v1","v2","v3","again1","again2","again3"]:
			story.selected = 1
		if scene in ["teana","return"]:
			_check(story.choices.size()==3 and story.choices[2].id=="node:native:story-v2:festival","Missing festival exit")
		if scene=="return" and not spoke_again:
			spoke_again = true
			story.selected = 1
		story._accept()
		await process_frame
	var setup = app.find_child("BattlePreparation",true,false)
	if not setup or not setup.before_duel or setup.side!=1 or setup.deck.size()!=40:
		_check(false,"Missing pre-duel deck preparation")
		return
	setup._leave()
	await process_frame
	var table := app.find_child("DiscDuelScreen",true,false) as FMSoloScreen
	if not table:
		_check(false,"Opening route failed to reach duel")
		return
	_check(app.current_duel.opponent_id=="retail:duelist:02","Expected Teana")
	var disk_hash := FileAccess.get_sha256(campaign_smoke_path)
	_check(table.phase=="animation" and table.clips[0].scene=="opening","The duel did not open with its deal")
	var player := Player.new()
	player.sit(table)
	player.quick = true
	player.settle()
	var press := InputEventKey.new()
	press.pressed = true
	for key in [KEY_RIGHT,KEY_I]:
		press.keycode = key
		table._input(press)
	_check(table.phase=="card" and table.selected==1,"Inspect input broke")
	player.settle()
	player.press("circle")
	player.press("left")
	press.keycode = KEY_X
	table._input(press)
	_check(table.phase=="lift" and table.selected==0,"Lift input broke")
	for field in 40:
		if table.phase!="lift":
			break
		table._process(1.0/60)
	_check(table.phase=="flip","Lift did not enter flip")
	for field in 40:
		if table.phase!="flip":
			break
		table._process(1.0/60)
	_check(table.phase=="turn","Flip did not finish")
	player.press("right")
	_check(table.face_up,"Face selection lost")
	player.press("cross")
	_check(table.phase=="place","Missing placement confirmation")
	player.press("cross")
	player.press("down")
	_check(table.phase=="guardian" and table.choice==1,"Guardian choice did not move")
	_check(disk_hash==FileAccess.get_sha256(campaign_smoke_path),"Presentation wrote to a campaign save")
	var expected := str(table.candidates[1].guardian)
	table.handle(0,"cross",true)
	_check(table.phase=="animation" and table.locked(),"Missing summon sequence")
	var committed := FileAccess.get_sha256(campaign_smoke_path)
	table._process(0.7)
	table.skip()
	_check(player.problems.is_empty(),"Table: "+"; ".join(player.problems))
	_check(committed==FileAccess.get_sha256(campaign_smoke_path),"Skipping summon rewrote the profile")
	await process_frame
	var restored := native_bridge.campaign_status(cache_dir,campaign_smoke_path)
	_check(restored.duel.state.players[0].field[0].guardian==expected,"Committed guardian was not saved")
	_check(restored.duel.state_hash==app.current_duel.state_hash,"Opening duel desync after reload")
	var finish := native_bridge.autoplay_campaign(cache_dir,campaign_smoke_path)
	_check(finish.get("phase")=="complete" and int(finish.get("completed_duels",0))>=28,"Failed to finish native campaign: "+str(finish.get("errors",[])))
	var end := native_bridge.campaign_status(cache_dir,campaign_smoke_path)
	_check(end.get("completed_nodes")==finish.get("completed_nodes") and end.get("phase")=="complete","Endgame reload failed")
	for opponent in [9,17,22,24,26,28,30,31,33,34,35,36,37,38]:
		_check(("native:story-v2:match"+str(opponent)) in end.get("completed_nodes",[]),"Missing endgame opponent "+str(opponent))
	_check(not "native:story-v2:match32" in end.get("completed_nodes",[]),"Late route forced the early rescue duel")
	var map_file := smoke_directory.path_join("map-visits.fmprofile")
	var visit := native_bridge.new_campaign(cache_dir,"MAP",424242,map_file,true)
	for target in ["simon","escape","city","plaza","city","shop","city","shrine","city"]:
		visit = native_bridge.choose_campaign(cache_dir,map_file,"node:native:story-v2:"+target)
		_check(visit.get("ok",false),"Missing map exit "+target)
	var restored_city := native_bridge.campaign_status(cache_dir,map_file)
	_check(int(restored_city.get("city_cursor",-1))==4,"Map cursor did not persist across visits")
	var expected_cues := ["move","ok","inspect","mark","flip","deal","summon","page","attack","impact","circle","flames","vanish","altar","materialize"]
	for cue in expected_cues:
		_check(app.sound.samples.has(cue),"Missing verified sound effect: "+cue)
	for sample in app.sound.samples.values():
		_check(sample.get_length()>0.05 and sample.data.count(0)<sample.data.size(),"Empty disc sound effect")
	for branch in ["refuse","tell"]:
		var file := smoke_directory.path_join("opening-"+branch+".fmprofile")
		var progress := native_bridge.new_campaign(cache_dir,"TEST",424242,file,true)
		for target in ["simon","listen1","listen2","listen3","listen4","chamber","invasion","hall","power","servant","guards","seto",branch,"puzzle","flight","stay","stay","heishin","pass","pass","face","duel8"]:
			var scene := FMOpeningStory.new()
			_check(scene.configure(cache_dir,progress),"Missing campaign scene before "+target)
			scene.free()
			var destination: String = "node:native:story-v2:"+target
			if target=="duel8" and branch=="refuse":
				var digest := FileAccess.get_sha256(file)
				var rev := int(progress.revision)
				var deck: Array = progress.equipped_deck
				var stale := native_bridge.prepare_duel(cache_dir,file,rev-1,destination,deck)
				var bad := native_bridge.prepare_duel(cache_dir,file,rev,destination,deck.slice(1))
				var forged: Array = deck.duplicate()
				forged.fill("retail:0001")
				var unowned := native_bridge.prepare_duel(cache_dir,file,rev,destination,forged)
				_check(not stale.ok and not bad.ok and not unowned.ok and FileAccess.get_sha256(file)==digest,"Invalid preparation mutated save")
				progress = native_bridge.prepare_duel(cache_dir,file,rev,destination,deck)
			else:
				progress = native_bridge.choose_campaign(cache_dir,file,destination)
			if not progress.get("ok",false):
				_check(false,"Failed invasion transition to "+target)
				return
		var high := native_bridge.campaign_status(cache_dir,file)
		_check(high.phase=="duel" and high.duel.opponent_id=="retail:duelist:08","Invasion did not reach Heishin")
		_check(high.duel.state_hash==progress.duel.state_hash,"Heishin reload mismatch")
		var before := FileAccess.get_sha256(file)
		var illegal := native_bridge.choose_campaign(cache_dir,file,"node:native:story-v2:end")
		_check(not illegal.ok and FileAccess.get_sha256(file)==before,"Illegal chapter skip mutated save")


func _check_retail_duel_ui(app: Node) -> void:
	var surface: Control = app.find_child("DiscDuelScreen", true, false) as Control
	_check(surface is TextureRect and surface.is_visible_in_tree() and surface.texture.get_size()==Vector2(320,240), "disc-backed 320x240 duel screen not displayed")
	_check(surface != null, "retail duel surface is missing")
	if surface != null:
		_check(surface.size.x > 0.0 and surface.size.y > 0.0, "retail duel surface has no rendered size")
		if surface.size.y > 0.0:
			_check(absf(surface.size.x / surface.size.y - 4.0 / 3.0) <= 0.01, "retail duel surface is not 4:3")

	var hand: Node = app.find_child("NativePlayerHand", true, false)
	_check(hand != null, "player hand is missing from the retail duel surface")
	if hand != null:
		var retail_hand_cards := 0
		for child: Node in hand.get_children():
			if _is_retail_card_view(child):
				retail_hand_cards += 1
		_check(retail_hand_cards > 0, "player hand did not render FMRetailCardView children")
		_check(retail_hand_cards == hand.get_child_count(), "player hand contains non-FMRetailCardView children")

	var player_field: Node = app.find_child("NativePlayerField", true, false)
	var opponent_field: Node = app.find_child("NativeOpponentField", true, false)
	_check(player_field != null and player_field.get_child_count() == 5, "retail player field did not render exactly five slots")
	_check(opponent_field != null and opponent_field.get_child_count() == 5, "retail opponent field did not render exactly five slots")
	_check(app.find_child("NativeSelectedCardInfo", true, false) != null, "retail selected-card information is missing")


func _check_retail_menu_geometry(menu: FMRetailMainMenu) -> void:
	_check(FMRetailMainMenu.LOGICAL_SIZE == Vector2i(320, 240), "retail main-menu logical framebuffer is not 320x240")
	_check(FMRetailMainMenu.RAW_FRAMEBUFFER_DESTINATION == Rect2(0, 0, 320, 240), "retail main-menu crops the traced full framebuffer")
	_check(FMRetailMainMenu.RETAIL_VISIBLE_APERTURE == Rect2(0, 0, 320, 240), "retail main-menu masks the traced full display aperture")
	var raw_viewport: SubViewport = menu.find_child("RetailMainMenuRawViewport", true, false) as SubViewport
	var output_viewport: SubViewport = menu.find_child("RetailMainMenuViewport", true, false) as SubViewport
	_check(raw_viewport != null and raw_viewport.size == Vector2i(320, 240), "retail main-menu raw viewport is not exactly 320x240")
	_check(output_viewport != null and output_viewport.size == Vector2i(320, 240), "retail main-menu output viewport is not exactly 320x240")
	var raw_layers: Node2D = menu.find_child("RetailMainMenuRawLayers", true, false) as Node2D
	_check(raw_layers != null and raw_layers.position == Vector2.ZERO and raw_layers.scale == Vector2.ONE, "retail main-menu raw composition is not identity transformed")
	var raw_frame: Sprite2D = menu.find_child("RetailMainMenuRawFrame", true, false) as Sprite2D
	_check(raw_frame != null and raw_frame.position == Vector2.ZERO, "retail main-menu raw framebuffer is offset from the GPU origin")
	if raw_frame != null:
		_check(raw_frame.scale == Vector2.ONE, "retail main-menu still applies the emulator screenshot compression")
	_check(menu.find_child("RetailMainMenuTopMask", true, false) == null, "retail main-menu still hides the first eight game rows")
	_check(menu.find_child("RetailMainMenuBottomMask", true, false) == null, "retail main-menu still hides the final eight game rows")
	_check(FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS["load"].size() == 1, "retail LOAD gray fragment contract changed")
	_check(FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS["2p_duel"].size() == 3, "retail 2P DUEL gray fragment contract changed")
	_check(FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS["trade"].size() == 5, "retail TRADE does not use the five traced GPU fragments")
	_check(FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS["option"].size() == 2, "retail OPTION gray fragment contract changed")

	var original_minimum := menu.custom_minimum_size
	var original_size := menu.size
	menu.custom_minimum_size = Vector2.ZERO
	for test_size: Vector2 in [Vector2(320, 240), Vector2(640, 480), Vector2(960, 720), Vector2(1440, 900), Vector2(700, 1000)]:
		menu.size = test_size
		var frame: Rect2 = menu.framebuffer_rect()
		_check(absf(frame.size.x / frame.size.y - 4.0 / 3.0) < 0.00001, "retail menu stretches outside 4:3 at size %s" % test_size)
		_check(frame.get_center().distance_to(test_size * 0.5) < 0.00001, "retail menu is not centered at size %s" % test_size)
		var local_center := frame.get_center()
		var raw_center: Vector2 = menu.call("_local_to_raw", local_center)
		_check(raw_center.distance_to(Vector2(160, 120)) <= 0.0001, "retail main-menu transform does not preserve the raw center at size %s" % test_size)
		var raw_origin: Vector2 = menu.call("_local_to_raw", frame.position)
		_check(raw_origin == Vector2.ZERO, "retail main-menu lost the full framebuffer's top-left pixel at size %s" % test_size)
		var before_frame: Vector2 = menu.call("_local_to_raw", frame.position - Vector2(0.01, 0.01))
		_check(not is_finite(before_frame.x), "retail main-menu accepts coordinates outside its letterboxed framebuffer")
		for index in FMRetailMainMenu.ORDERED_ACTION_IDS.size():
			var action_id := str(FMRetailMainMenu.ORDERED_ACTION_IDS[index])
			var hit: Rect2 = FMRetailMainMenu.RAW_HIT_DESTINATIONS[action_id]
			_check(hit.encloses(FMRetailMainMenu.RAW_SELECTED_DESTINATIONS[action_id]), "retail main-menu hitbox does not contain selected %s pixels" % action_id)
			_check(hit.encloses(FMRetailMainMenu.RAW_UNSELECTED_PANEL_DESTINATIONS[action_id]), "retail main-menu hitbox does not contain unselected %s panel pixels" % action_id)
			for fragment in FMRetailMainMenu.RAW_SELECTED_FRAGMENTS[action_id]:
				_check(hit.encloses(fragment[0]), "retail main-menu hitbox does not contain selected %s fragments" % action_id)
			for fragment in FMRetailMainMenu.RAW_UNSELECTED_PANEL_FRAGMENTS[action_id]:
				_check(hit.encloses(fragment[0]), "retail main-menu hitbox does not contain unselected %s panel fragments" % action_id)
			if FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS.has(action_id):
				for fragment in FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS[action_id]:
					_check(hit.encloses(fragment[0]), "retail main-menu hitbox does not contain unselected %s text fragments" % action_id)
			var raw_hit_center := hit.get_center()
			var local_hit_center := frame.position + raw_hit_center * frame.size / Vector2(320, 240)
			_check(int(menu.call("_item_at_position", local_hit_center)) == index, "retail main-menu hitbox diverges from visible action %s at size %s" % [action_id, test_size])
		if frame.position.x > 0.0:
			_check(int(menu.call("_item_at_position", Vector2(frame.position.x * 0.5, test_size.y * 0.5))) == -1, "retail main-menu accepts clicks in a side letterbox")
		if frame.position.y > 0.0:
			_check(int(menu.call("_item_at_position", Vector2(test_size.x * 0.5, frame.position.y * 0.5))) == -1, "retail main-menu accepts clicks in a top letterbox")
	menu.custom_minimum_size = original_minimum
	menu.size = original_size


func _run() -> void:
	print("FM Native headless smoke · Godot %s" % Engine.get_version_info().get("string", "unknown"))
	for boundary: Array in [[0, 128], [60, 128], [61, 126], [92, 64], [93, 66], [123, 126], [124, 128]]:
		_check(FMRetailTitleScreen.prompt_shade_at_frame(int(boundary[0])) == int(boundary[1]), "title prompt pulse differs at frame %d" % int(boundary[0]))
	campaign_smoke_path = smoke_directory.path_join("native-campaign-ui-smoke.fmprofile")
	if FileAccess.file_exists(campaign_smoke_path):
		DirAccess.remove_absolute(campaign_smoke_path)
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE", campaign_smoke_path)
	var scene: PackedScene = load("res://main.tscn")
	_check(scene != null, "native main scene could not be loaded")
	if scene == null:
		_finish()
		return
	var app := scene.instantiate()
	# Its own test covers the fades and walks between the pages.
	app.story_steps = false
	root.add_child(app)
	await process_frame
	await process_frame

	_check(app.find_child("NativeAppShell", true, false) != null, "native application shell did not build")
	var exact_title_ready := bool(app.call("_retail_title_ready"))
	if exact_title_ready:
		_check(app.find_child("NativeExactRetailTitleScreen", true, false) != null, "verified retail cache did not open the exact title screen")
		var exact_title: FMRetailTitleScreen = app.find_child("NativeExactRetailTitle", true, false) as FMRetailTitleScreen
		_check(exact_title != null, "exact retail title renderer is missing")
		if exact_title != null:
			var start_received := [0]
			exact_title.start_pressed.connect(func() -> void: start_received[0] += 1)
			var controller_start := InputEventJoypadButton.new()
			controller_start.button_index = JOY_BUTTON_START
			controller_start.pressed = true
			exact_title.call("_gui_input", controller_start)
			exact_title.call("_gui_input", controller_start)
			_check(int(start_received[0]) == 0, "exact retail title must darken before the menu opens")
			while exact_title._handover >= 0.0:
				exact_title._process(1.0 / 60.0)
			_check(int(start_received[0]) == 1, "exact retail title must consume controller Start exactly once")
		if bool(app.call("_retail_main_menu_ready")):
			app.call("_show_retail_main_menu")
			await process_frame
			_check(app.find_child("NativeRetailMainMenuScreen", true, false) != null, "retail title did not enter the vanilla main-menu topology")
			var retail_menu: FMRetailMainMenu = app.find_child("NativeRetailMainMenu", true, false) as FMRetailMainMenu
			_check(retail_menu != null and retail_menu.content_valid(), "disc-derived retail main-menu renderer is missing")
			if retail_menu != null:
				_check(retail_menu.source_status() == "disc-exact-atlas-gpu-traced-static-menu", "retail main-menu source status does not identify the traced static layout")
				_check(retail_menu.ordered_action_ids() == PackedStringArray(["new_game", "load", "2p_duel", "trade", "option"]), "retail main-menu order diverges from vanilla")
				_check(retail_menu.selected_index() == 0 and retail_menu.selected_action_id() == "new_game", "retail main-menu did not begin on NEW GAME")
				_check_retail_menu_geometry(retail_menu)
				var keyboard_down := InputEventKey.new()
				keyboard_down.pressed = true
				keyboard_down.keycode = KEY_S
				_check(bool(retail_menu.call("_handle_navigation_event", keyboard_down)), "retail main-menu did not consume keyboard Down")
				_check(retail_menu.selected_action_id() == "load", "retail main-menu keyboard Down navigation is not deterministic")
				var controller_up := InputEventAction.new()
				controller_up.action = "ui_up"
				controller_up.pressed = true
				_check(bool(retail_menu.call("_handle_navigation_event", controller_up)), "retail main-menu did not consume controller Up")
				_check(retail_menu.selected_action_id() == "new_game", "retail main-menu controller Up navigation is not deterministic")
				retail_menu.move_selection(-1)
				_check(retail_menu.selected_action_id() == "option", "retail main-menu Up navigation did not wrap deterministically")
		app.call("_show_native_hub")
		await process_frame
	_check(app.find_child("NativeTitleScreen", true, false) != null, "native title screen did not build")
	_check(app.find_child("NativeGameTitle", true, false) != null, "native game title is missing")
	_check(app.find_child("NativeMainMenu", true, false) != null, "native main menu is missing")
	_check(app.find_child("NativeNewGameButton", true, false) != null, "New Game campaign action is missing")
	_check(app.find_child("ContinueNativeCampaignButton", true, false) != null, "Continue campaign action is missing")
	_check(app.find_child("NativeFreeDuelButton", true, false) != null, "Free Duel action is missing")
	_check(app.find_child("NativeCardLibraryButton", true, false) != null, "Card Library action is missing")
	_check(app.find_child("NativeDeckButton", true, false) != null, "Deck action is missing")
	app.call("_show_data_setup")
	await process_frame
	_check(app.find_child("NativeDataSetupScreen", true, false) != null, "imported-data setup screen did not build")
	_check(app.find_child("UseRetailCacheButton", true, false) != null, "existing-cache action is missing")
	_check(app.find_child("ImportRetailDataButton", true, false) != null, "original-disc import action is missing")
	_check(app.find_child("NativeImportStatus", true, false) != null, "native import status is missing")

	var native_bridge: FMNativeBridge = app.get("bridge")
	var exact_cache_available := bool(app.get("cache_valid"))
	var bridge_available := native_bridge != null and native_bridge.available()
	var strict_retail_smoke := not OS.get_environment("FM_IMPORT_CACHE").is_empty()
	if not strict_retail_smoke:
		print("FM_NATIVE_RETAIL_SMOKE_SKIPPED · set FM_IMPORT_CACHE explicitly to run strict retail and campaign integration")
		root.remove_child(app)
		app.free()
		_finish()
		return
	if not exact_cache_available or not bridge_available:
		_check(exact_cache_available, "FM_IMPORT_CACHE did not resolve to the exact supported private cache")
		_check(bridge_available, "strict retail smoke could not find fmcore-bridge")
		root.remove_child(app)
		app.free()
		_finish()
		return
	retail_lifecycle_ran = true

	_check(bool(app.get("cache_valid")), "exact private retail cache was not accepted")
	_check(bool(app.get("retail_ui_valid")), "private retail UI extension was not accepted")
	_check(str(app.get("cache_dir")).length() > 0, "private cache path is empty")
	_check(app.get("cards").size() == 722, "native app did not load 722 retail cards")
	_check(app.get("duelists").size() == 39, "native app did not load 39 retail opponents")
	var loaded_manifest: Dictionary = app.get("manifest")
	_check(str(loaded_manifest.get("source", {}).get("bin_sha256", "")) == EXPECTED_HASH, "native app accepted the wrong disc source")
	var retail_ui_status: Dictionary = app.get("retail_ui_status")
	_check(bool(retail_ui_status.get("ok", false)), "retail UI cache validation status is not successful")
	_check(str(retail_ui_status.get("source_bin_sha256", "")) == EXPECTED_HASH, "retail UI cache accepted the wrong disc source")
	_check(str(retail_ui_status.get("manifest_sha256", "")) == FMPrivateRetailAssets.EXPECTED_MANIFEST_HASH, "retail UI cache accepted a non-exact presentation manifest")
	_check(bool(app.call("_retail_main_menu_ready")), "private retail UI cache is missing the disc-derived main-menu label atlas")
	if bool(app.call("_retail_main_menu_ready")):
		app.call("_show_retail_main_menu")
		await process_frame
		var strict_retail_menu: FMRetailMainMenu = app.find_child("NativeRetailMainMenu", true, false) as FMRetailMainMenu
		_check(strict_retail_menu != null and strict_retail_menu.content_valid(), "strict retail smoke could not render the vanilla main-menu topology")
		if strict_retail_menu != null:
			strict_retail_menu.move_selection(2)
			var keyboard_accept := InputEventKey.new()
			keyboard_accept.pressed = true
			keyboard_accept.keycode = KEY_SPACE
			_check(bool(strict_retail_menu.call("_handle_navigation_event", keyboard_accept)), "retail main-menu did not consume keyboard Accept")
			var controller_start := InputEventJoypadButton.new()
			controller_start.button_index = JOY_BUTTON_START
			controller_start.pressed = true
			_check(bool(strict_retail_menu.call("_handle_navigation_event", controller_start)), "retail main-menu did not consume controller Start")
			await process_frame
			_check(is_instance_valid(app.two_player.loader) and app.two_player.mode=="2p_duel", "2P DUEL did not ask for both memory cards")
			app.two_player._close_loader()
			var controller_back := InputEventAction.new()
			controller_back.action = "ui_cancel"
			controller_back.pressed = true
			_check(bool(strict_retail_menu.call("_handle_navigation_event", controller_back)), "retail main-menu did not consume controller Back")
			await process_frame
			_check(app.find_child("NativeRetailMainMenu", true, false) != null, "retail main-menu Circle/B unexpectedly left the menu")
			var developer_escape := InputEventKey.new()
			developer_escape.pressed = true
			developer_escape.keycode = KEY_ESCAPE
			_check(bool(strict_retail_menu.call("_handle_navigation_event", developer_escape)), "retail menu did not consume desktop Escape")
			await process_frame
			_check(app.find_child("NativeTitleScreen", true, false) != null, "desktop Escape did not open native setup/developer fallback")
	app.call("_show_retail_ui_trace")
	await process_frame
	_check(app.find_child("NativeExactRetailUiTraceScreen", true, false) != null, "exact retail UI trace screen did not build")
	_check(app.find_child("NativeExactRetailDialogue", true, false) != null, "disc-derived story frame/font renderer is missing")
	app.call("_show_native_hub")
	await process_frame

	app.call("_show_card_library")
	await process_frame
	_check(app.find_child("NativeCardLibraryScreen", true, false) != null, "Card Library screen did not build")
	var card_list: ItemList = app.find_child("RetailCardList", true, false)
	_check(card_list != null and card_list.item_count == 722, "Card Library does not list all 722 cards")
	var library_face: Node = app.find_child("NativeCardLibraryFace", true, false)
	_check(_is_retail_card_view(library_face), "Card Library full-card face is not an FMRetailCardView")
	if library_face is Control:
		var library_face_control := library_face as Control
		_check(library_face_control.size.x > 0.0 and library_face_control.size.y > 0.0, "Card Library full-card face has no rendered size")
	app.call("_open_model",0)
	await process_frame
	var model := app.find_child("LibraryMonster",true,false) as FMDuelScreen
	_check(model!=null and model.phase=="preview" and model.texture!=null,"Library 3D preview failed")
	if model:
		model._accept()
		model._process(0.14)
		model._back()
		await process_frame
		_check(card_list.is_visible_in_tree(),"Model preview did not return to library")

	app.call("_show_free_duel")
	await process_frame
	_check(app.find_child("NativeFreeDuelScreen", true, false) != null, "Free Duel opponent selection did not build")
	var opponent_list: ItemList = app.find_child("RetailOpponentList", true, false)
	_check(opponent_list != null and opponent_list.item_count == 39, "Free Duel does not list all 39 opponents")
	_check(app.find_child("StartNativeDuelButton", true, false) != null, "native duel start action is missing")

	_check(native_bridge != null and native_bridge.available(), "fmcore native bridge was not found")
	var cache_dir: String = app.get("cache_dir")
	var catalog := native_bridge.retail_catalog(cache_dir) if native_bridge != null else {}
	_check(bool(catalog.get("ok", false)), "fmcore rejected the retail cache")
	_check(catalog.get("opponents", []).size() == 39, "fmcore retail catalog does not expose 39 opponents")
	await _check_retail_new_game_flow(app, native_bridge, cache_dir)

	app.call("_show_new_campaign")
	await process_frame
	_check(app.find_child("NativeNewGameScreen", true, false) != null, "New Game profile screen did not build")
	var profile_edit: LineEdit = app.find_child("NativeCampaignProfileName", true, false)
	var campaign_seed: SpinBox = app.find_child("NativeCampaignSeed", true, false)
	_check(profile_edit != null and campaign_seed != null, "campaign profile controls are missing")
	if profile_edit != null:
		profile_edit.text = "SMOKE DUELIST"
	if campaign_seed != null:
		campaign_seed.value = 305419896
	app.call("_start_new_campaign")
	await process_frame
	var opened_campaign: Dictionary = app.get("campaign_state")
	_check(bool(opened_campaign.get("ok", false)), "native campaign could not be created")
	_check(opened_campaign.get("campaign_id")=="native:story-v2" and opened_campaign.get("node",{}).get("id")=="native:story-v2:prologue", "seeded New Game must open the same story as name entry")
	_check(app.find_child("OpeningStory",true,false)!=null,"seeded story did not render")
	_check(str(opened_campaign.get("profile_name", "")) == "SMOKE DUELIST", "campaign profile name did not round trip")
	var checkpoint := FileAccess.get_sha256(campaign_smoke_path)
	var shortcut := InputEventKey.new()
	shortcut.pressed = true
	shortcut.keycode = KEY_F6
	app.call("_input",shortcut)
	await process_frame
	var profile := app.find_child("NativeRetailMainMenu",true,false) as FMRetailMainMenu
	_check(profile!=null and profile.profile and profile.selected_action_id()=="campaign","checkpoint did not show profile menu")
	if profile:
		profile.activate_selection()
		await process_frame
		_check(app.find_child("OpeningStory",true,false)!=null and FileAccess.get_sha256(campaign_smoke_path)==checkpoint,"profile return changed the checkpoint")
	# The old short trial is still loadable, but never created by New Game.
	opened_campaign = native_bridge.new_campaign(cache_dir, "SMOKE DUELIST", 305419896, campaign_smoke_path)
	app.call("_continue_campaign")
	await process_frame
	_check(app.get("campaign_state").campaign_id=="native:provisional-trial", "legacy trial did not resume")
	_check(str(opened_campaign.get("node", {}).get("source_status", "")) == "provisional", "campaign source status is not explicit")
	_check(app.find_child("NativeCampaignScreen", true, false) != null, "campaign location screen did not build")
	_check(app.find_child("NativeCampaignChoices", true, false) != null, "campaign choices did not render")
	for _step in 8:
		var current_campaign: Dictionary = app.get("campaign_state")
		if str(current_campaign.get("phase", "")) == "duel":
			break
		var choices: Array = current_campaign.get("available_choices", [])
		var selected_choice := ""
		for choice_value: Variant in choices:
			if typeof(choice_value) == TYPE_DICTIONARY and bool(choice_value.get("unlocked", true)):
				selected_choice = str(choice_value.get("id", ""))
				break
		if selected_choice.is_empty():
			break
		app.call("_choose_campaign", selected_choice)
		await process_frame
	var active_campaign: Dictionary = app.get("campaign_state")
	_check(str(active_campaign.get("phase", "")) == "duel", "campaign choices did not reach a native duel")
	_check(app.find_child("NativeDuelBoard", true, false) != null, "campaign duel did not use the native board")
	_check_retail_duel_ui(app)
	var campaign_duel: Dictionary = app.get("current_duel")
	_check(not campaign_duel.get("legal_actions", []).is_empty(), "campaign duel exposed no legal player actions")
	if not campaign_duel.get("legal_actions", []).is_empty():
		var campaign_action_id := str(campaign_duel.get("legal_actions", [])[0].get("id", ""))
		var revision_before := int(active_campaign.get("revision", 0))
		app.call("_apply_native_action", campaign_action_id)
		await process_frame
		var advanced_campaign: Dictionary = app.get("campaign_state")
		_check(bool(advanced_campaign.get("ok", false)), "campaign duel action failed")
		_check(int(advanced_campaign.get("revision", 0)) > revision_before, "campaign action did not advance the persistent revision")
	var campaign_lifecycle := native_bridge.autoplay_campaign(cache_dir, campaign_smoke_path)
	_check(bool(campaign_lifecycle.get("ok", false)), "complete native campaign lifecycle failed")
	_check(str(campaign_lifecycle.get("phase", "")) == "complete", "native campaign did not reach complete")
	_check(int(campaign_lifecycle.get("completed_duels", 0)) > 0, "native campaign recorded no completed duels")
	_check(campaign_lifecycle.get("rewards", []).size() > 0, "native campaign recorded no rewards")
	_check(bool(campaign_lifecycle.get("save", {}).get("reloaded", false)), "native campaign save did not reload")
	app.call("_present_campaign_response", campaign_lifecycle)
	await process_frame
	_check(app.find_child("NativeCampaignScreen", true, false) != null, "completed campaign presentation did not render")
	_check(FileAccess.file_exists(campaign_smoke_path), "campaign save disappeared before restart validation")

	var interactive_session := smoke_directory.path_join("native-ui-interactive-smoke.fmduel")
	if FileAccess.file_exists(interactive_session):
		DirAccess.remove_absolute(interactive_session)
	var opponent_id := str(app.get("duelists")[0].get("id", "retail:duelist:01"))
	var opened := native_bridge.new_duel(cache_dir, opponent_id, 305419896, interactive_session, str(catalog.get("default_player_template", ""))) if native_bridge != null else {}
	_check(bool(opened.get("ok", false)), "interactive native duel could not be created")
	_check(opened.get("state", {}).get("players", []).size() == 2, "interactive native duel has no player/opponent state")
	_check(opened.get("legal_actions", []).size() > 0, "interactive native duel has no legal actions")
	if bool(opened.get("ok", false)) and not opened.get("legal_actions", []).is_empty():
		var first_action_id := str(opened.get("legal_actions", [])[0].get("id", ""))
		app.set("duel_context", "free_duel")
		app.call("_consume_duel_result", opened)
		app.call("_show_duel_board")
		await process_frame
		_check_retail_duel_ui(app)
		var opening_hand: Array = opened.get("state", {}).get("players", [])[0].get("hand", [])
		var rendered_hand: Node = app.find_child("NativePlayerHand", true, false)
		_check(opening_hand.size() == 5 and rendered_hand != null and rendered_hand.get_child_count() == 5, "retail duel opening hand did not render five source-derived cards")
		var selected_name: Label = app.get("board_selected_name")
		_check(selected_name != null and selected_name.text == str(opening_hand[0].get("name", "")), "retail selected-card strip does not match the first bridge card")
		var action_host: VBoxContainer = app.find_child("NativeLegalActions", true, false)
		_check_opening_actions(action_host, opened.legal_actions, 0)
		app.call("_select_hand_card", 1)
		await process_frame
		_check(selected_name.text == str(opening_hand[1].get("name", "")), "retail hand selection did not update selected-card information")
		_check_opening_actions(action_host, opened.legal_actions, 1)
		app.call("_select_hand_card", 0)
		await process_frame
		app.call("_apply_native_action", first_action_id)
		await process_frame
		var advanced: Dictionary = app.get("current_duel")
		_check(bool(advanced.get("ok", false)), "interactive native action was rejected")
		_check(str(advanced.get("state_hash", "")) != str(opened.get("state_hash", "")), "interactive action did not change state")
		var reloaded := native_bridge.load_duel(cache_dir, interactive_session)
		_check(bool(reloaded.get("ok", false)), "interactive native session did not reload")
		_check(str(reloaded.get("state_hash", "")) == str(advanced.get("state_hash", "")), "reloaded interactive state hash diverged")
		app.call("_save_checkpoint")
		await process_frame
		var save_status: Label = app.find_child("NativeSaveStatus", true, false)
		_check(save_status != null and save_status.text.begins_with("SAVED + RELOADED"), "native Save + Reload UI did not verify the session")

	var smoke_session := smoke_directory.path_join("native-ui-smoke.fmduel")
	if FileAccess.file_exists(smoke_session):
		DirAccess.remove_absolute(smoke_session)
	var lifecycle := native_bridge.autoplay(cache_dir, opponent_id, 305419896, smoke_session, str(catalog.get("default_player_template", ""))) if native_bridge != null else {}
	_check(bool(lifecycle.get("ok", false)), "complete native duel lifecycle failed")
	var state: Dictionary = lifecycle.get("state", {})
	_check(state.get("players", []).size() == 2, "native lifecycle did not return both player states")
	_check(int(state.get("winner", -1)) >= 0, "native lifecycle did not finish the duel")
	var result: Variant = lifecycle.get("result", null)
	_check(typeof(result) == TYPE_DICTIONARY, "native lifecycle returned no rank/reward result")
	if typeof(result) == TYPE_DICTIONARY:
		_check(not str(result.get("rank", "")).is_empty(), "native lifecycle returned no rank")
		_check(not str(result.get("reward_card_id", "")).is_empty(), "native lifecycle returned no reward")
		_check(result.get("rewards", []) == [result.get("reward_card_id")], "native lifecycle did not list its reward")
	_check(bool(lifecycle.get("replay", {}).get("verified", false)), "native replay did not verify")
	_check(bool(lifecycle.get("save", {}).get("reloaded", false)), "native save did not reload")

	if bool(lifecycle.get("ok", false)):
		app.call("_consume_duel_result", lifecycle)
		app.call("_show_duel_board")
		await process_frame
		_check(app.find_child("NativeDuelBoard", true, false) != null, "native duel board did not build")
		_check(app.find_child("NativePlayerLP", true, false) != null, "player LP is missing")
		_check(app.find_child("NativeOpponentLP", true, false) != null, "opponent LP is missing")
		_check(app.find_child("NativePlayerHand", true, false) != null, "player hand is missing")
		_check(app.find_child("NativePlayerField", true, false) != null, "player field is missing")
		_check(app.find_child("NativeOpponentField", true, false) != null, "opponent field is missing")
		_check(app.find_child("NativeLegalActions", true, false) != null, "legal-actions panel is missing")
		_check(app.find_child("NativeEventLog", true, false) != null, "duel event log is missing")
		_check(app.find_child("NativeResultPanel", true, false) != null, "reward result panel is missing")
		app.call("_show_deck")
		await process_frame
		var deck_grid: GridContainer = app.find_child("NativeStartingDeckGrid", true, false)
		_check(deck_grid != null and deck_grid.get_child_count() == 40, "Deck screen did not render the 40-card native starting deck")

	if FileAccess.file_exists(smoke_session):
		DirAccess.remove_absolute(smoke_session)
	if FileAccess.file_exists(interactive_session):
		DirAccess.remove_absolute(interactive_session)
	root.remove_child(app)
	app.free()
	var restarted_app := scene.instantiate()
	restarted_app.story_steps = false
	root.add_child(restarted_app)
	await process_frame
	await process_frame
	if bool(restarted_app.call("_retail_title_ready")):
		restarted_app.call("_show_native_hub")
		await process_frame
	var continue_campaign: Button = restarted_app.find_child("ContinueNativeCampaignButton", true, false)
	_check(continue_campaign != null and not continue_campaign.disabled, "Continue campaign was not enabled after application restart")
	restarted_app.call("_continue_campaign")
	await process_frame
	var restarted_campaign: Dictionary = restarted_app.get("campaign_state")
	_check(str(restarted_campaign.get("profile_name", "")) == "SMOKE DUELIST", "restarted campaign loaded the wrong profile")
	_check(str(restarted_campaign.get("phase", "")) == "complete", "restarted campaign did not preserve completion")
	_check(restarted_app.find_child("NativeCampaignScreen", true, false) != null, "Continue did not return to the campaign presentation")
	root.remove_child(restarted_app)
	restarted_app.free()
	_finish()


func _finish() -> void:
	if not campaign_smoke_path.is_empty() and FileAccess.file_exists(campaign_smoke_path):
		DirAccess.remove_absolute(campaign_smoke_path)
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE", previous_campaign_file)
	OS.set_environment("FM_SETTINGS_FILE", previous_settings_file)
	if failures.is_empty():
		if retail_lifecycle_ran:
			print("FM_NATIVE_SMOKE_OK · title/setup + campaign restart/progression + 722 cards + 39 opponents + native duel + AI + rank/reward + save/reload")
		else:
			print("FM_NATIVE_SMOKE_OK · source-clean title/setup shell")
		quit(0)
	else:
		for failure in failures:
			push_error("NATIVE SMOKE FAILURE · " + failure)
		quit(1)
