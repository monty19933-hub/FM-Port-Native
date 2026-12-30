extends Control

const EXPECTED_HASH := "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c"
const EXPECTED_CARD_COUNT := 722
const EXPECTED_DUELIST_COUNT := 39
const EXPECTED_FUSION_COUNT := 25131

var screen_host: MarginContainer
var app_shell: MarginContainer
var app_topbar: PanelContainer
var app_main_panel: PanelContainer
var title_status: Label
var cache_dir := ""
var cache_valid := false
var retail_ui_valid := false
var retail_ui: FMPrivateRetailAssets
var retail_ui_status: Dictionary = {}
var manifest: Dictionary = {}
var summary: Dictionary = {}
var cards: Array = []
var duelists: Array = []
var cards_by_id: Dictionary = {}
var bridge: FMNativeBridge
var bridge_catalog: Dictionary = {}
var current_duel: Dictionary = {}
var campaign_state: Dictionary = {}
var duel_context := "free_duel"
var selected_opponent_index := 0
var selected_card_index := 0
var library_rival := 1
var event_history: Array = []
var importer_runner: FMProcessRunner
var importer_status: Label
var setup_cue_edit: LineEdit
var setup_cache_edit: LineEdit
var import_operation := "import"
var import_followup_ui := false
var opponent_list: ItemList
var opponent_detail: VBoxContainer
var start_duel_button: Button
var seed_spin: SpinBox
var card_list: ItemList
var card_detail: VBoxContainer
var board_status: Label
var board_opponent_lp: Label
var board_player_lp: Label
var board_opponent_hand: Label
var board_player_hand: Label
var board_player_deck: Label
var board_opponent_deck: Label
var board_turn: Label
var board_hash: Label
var board_selected_name: Label
var board_selected_stats: Label
var board_selected_guardian: Label
var opponent_field_host: HBoxContainer
var player_field_host: HBoxContainer
var hand_host: HBoxContainer
var native_table: FMDuelScreen
var sound := FMDiscAudio.new()
var command_panel: PanelContainer
var legal_actions_host: VBoxContainer
var event_log: RichTextLabel
var save_status: Label
var campaign_profile_edit: LineEdit
var campaign_seed_spin: SpinBox
var campaign_drops_spin: SpinBox
var campaign_choice_host: VBoxContainer
var campaign_status_label: Label
var selected_hand_index := 0
var _self_test_running := false
var retail_main_menu: FMRetailMainMenu
var profile_menu_index := -1
var studio: FMCardStudio
var test_manifest := ""
var test_session := ""
var studio_free_duel := false
## The campaign was beaten for the first time and the player does not know yet.
var studio_news := false
var opens_with_movie := false
var _studio_checked := ""
var story_manifest := ""
## The story plays its fades and movements. Tests that only follow the
## campaign turn this off.
var story_steps := true
var story_session := ""
var previous_campaign := {}
var previous_duel := {}
var previous_events: Array = []
var previous_context := ""
var modern_material := ShaderMaterial.new()
var graphics := "original"
var autosave := FMAutosave.new()
var two_player := FMTwoPlayer.new()


func _ready() -> void:
	get_tree().auto_accept_quit = false
	modern_material.shader = preload("res://controls/modern.gdshader")
	graphics = str(AppSettings.data.get("graphics_profile"))
	if graphics not in ["modern","remastered"] or (graphics=="remastered" and not FMHdPack.open()):
		graphics = "original"
	FMDuelRaster.remaster = graphics=="remastered"
	get_tree().node_added.connect(_register_display)
	theme = FMUITheme.build()
	bridge = FMNativeBridge.new(_find_core_bridge())
	retail_ui = FMPrivateRetailAssets.new()
	importer_runner = FMProcessRunner.new()
	importer_runner.completed.connect(_on_import_completed)
	add_child(importer_runner)
	_build_root()
	add_child(sound)
	add_child(autosave)
	two_player.main = self
	add_child(two_player)
	autosave.restore_requested.connect(_confirm_restore)
	_load_retail_cache()
	# --workshop is for testing the Studio without finishing the campaign.
	var studio_app := OS.get_executable_path().get_file().get_basename()=="FM Card Studio"
	if OS.get_cmdline_user_args().has("--workshop") or (studio_app and _studio_unlocked()):
		_show_studio()
	else:
		# Tests that place this scene in their own tree start at the title.
		opens_with_movie = get_tree().current_scene==self and not studio_app and _plain_start()
		if not opens_with_movie or not _show_opening(true):
			_show_title()
		if studio_app:
			_open_studio.call_deferred()
	var menu_capture_path := ""
	var menu_capture_index := 0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-initial="):
			call_deferred("_capture_initial", argument.trim_prefix("--capture-initial="))
		if argument.begins_with("--capture-title="):
			call_deferred("_capture_title", argument.trim_prefix("--capture-title="))
		elif argument.begins_with("--capture-menu="):
			menu_capture_path = argument.trim_prefix("--capture-menu=")
		elif argument.begins_with("--capture-name="):
			call_deferred("_capture_name", argument.trim_prefix("--capture-name="))
		elif argument.begins_with("--capture-menu-index="):
			var index_text := argument.trim_prefix("--capture-menu-index=")
			if index_text.is_valid_int():
				menu_capture_index = clampi(index_text.to_int(), 0, 4)
		elif argument.begins_with("--capture-duel="):
			call_deferred("_capture_duel", argument.trim_prefix("--capture-duel="))
		elif argument.begins_with("--capture-campaign="):
			call_deferred("_capture_campaign", argument.trim_prefix("--capture-campaign="))
		elif argument.begins_with("--capture-card="):
			call_deferred("_capture_card", argument.trim_prefix("--capture-card="))
		elif argument.begins_with("--capture-retail-ui="):
			call_deferred("_capture_retail_ui", argument.trim_prefix("--capture-retail-ui="))
	if not menu_capture_path.is_empty():
		call_deferred("_capture_menu", menu_capture_path, menu_capture_index)
	if OS.get_cmdline_user_args().has("--self-test"):
		_self_test_running = true
		call_deferred("_run_native_self_test")


## Whether the program was started to play, not for a picture or a self-test.
static func _plain_start() -> bool:
	for argument in OS.get_cmdline_user_args():
		if argument=="--self-test" or argument=="--no-opening" or argument.begins_with("--capture-"):
			return false
	return true


# Remastered card faces are kept for reuse and belong to no node.
func _exit_tree() -> void:
	FMHdView.forget()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if studio != null and studio.dirty:
			var confirm := ConfirmationDialog.new()
			confirm.dialog_text = "Quit without saving your Card Studio changes?"
			confirm.get_ok_button().text = "Discard and quit"
			confirm.confirmed.connect(_close_player)
			confirm.canceled.connect(confirm.queue_free)
			add_child(confirm)
			confirm.popup_centered()
		else:
			_close_player()


func _close_player(code := 0) -> void:
	sound.stop_all()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit(code)


func _capture_initial(path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_finish_capture(path, "fm.native-initial.v1")


## Card Studio opens for good once someone has beaten the campaign, so that
## its cards cannot spoil the story.
func _studio_unlocked() -> bool:
	if AppSettings.data.get("campaign_beaten",false):
		return true
	# A save that reached the ending in an older version counts as well.
	var path := _campaign_path()
	if _native_ready() and FileAccess.file_exists(path):
		var stamp := "%s %d"%[path,FileAccess.get_modified_time(path)]
		if stamp!=_studio_checked:
			_studio_checked = stamp
			_note_ending(bridge.campaign_status(cache_dir,path))
	return AppSettings.data.get("campaign_beaten",false)


# True when this ending is the first one.
func _note_ending(state: Dictionary) -> bool:
	if AppSettings.data.get("campaign_beaten",false) or not story_manifest.is_empty() or \
		state.get("phase")!="complete" or state.get("campaign_id")!="native:story-v2":
		return false
	AppSettings.save({"campaign_beaten":true})
	return true


func _open_studio() -> void:
	if _uses_studio() or _studio_unlocked():
		_show_studio()
		return
	_studio_message("Card Studio is locked","Beat the campaign to open Card Studio.\nUntil then its cards, fusions and opponents have to wait.")


func _studio_message(title: String, text: String) -> void:
	if has_node("StudioMessage"):
		return
	var dialog := AcceptDialog.new()
	dialog.name = "StudioMessage"
	dialog.title = title
	dialog.dialog_text = text
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620,180))


func _show_studio() -> void:
	profile_menu_index = -1
	_clear_screen()
	app_shell.hide()
	if studio == null:
		studio = FMCardStudio.new()
		studio.name = "CardStudio"
		studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(studio)
		var sample := ""
		for root in _support_roots():
			var path := root.path_join("samples/Asterion-Wayfinder.fmpack")
			if FileAccess.file_exists(path):
				sample = path
				break
		studio.setup(bridge, cache_dir, bridge_catalog, retail_ui, sample)
		studio.play_requested.connect(_start_test)
		studio.campaign_requested.connect(_start_pack_campaign)
		studio.closed.connect(func():
			studio.hide()
			app_shell.show()
			_show_title()
		)
	else:
		if _uses_studio():
			current_duel = previous_duel
			event_history = previous_events
			duel_context = previous_context
			if not story_manifest.is_empty():
				campaign_state = previous_campaign
				story_manifest = ""
				story_session = ""
		if studio.cache != cache_dir:
			studio.connect_catalog(cache_dir, bridge_catalog)
			studio._refresh()
		studio.show()


func _uses_studio() -> bool:
	return duel_context == "workshop" or not story_manifest.is_empty()


func _start_pack_campaign(path: String, slot: String, profile: String, seed: int, starter: String, resume: bool, drops := 1) -> void:
	var result := bridge.pack_campaign("status" if resume else "opening", cache_dir, path, slot, [] if resume else [profile, str(seed), starter, str(drops)])
	if not result.ok:
		studio._say(_bridge_message(result), FMUITheme.RED)
		return
	previous_duel = current_duel
	previous_events = event_history
	previous_context = duel_context
	previous_campaign = campaign_state
	story_manifest = path
	story_session = slot
	current_duel = {}
	duel_context = "campaign"
	event_history = []
	studio.hide()
	app_shell.show()
	_present_campaign_response(result,resume)


func _campaign_command(operation: String, value := "") -> Dictionary:
	if not story_manifest.is_empty():
		return bridge.pack_campaign(operation, cache_dir, story_manifest, story_session, [] if value.is_empty() else [value])
	match operation:
		"choose": return bridge.choose_campaign(cache_dir, _campaign_path(), value)
		"action": return bridge.apply_campaign_action(cache_dir, _campaign_path(), value)
	return bridge.campaign_status(cache_dir, _campaign_path())


func _start_test(path: String, session: String, probe: String, operation: String, seed: int, deck: Array) -> void:
	var result := bridge.studio(operation, cache_dir, path, session, probe, seed, deck)
	if not result.ok:
		studio._say(_bridge_message(result), FMUITheme.RED)
		return
	previous_duel = current_duel
	previous_events = event_history
	previous_context = duel_context
	event_history = []
	test_manifest = path
	studio_free_duel = operation != "new"
	test_session = session
	duel_context = "workshop"
	studio.hide()
	app_shell.show()
	_consume_duel_result(result)
	_show_duel_board()


func _capture_title(path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_capture(path, "fm.native-title-capture.v1")


func _capture_menu(path: String, selection_index: int = 0) -> void:
	if not _retail_main_menu_ready():
		print("FM_NATIVE_MENU_CAPTURE " + JSON.stringify({"schema": "fm.native-menu-capture.v1", "ok": false, "path": path, "error": "verified retail main-menu atlas is not ready"}, "", false))
		get_tree().quit(1)
		return
	_show_retail_main_menu()
	retail_main_menu.move_selection(clampi(selection_index, 0, 4))
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_capture(path, "fm.native-menu-capture.v1")


func _capture_name(path: String) -> void:
	_show_retail_name_entry()
	await get_tree().process_frame
	var editor := find_child("RetailNameEntry", true, false) as FMRetailNameEntry
	if editor == null or not editor.content_valid():
		push_error("Verified retail name-entry v2 cache is required")
		get_tree().quit(1)
		return
	# The page comes out of the dark and the question of the box types itself.
	if OS.get_cmdline_user_args().has("--name-no-prompt"):
		editor.dismiss_prompt()
	else:
		editor.settle()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--name-text="):
			for character in argument.trim_prefix("--name-text="):
				editor.insert_character(character)
	var result := editor.raw_frame().save_png(path)
	print("FM_NATIVE_NAME_CAPTURE " + JSON.stringify({"ok": result == OK, "path": path, "raw_dimensions": [320, 240]}))
	get_tree().quit(0 if result == OK else 1)


func _capture_duel(path: String) -> void:
	if not _native_ready() or duelists.is_empty():
		print("FM_NATIVE_DUEL_CAPTURE " + JSON.stringify({"schema": "fm.native-duel-capture.v1", "ok": false, "path": path, "error": "native player is not ready"}, "", false))
		get_tree().quit(1)
		return
	var capture_root := OS.get_environment("FM_TEST_OUTPUT_DIR")
	if capture_root.is_empty():
		capture_root = ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(capture_root)
	var capture_session := capture_root.path_join("native-capture-%d.fmduel" % Time.get_ticks_usec())
	var opened := bridge.new_duel(cache_dir, str(duelists[0].get("id", "retail:duelist:01")), 305419896, capture_session, str(bridge_catalog.get("default_player_template", "")))
	if not bool(opened.get("ok", false)):
		print("FM_NATIVE_DUEL_CAPTURE " + JSON.stringify({"schema": "fm.native-duel-capture.v1", "ok": false, "path": path, "error": _bridge_message(opened)}, "", false))
		get_tree().quit(1)
		return
	event_history.clear()
	_consume_duel_result(opened)
	_show_duel_board()
	if native_table:
		native_table.settle()
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_capture(path, "fm.native-duel-capture.v1")
	if FileAccess.file_exists(capture_session):
		DirAccess.remove_absolute(capture_session)


func _capture_campaign(path: String) -> void:
	if not _native_ready():
		print("FM_NATIVE_CAMPAIGN_CAPTURE " + JSON.stringify({"schema": "fm.native-campaign-capture.v1", "ok": false, "path": path, "error": "native player is not ready"}, "", false))
		get_tree().quit(1)
		return
	var capture_save := ProjectSettings.globalize_path("user://native-campaign-capture.fmprofile")
	var previous_campaign_file := OS.get_environment("FM_NATIVE_CAMPAIGN_FILE")
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE", capture_save)
	if FileAccess.file_exists(capture_save):
		DirAccess.remove_absolute(capture_save)
	var opened := bridge.new_campaign(cache_dir, "CAPTURE DUELIST", 305419896, capture_save)
	if bool(opened.get("ok", false)):
		var choices: Array = opened.get("available_choices", [])
		for choice_value: Variant in choices:
			if typeof(choice_value) == TYPE_DICTIONARY and bool(choice_value.get("unlocked", true)) and str(choice_value.get("kind", "")) == "story":
				var advanced := bridge.choose_campaign(cache_dir, capture_save, str(choice_value.get("id", "")))
				if bool(advanced.get("ok", false)) and str(advanced.get("phase", "")) == "story":
					opened = advanced
				break
	if not bool(opened.get("ok", false)):
		print("FM_NATIVE_CAMPAIGN_CAPTURE " + JSON.stringify({"schema": "fm.native-campaign-capture.v1", "ok": false, "path": path, "error": _bridge_message(opened)}, "", false))
		if FileAccess.file_exists(capture_save):
			DirAccess.remove_absolute(capture_save)
		OS.set_environment("FM_NATIVE_CAMPAIGN_FILE", previous_campaign_file)
		get_tree().quit(1)
		return
	campaign_state = opened
	_show_campaign_location()
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_capture(path, "fm.native-campaign-capture.v1")
	if FileAccess.file_exists(capture_save):
		DirAccess.remove_absolute(capture_save)
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE", previous_campaign_file)


func _capture_card(path: String) -> void:
	if not cache_valid or cards.is_empty():
		print("FM_NATIVE_CARD_CAPTURE " + JSON.stringify({"schema": "fm.native-card-capture.v1", "ok": false, "path": path, "error": "retail card cache is not ready"}, "", false))
		get_tree().quit(1)
		return
	selected_card_index = 0
	_show_card_library()
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_capture(path, "fm.native-card-capture.v1")


func _capture_retail_ui(path: String) -> void:
	if not retail_ui_valid:
		print("FM_NATIVE_RETAIL_UI_CAPTURE " + JSON.stringify({"schema": "fm.native-retail-ui-capture.v1", "ok": false, "path": path, "error": "verified retail UI cache is not ready"}, "", false))
		get_tree().quit(1)
		return
	_show_retail_ui_trace()
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_capture(path, "fm.native-retail-ui-capture.v1")


func _finish_capture(path: String, schema: String) -> void:
	var error := ERR_UNAVAILABLE
	if DisplayServer.get_name() != "headless":
		var image := get_viewport().get_texture().get_image()
		error = ERR_UNAVAILABLE if image == null else image.save_png(path)
	print("FM_NATIVE_CAPTURE " + JSON.stringify({"schema": schema, "ok": error == OK, "path": path, "error": error}, "", false))
	if not _self_test_running:
		_close_player(0 if error == OK else 1)


func _build_root() -> void:
	var backdrop := FMBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	app_shell = MarginContainer.new()
	app_shell.name = "NativeAppShell"
	app_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app_shell.add_theme_constant_override("margin_left", 28)
	app_shell.add_theme_constant_override("margin_right", 28)
	app_shell.add_theme_constant_override("margin_top", 24)
	app_shell.add_theme_constant_override("margin_bottom", 24)
	add_child(app_shell)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	app_shell.add_child(column)

	app_topbar = PanelContainer.new()
	app_topbar.custom_minimum_size = Vector2(0, 58)
	app_topbar.add_theme_stylebox_override("panel", FMUITheme.box(Color("#0a1220e8"), 13, Color("#26364d"), 1, 18, 10))
	column.add_child(app_topbar)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	app_topbar.add_child(top_row)
	var brand := Button.new()
	brand.name = "NativeHomeButton"
	brand.text = "FM  /  NATIVE EDITION"
	brand.flat = true
	brand.add_theme_font_size_override("font_size", 15)
	brand.pressed.connect(_show_main_menu_or_title)
	top_row.add_child(brand)
	var native_badge := _pill("GROUND-UP C++ + GODOT", FMUITheme.MINT, Color("#102b2b"))
	top_row.add_child(native_badge)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	title_status = _label("CHECKING IMPORTED DATA", 10, FMUITheme.MUTED)
	top_row.add_child(_pill_control(title_status, Color("#142033"), Color("#30415c")))

	app_main_panel = PanelContainer.new()
	app_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_main_panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#0b1322e6"), 17, Color("#25344b"), 1, 0, 0))
	column.add_child(app_main_panel)
	screen_host = MarginContainer.new()
	screen_host.name = "NativeScreenHost"
	screen_host.add_theme_constant_override("margin_left", 28)
	screen_host.add_theme_constant_override("margin_right", 28)
	screen_host.add_theme_constant_override("margin_top", 24)
	screen_host.add_theme_constant_override("margin_bottom", 24)
	app_main_panel.add_child(screen_host)


func _clear_screen() -> void:
	_update_music.call_deferred()
	native_table = null
	command_panel = null
	_set_retail_duel_mode(false)
	for child in screen_host.get_children():
		screen_host.remove_child(child)
		child.queue_free()


func _set_retail_duel_mode(enabled: bool) -> void:
	if app_shell == null or app_topbar == null or app_main_panel == null or screen_host == null:
		return
	app_topbar.visible = not enabled
	var outer_margin := 0 if enabled else 28
	var outer_vertical_margin := 0 if enabled else 24
	app_shell.add_theme_constant_override("margin_left", outer_margin)
	app_shell.add_theme_constant_override("margin_right", outer_margin)
	app_shell.add_theme_constant_override("margin_top", outer_vertical_margin)
	app_shell.add_theme_constant_override("margin_bottom", outer_vertical_margin)
	var screen_margin := 0 if enabled else 28
	var screen_vertical_margin := 0 if enabled else 24
	screen_host.add_theme_constant_override("margin_left", screen_margin)
	screen_host.add_theme_constant_override("margin_right", screen_margin)
	screen_host.add_theme_constant_override("margin_top", screen_vertical_margin)
	screen_host.add_theme_constant_override("margin_bottom", screen_vertical_margin)
	if enabled:
		app_main_panel.add_theme_stylebox_override("panel", FMUITheme.box(Color.BLACK, 0, Color("#d4b45c"), 0, 0, 0))
	else:
		app_main_panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#0b1322e6"), 17, Color("#25344b"), 1, 0, 0))


## The signs and the movie before the title. False when the import has none.
func _show_opening(signs: bool) -> bool:
	var opening := FMOpeningMovie.new()
	if not cache_valid or not _retail_title_ready() or not opening.configure(cache_dir,_find_importer(),signs):
		opening.free()
		return false
	_clear_screen()
	_set_retail_duel_mode(true)
	opening.sound = sound
	opening.smooth = graphics!="original"
	opening.finished.connect(func(skipped: bool): _show_title("rise" if skipped else "flash"),CONNECT_DEFERRED)
	screen_host.add_child(opening)
	return true


func _show_title(how := "") -> void:
	profile_menu_index = -1
	duel_context = "free_duel"
	if not _retail_title_ready():
		_show_native_hub()
		return
	_clear_screen()
	_set_retail_duel_mode(true)
	var black := ColorRect.new()
	black.name = "NativeExactRetailTitleScreen"
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_host.add_child(black)
	var title := FMRetailTitleScreen.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.configure(retail_ui)
	title.sound = sound
	title.start_pressed.connect(_show_retail_main_menu.bind(-1,"slide"))
	title.attract = opens_with_movie
	title.idled.connect(func():
		if not _show_opening(false):
			_show_title("rise"))
	black.add_child(title)
	if how=="flash":
		title.flash()
	elif how=="rise":
		FMPageCurtain.rise(title)


## `how` is how the menu comes on screen: at once, with its rows sliding in, or
## after the picture behind them has faded in.
func _show_retail_main_menu(profile_index := -1, how := "") -> void:
	var echoes: Array = retail_main_menu.echoes if how=="slide" and is_instance_valid(retail_main_menu) else []
	profile_menu_index = profile_index
	if not _retail_main_menu_ready():
		_show_native_hub()
		return
	_clear_screen()
	_set_retail_duel_mode(true)
	var black := ColorRect.new()
	black.name = "NativeRetailMainMenuScreen"
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_host.add_child(black)
	retail_main_menu = FMRetailMainMenu.new()
	retail_main_menu.sound = sound
	retail_main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	retail_main_menu.profile = profile_index>=0
	retail_main_menu.configure(retail_ui)
	if retail_main_menu.profile:
		retail_main_menu.action_confirmed.connect(_on_profile_action)
		retail_main_menu.profile_closed.connect(_close_profile)
	else:
		retail_main_menu.action_confirmed.connect(_on_retail_main_menu_action)
	retail_main_menu.developer_hub_requested.connect(_show_native_hub)
	black.add_child(retail_main_menu)
	retail_main_menu.playable = _native_ready()
	if profile_index>0:
		retail_main_menu.point_at(profile_index)
	if how:
		retail_main_menu.arrive(how=="fade",echoes)


func _close_profile() -> void:
	_show_retail_main_menu(-1,"slide")
	retail_main_menu.point_at(1)


func _load_profile(index := 0, how := "") -> void:
	var state := _campaign_command("status")
	if not state.ok:
		_show_bridge_error("Could not load campaign",state)
		return
	if state.campaign_id!="native:story-v2" or not state.phase in ["story","complete"]:
		_present_campaign_response(state,true)
		return
	if state.get("rematch") is Dictionary:
		_open_rematch(state)
		return
	campaign_state = state
	_show_retail_main_menu(index,how)


func _on_profile_action(action_id: String) -> void:
	profile_menu_index = retail_main_menu.selected_index()
	match action_id:
		"campaign":
			profile_menu_index = -1
			_continue_campaign()
		"free_duel":
			_show_rematch_grid()
		"build_deck":
			_campaign_deck()
		"library":
			_show_library()
		"password":
			_show_password()
		"save":
			_ask_memory_card(true)


## LOAD and SAVE in the menu.
func _ask_memory_card(saving: bool) -> void:
	var page := FMSaveBox.new()
	var job := func() -> String:
		var state := _campaign_command("status")
		if not saving:
			return "" if state.ok else "ILLEGAL DATA!"
		if not state.ok or state.get("revision")!=campaign_state.get("revision"):
			return "SAVE INCOMPLETE!"
		return ""
	if not page.configure(cache_dir,saving,job):
		page.free()
		if saving:
			_confirm_saved_story()
		else:
			_load_profile()
		return
	page.sound = sound
	page.empty = not saving and not FileAccess.file_exists(_campaign_path())
	page.finished.connect(func(done: bool):
		page.queue_free()
		if done and not saving:
			retail_main_menu.depart(_load_profile.bind(0,"slide"),false)
		elif is_instance_valid(retail_main_menu) and retail_main_menu.is_inside_tree():
			retail_main_menu.grab_focus()
		else:
			var story := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
			if story:
				story.parting = false)
	var shop := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
	if shop:
		# The shop waits behind the box.
		shop.parting = true
	screen_host.add_child(page)


func _show_library() -> void:
	var page := preload("res://controls/library_screen.gd").new()
	if not page.configure(campaign_state,cache_dir,cards):
		page.free()
		_show_card_library()
		return
	page.sound = sound
	page.closed.connect(_load_profile.bind(3,"fade"))
	page.desktop_requested.connect(_show_card_library,CONNECT_DEFERRED)
	_clear_screen()
	_set_retail_duel_mode(true)
	screen_host.add_child(page)


func _show_rematch_grid(initial := 0) -> void:
	var grid := preload("res://controls/free_duel_grid.gd").new()
	grid.prompt = not initial
	if not grid.configure(cache_dir,duelists,campaign_state,initial):
		grid.free()
		_set_retail_main_menu_notice("FREE DUEL ASSETS UNAVAILABLE")
		return
	grid.sound = sound
	grid.closed.connect(_load_profile.bind(1,"fade"))
	grid.deck_requested.connect(_campaign_deck)
	grid.selected.connect(_prepare_rematch)
	_show_profile_panel(grid)


## The deck is shown once more before a Free Duel, as before a story duel.
func _prepare_rematch(id: String) -> void:
	var list := preload("res://controls/story_deck.gd").new()
	var save := func(ids: Array) -> String:
		if ids!=list.original:
			var changed := bridge.equip_deck(cache_dir,_campaign_path(),int(campaign_state.revision),ids,story_manifest)
			if not changed.ok:
				return _bridge_message(changed)
			campaign_state = changed
		var next := bridge.profile_duel(cache_dir,_campaign_path(),int(campaign_state.revision),"challenge",id)
		if not next.ok:
			return _bridge_message(next)
		_open_rematch(next)
		return ""
	list.before_duel = true
	list.side = 1
	if not list.configure(campaign_state,cache_dir,cards,_duel_definition,save):
		list.free()
		_challenge(id)
		return
	_clear_screen()
	_set_retail_duel_mode(true)
	list.name = "BattlePreparation"
	list.sound = sound
	screen_host.add_child(list)


func _challenge(id: String) -> void:
	var response := bridge.profile_duel(cache_dir,_campaign_path(),int(campaign_state.revision),"challenge",id)
	if response.ok:
		_open_rematch(response)
	else:
		_show_bridge_error("Free Duel could not start",response)


func _open_rematch(state: Dictionary) -> void:
	profile_menu_index = 1
	duel_context = "rematch"
	campaign_state = state
	event_history.clear()
	_consume_duel_result(state.rematch)
	_show_duel_board()


func _leave_rematch() -> void:
	var response := bridge.profile_duel(cache_dir,_campaign_path(),int(campaign_state.revision),"leave")
	if not response.ok:
		_show_bridge_error("Could not leave Free Duel",response)
		return
	duel_context = "free_duel"
	campaign_state = response
	_show_rematch_grid(_duelist_index(str(current_duel.opponent_id))+1)


func _show_password() -> void:
	var panel := preload("res://controls/password_screen.gd").new()
	if not panel.configure(cache_dir,cards,campaign_state):
		panel.free()
		_set_retail_main_menu_notice("PASSWORD ASSETS UNAVAILABLE")
		return
	panel.sound = sound
	panel.closed.connect(_load_profile.bind(4,"fade"))
	panel.purchase.connect(func(code: String):
		var path := story_session if not story_session.is_empty() else _campaign_path()
		var status := bridge.exchange(cache_dir,path,int(campaign_state.revision),code,story_manifest)
		if status.ok:
			campaign_state = status
		else:
			_show_bridge_error("Exchange failed",status)
		panel.purchased(status))
	_show_profile_panel(panel)


func _show_profile_panel(panel: TextureRect) -> void:
	_clear_screen()
	_set_retail_duel_mode(true)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	screen_host.add_child(aspect)
	aspect.add_child(panel)


func _show_main_menu_or_title() -> void:
	if _uses_studio():
		_show_studio()
		return
	if profile_menu_index>=0:
		_load_profile(profile_menu_index)
	elif _retail_main_menu_ready():
		_show_retail_main_menu()
	else:
		_show_title()


func _on_retail_main_menu_action(action_id: String) -> void:
	match action_id:
		"new_game":
			if _native_ready():
				_show_retail_name_entry()
			else:
				_show_data_setup()
		"load":
			if not _native_ready():
				_set_retail_main_menu_notice("NATIVE DATA SETUP REQUIRED  ·  ESC FOR SETUP")
			else:
				_ask_memory_card(false)
		"2p_duel":
			_start_two_player("2p_duel")
		"trade":
			_start_two_player("trade")
		"option":
			_graphics_options()
		_:
			_set_retail_main_menu_notice("UNSUPPORTED NATIVE MENU ACTION")


func _start_two_player(mode: String) -> void:
	if _native_ready():
		two_player.start(mode)
	else:
		_set_retail_main_menu_notice("NATIVE DATA SETUP REQUIRED  ·  ESC FOR SETUP")


func _register_display(node: Node) -> void:
	# Only scale the completed frame. Internal sprite atlases and raw
	# subviewports must retain their original samples and geometry.
	if node.has_method("refresh_graphics"):
		node.add_to_group("fm_graphics")
	if node is FMDuelScreen or node is FMOpeningStory or (node is TextureRect and node.name in [
			"DeckFramebuffer","LibraryFramebuffer","EndingFramebuffer","FreeDuelFramebuffer","PasswordFramebuffer","RetailTitleFramebuffer","RetailMainMenuFramebuffer","NameEntryFramebuffer","NativeTitleRetailArt","MemoryCardFramebuffer","TradeFramebuffer","DuelRulesFramebuffer","VersusResultsFramebuffer","DropCountFramebuffer","SignFramebuffer"]):
		node.add_to_group("fm_final_display")
		_dress(node)
	elif node is FMRetailCardView:
		node.add_to_group("fm_card_display")
		node.texture_filter = _card_filter()


func _card_filter() -> CanvasItem.TextureFilter:
	match graphics:
		"remastered": return CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		"modern": return CanvasItem.TEXTURE_FILTER_LINEAR
	return CanvasItem.TEXTURE_FILTER_NEAREST


# The smoothing shader is also what Remastered falls back to, for a
# picture that has no remastered textures.
func _dress(display: CanvasItem) -> void:
	var smooth := graphics!="original"
	if display.has_meta("card_art"):
		var drawing: TextureRect = display
		var remastered := FMHdScreens.artwork(cache_dir,int(display.get_meta("card_art")),true)
		drawing.texture = remastered if remastered else display.get_meta("original_art")
		drawing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if remastered else CanvasItem.TEXTURE_FILTER_NEAREST
		smooth = smooth and not remastered
	display.material = modern_material if smooth else null


func _set_graphics(profile: String) -> void:
	if profile=="remastered" and not FMHdPack.open():
		return
	graphics = profile
	_apply_graphics()
	var saved := AppSettings.save({"graphics_profile":graphics})
	if saved != OK:
		_show_bridge_error("Graphics changed for this session only",{"error":{"message":error_string(saved)}})


func _apply_graphics() -> void:
	var before := FMDuelRaster.remaster
	FMDuelRaster.remaster = graphics=="remastered" and FMHdPack.open()
	for display in get_tree().get_nodes_in_group("fm_final_display"):
		if not FMDuelRaster.remaster:
			FMHdView.attach(display,null)
		_dress(display)
	for card in get_tree().get_nodes_in_group("fm_card_display"):
		card.texture_filter = _card_filter()
	if before!=FMDuelRaster.remaster:
		get_tree().call_group("fm_graphics","refresh_graphics")
		if before:
			FMHdView.forget()
			FMHdPack.rest()


# F4 compares the original picture with the best one installed.
func _next_graphics() -> String:
	if graphics!="original":
		return "original"
	return "remastered" if FMHdPack.open() else "modern"


func _set_music(profile: String) -> void:
	sound.set_remastered(profile=="remastered")
	var saved := AppSettings.save({"music_profile":profile})
	if saved!=OK:
		_show_bridge_error("Music changed for this session only",{"error":{"message":error_string(saved)}})


func _graphics_options() -> void:
	var panel := AcceptDialog.new()
	panel.title = "Options   /   F4 graphics   ·   F9 music"
	panel.get_ok_button().text = "Done"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",12)
	box.custom_minimum_size.x = 540
	panel.add_child(box)
	var installed := FMHdPack.open()
	var group := ButtonGroup.new()
	var current: Button
	box.add_child(_label("GRAPHICS",14,FMUITheme.MUTED))
	for item in [
			["original","ORIGINAL","Sharp PS1 pixels   ·   4:3"],
			["modern","SMOOTHED","The original pictures with softer edges   ·   4:3"],
			["remastered","REMASTERED","AI-upscaled cards, text, scenery and monsters   ·   4:3" if installed else "Needs the texture pack made from your disc. See README."]]:
		var button := _menu_button(item[1],item[2])
		button.name = "Graphics"+str(item[0]).capitalize()
		button.toggle_mode = true
		button.button_group = group
		button.disabled = item[0]=="remastered" and not installed
		box.add_child(button)
		button.button_pressed = graphics==item[0]
		if graphics==item[0]:
			current = button
		button.pressed.connect(_set_graphics.bind(item[0]))
	box.add_child(_label("MUSIC",14,FMUITheme.MUTED))
	var songs := ButtonGroup.new()
	for item in [
			["original","ORIGINAL","As the console's sound chip plays it"],
			["remastered","REMASTERED","The same notes with clearer instruments and a fuller hall"]]:
		var button := _menu_button(item[1],item[2])
		button.name = "Music"+str(item[0]).capitalize()
		button.toggle_mode = true
		button.button_group = songs
		button.button_pressed = sound.remastered==(item[0]=="remastered")
		button.pressed.connect(_set_music.bind(item[0]))
		box.add_child(button)
	box.add_child(_label("All use your own game data. No change to gameplay or saves.",14,FMUITheme.MUTED))
	panel.visibility_changed.connect(func():
		if not panel.visible:
			panel.queue_free()
	)
	add_child(panel)
	panel.popup_centered()
	if current and not current.disabled:
		current.grab_focus()


func _set_retail_main_menu_notice(message: String) -> void:
	if retail_main_menu != null and is_instance_valid(retail_main_menu):
		retail_main_menu.set_notice(message)


func _show_native_hub() -> void:
	profile_menu_index = -1
	_clear_screen()
	var layout := HBoxContainer.new()
	layout.name = "NativeTitleScreen"
	layout.add_theme_constant_override("separation", 34)
	screen_host.add_child(layout)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	layout.add_child(left)
	left.add_child(_label("ORIGINAL PLAYSTATION DUEL RPG · REBUILT NATIVELY", 10, FMUITheme.GOLD))
	var heading := _label("YU-GI-OH!\nFORBIDDEN MEMORIES", 48, FMUITheme.INK)
	heading.name = "NativeGameTitle"
	left.add_child(heading)
	left.add_child(_label("NATIVE EDITION", 19, FMUITheme.MINT))
	var promise := _label("An independently written desktop reimplementation powered by data extracted from your own original disc. After import, the game launches and plays directly on your computer.", 14, FMUITheme.MUTED)
	promise.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	promise.custom_minimum_size = Vector2(0, 62)
	left.add_child(promise)

	var status_panel := _panel(FMUITheme.MINT if cache_valid and bridge.available() else FMUITheme.GOLD)
	left.add_child(status_panel)
	var status_box := _panel_column(status_panel, 14)
	status_box.add_child(_label("NATIVE PLAYER STATUS", 10, FMUITheme.MINT if cache_valid and bridge.available() else FMUITheme.GOLD))
	if cache_valid:
		status_box.add_child(_label("RETAIL DATA READY  ·  %d cards  ·  %d duelists  ·  %s fusions" % [cards.size(), duelists.size(), _format_number(int(_summary_count("fusions")))], 13, FMUITheme.INK))
		status_box.add_child(_label("PRIVATE CACHE  ·  " + cache_dir, 10, FMUITheme.DIM))
	else:
		status_box.add_child(_label("Connect the private retail-data cache created from your own USA BIN/CUE.", 13, FMUITheme.MUTED))
	if not bridge.available():
		status_box.add_child(_label("Native engine helper is missing from this build.", 11, FMUITheme.RED))

	var menu := VBoxContainer.new()
	menu.name = "NativeMainMenu"
	menu.add_theme_constant_override("separation", 9)
	left.add_child(menu)
	var new_game := _menu_button("NEW GAME", "Start the opening chapter with the original name screen")
	new_game.name = "NativeNewGameButton"
	new_game.disabled = not _native_ready()
	new_game.pressed.connect(_show_retail_name_entry if retail_ui_status.get("name_entry_ready",false) else _show_new_campaign)
	menu.add_child(new_game)
	var continue_campaign := _menu_button("CONTINUE", "Resume your saved native campaign")
	continue_campaign.name = "ContinueNativeCampaignButton"
	continue_campaign.disabled = not _native_ready() or not FileAccess.file_exists(_campaign_path())
	continue_campaign.pressed.connect(_continue_campaign)
	menu.add_child(continue_campaign)
	var free_duel := _menu_button("FREE DUEL", "39 opponents   ·   3 model   ·   S 3D attack   ·   E end turn   ·   F1 commands")
	free_duel.name = "NativeFreeDuelButton"
	free_duel.disabled = not _native_ready()
	free_duel.pressed.connect(_show_free_duel)
	menu.add_child(free_duel)
	var library := _menu_button("CARD LIBRARY", "Browse all extracted retail cards and artwork")
	library.name = "NativeCardLibraryButton"
	library.disabled = not cache_valid
	library.pressed.connect(_show_card_library)
	menu.add_child(library)
	var deck := _menu_button("DECK", "Inspect the native player deck and active session")
	deck.name = "NativeDeckButton"
	deck.disabled = not cache_valid
	deck.pressed.connect(_show_deck)
	menu.add_child(deck)
	var data_setup := _menu_button("IMPORTED DATA", "Choose or rebuild the private retail cache")
	data_setup.name = "NativeDataSetupButton"
	data_setup.pressed.connect(_show_data_setup)
	menu.add_child(data_setup)
	var retail_trace := _menu_button("RETAIL UI TRACE", "View the disc-derived dialogue frame, glyphs, and prompt at native coordinates")
	retail_trace.name = "NativeRetailUiTraceButton"
	retail_trace.disabled = not retail_ui_valid
	retail_trace.pressed.connect(_show_retail_ui_trace)
	menu.add_child(retail_trace)

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(390, 0)
	right.add_theme_stylebox_override("panel", FMUITheme.box(Color("#111d30"), 16, Color("#3b4b66"), 1, 22, 20))
	layout.add_child(right)
	var art_box := VBoxContainer.new()
	art_box.alignment = BoxContainer.ALIGNMENT_CENTER
	art_box.add_theme_constant_override("separation", 12)
	right.add_child(art_box)
	var unlocked := _studio_unlocked()
	var studio_button := _menu_button("CARD STUDIO   ·   F2" if unlocked else "CARD STUDIO   ·   LOCKED",
		"Cards, fusions, decks, rivals and pack campaigns" if unlocked else "Beat the campaign to open it")
	studio_button.name = "NativeCardStudioButton"
	studio_button.pressed.connect(_open_studio)
	art_box.add_child(studio_button)
	var display := _menu_button("GRAPHICS & MUSIC   ·   F4   F9", "Original or remastered")
	display.pressed.connect(_graphics_options)
	art_box.add_child(display)
	var autosaves := _menu_button("AUTOSAVES   ·   F7", "Go back to the end of an earlier duel")
	autosaves.name = "NativeAutosavesButton"
	autosaves.disabled = not _native_ready()
	autosaves.pressed.connect(_show_autosaves)
	art_box.add_child(autosaves)
	var memory_cards := _menu_button("MEMORY CARDS   ·   F8", "Player 2's save for 2P DUEL and TRADE")
	memory_cards.name = "NativeMemoryCardsButton"
	memory_cards.disabled = not _native_ready()
	memory_cards.pressed.connect(_show_memory_cards)
	art_box.add_child(memory_cards)
	var art := _card_art("retail:0001", Vector2(330, 350))
	art.name = "NativeTitleRetailArt"
	art_box.add_child(art)
	art_box.add_child(_label("#001  ·  BLUE-EYES WHITE DRAGON", 12, FMUITheme.GOLD))
	art_box.add_child(_label("Retail art is loaded locally from your private import and is never included in the application package.", 11, FMUITheme.MUTED))
	_refresh_status()


func _show_retail_ui_trace() -> void:
	if not retail_ui_valid:
		_show_data_setup()
		return
	_clear_screen()
	_set_retail_duel_mode(true)
	var black := ColorRect.new()
	black.name = "NativeExactRetailUiTraceScreen"
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_host.add_child(black)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.add_child(center)
	var dialogue := FMRetailStoryDialogue.new()
	dialogue.name = "NativeExactRetailDialogue"
	dialogue.custom_minimum_size = Vector2(960, 720)
	dialogue.configure(retail_ui, PackedStringArray([
		"RETAIL UI TRACE VERIFIED",
		"DISC-DERIVED FRAME + FONT",
		"ESC RETURNS TO NATIVE HUB",
	]))
	center.add_child(dialogue)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or (studio != null and studio.visible):
		return
	if event.keycode == KEY_F2 or (event.keycode == KEY_ESCAPE and _uses_studio()):
		_open_studio()
	elif event.keycode == KEY_ESCAPE:
		if screen_host.get_child_count() > 0 and screen_host.get_child(0) is FMRetailNameEntry:
			return
		_show_native_hub()
	else:
		return
	get_viewport().set_input_as_handled()


func _show_retail_name_entry() -> void:
	if not bool(retail_ui_status.get("name_entry_ready", false)):
		_set_retail_main_menu_notice("NAME SCREEN ASSETS REQUIRED  ·  ESC → DATA SETUP → IMPORT / VERIFY")
		return
	_clear_screen()
	_set_retail_duel_mode(true)
	var editor := FMRetailNameEntry.new()
	editor.configure(retail_ui)
	editor.sound = sound
	editor.name_confirmed.connect(func(profile_name: String) -> void:
		ask_drops(editor, func(drops: int, page: Control) -> void:
			_request_campaign_values(profile_name, int(AppSettings.data.get("campaign_seed", 19991209)), page, drops))
	)
	editor.canceled.connect(_show_retail_main_menu)
	screen_host.add_child(editor)
	editor.arrive()


## The page after the name: how many cards each won duel brings. `then` gets
## the number and the page, which can take the answer back.
func ask_drops(editor: FMRetailNameEntry, then: Callable) -> void:
	var page := preload("res://controls/drop_count.gd").new()
	if not page.configure(cache_dir):
		page.free()
		then.call(1,editor)
		return
	page.sound = sound
	page.chosen.connect(func(drops: int) -> void: then.call(drops,page))
	page.canceled.connect(func() -> void:
		page.queue_free()
		editor.show()
		editor.resume_editing())
	editor.hide()
	screen_host.add_child(page)
	FMPageCurtain.rise(page)


func _show_new_campaign() -> void:
	if not _native_ready():
		_show_data_setup()
		return
	_clear_screen()
	var column := _scroll_column("NativeNewGameScreen")
	_screen_header(column, "NEW GAME", "Create a native campaign profile", "Start the story in the palace. Your deck, choices, duels and rewards are saved automatically.")
	column.add_child(_callout("CAMPAIGN SEED", "Use the same seed to repeat the starting deal. Beating the campaign opens Card Studio, where you can make your own cards and opponents.", FMUITheme.GOLD))
	var panel := _panel(FMUITheme.MINT)
	column.add_child(panel)
	var box := _panel_column(panel, 18)
	box.add_child(_label("CAMPAIGN PROFILE", 10, FMUITheme.MINT))
	box.add_child(_label("Name your duelist", 25, FMUITheme.INK))
	campaign_profile_edit = LineEdit.new()
	campaign_profile_edit.name = "NativeCampaignProfileName"
	campaign_profile_edit.placeholder_text = "DUELIST"
	campaign_profile_edit.max_length = 24
	campaign_profile_edit.text = str(AppSettings.data.get("player_name", "DUELIST"))
	box.add_child(campaign_profile_edit)
	var seed_row := HBoxContainer.new()
	box.add_child(seed_row)
	seed_row.add_child(_label("CAMPAIGN SEED", 10, FMUITheme.DIM))
	campaign_seed_spin = SpinBox.new()
	campaign_seed_spin.name = "NativeCampaignSeed"
	campaign_seed_spin.min_value = 0
	campaign_seed_spin.max_value = 4294967295.0
	campaign_seed_spin.step = 1
	campaign_seed_spin.value = float(int(AppSettings.data.get("campaign_seed", 19991209)))
	campaign_seed_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(campaign_seed_spin)
	var drops_row := HBoxContainer.new()
	box.add_child(drops_row)
	drops_row.add_child(_label("CARDS FOR EACH WIN", 10, FMUITheme.DIM))
	campaign_drops_spin = SpinBox.new()
	campaign_drops_spin.name = "NativeCampaignDrops"
	campaign_drops_spin.min_value = 1
	campaign_drops_spin.max_value = 15
	campaign_drops_spin.value = 1
	campaign_drops_spin.tooltip_text = "This cannot be changed later."
	campaign_drops_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drops_row.add_child(campaign_drops_spin)
	var start := Button.new()
	start.name = "StartNativeCampaignButton"
	start.text = "BEGIN NATIVE CAMPAIGN"
	start.custom_minimum_size = Vector2(0, 48)
	start.add_theme_color_override("font_color", Color("#071511"))
	start.add_theme_stylebox_override("normal", FMUITheme.box(FMUITheme.MINT, 9, FMUITheme.MINT, 1, 14, 9))
	start.pressed.connect(_request_start_new_campaign)
	box.add_child(start)
	campaign_status_label = _label("SAVE  ·  " + _campaign_path(), 10, FMUITheme.DIM)
	campaign_status_label.name = "NativeCampaignCreateStatus"
	campaign_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(campaign_status_label)
	column.add_child(_back_button())


func _request_start_new_campaign() -> void:
	var profile_name := campaign_profile_edit.text.strip_edges() if is_instance_valid(campaign_profile_edit) else ""
	if profile_name.is_empty():
		campaign_status_label.text = "PROFILE NAME REQUIRED"
		return
	var seed := int(campaign_seed_spin.value) if is_instance_valid(campaign_seed_spin) else 19991209
	_request_campaign_values(profile_name, seed, null, _chosen_drops())


func _chosen_drops() -> int:
	return int(campaign_drops_spin.value) if is_instance_valid(campaign_drops_spin) else 1


# `editor` is the page to return to when the new game does not begin.
func _request_campaign_values(profile_name: String, seed: int, editor: Control = null, drops := 1) -> void:
	if not FileAccess.file_exists(_campaign_path()):
		_start_campaign_values(profile_name, seed, editor, drops)
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Replace native campaign?"
	dialog.dialog_text = "Beginning a new campaign replaces the current campaign profile at this save slot. The current one is kept under Autosaves (F7)."
	dialog.ok_button_text = "BEGIN NEW GAME"
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		_start_campaign_values(profile_name, seed, editor, drops)
	)
	dialog.canceled.connect(func() -> void:
		dialog.queue_free()
		if is_instance_valid(editor):
			editor.resume_editing()
	)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 220))


func _start_new_campaign() -> void:
	var profile_name := campaign_profile_edit.text.strip_edges() if is_instance_valid(campaign_profile_edit) else "DUELIST"
	if profile_name.is_empty():
		campaign_status_label.text = "PROFILE NAME REQUIRED"
		campaign_status_label.add_theme_color_override("font_color", FMUITheme.RED)
		return
	var seed := int(campaign_seed_spin.value) if is_instance_valid(campaign_seed_spin) else 19991209
	_start_campaign_values(profile_name, seed, null, _chosen_drops())


func _start_campaign_values(profile_name: String, seed: int, editor: Control = null, drops := 1) -> void:
	# The new profile replaces this slot, so keep the finished duels in it.
	if FileAccess.file_exists(_campaign_path()):
		var replaced := bridge.campaign_status(cache_dir,_campaign_path())
		campaign_state = replaced if replaced.ok else {}
		if not _checkpoint("Before starting a new game"):
			_show_bridge_error("The current campaign could not be kept",{"error":{"message":autosave.last_error}})
			if is_instance_valid(editor):
				editor.resume_editing()
			return
	var result := bridge.new_campaign(cache_dir, profile_name, seed, _campaign_path(), true, drops)
	if not bool(result.get("ok", false)):
		_show_bridge_error("Campaign could not start", result)
		if is_instance_valid(editor):
			editor.resume_editing()
		return
	AppSettings.save({"player_name": profile_name, "campaign_seed": seed})
	event_history.clear()
	if is_instance_valid(editor) and editor.is_visible_in_tree():
		# The page goes dark before the story begins.
		campaign_state = result
		sound.cue("leave")
		FMPageCurtain.fall(editor).finished.connect(_present_campaign_response.bind(result))
	else:
		_present_campaign_response(result)


func _continue_campaign() -> void:
	if not _native_ready() or not FileAccess.file_exists(_campaign_path()):
		_show_new_campaign()
		return
	var result := bridge.campaign_status(cache_dir, _campaign_path())
	if not bool(result.get("ok", false)):
		_show_bridge_error("Could not load native campaign", result)
		return
	event_history.clear()
	if result.get("rematch") is Dictionary:
		_open_rematch(result)
		return
	_present_campaign_response(result,true)


const PAGE_SCORES := {"FreeDuelFramebuffer":44,"PasswordFramebuffer":53,"CardLibrary":45,"RetailNameEntry":1,"DropCount":1}


func _update_music() -> void:
	# The pages of the menu have a piece of their own, as on the disc.
	var deck := get_node_or_null("CampaignDeck")
	if screen_host.has_node("BattlePreparation") or (deck and deck.visible):
		sound.score(14)
		return
	for page in PAGE_SCORES:
		if screen_host.find_child(page,true,false):
			sound.score(PAGE_SCORES[page])
			return
	if screen_host.find_child("EndingFramebuffer",true,false):
		sound.score(51)
		return
	if screen_host.has_node("NativeRetailMainMenuScreen") or screen_host.has_node("NativeExactRetailTitleScreen"):
		sound.score(0)
		return
	sound.expect(42 if native_table and is_instance_valid(native_table) or two_player.score()==39 else -1)
	if native_table and is_instance_valid(native_table):
		if native_table.hushed():
			sound.score(-1,sound.HUSH)
		elif native_table.phase=="animation" and not native_table.clips.is_empty() and native_table.clips[0].kind=="model":
			sound.score(42)
		else:
			sound.score(sound.duel_score(str(current_duel.get("opponent_id",""))))
		return
	if two_player.hushed():
		sound.score(-1,sound.HUSH)
		return
	if two_player.score()>=0:
		sound.score(two_player.score())
		return
	var gallery := screen_host.find_child("LibraryMonster",true,false) as FMDuelScreen
	if gallery:
		sound.score(42 if gallery.phase=="animation" else 32)
		return
	var story := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
	sound.score(story.music_id() if story else -1)


func _present_campaign_response(result: Dictionary, resume := false, after_defeat := false, after_report := false) -> void:
	campaign_state = result
	autosave.flush_notice()
	var campaign_events: Variant = result.get("events", [])
	if not after_report and typeof(campaign_events) == TYPE_ARRAY:
		for event: Variant in campaign_events:
			if typeof(event) == TYPE_DICTIONARY:
				event_history.append(event)
	var phase := str(result.get("phase", "story"))
	var nested: Variant = result.get("duel", null)
	var replay_ending: bool = phase=="complete" and resume and result.campaign_id=="native:story-v2"
	studio_news = _note_ending(result) or studio_news
	if phase=="complete" and result.campaign_id=="native:story-v2" and not replay_ending:
		_show_credits()
		return
	var gate: bool = phase=="reward" and result.available_choices.size()==2 and result.available_choices[1].id in ["retreat","left","ignore"]
	var show_result: bool = phase in ["reward","failed"] and not gate and result.campaign_id=="native:story-v2"
	if (phase=="story" or gate or show_result or replay_ending) and result.campaign_id in ["native:egypt-opening-v1","native:story-v2"]:
		var story := FMOpeningStory.new()
		var presentation := result
		if replay_ending:
			presentation = {"node":{"id":"native:story-v2:epilogue"}, "profile_name":result.profile_name, "available_choices":[{"id":"title"}]}
		var defeat := FMCampaignPages.defeat_scene(result)
		var taunt: bool = phase=="failed" and not after_defeat and result.campaign_id=="native:story-v2" and FMCampaignPages.GROUPS.has(defeat)
		if taunt:
			presentation = {"node":{"id":"native:story-v2:"+defeat},"profile_name":result.profile_name,"available_choices":[{"id":"continue"}]}
		# A fresh victory can be followed by a script prompt, even when
		# the phase remains Reward (e.g. each labyrinth junction).
		var victory: bool = phase=="reward" and not after_report and nested is Dictionary and (not gate or
			(result.get("transition") is Dictionary and result.transition.from_phase=="duel"))
		var loss: bool = phase=="failed" and not after_report and not after_defeat and nested is Dictionary
		var report := (victory or loss) and story.configure_report(cache_dir,nested,_duel_definition)
		story.staged = story_steps and not report
		var configured := report or (story.configure_result(cache_dir,result,_duel_definition) if show_result and not taunt else story.configure(cache_dir,presentation))
		if configured:
			var previous := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
			if not resume and story.scene_id.begins_with("valley"):
				story.begin_chamber(previous)
			if not resume and not report:
				story.follow(previous)
			_clear_screen()
			_set_retail_duel_mode(true)
			var aspect := AspectRatioContainer.new()
			aspect.ratio = 4.0/3.0
			screen_host.add_child(aspect)
			story.name = "OpeningStory"
			story.sound = sound
			story.begin_prologue()
			if not resume and story.city:
				var source := str(result.transition.get("from_node_id","")) if result.get("transition") is Dictionary else ""
				story.begin_city(source=="native:story-v2:escape",source=="native:story-v2:ruins")
			aspect.add_child(story)
			if report:
				story.advance.connect(func(_id: String):
					if result.available_choices.size()==1:
						_choose_campaign(result.available_choices[0].id)
					else:
						_present_campaign_response(result,false,false,true))
			elif taunt:
				story.advance.connect(func(_id: String): _present_campaign_response(result,false,true,true))
			elif replay_ending:
				story.advance.connect(func(_id: String): _show_credits())
			else:
				story.advance.connect(_choose_campaign)
			story.deck_requested.connect(_campaign_deck)
			story.return_requested.connect(_show_studio if _uses_studio() else _load_profile.bind(0,"slide" if story.staged else ""))
			story.save_requested.connect(_ask_memory_card.bind(true) if story.staged else _confirm_saved_story)
			return
		story.free()
	if phase == "duel" and typeof(nested) == TYPE_DICTIONARY:
		# The cards stay where they are as long as the same duel goes on.
		var answered: Variant = result.get("table")
		var goes_on: bool = duel_context=="campaign" and native_table!=null and is_instance_valid(native_table) and answered is Dictionary and answered.state.get("winner")==null
		duel_context = "campaign"
		_consume_duel_result(nested)
		if goes_on:
			_render_duel_state()
		else:
			_show_duel_board()
	else:
		_show_campaign_location()


func _show_credits() -> void:
	var credits := preload("res://controls/ending_credits.gd").new()
	if not credits.configure(cache_dir):
		credits.free()
		_exit_ending()
		return
	credits.finished.connect(_exit_ending)
	_show_profile_panel(credits)


func _exit_ending() -> void:
	if not story_manifest.is_empty():
		_show_studio()
	else:
		_show_title()
		if studio_news:
			studio_news = false
			_studio_message("Card Studio is open","You have beaten the campaign!\nPress F2 to make your own cards, fusions, decks and opponents in Card Studio.")


func _confirm_saved_story() -> void:
	var check := _campaign_command("status")
	if not check.ok or check.get("revision")!=campaign_state.revision:
		_show_bridge_error("Campaign checkpoint could not be verified",check)
		return
	var story := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
	if story and story.page==story.shop_page:
		story.shop.panel = story.shop.Mode.SAVED
		story._render()
		return
	var confirmation := AcceptDialog.new()
	confirmation.title = "Card Shop"
	confirmation.dialog_text = "SAVE COMPLETE!    ·    " + str(check.profile_name)
	confirmation.confirmed.connect(confirmation.queue_free)
	confirmation.canceled.connect(confirmation.queue_free)
	add_child(confirmation)
	confirmation.popup_centered()


func _campaign_deck(desktop := false) -> void:
	if not campaign_state.get("phase") in ["story","complete"] or campaign_state.get("campaign_id")!="native:story-v2" or has_node("CampaignDeck"):
		return

	var path := story_session if not story_session.is_empty() else _campaign_path()
	var revision := int(campaign_state.revision)
	var save := func(cards_to_equip: Array) -> String:
		var response := bridge.equip_deck(cache_dir,path,revision,cards_to_equip,story_manifest)
		if not response.ok:
			return _bridge_message(response)
		campaign_state = response
		return ""
	if not desktop:
		var list := preload("res://controls/story_deck.gd").new()
		if list.configure(campaign_state,cache_dir,cards,_duel_definition,save):
			list.sound = sound
			list.desktop_requested.connect(func():
				list.tree_exited.connect(_campaign_deck.bind(true),CONNECT_ONE_SHOT|CONNECT_DEFERRED))
			list.closed.connect(_deck_closed)
			add_child(list)
			_update_music()
			return
		list.free()
	var dialog := preload("res://controls/campaign_deck.gd").new()
	dialog.configure(campaign_state,cache_dir,retail_ui,_duel_definition,save)
	add_child(dialog)
	dialog.popup_centered()


## Back to the page that opened the deck.
func _deck_closed() -> void:
	_update_music.call_deferred()
	var grid := screen_host.find_child("FreeDuelFramebuffer",true,false)
	if grid:
		grid.resume()
	elif is_instance_valid(retail_main_menu) and retail_main_menu.is_inside_tree() and retail_main_menu.profile:
		_load_profile(2,"fade")
	else:
		var story := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
		if story:
			story.resume()


func _show_campaign_location() -> void:
	_clear_screen()
	var column := _scroll_column("NativeCampaignScreen")
	var phase := str(campaign_state.get("phase", "story"))
	var profile_name := str(campaign_state.get("profile_name", "DUELIST"))
	_screen_header(column, "NATIVE CAMPAIGN  ·  " + phase.to_upper(), "Welcome, " + profile_name, "Campaign choices and progression below are supplied by fmcore and persist across application restarts.")
	var progress := GridContainer.new()
	progress.columns = 4
	progress.add_theme_constant_override("h_separation", 9)
	column.add_child(progress)
	progress.add_child(_mini_state("CHAPTER", str(int(campaign_state.get("chapter", 0))), FMUITheme.MINT))
	progress.add_child(_mini_state("STEP", str(int(campaign_state.get("index", 0))), FMUITheme.MINT))
	progress.add_child(_mini_state("DUELS WON", str(int(campaign_state.get("completed_duels", 0))), FMUITheme.GOLD))
	progress.add_child(_mini_state("REWARDS", str(int(campaign_state.get("rewards", []).size())), FMUITheme.GOLD))

	var node: Dictionary = campaign_state.get("node", {})
	var source_status := str(node.get("source_status", "provisional")).to_lower()
	var traced := source_status == "traced"
	var node_panel := _panel(FMUITheme.MINT if traced else FMUITheme.GOLD)
	column.add_child(node_panel)
	var node_box := _panel_column(node_panel, 20)
	node_box.add_child(_label("TRACED RETAIL STRUCTURE" if traced else "PROVISIONAL CAMPAIGN STRUCTURE", 10, FMUITheme.MINT if traced else FMUITheme.GOLD))
	node_box.add_child(_label(str(node.get("location", "Unknown location")), 13, FMUITheme.MUTED))
	node_box.add_child(_label(str(node.get("title", "Campaign node")), 29, FMUITheme.INK))
	var summary_text := str(node.get("summary", "No traced story summary is available for this node."))
	var summary_label := _label(summary_text, 14, FMUITheme.MUTED)
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node_box.add_child(summary_label)
	var provenance := str(node.get("provenance", "Campaign structure is pending runtime trace evidence."))
	node_box.add_child(_callout("SOURCE STATUS  ·  " + source_status.to_upper(), provenance + " No retail dialogue is invented by this presentation layer.", FMUITheme.MINT if traced else FMUITheme.GOLD))

	if phase == "reward":
		_build_campaign_reward(column)
	elif phase == "complete":
		var opening: bool = campaign_state.campaign_id=="native:egypt-opening-v1"
		column.add_child(_callout("OPENING CHECKPOINT" if opening else "CAMPAIGN MILESTONE COMPLETE", "This is the limit of this build, not the end of the game. Your progress is saved." if opening else "This versioned native campaign route is complete. Your profile, rewards, and verified progression remain saved.", FMUITheme.MINT))
	elif phase == "failed":
		if node.id=="native:story-v2:duel8":
			column.add_child(_callout("HEISHIN", "The story continues after this defeat. Your deck and progress are saved.", FMUITheme.GOLD))
		elif campaign_state.campaign_id=="native:story-v2":
			column.add_child(_callout("CAMPAIGN DUEL LOST", "Retry with your deck, or borrow a deck from the opponent’s pool for this duel only. The loaner is a native assist.", FMUITheme.RED))
		else:
			column.add_child(_callout("CAMPAIGN DUEL LOST", "Retry or return to the title without losing the existing profile.", FMUITheme.RED))

	campaign_choice_host = VBoxContainer.new()
	campaign_choice_host.name = "NativeCampaignChoices"
	campaign_choice_host.add_theme_constant_override("separation", 8)
	column.add_child(campaign_choice_host)
	_render_campaign_choices()
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(footer)
	var title_button := _back_button()
	title_button.custom_minimum_size = Vector2(180, 42)
	footer.add_child(title_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var save_label := _label("AUTO-SAVED  ·  REVISION %d" % int(campaign_state.get("revision", 0)), 9, FMUITheme.DIM)
	save_label.tooltip_text = _campaign_path() if story_session.is_empty() else story_session
	save_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(save_label)


func _build_campaign_reward(parent: VBoxContainer) -> void:
	var nested: Variant = campaign_state.get("duel", null)
	var nested_result: Variant = nested.get("result", {}) if typeof(nested) == TYPE_DICTIONARY else {}
	var last_result: Variant = campaign_state.get("last_duel_result", {})
	var duel_result: Dictionary = nested_result if typeof(nested_result) == TYPE_DICTIONARY and not nested_result.is_empty() else last_result if typeof(last_result) == TYPE_DICTIONARY else {}
	var rewards: Array = campaign_state.get("rewards", [])
	var latest := _prize_names(duel_result)
	if latest.is_empty() and not rewards.is_empty():
		latest = _card_name(str(rewards.back()))
	var panel := _panel(FMUITheme.GOLD)
	parent.add_child(panel)
	var box := _panel_column(panel, 16)
	box.add_child(_label("DUEL RESULT", 10, FMUITheme.GOLD))
	var prizes := _label("CARDS WON  ·  %s" % (latest if not latest.is_empty() else "None"), 14, FMUITheme.MINT)
	prizes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(prizes)
	box.add_child(_label("PROGRESSION SAVED  ·  %d completed duel(s)" % int(campaign_state.get("completed_duels", 0)), 10, FMUITheme.MUTED))


# Each card once, with its number of copies.
func _prize_names(duel_result: Dictionary) -> String:
	var copies := {}
	for id in duel_result.get("rewards",[]):
		copies[id] = copies.get(id,0)+1
	var names := PackedStringArray()
	for id in copies:
		names.append(str(_duel_definition(str(id)).get("name",id))+("  x%d"%copies[id] if copies[id]>1 else ""))
	return ",  ".join(names)


func _render_campaign_choices() -> void:
	if campaign_choice_host == null:
		return
	var choices: Array = campaign_state.get("available_choices", [])
	if choices.is_empty():
		campaign_choice_host.add_child(_label("No further campaign choice is available in this phase.", 11, FMUITheme.MUTED))
		return
	for choice_value: Variant in choices:
		if typeof(choice_value) != TYPE_DICTIONARY:
			continue
		var choice: Dictionary = choice_value
		var unlocked := bool(choice.get("unlocked", true))
		var button := Button.new()
		button.name = "CampaignChoice_" + str(choice.get("id", "choice")).validate_node_name()
		button.text = str(choice.get("label", choice.get("id", "CONTINUE"))).to_upper()
		var opponent_name := str(choice.get("opponent_name", ""))
		if not opponent_name.is_empty() and not button.text.contains(opponent_name.to_upper()):
			button.text += "  ·  " + opponent_name.to_upper()
		if choice.get("target_node_id","") in campaign_state.get("completed_nodes",[]) and campaign_state.node.id=="native:story-v2:temples":
			button.text += "  ·  CLEARED"
		var edge_source := str(choice.get("source_status", "provisional")).to_lower()
		button.text += "  ·  " + ("TRACED PATH" if edge_source == "traced" else "PROVISIONAL PATH")
		button.disabled = not unlocked
		button.tooltip_text = "%s  ·  %s\n%s  ·  %s" % [
			str(choice.get("kind", "story")),
			str(choice.get("target_node_id", "")),
			edge_source.to_upper(),
			str(choice.get("provenance", "No independent edge provenance is available."))
		]
		button.pressed.connect(_choose_campaign.bind(str(choice.get("id", ""))))
		campaign_choice_host.add_child(button)
		if unlocked and button.get_index()==0:
			button.call_deferred("grab_focus")


func _choose_campaign(choice_id: String) -> void:
	if choice_id.is_empty():
		return
	# Introductions are read-only until their last page. A reload or a
	# rejected transition still points at the last real engine checkpoint.
	var next := choice_id.get_slice(":",3) if choice_id.begins_with("node:") else ""
	var current := str(campaign_state.get("node",{}).get("id","")).get_slice(":",2)
	var pages := FMCampaignPages.evening_exit(current,choice_id,campaign_state)
	var revisit := false
	if choice_id=="heishin-again":
		pages = "heishin-again"
	elif choice_id in ["festival-duel","festival-pass","jono-duel","jono-pass","obey","disobey","palace-leave","card-history","decline-history"]:
		pages = choice_id
	elif current=="won1" and next=="v1":
		pages = "teana-farewell"
	elif current=="match3" and next=="match7":
		pages = "jono-victory"
	elif choice_id in ["ahead","passage"]:
		pages = choice_id
	elif current=="match31" and choice_id in ["right","left"]:
		for choice in campaign_state.available_choices:
			if choice.id==choice_id and choice.kind=="duel":
				pages = "maze-again"+str(clampi(int(campaign_state.get("maze_wins",1)),1,4))
	elif choice_id=="return-with-teana":
		pages = "rescued"
	elif choice_id=="friend-duel":
		var opponent := str(campaign_state.available_choices[0].target_node_id).get_slice(":",2)
		pages = "friend-ready"+str(["match19","match20","duel2","duel3"].find(opponent)+1)
	elif choice_id.begins_with("node:native:story-v2:match"):
		pages = next
		if current=="temples" and next in ["match21","match23","match25","match27","match29"]:
			pages = FMCampaignPages.shrine_intro(int(next.trim_prefix("match")),campaign_state.get("completed_nodes",[]))
			revisit = pages.begins_with("empty")
	elif choice_id=="node:native:story-v2:temples":
		if current=="refuge":
			pages = "decline"
		elif current.begins_with("match") and campaign_state.phase=="reward":
			pages = "won"+current.trim_prefix("match")
	if FMCampaignPages.GROUPS.has(pages):
		var intro := FMOpeningStory.new()
		intro.staged = story_steps
		if intro.configure(cache_dir,{"node":{"id":"native:story-v2:"+pages},"profile_name":campaign_state.profile_name,"completed_nodes":campaign_state.get("completed_nodes",[]),"rescued":campaign_state.get("rescued",false),"available_choices":[{"id":choice_id}]}):
			intro.follow(screen_host.find_child("OpeningStory",true,false) as FMOpeningStory)
			_clear_screen()
			_set_retail_duel_mode(true)
			var aspect := AspectRatioContainer.new()
			aspect.ratio = 4.0/3.0
			screen_host.add_child(aspect)
			intro.name = "OpeningStory"
			intro.sound = sound
			aspect.add_child(intro)
			if revisit:
				intro.advance.connect(func(_id: String): _present_campaign_response(campaign_state))
			else:
				intro.advance.connect(_prepare_campaign_choice)
			return
		intro.free()
	if revisit:
		return
	_prepare_campaign_choice(choice_id)


func _prepare_campaign_choice(choice_id: String) -> void:
	if campaign_state.get("campaign_id")=="native:story-v2" and choice_id!="loaner":
		for choice in campaign_state.available_choices:
			if choice.id==choice_id and choice.kind=="duel" and choice.unlocked:
				_preduel_deck(choice_id)
				return
	_commit_campaign_choice(choice_id)


func _preduel_deck(choice_id: String) -> void:
	var list := preload("res://controls/story_deck.gd").new()
	var path := story_session if not story_session.is_empty() else _campaign_path()
	var revision := int(campaign_state.revision)
	var save := func(ids: Array) -> String:
		var next := bridge.prepare_duel(cache_dir,path,revision,choice_id,ids,story_manifest)
		if not next.ok:
			return _bridge_message(next)
		_present_campaign_response(next)
		return ""
	list.before_duel = true
	list.side = 1
	if not list.configure(campaign_state,cache_dir,cards,_duel_definition,save):
		list.free()
		_commit_campaign_choice(choice_id)
		return
	_clear_screen()
	_set_retail_duel_mode(true)
	list.name = "BattlePreparation"
	list.sound = sound
	screen_host.add_child(list)


func _commit_campaign_choice(choice_id: String) -> void:
	var result := _campaign_command("choose", choice_id)
	if not bool(result.get("ok", false)):
		_show_bridge_error("Campaign choice was rejected", result)
		return
	_present_campaign_response(result)


func _show_data_setup() -> void:
	_clear_screen()
	var column := _scroll_column("NativeDataSetupScreen")
	_screen_header(column, "IMPORTED DATA", "Connect your original disc once", "Choose the supplied USA CUE and create a private, versioned retail-data cache. The source BIN/CUE remains read-only and is not required after import.")
	column.add_child(_callout("NATIVE RUNTIME + RETAIL UI", "Native Mode uses decoded gameplay data plus separately verified title, dialogue, font, and HUD pages from this cache. All retail presentation files remain private and outside the application package.", FMUITheme.MINT))
	var panel := _panel(FMUITheme.GOLD)
	column.add_child(panel)
	var box := _panel_column(panel, 18)
	setup_cue_edit = _path_field(box, "ORIGINAL USA CUE", str(AppSettings.data.get("cue_path", "")), "Choose BIN/CUE…", _choose_cue)
	setup_cache_edit = _path_field(box, "PRIVATE IMPORT CACHE", cache_dir if not cache_dir.is_empty() else str(AppSettings.data.get("cache_dir", "")), "Choose cache folder…", _choose_cache_folder)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var use_cache := Button.new()
	use_cache.name = "UseRetailCacheButton"
	use_cache.text = "USE EXISTING IMPORT"
	use_cache.pressed.connect(_use_configured_cache)
	actions.add_child(use_cache)
	var import_button := Button.new()
	import_button.name = "ImportRetailDataButton"
	import_button.text = "IMPORT + BUILD RETAIL UI"
	import_button.add_theme_color_override("font_color", Color("#071511"))
	import_button.add_theme_stylebox_override("normal", FMUITheme.box(FMUITheme.MINT, 9, FMUITheme.MINT, 1, 14, 9))
	import_button.pressed.connect(_import_retail_data)
	actions.add_child(import_button)
	importer_status = _label("READY  ·  no source files will be modified", 11, FMUITheme.MUTED)
	importer_status.name = "NativeImportStatus"
	importer_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(importer_status)

	var facts := _panel(Color("#40506a"))
	column.add_child(facts)
	var facts_box := _panel_column(facts, 15)
	facts_box.add_child(_label("SUPPORTED SOURCE", 10, FMUITheme.GOLD))
	facts_box.add_child(_key_values([
		["Game", "Yu-Gi-Oh! Forbidden Memories (USA)"],
		["Executable", "SLUS_014.11"],
		["Track", "MODE2/2352"],
		["BIN SHA-256", EXPECTED_HASH],
		["Imported cache", "722 cards · 39 duelists · 25,131 fusion entries"]
	]))
	column.add_child(_back_button())


func _show_free_duel() -> void:
	if not _native_ready():
		_show_data_setup()
		return
	_clear_screen()
	var column := VBoxContainer.new()
	column.name = "NativeFreeDuelScreen"
	column.add_theme_constant_override("separation", 14)
	screen_host.add_child(column)
	_screen_header(column, "FREE DUEL", "Choose your opponent", "All 39 opponent identities and deck pools come from your private retail import. The C++ core owns deck generation, RNG, legal actions, AI, rewards, and the saved session.")
	if FileAccess.file_exists(_session_path()):
		var resume_duel := Button.new()
		resume_duel.name = "ContinueNativeDuelButton"
		resume_duel.text = "RESUME SAVED FREE DUEL"
		resume_duel.pressed.connect(_continue_duel)
		column.add_child(resume_duel)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	var list_panel := _panel(Color("#40506a"))
	list_panel.custom_minimum_size = Vector2(360, 0)
	body.add_child(list_panel)
	var list_box := _panel_column(list_panel, 12)
	opponent_list = ItemList.new()
	opponent_list.name = "RetailOpponentList"
	opponent_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	opponent_list.allow_reselect = true
	for index in duelists.size():
		var duelist: Dictionary = duelists[index]
		opponent_list.add_item("%02d  ·  %s" % [int(duelist.get("retail_id", index + 1)), duelist.get("name", "Unknown")])
	opponent_list.item_selected.connect(_select_opponent)
	list_box.add_child(opponent_list)
	var saved_id := str(AppSettings.data.get("selected_duelist", "retail:duelist:01"))
	selected_opponent_index = maxi(0, _duelist_index(saved_id))
	opponent_list.select(selected_opponent_index)

	var detail_panel := _panel(FMUITheme.GOLD)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail_panel)
	opponent_detail = _panel_column(detail_panel, 20)
	_render_opponent_detail()
	column.add_child(_back_button())


func _select_opponent(index: int) -> void:
	selected_opponent_index = clampi(index, 0, maxi(0, duelists.size() - 1))
	_render_opponent_detail()


func _render_opponent_detail() -> void:
	if opponent_detail == null or duelists.is_empty():
		return
	for child in opponent_detail.get_children():
		opponent_detail.remove_child(child)
		child.queue_free()
	var opponent: Dictionary = duelists[selected_opponent_index]
	var opponent_id := str(opponent.get("id", ""))
	opponent_detail.add_child(_label("RETAIL OPPONENT %02d / %02d" % [selected_opponent_index + 1, duelists.size()], 10, FMUITheme.GOLD))
	opponent_detail.add_child(_label(str(opponent.get("name", "Unknown Duelist")), 31, FMUITheme.INK))
	var pool_stats := _duelist_pool_stats(opponent)
	opponent_detail.add_child(_key_values([
		["Native ID", opponent_id],
		["Weighted deck pool", "%d eligible cards" % int(pool_stats.get("eligible", 0))],
		["Strongest weighted card", str(pool_stats.get("strongest_name", "Unknown"))],
		["AI profile", _bridge_opponent_ai(opponent_id)],
		["Rules", "Forbidden Memories native vertical-slice rules"]
	]))
	var strongest_id := str(pool_stats.get("strongest_id", "retail:0001"))
	var preview := HBoxContainer.new()
	preview.add_theme_constant_override("separation", 14)
	opponent_detail.add_child(preview)
	preview.add_child(_card_art(strongest_id, Vector2(180, 190)))
	var preview_text := VBoxContainer.new()
	preview_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.add_child(preview_text)
	preview_text.add_child(_label("DECK POOL PREVIEW", 10, FMUITheme.MUTED))
	preview_text.add_child(_label(str(pool_stats.get("strongest_name", "Unknown")), 18, FMUITheme.INK))
	preview_text.add_child(_label("The actual 40-card deck is generated and shuffled by fmcore when the duel begins.", 11, FMUITheme.MUTED))
	var seed_row := HBoxContainer.new()
	opponent_detail.add_child(seed_row)
	seed_row.add_child(_label("DUEL SEED", 10, FMUITheme.DIM))
	seed_spin = SpinBox.new()
	seed_spin.name = "NativeDuelSeed"
	seed_spin.min_value = 0
	seed_spin.max_value = 4294967295.0
	seed_spin.step = 1
	seed_spin.value = float(int(AppSettings.data.get("duel_seed", 24051996)))
	seed_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_spin)
	start_duel_button = Button.new()
	start_duel_button.name = "StartNativeDuelButton"
	start_duel_button.text = "START NATIVE DUEL"
	start_duel_button.custom_minimum_size = Vector2(0, 48)
	start_duel_button.add_theme_color_override("font_color", Color("#071511"))
	start_duel_button.add_theme_stylebox_override("normal", FMUITheme.box(FMUITheme.MINT, 9, FMUITheme.MINT, 1, 14, 9))
	start_duel_button.pressed.connect(_start_selected_duel)
	opponent_detail.add_child(start_duel_button)


func _start_selected_duel() -> void:
	if duelists.is_empty() or not bridge.available():
		return
	var opponent: Dictionary = duelists[selected_opponent_index]
	var opponent_id := str(opponent.get("id", ""))
	var seed := int(seed_spin.value) if seed_spin != null else 24051996
	AppSettings.save({"selected_duelist": opponent_id, "duel_seed": seed, "configured": true})
	var session := _session_path()
	var result := bridge.new_duel(cache_dir, opponent_id, seed, session, str(bridge_catalog.get("default_player_template", "")))
	if not bool(result.get("ok", false)):
		_show_bridge_error("Could not start native duel", result)
		return
	duel_context = "free_duel"
	event_history.clear()
	_consume_duel_result(result)
	_show_duel_board()


func _continue_duel() -> void:
	if not _native_ready() or not FileAccess.file_exists(_session_path()):
		_show_main_menu_or_title()
		return
	var result := bridge.load_duel(cache_dir, _session_path())
	if not bool(result.get("ok", false)):
		_show_bridge_error("Could not reload saved duel", result)
		return
	duel_context = "free_duel"
	event_history.clear()
	_consume_duel_result(result)
	_show_duel_board()


func _consume_duel_result(result: Dictionary) -> void:
	current_duel = result
	var new_events: Variant = result.get("events", [])
	if typeof(new_events) == TYPE_ARRAY:
		for event: Variant in new_events:
			if typeof(event) == TYPE_DICTIONARY:
				event_history.append(event)


func _show_duel_board() -> void:
	_clear_screen()
	_set_retail_duel_mode(true)
	selected_hand_index = 0

	var body := HBoxContainer.new()
	body.name = "NativeDuelBoard"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	screen_host.add_child(body)

	var aspect := AspectRatioContainer.new()
	aspect.name = "NativeRetailDuelAspect"
	aspect.ratio = 4.0 / 3.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(aspect)
	var board := FMRetailDuelSurface.new()
	board.name = "NativeRetailDuelSurface"
	board.custom_minimum_size = Vector2(800, 600)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect.add_child(board)

	var field_badge := PanelContainer.new()
	field_badge.add_theme_stylebox_override("panel", FMUITheme.box(Color("#08042eea"), 0, Color("#e9e5dc"), 2, 10, 6))
	_anchor_control(field_badge, 0.035, 0.035, 0.225, 0.125)
	board.add_child(field_badge)
	var field_box := VBoxContainer.new()
	field_box.alignment = BoxContainer.ALIGNMENT_CENTER
	field_badge.add_child(field_box)
	var field_title := _retail_label("FIELD", 17, Color("#bd93e8"))
	field_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field_box.add_child(field_title)
	var field_value := _retail_label("NORMAL", 10, Color.WHITE)
	field_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field_box.add_child(field_value)

	var opponent_name := str(current_duel.get("opponent_name", _duelist_name(str(current_duel.get("opponent_id", "")))))
	var duel_mode := "CAMPAIGN" if duel_context == "campaign" else "FREE DUEL"
	if not story_manifest.is_empty():
		duel_mode = "PACK CAMPAIGN"
	elif duel_context == "workshop":
		duel_mode = "PACK DUEL" if studio_free_duel else "PLAYTEST"
	var duel_name := _retail_label(duel_mode + "  ·  YOU vs " + opponent_name.to_upper(), 12, Color("#f3e5a6"))
	duel_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor_control(duel_name, 0.245, 0.035, 0.715, 0.085)
	board.add_child(duel_name)

	var hud := VBoxContainer.new()
	hud.add_theme_constant_override("separation", 2)
	_anchor_control(hud, 0.735, 0.025, 0.975, 0.17)
	board.add_child(hud)
	var com_panel := PanelContainer.new()
	com_panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#1b1d64ee"), 0, Color("#e7dcaa"), 2, 8, 3))
	hud.add_child(com_panel)
	var com_grid := GridContainer.new()
	com_grid.columns = 3
	com_panel.add_child(com_grid)
	var com_title := _retail_label("COM", 16, Color("#aca9ff"))
	com_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	com_grid.add_child(com_title)
	board_opponent_hand = _retail_label("H 5", 10, Color("#d5d1ed"))
	com_grid.add_child(board_opponent_hand)
	board_opponent_deck = _retail_label("35", 16, Color.WHITE)
	com_grid.add_child(board_opponent_deck)
	board_opponent_lp = _retail_label("LP 8000", 17, Color("#e8d37e"))
	board_opponent_lp.name = "NativeOpponentLP"
	board_opponent_lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	board_opponent_lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	com_grid.add_child(board_opponent_lp)
	var com_fill := Control.new()
	com_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	com_grid.add_child(com_fill)
	com_grid.add_child(Control.new())

	var you_panel := PanelContainer.new()
	you_panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#771322ee"), 0, Color("#f0d7a0"), 2, 8, 3))
	hud.add_child(you_panel)
	var you_grid := GridContainer.new()
	you_grid.columns = 3
	you_panel.add_child(you_grid)
	var you_title := _retail_label("YOU", 16, Color.WHITE)
	you_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	you_grid.add_child(you_title)
	board_player_hand = _retail_label("H 5", 10, Color("#f4ced2"))
	board_player_hand.name = "NativePlayerHandCount"
	you_grid.add_child(board_player_hand)
	board_player_deck = _retail_label("35", 16, Color.WHITE)
	you_grid.add_child(board_player_deck)
	board_player_lp = _retail_label("LP 8000", 17, Color("#ffe572"))
	board_player_lp.name = "NativePlayerLP"
	board_player_lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	board_player_lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	you_grid.add_child(board_player_lp)
	var you_fill := Control.new()
	you_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	you_grid.add_child(you_fill)
	you_grid.add_child(Control.new())

	opponent_field_host = HBoxContainer.new()
	opponent_field_host.name = "NativeOpponentField"
	opponent_field_host.alignment = BoxContainer.ALIGNMENT_CENTER
	opponent_field_host.add_theme_constant_override("separation", 9)
	_anchor_control(opponent_field_host, 0.17, 0.235, 0.83, 0.405)
	board.add_child(opponent_field_host)

	var center_line := HBoxContainer.new()
	center_line.add_theme_constant_override("separation", 8)
	_anchor_control(center_line, 0.04, 0.425, 0.96, 0.485)
	board.add_child(center_line)
	board_turn = _retail_label("TURN 1", 12, Color("#f5df99"))
	board_turn.name = "NativeTurnLabel"
	center_line.add_child(board_turn)
	board_status = _retail_label("PLAYER ACTION", 12, Color("#fff3c4"))
	board_status.name = "NativeBoardStatus"
	center_line.add_child(board_status)
	var center_space := Control.new()
	center_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_line.add_child(center_space)
	board_hash = _retail_label("STATE —", 9, Color("#c5b77c"))
	board_hash.name = "NativeStateHash"
	center_line.add_child(board_hash)

	player_field_host = HBoxContainer.new()
	player_field_host.name = "NativePlayerField"
	player_field_host.alignment = BoxContainer.ALIGNMENT_CENTER
	player_field_host.add_theme_constant_override("separation", 9)
	_anchor_control(player_field_host, 0.17, 0.485, 0.83, 0.655)
	board.add_child(player_field_host)

	hand_host = HBoxContainer.new()
	hand_host.name = "NativePlayerHand"
	hand_host.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_host.add_theme_constant_override("separation", 8)
	_anchor_control(hand_host, 0.035, 0.65, 0.965, 0.905)
	board.add_child(hand_host)

	var selected_info := PanelContainer.new()
	selected_info.name = "NativeSelectedCardInfo"
	selected_info.add_theme_stylebox_override("panel", FMUITheme.box(Color("#080808ed"), 0, Color("#aaa17c"), 2, 12, 4))
	_anchor_control(selected_info, 0.02, 0.915, 0.98, 0.985)
	board.add_child(selected_info)
	var selected_row := HBoxContainer.new()
	selected_row.add_theme_constant_override("separation", 12)
	selected_info.add_child(selected_row)
	board_selected_name = _retail_label("SELECT A CARD", 17, Color.WHITE)
	board_selected_name.clip_text = true
	board_selected_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selected_row.add_child(board_selected_name)
	board_selected_stats = _retail_label("", 16, Color("#f3df91"))
	selected_row.add_child(board_selected_stats)
	board_selected_guardian = _retail_label("", 14, Color("#bbb7ff"))
	selected_row.add_child(board_selected_guardian)

	var side_panel := PanelContainer.new()
	command_panel = side_panel
	side_panel.custom_minimum_size = Vector2(304, 0)
	side_panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#090909"), 0, Color("#8b7a45"), 2, 0, 0))
	body.add_child(side_panel)
	var side := _panel_column(side_panel, 14)
	side.add_child(_retail_label("DUEL COMMAND", 18, Color("#e7cf79")))
	var opponent_label := _retail_label(opponent_name.to_upper(), 16, Color.WHITE)
	opponent_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(opponent_label)
	var save_button := Button.new()
	save_button.name = "NativeSaveButton"
	save_button.text = "SAVE + RELOAD"
	save_button.pressed.connect(_save_checkpoint)
	side.add_child(save_button)
	var quit_button := Button.new()
	quit_button.text = "RETURN TO CAMPAIGN" if duel_context == "campaign" else "RETURN TO MAIN MENU"
	if duel_context=="rematch":
		quit_button.text = "RETURN TO FREE DUEL"
		quit_button.pressed.connect(_leave_rematch)
	elif _uses_studio():
		quit_button.text = "RETURN TO STUDIO"
		quit_button.pressed.connect(_show_studio)
	else:
		quit_button.pressed.connect(_continue_campaign if duel_context == "campaign" else _show_main_menu_or_title)
	side.add_child(quit_button)
	side.add_child(_retail_label("ACTION", 12, Color("#cdb96e")))
	legal_actions_host = VBoxContainer.new()
	legal_actions_host.name = "NativeLegalActions"
	legal_actions_host.add_theme_constant_override("separation", 6)
	var action_scroll := ScrollContainer.new()
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	action_scroll.custom_minimum_size.y = 180
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_scroll.size_flags_stretch_ratio = 2.5
	action_scroll.follow_focus = true
	legal_actions_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(action_scroll)
	action_scroll.add_child(legal_actions_host)
	side.add_child(_retail_label("DUEL EVENTS", 12, Color("#cdb96e")))
	event_log = RichTextLabel.new()
	event_log.name = "NativeEventLog"
	event_log.bbcode_enabled = true
	event_log.fit_content = false
	event_log.custom_minimum_size = Vector2(0, 180)
	event_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(event_log)
	save_status = _retail_label(("CAMPAIGN" if duel_context == "campaign" else "SESSION") + "  ·  AUTO-SAVED", 9, Color("#8f8565"))
	save_status.name = "NativeSaveStatus"
	save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(save_status)
	var screen := FMSoloScreen.new()
	if screen.configure(cache_dir):
		native_table = screen
		screen.score_changed.connect(_update_music)
		screen.sound = sound
		aspect.add_child(screen)
		screen.command_mode.connect(_toggle_commands)
		screen.selected_card.connect(_select_hand_card)
		screen.submit.connect(_apply_native_action)
		screen.lookup = _duel_definition
		board.visible = false
		side_panel.visible = false
	else:
		screen.free()
	_render_duel_state()


func _duel_definition(id: String) -> Dictionary:
	if _uses_studio() and id.begins_with("mod:"):
		return studio.decorate(studio._lookup(id))
	return _card_for_id(id)


func _toggle_commands(enabled: bool) -> void:
	if native_table == null:
		return
	command_panel.visible = enabled
	native_table.visible = not enabled
	hand_host.get_parent().visible = enabled
	if enabled:
		if selected_hand_index < hand_host.get_child_count():
			hand_host.get_child(selected_hand_index).grab_focus()
	else:
		native_table.resume_hand(selected_hand_index)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_F6 and event.pressed and not event.echo and not event.alt_pressed:
		_story_to_profile()
		return
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_BACK and event.pressed and app_shell.is_visible_in_tree() and not native_table:
		# SELECT is free on these screens. It stands for F6, F7 and F8.
		if is_instance_valid(retail_main_menu) and retail_main_menu.is_visible_in_tree():
			get_viewport().set_input_as_handled()
			if retail_main_menu.profile:
				_show_autosaves()
			elif not two_player.busy():
				_show_memory_cards()
		else:
			_story_to_profile()
		return
	if event is InputEventKey and event.keycode==KEY_F5 and event.pressed and not event.echo and screen_host.find_child("OpeningStory",true,false):
		_campaign_deck()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_F4 and event.pressed and not event.echo and not event.alt_pressed:
		_set_graphics(_next_graphics())
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_F9 and event.pressed and not event.echo and not event.alt_pressed:
		_set_music("original" if sound.remastered else "remastered")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_F7 and event.pressed and not event.echo and app_shell.is_visible_in_tree():
		if not two_player.busy():
			_show_autosaves()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_F8 and event.pressed and not event.echo and app_shell.is_visible_in_tree():
		_show_memory_cards()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_F3 and event.pressed and not event.echo:
		sound.toggle()
		AppSettings.save({"muted":sound.muted})
		get_viewport().set_input_as_handled()
		return
	if not native_table or not app_shell.is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	# START ends the turn on the table. It only leaves the list of commands.
	if (event is InputEventKey and event.keycode==KEY_F1) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START and not native_table.visible):
		if current_duel.get("result") == null and not native_table.busy():
			get_viewport().set_input_as_handled()
			_toggle_commands(not command_panel.visible)


# The same as returning to the title and choosing LOAD. It never changes the
# active slot or dismisses travel, a result or a deck edit.
func _story_to_profile() -> void:
	var story := screen_host.find_child("OpeningStory",true,false) as FMOpeningStory
	if story and not story.locked and not story.travel and not story.report and not _uses_studio() and not has_node("CampaignDeck") and campaign_state.get("phase")=="story" and campaign_state.get("campaign_id")=="native:story-v2":
		get_viewport().set_input_as_handled()
		_load_profile()


# Circle leaves a desktop page through its own button.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B:
		for button: Button in get_tree().get_nodes_in_group("fm_back"):
			if button.is_visible_in_tree():
				get_viewport().set_input_as_handled()
				button.pressed.emit()
				return


func _render_duel_state() -> void:
	if current_duel.is_empty() or board_status == null:
		return
	var state: Dictionary = current_duel.get("state", {})
	var players: Array = state.get("players", [])
	var player: Dictionary = players[0] if players.size() > 0 and typeof(players[0]) == TYPE_DICTIONARY else {}
	var opponent: Dictionary = players[1] if players.size() > 1 and typeof(players[1]) == TYPE_DICTIONARY else {}
	board_player_lp.text = "LP %d" % int(player.get("life_points", 0))
	board_opponent_lp.text = "LP %d" % int(opponent.get("life_points", 0))
	board_player_deck.text = "%02d" % int(player.get("deck_remaining", 0))
	board_opponent_deck.text = "%02d" % int(opponent.get("deck_remaining", 0))
	board_opponent_hand.text = "H %d" % int(opponent.get("hand_count", opponent.get("hand", []).size()))
	board_player_hand.text = "H %d" % int(player.get("hand_count", player.get("hand", []).size()))
	board_turn.text = "TURN %d" % int(state.get("turn", 1))
	board_hash.text = "STATE  " + _short_hash(str(current_duel.get("state_hash", "")))
	var winner_value: Variant = state.get("winner", null)
	var complete := winner_value != null and int(winner_value) >= 0
	board_status.text = "DUEL COMPLETE" if complete else "YOUR ACTION" if int(state.get("active_player", 0)) == 0 else "OPPONENT THINKING"
	board_status.add_theme_color_override("font_color", Color("#ffe680") if complete else Color("#fff3c4"))
	_render_field(opponent_field_host, opponent.get("field", []), true)
	_render_field(player_field_host, player.get("field", []), false)
	_render_hand(player.get("hand", []))
	_render_actions(current_duel.get("legal_actions", []), complete)
	_render_events()
	if native_table:
		var view := _dressed(state)
		view.chains = current_duel.get("chains",[])
		view.mounts = current_duel.get("mounts",[])
		native_table.sync(view,current_duel.legal_actions,selected_hand_index)
		if complete:
			_toggle_commands(true)
	if current_duel.get("result", null) != null:
		autosave.flush_notice()
		_render_duel_result(current_duel.get("result", {}))
		if native_table and duel_context!="campaign" and not native_table.get_parent().has_node("FreeDuelReport"):
			var report := FMOpeningStory.new()
			if report.configure_report(cache_dir,current_duel,_duel_definition):
				report.name = "FreeDuelReport"
				report.sound = sound
				command_panel.visible = false
				hand_host.get_parent().visible = false
				native_table.get_parent().add_child(report)
				report.advance.connect(func(_id: String):
					report.queue_free()
					if duel_context=="rematch":
						_leave_rematch()
					else:
						_toggle_commands(true))
			else:
				report.free()


# A position with the pictures of the Studio's own cards.
func _dressed(state: Dictionary) -> Dictionary:
	var view := state.duplicate(true)
	if _uses_studio():
		for side in view.players:
			for list in [side.get("hand",[]),side.get("back_row",[])]:
				for i in list.size():
					if list[i] is Dictionary and list[i].has("id"):
						list[i] = studio.decorate(list[i])
			for entry in side.field:
				entry.card = studio.decorate(entry.card)
	return view


# The engine's answer, with every position the table shows on the way.
func _table_answer(answer: Dictionary) -> Dictionary:
	if not answer.get("table") is Dictionary or not _uses_studio():
		return answer
	var copy := answer.duplicate()
	copy.table = answer.table.duplicate()
	copy.table.state = _dressed(answer.table.state)
	copy.table.steps = answer.table.steps.map(func(step: Dictionary) -> Dictionary:
		var dressed := step.duplicate()
		dressed.state = _dressed(step.state)
		return dressed)
	return copy


func _render_field(host: HBoxContainer, values: Variant, opponent_side: bool) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()
	var field: Array = values if typeof(values) == TYPE_ARRAY else []
	var entries_by_slot: Dictionary = {}
	for entry_value: Variant in field:
		if typeof(entry_value) == TYPE_DICTIONARY:
			entries_by_slot[int(entry_value.get("slot", entries_by_slot.size()))] = entry_value
	for index in 5:
		var field_entry: Dictionary = entries_by_slot.get(index, {})
		var card: Dictionary = field_entry.get("card", {}) if typeof(field_entry.get("card", {})) == TYPE_DICTIONARY else {}
		var display_card := card.duplicate(true)
		if _uses_studio():
			display_card = studio.decorate(display_card)
		if not display_card.is_empty():
			display_card["guardian_primary"] = str(field_entry.get("guardian", display_card.get("guardian_primary", "none")))
			display_card["has_attacked"] = bool(field_entry.get("has_attacked", false))
			display_card["field_side"] = "opponent" if opponent_side else "player"
		if opponent_side and field_entry.get("face_down",false):
			display_card = {"hidden":true}
		var slot := FMRetailCardView.new()
		slot.name = ("Opponent" if opponent_side else "Player") + "FieldSlot%02d" % (index + 1)
		slot.configure(display_card, cache_dir, FMRetailCardView.DisplayMode.FIELD, index, retail_ui)
		host.add_child(slot)


func _render_hand(values: Variant) -> void:
	for child in hand_host.get_children():
		hand_host.remove_child(child)
		child.queue_free()
	var hand: Array = values if typeof(values) == TYPE_ARRAY else []
	if hand.is_empty():
		selected_hand_index = 0
	else:
		selected_hand_index = clampi(selected_hand_index, 0, hand.size() - 1)
	for index in hand.size():
		var card: Dictionary = hand[index] if typeof(hand[index]) == TYPE_DICTIONARY else {}
		var view := FMRetailCardView.new()
		view.name = "HandCard%02d" % (index + 1)
		if _uses_studio():
			card = studio.decorate(card)
		view.configure(card, cache_dir, FMRetailCardView.DisplayMode.HAND, index, retail_ui)
		view.set_selected(index == selected_hand_index)
		view.card_selected.connect(_select_hand_card)
		view.focus_entered.connect(_select_hand_card.bind(index))
		view.command_requested.connect(func():
			if legal_actions_host.get_child_count() and legal_actions_host.get_child(0) is Button:
				legal_actions_host.get_child(0).grab_focus()
		)
		hand_host.add_child(view)
	if not hand.is_empty() and hand_host.is_visible_in_tree():
		hand_host.get_child(selected_hand_index).grab_focus()
	_update_selected_card_info(hand)


func _select_hand_card(index: int) -> void:
	selected_hand_index = maxi(0, index)
	var state: Dictionary = current_duel.get("state", {})
	var players: Array = state.get("players", [])
	var player: Dictionary = players[0] if players.size() > 0 and typeof(players[0]) == TYPE_DICTIONARY else {}
	for view in hand_host.get_children():
		view.set_selected(view.source_index == selected_hand_index)
	_update_selected_card_info(player.get("hand", []))
	var winner_value: Variant = state.get("winner", null)
	var complete := winner_value != null and int(winner_value) >= 0
	if not complete:
		_render_actions(current_duel.get("legal_actions", []), false)


func _update_selected_card_info(hand: Array) -> void:
	if board_selected_name == null or board_selected_stats == null or board_selected_guardian == null:
		return
	if hand.is_empty() or selected_hand_index >= hand.size() or typeof(hand[selected_hand_index]) != TYPE_DICTIONARY:
		board_selected_name.text = "NO CARD SELECTED"
		board_selected_stats.text = ""
		board_selected_guardian.text = ""
		return
	var card: Dictionary = hand[selected_hand_index]
	board_selected_name.text = str(card.get("name", card.get("card_id", "UNKNOWN")))
	var kind := str(card.get("kind", "monster"))
	board_selected_stats.text = "%d  /  %d" % [int(card.get("attack", 0)), int(card.get("defense", 0))] if kind == "monster" else kind.to_upper()
	board_selected_guardian.text = str(card.get("guardian_primary", "none")).to_upper()


func _render_actions(values: Variant, complete: bool) -> void:
	for child in legal_actions_host.get_children():
		legal_actions_host.remove_child(child)
		child.queue_free()
	if complete:
		var result: Dictionary = current_duel.get("result", {})
		legal_actions_host.add_child(_label("WINNER  ·  %s" % ("PLAYER" if int(result.get("winner", -1)) == 0 else "OPPONENT"), 13, FMUITheme.GOLD))
		return
	var actions: Array = values if typeof(values) == TYPE_ARRAY else []
	if actions.is_empty():
		legal_actions_host.add_child(_retail_label("NO LEGAL ACTION", 11, Color("#ff7d82")))
		return
	var hand: Array = current_duel.state.players[0].hand
	legal_actions_host.get_parent().scroll_vertical = 0
	for action_value: Variant in actions:
		if typeof(action_value) != TYPE_DICTIONARY:
			continue
		var action: Dictionary = action_value
		var action_type := str(action.get("type", ""))
		var source := int(action.get("source", -1))
		var target := int(action.get("target", -1))
		if action_type in ["play","set_magic","cast"] and source != selected_hand_index:
			continue
		if action_type == "fuse" and selected_hand_index not in [source, target]:
			continue
		var button := Button.new()
		if action_type == "play":
			button.text = "PLAY  ·  " + str(action.get("guardian", "none")).to_upper()
		elif action_type == "fuse":
			var other := source if target == selected_hand_index else target
			button.text = "FUSE  +  %s\n%s  ·  %s" % [hand[other].name, action.card_name, str(action.guardian).to_upper()]
			button.add_theme_color_override("font_color", Color("#ffda82"))
		elif action_type == "attack":
			var label := "Direct"
			if target>=0:
				var entry: Dictionary = current_duel.state.players[1].field[target]
				label = "Target %d  ·  %s" % [target+1,"Face-down" if entry.get("face_down",false) else entry.card.name]
			button.text = "ATTACK  ·  %s\n%s" % [action.card_name,label]
		elif action_type == "end_turn":
			button.text = "END TURN"
		else:
			button.text = str(action.get("label", action.get("id", "ACTION"))).to_upper()
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.tooltip_text = button.text
		button.set_meta("action_id", action.id)
		button.add_theme_stylebox_override("focus", FMUITheme.box(Color.TRANSPARENT, 0, Color("#ffde76"), 2, 0, 0))
		button.custom_minimum_size = Vector2(0, 38)
		button.add_theme_stylebox_override("normal", FMUITheme.box(Color("#17140d"), 0, Color("#817446"), 1, 10, 6))
		button.add_theme_stylebox_override("hover", FMUITheme.box(Color("#433b1a"), 0, Color("#ead36e"), 2, 10, 6))
		button.add_theme_stylebox_override("pressed", FMUITheme.box(Color("#5b4d17"), 0, Color.WHITE, 2, 10, 6))
		button.pressed.connect(_apply_native_action.bind(str(action.get("id", ""))))
		button.gui_input.connect(_command_input.bind(button))
		if action_type == "end_turn":
			button.add_theme_color_override("font_color", Color("#e8cd73"))
		legal_actions_host.add_child(button)


func _command_input(event: InputEvent, button: Button) -> void:
	if event is InputEventKey and event.echo:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_Z):
		if hand_host.get_child_count() > selected_hand_index:
			get_viewport().set_input_as_handled()
			hand_host.get_child(selected_hand_index).grab_focus()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_X:
		get_viewport().set_input_as_handled()
		button.pressed.emit()


func _apply_native_action(action_id: String) -> void:
	if native_table and native_table.locked():
		return
	if action_id.is_empty() or not bridge.available():
		return
	_set_action_buttons_disabled(true)
	if duel_context=="rematch":
		var update := bridge.profile_duel(cache_dir,_campaign_path(),int(campaign_state.revision),"rematch",action_id)
		if not update.ok:
			_set_action_buttons_disabled(false)
			_show_bridge_error("Free Duel action rejected",update)
			return
		campaign_state = update
		_consume_duel_result(update.rematch)
		_autosave_duel(update.rematch)
		if native_table:
			var shown := current_duel.duplicate()
			shown.table = update.get("table",{})
			native_table.play_events(_table_answer(shown),action_id,_render_duel_state)
		else:
			_render_duel_state()
		return
	if duel_context == "campaign":
		var campaign_result := _campaign_command("action", action_id)
		if not bool(campaign_result.get("ok", false)):
			_set_action_buttons_disabled(false)
			_show_bridge_error("Campaign duel action was rejected", campaign_result)
			return
		campaign_state = campaign_result
		if campaign_result.get("duel") is Dictionary:
			current_duel = campaign_result.duel
			_autosave_duel(campaign_result.duel)
		if native_table:
			native_table.play_events(_table_answer(campaign_result),action_id,_present_campaign_response.bind(campaign_result))
		else:
			_present_campaign_response(campaign_result)
		return
	var result := bridge.studio("action", cache_dir, test_manifest, test_session, action_id) if duel_context == "workshop" else bridge.apply_action(cache_dir, _active_session_path(), action_id)
	if not bool(result.get("ok", false)):
		_set_action_buttons_disabled(false)
		_show_bridge_error("Native action was rejected", result)
		return
	_consume_duel_result(result)
	if native_table:
		native_table.play_events(_table_answer(result),action_id,_render_duel_state)
	else:
		_render_duel_state()


func _progress_path() -> String:
	return story_session if not story_session.is_empty() else _campaign_path()


func _checkpoint(label: String, result: Variant = null) -> bool:
	var details := {
		"label":label,
		"revision":int(campaign_state.get("revision",0)),
		"profile_name":str(campaign_state.get("profile_name","")),
		"wins":int(campaign_state.get("completed_duels",0)),
		"star_chips":int(campaign_state.get("star_chips",0)),
		"campaign_id":str(campaign_state.get("campaign_id","")),
	}
	if result is Dictionary:
		details.result = result
	return not autosave.checkpoint(_progress_path(),details).is_empty()


# Story and profile Free Duel results both change the campaign.
func _autosave_duel(duel: Dictionary) -> void:
	if not duel.get("result") is Dictionary:
		return
	var won := int(duel.result.get("winner",-1))==0
	var opponent := str(duel.get("opponent_name",_duelist_name(str(duel.get("opponent_id","")))))
	if _checkpoint("%s %s"%["Won against" if won else "Lost to",opponent],duel.result):
		autosave.hold_notice("AUTOSAVED")
	else:
		autosave.notify("AUTOSAVE FAILED   ·   "+autosave.last_error,FMUITheme.RED)


# Changing a save is only safe where nothing is playing from it.
func _show_memory_cards() -> void:
	if not _native_ready() or _uses_studio() or profile_menu_index>=0:
		return
	if screen_host.has_node("NativeRetailMainMenuScreen") or screen_host.has_node("NativeExactRetailTitleScreen") or screen_host.find_child("NativeMemoryCardsButton",true,false):
		two_player.show_cards()


func _show_autosaves() -> void:
	if not _native_ready() or (native_table and native_table.busy()):
		return
	autosave.open_list(_progress_path())


func _confirm_restore(entry: Dictionary) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Restore autosave"
	dialog.dialog_text = "Go back to this point?\n\n%s\n%s\n\nYour current progress is kept as an autosave first."%[entry.get("label",""),str(entry.saved_at).replace("T","   ")]
	dialog.get_ok_button().text = "Restore"
	dialog.confirmed.connect(_restore_autosave.bind(entry))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()


func _restore_autosave(entry: Dictionary) -> bool:
	# Read it through fmcore before touching the live save. This also
	# checks a pack campaign against its own locked content.
	var check := bridge.pack_campaign("status",cache_dir,story_manifest,str(entry.path)) if not story_manifest.is_empty() else bridge.campaign_status(cache_dir,str(entry.path))
	if not check.ok:
		_show_bridge_error("This autosave cannot be loaded",check)
		return false
	var path := _progress_path()
	if FileAccess.file_exists(path):
		var current := _campaign_command("status")
		if current.ok:
			campaign_state = current
			if not _checkpoint("Before restoring an autosave"):
				_show_bridge_error("Current progress could not be kept",{"error":{"message":autosave.last_error}})
				return false
	if not autosave.restore(entry,path):
		_show_bridge_error("Autosave was not restored",{"error":{"message":autosave.last_error}})
		return false
	var state := _campaign_command("status")
	if not state.ok:
		_show_bridge_error("Could not load campaign",state)
		return false
	event_history.clear()
	autosave.notify("AUTOSAVE RESTORED")
	if state.get("rematch") is Dictionary:
		_open_rematch(state)
	else:
		_present_campaign_response(state,true)
	return true


func _set_action_buttons_disabled(value: bool) -> void:
	if legal_actions_host == null:
		return
	for child in legal_actions_host.get_children():
		if child is Button:
			child.disabled = value


func _render_events() -> void:
	if event_log == null:
		return
	var lines := PackedStringArray()
	var start := maxi(0, event_history.size() - 14)
	for index in range(start, event_history.size()):
		var event: Dictionary = event_history[index]
		var actor := "YOU" if int(event.get("actor", 0)) == 0 else "OPPONENT"
		var message := str(event.get("message", ""))
		if message.is_empty():
			message = str(event.get("type", event.get("detail", "event"))).replace("_", " ").capitalize()
		var card_id := str(event.get("card_id", ""))
		if actor=="OPPONENT" and event.get("type")=="card_played":
			message = "Card played"
		elif not card_id.is_empty():
			message += "  ·  " + _card_name(card_id)
		if int(event.get("value", 0)) != 0:
			message += "  ·  %d" % int(event.get("value", 0))
		message = actor + "  ·  " + message
		lines.append("[color=#68758c]%02d[/color]  %s" % [index + 1, message.replace("[", "[lb]")])
	event_log.text = "\n".join(lines)
	event_log.scroll_to_line(maxi(0, lines.size() - 1))


func _render_duel_result(result: Dictionary) -> void:
	if legal_actions_host == null or legal_actions_host.has_node("NativeResultPanel"):
		return
	var panel := PanelContainer.new()
	panel.name = "NativeResultPanel"
	panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#2a2314"), 10, FMUITheme.GOLD, 1, 12, 10))
	legal_actions_host.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(_label("DUEL COMPLETE", 11, FMUITheme.GOLD))
	if int(result.get("winner",-1))==0:
		var prizes := _label("CARDS WON  ·  %s" % _prize_names(result), 12, FMUITheme.MINT)
		prizes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(prizes)
	box.add_child(_label("%d turns  ·  %d actions" % [int(result.get("turns", 0)), int(result.get("actions", 0))], 10, FMUITheme.MUTED))
	var replay: Dictionary = current_duel.get("replay", {})
	box.add_child(_label("REPLAY  ·  %s" % ("VERIFIED" if bool(replay.get("verified", false)) else "NOT VERIFIED"), 10, FMUITheme.MINT if bool(replay.get("verified", false)) else FMUITheme.RED))


func _save_checkpoint() -> void:
	if current_duel.is_empty():
		return
	if duel_context in ["campaign","rematch"]:
		var campaign_status := _campaign_command("status")
		var key := "rematch" if duel_context=="rematch" else "duel"
		if campaign_status.ok and campaign_status.revision==campaign_state.revision and campaign_status.get(key) is Dictionary and campaign_status[key].state_hash==current_duel.state_hash:
			campaign_state = campaign_status
			current_duel = campaign_status[key]
			save_status.text = "CAMPAIGN SAVED + RELOADED  ·  REVISION %s" % campaign_status.get("revision", 0)
			save_status.add_theme_color_override("font_color", FMUITheme.MINT)
		else:
			save_status.text = "CAMPAIGN SAVE CHECK FAILED  ·  " + _bridge_message(campaign_status)
			save_status.add_theme_color_override("font_color", FMUITheme.RED)
		return
	var status := bridge.studio("load", cache_dir, test_manifest, test_session) if duel_context == "workshop" else bridge.load_duel(cache_dir, _active_session_path())
	if bool(status.get("ok", false)):
		_consume_duel_result(status)
		save_status.text = "SAVED + RELOADED  ·  %s" % _short_hash(str(status.get("state_hash", "")))
		save_status.add_theme_color_override("font_color", FMUITheme.MINT)
	else:
		save_status.text = "SAVE CHECK FAILED  ·  " + _bridge_message(status)
		save_status.add_theme_color_override("font_color", FMUITheme.RED)


func _show_card_library() -> void:
	if not cache_valid:
		_show_data_setup()
		return
	_clear_screen()
	var column := VBoxContainer.new()
	column.name = "NativeCardLibraryScreen"
	column.add_theme_constant_override("separation", 14)
	screen_host.add_child(column)
	_screen_header(column, "CARD LIBRARY", "The complete retail catalog", "%d cards decoded from your original disc. Names, stats, descriptions, passwords, thumbnails, and full artwork are read directly from the private cache." % cards.size())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	var list_panel := _panel(Color("#40506a"))
	list_panel.custom_minimum_size = Vector2(390, 0)
	body.add_child(list_panel)
	var list_box := _panel_column(list_panel, 10)
	card_list = ItemList.new()
	card_list.name = "RetailCardList"
	card_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for card_value: Variant in cards:
		var card: Dictionary = card_value
		card_list.add_item("%03d  ·  %s" % [int(card.get("retail_id", 0)), card.get("name", "Unknown")])
	card_list.item_selected.connect(_select_card)
	card_list.item_activated.connect(_open_model)
	card_list.select(selected_card_index)
	card_list.ensure_current_is_visible.call_deferred()
	list_box.add_child(card_list)
	var detail_panel := _panel(FMUITheme.MINT)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail_panel)
	card_detail = _panel_column(detail_panel, 20)
	_render_card_detail()
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	buttons.add_child(_back_button())
	var battle := Button.new()
	battle.name = "BattlePreviewButton"
	battle.text = "WATCH 3D BATTLE  ·  558 vs 009"
	battle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	battle.pressed.connect(func(): _open_model(selected_card_index,true))
	buttons.add_child(battle)
	var dragon := Button.new()
	dragon.name = "DragonPreviewButton"
	dragon.text = "001 vs 009  ·  DRAGON"
	dragon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dragon.pressed.connect(func(): _open_model(selected_card_index,true,true))
	buttons.add_child(dragon)
	card_list.grab_focus()


func _select_card(index: int) -> void:
	selected_card_index = clampi(index, 0, maxi(0, cards.size() - 1))
	_render_card_detail()


func _render_card_detail() -> void:
	if card_detail == null or cards.is_empty():
		return
	for child in card_detail.get_children():
		card_detail.remove_child(child)
		child.queue_free()
	var card: Dictionary = cards[selected_card_index]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	card_detail.add_child(top)
	var card_face := FMRetailCardView.new()
	card_face.name = "NativeCardLibraryFace"
	card_face.custom_minimum_size = Vector2(292, 410)
	card_face.configure(card, cache_dir, FMRetailCardView.DisplayMode.FULL, -1, retail_ui)
	top.add_child(card_face)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	info.add_child(_label("CARD %03d / %03d" % [int(card.get("retail_id", 0)), cards.size()], 10, FMUITheme.MINT))
	var card_name := _label(str(card.get("name", "Unknown")), 28, FMUITheme.INK)
	card_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(card_name)
	var description := _label(str(card.get("description","")).replace("\n"," "),16,FMUITheme.INK)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(description)
	info.add_child(_label("%d ATK  /  %d DEF" % [int(card.get("attack", 0)), int(card.get("defense", 0))], 18, FMUITheme.GOLD))
	info.add_child(_key_values([
		["Type", _nested_name(card.get("type", {}))],
		["Attribute", _nested_name(card.get("attribute", {}))],
		["Level", str(int(card.get("level", 0)))],
		["Guardian stars", "%s / %s" % [_nested_name(card.get("guardian_star_1", {})), _nested_name(card.get("guardian_star_2", {}))]],
		["Password", str(card.get("password", "—"))],
		["Starchip cost", _format_number(int(card.get("starchip_cost", 0)))],
		["Native ID", str(card.get("id", ""))]
	]))


	if card.has("ritual_recipe"):
		var recipe: Array = card.ritual_recipe
		var names := PackedStringArray()
		for material in recipe.slice(0,3):
			names.append(cards_by_id[material].name)
		var request := _label(" + ".join(names)+"  →  "+cards_by_id[recipe[3]].name,15,FMUITheme.GOLD)
		request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(request)
		var ritual := Button.new()
		ritual.text = "PREVIEW RITUAL"
		ritual.pressed.connect(_open_model.bind(selected_card_index))
		info.add_child(ritual)
	elif int(card.type.id)<20:
		var preview := Button.new()
		preview.text = "VIEW 3D MONSTER"
		preview.name = "ModelPreviewButton"
		preview.pressed.connect(_open_model.bind(selected_card_index))
		var actions := HBoxContainer.new()
		info.add_child(actions)
		preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(preview)
		var pin := Button.new()
		pin.text = "SET AS RIVAL"
		pin.name = "SetRival"
		pin.disabled = library_rival==selected_card_index
		pin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pin.pressed.connect(func():
			library_rival = selected_card_index
			_render_card_detail()
			card_list.grab_focus())
		actions.add_child(pin)
		var pair := HBoxContainer.new()
		info.add_child(pair)
		for side in 2:
			var clip := Button.new()
			clip.name = "WatchAttack" if not side else "WatchDefense"
			clip.text = "ATTACK vs 009" if not side else "DEFEND vs 558"
			clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clip.pressed.connect(_open_model.bind(selected_card_index,true,false,side))
			pair.add_child(clip)
		var versus := Button.new()
		versus.name = "WatchMatchup"
		versus.text = "VS  %03d  ·  %s" % [cards[library_rival].retail_id,str(cards[library_rival].name).to_upper()]
		versus.clip_text = true
		versus.tooltip_text = "Preview by printed ATK. No stars, equipment or field bonuses."
		versus.pressed.connect(_open_model.bind(selected_card_index,true,false,2))
		info.add_child(versus)


func _open_model(index: int, battle := false, dragon := false, role := -1) -> void:
	if index<0 or index>=cards.size() or (not battle and int(cards[index].type.id)>=20 and not cards[index].has("ritual_recipe")):
		return
	var viewer := FMDuelScreen.new()
	viewer.name = "LibraryMonster"
	selected_card_index = index
	viewer.sound = sound
	var frame := AspectRatioContainer.new()
	frame.ratio = 4.0/3.0
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(viewer)
	screen_host.add_child(frame)
	var opened: bool
	if role==2:
		var attacker: Dictionary = cards[index]
		var rival: Dictionary = cards[library_rival]
		var outcome := 0 if attacker.attack>rival.attack else (1 if attacker.attack<rival.attack else 2)
		opened = viewer.show_matchup(cache_dir,[int(attacker.retail_id),int(rival.retail_id)],outcome)
	elif role>=0:
		opened = viewer.show_pair(cache_dir,int(cards[index].retail_id),role==1)
	elif not battle and cards[index].has("ritual_recipe"):
		opened = viewer.show_ritual(cache_dir,cards[index],cards_by_id[cards[index].ritual_recipe[3]])
	else:
		opened = viewer.show_battle(cache_dir,dragon) if battle else viewer.show_model(cache_dir,cards[index])
	if not opened:
		frame.free()
		_show_bridge_error("Model data unavailable. Verify your disc cache.",{})
		return
	var list_screen := screen_host.get_node("NativeCardLibraryScreen")
	list_screen.hide()
	_set_retail_duel_mode(true)
	_update_music()
	var close := func():
		screen_host.remove_child(frame)
		frame.queue_free()
		_set_retail_duel_mode(false)
		sound.stop_all()
		list_screen.show()
		card_list.grab_focus()
	viewer.close_model.connect(close)
	viewer.grab_focus()


func _show_deck() -> void:
	if not cache_valid:
		_show_data_setup()
		return
	_clear_screen()
	var column := _scroll_column("NativeDeckScreen")
	_screen_header(column, "DECK", "Native deck information", "The C++ core creates a deterministic 40-card player deck from the imported retail template and persists exact order, hand, field, RNG state, and actions in the native session.")
	if not bridge.available():
		column.add_child(_callout("CORE MISSING", "Build or install fmcore-bridge to inspect the playable deck.", FMUITheme.RED))
	elif current_duel.is_empty() and not FileAccess.file_exists(_session_path()):
		column.add_child(_callout("NO ACTIVE DECK", "Start a Free Duel. fmcore will generate and shuffle the player and opponent decks from retail data.", FMUITheme.GOLD))
		var duel_button := Button.new()
		duel_button.text = "CHOOSE FREE DUEL OPPONENT"
		duel_button.pressed.connect(_show_free_duel)
		column.add_child(duel_button)
	else:
		var status := current_duel if not current_duel.is_empty() else bridge.load_duel(cache_dir, _session_path())
		if bool(status.get("ok", false)):
			current_duel = status
			var state: Dictionary = status.get("state", {})
			var players: Array = state.get("players", [])
			var player: Dictionary = players[0] if players.size() > 0 and typeof(players[0]) == TYPE_DICTIONARY else {}
			var starting_decks: Array = status.get("starting_decks", [])
			var deck_values: Array = starting_decks[0] if starting_decks.size() > 0 and typeof(starting_decks[0]) == TYPE_ARRAY else []
			var panel := _panel(FMUITheme.MINT)
			column.add_child(panel)
			var box := _panel_column(panel, 16)
			box.add_child(_label("ACTIVE NATIVE SESSION", 10, FMUITheme.MINT))
			box.add_child(_key_values([
				["Template", str(status.get("player_template_name", status.get("player_template_id", bridge_catalog.get("default_player_template", "retail:duelist:39"))))],
				["Starting deck", "%d cards" % deck_values.size()],
				["Deck remaining", str(player.get("deck_remaining", 0))],
				["Hand", "%d cards" % player.get("hand", []).size()],
				["State hash", str(status.get("state_hash", ""))],
				["Saved session", _active_session_path()]
			]))
			if not deck_values.is_empty():
				var grid := GridContainer.new()
				grid.name = "NativeStartingDeckGrid"
				grid.columns = 4
				grid.add_theme_constant_override("h_separation", 8)
				grid.add_theme_constant_override("v_separation", 8)
				box.add_child(grid)
				for card_value: Variant in deck_values:
					var card_id := str(card_value.get("card_id", "")) if typeof(card_value) == TYPE_DICTIONARY else str(card_value)
					grid.add_child(_mini_state(card_id, _card_name(card_id), FMUITheme.MINT))
		else:
			column.add_child(_callout("SESSION COULD NOT LOAD", _bridge_message(status), FMUITheme.RED))
	column.add_child(_back_button())


func _choose_cue() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Choose Yu-Gi-Oh! Forbidden Memories USA CUE"
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.cue", "PlayStation CUE sheets")
	dialog.file_selected.connect(func(path: String) -> void:
		setup_cue_edit.text = path
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_ratio(0.78)


func _choose_cache_folder() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Choose private FM retail-data cache"
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.dir_selected.connect(func(path: String) -> void:
		setup_cache_edit.text = path
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_ratio(0.78)


func _use_configured_cache() -> void:
	var configured := setup_cache_edit.text.strip_edges()
	AppSettings.save({"cache_dir": configured, "cue_path": setup_cue_edit.text.strip_edges(), "configured": true})
	var legacy_needs_upgrade := FileAccess.file_exists(configured.path_join("disc_manifest.json")) and not FileAccess.file_exists(configured.path_join("catalog/native_content.json"))
	var ui_needs_upgrade := FileAccess.file_exists(configured.path_join("disc_manifest.json")) and not FileAccess.file_exists(configured.path_join("presentation/retail-ui-v2/manifest.json"))
	if (legacy_needs_upgrade or ui_needs_upgrade) and FileAccess.file_exists(setup_cue_edit.text.strip_edges()):
		_import_retail_data()
		return
	_load_retail_cache(configured)
	if cache_valid:
		if legacy_needs_upgrade or not retail_ui_valid:
			importer_status.text = "GAMEPLAY CACHE READY  ·  choose its original CUE to build/verify the private retail UI extension"
			importer_status.add_theme_color_override("font_color", FMUITheme.GOLD)
		else:
			importer_status.text = "READY  ·  exact retail cache verified"
			importer_status.add_theme_color_override("font_color", FMUITheme.MINT)
			call_deferred("_show_title")
	else:
		importer_status.text = "INVALID  ·  expected the exact completed USA retail cache"
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)


func _import_retail_data() -> void:
	if importer_runner.is_active():
		return
	var importer := _find_importer()
	if importer.is_empty():
		importer_status.text = "IMPORTER MISSING  ·  fm-import was not bundled or built"
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)
		return
	var cue := setup_cue_edit.text.strip_edges()
	var cache := setup_cache_edit.text.strip_edges()
	if not FileAccess.file_exists(cue):
		importer_status.text = "SOURCE MISSING  ·  choose an existing .cue"
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)
		return
	if cache.is_empty():
		importer_status.text = "CACHE MISSING  ·  choose a private destination"
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)
		return
	AppSettings.save({"cue_path": cue, "cache_dir": cache, "configured": true})
	var has_legacy_cache := FileAccess.file_exists(cache.path_join("disc_manifest.json")) and FileAccess.file_exists(cache.path_join("catalog/cards.json"))
	var has_native_contract := FileAccess.file_exists(cache.path_join("catalog/native_content.json"))
	var has_ui_contract := FileAccess.file_exists(cache.path_join("presentation/retail-ui-v1/manifest.json"))
	var has_name_contract := FileAccess.file_exists(cache.path_join("presentation/retail-ui-v2/manifest.json"))
	import_followup_ui = false
	if not has_legacy_cache:
		import_operation = "import"
		import_followup_ui = true
	elif not has_native_contract:
		import_operation = "upgrade-native"
		import_followup_ui = true
	elif not has_ui_contract:
		import_operation = "upgrade-ui"
	elif not has_name_contract:
		import_operation = "upgrade-ui-v2"
	else:
		import_operation = "verify-ui-v2"
	var operation_label := "UPGRADING NATIVE CONTRACT" if import_operation == "upgrade-native" else "BUILDING EXACT RETAIL UI" if import_operation == "upgrade-ui" else "VERIFYING RETAIL UI" if import_operation == "verify-ui" else "IMPORTING RETAIL DATA"
	importer_status.text = operation_label + "  ·  source is read-only; this can take a moment"
	importer_status.add_theme_color_override("font_color", FMUITheme.GOLD)
	importer_runner.run(importer, PackedStringArray([import_operation, cue, "--cache", cache]))


func _on_import_completed(result: Dictionary) -> void:
	if importer_status == null:
		return
	if int(result.get("code", -1)) != 0:
		importer_status.text = "%s FAILED  ·  %s" % [import_operation.to_upper(), str(result.get("output", "no diagnostic returned")).strip_edges()]
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)
		return
	if import_followup_ui:
		import_followup_ui = false
		var importer := _find_importer()
		var cue := str(AppSettings.data.get("cue_path", "")).strip_edges()
		var cache := str(AppSettings.data.get("cache_dir", "")).strip_edges()
		if importer.is_empty() or not FileAccess.file_exists(cue) or cache.is_empty():
			importer_status.text = "BASE IMPORT COMPLETE  ·  retail UI follow-up could not start"
			importer_status.add_theme_color_override("font_color", FMUITheme.RED)
			return
		import_operation = "upgrade-ui"
		importer_status.text = "BUILDING EXACT RETAIL UI  ·  decoding private title, frame, font, and HUD pages"
		importer_status.add_theme_color_override("font_color", FMUITheme.GOLD)
		importer_runner.run(importer, PackedStringArray([import_operation, cue, "--cache", cache]))
		return
	if import_operation == "upgrade-ui":
		import_operation = "upgrade-ui-v2"
		importer_status.text = "BUILDING RETAIL NAME SCREEN  ·  preserving existing v1 cache"
		importer_runner.run(_find_importer(), PackedStringArray([import_operation, str(AppSettings.data.get("cue_path", "")), "--cache", str(AppSettings.data.get("cache_dir", ""))]))
		return
	_load_retail_cache(str(AppSettings.data.get("cache_dir", "")))
	if cache_valid and retail_ui_valid:
		importer_status.text = "%s COMPLETE  ·  gameplay data and retail UI are verified" % import_operation.to_upper()
		importer_status.add_theme_color_override("font_color", FMUITheme.MINT)
		call_deferred("_show_title")
	elif cache_valid:
		importer_status.text = "GAMEPLAY CACHE READY  ·  retail UI extension did not pass validation"
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)
	else:
		importer_status.text = "IMPORT INCOMPLETE  ·  generated cache did not pass native validation"
		importer_status.add_theme_color_override("font_color", FMUITheme.RED)


func _load_retail_cache(preferred: String = "") -> void:
	cache_valid = false
	retail_ui_valid = false
	retail_ui_status = {}
	cache_dir = ""
	manifest = {}
	summary = {}
	cards = []
	duelists = []
	cards_by_id = {}
	bridge_catalog = {}
	var candidates := PackedStringArray()
	var explicit_cache := OS.get_environment("FM_IMPORT_CACHE").strip_edges()
	if not preferred.strip_edges().is_empty():
		candidates.append(preferred.strip_edges())
	elif not explicit_cache.is_empty():
		candidates.append(explicit_cache)
	else:
		for value in [str(AppSettings.data.get("cache_dir", "")), _default_cache_path()]:
			var candidate := str(value).strip_edges()
			if not candidate.is_empty() and not candidates.has(candidate):
				candidates.append(candidate)
	for candidate in candidates:
		var loaded_manifest: Variant = _read_json(candidate.path_join("disc_manifest.json"))
		var loaded_summary: Variant = _read_json(candidate.path_join("catalog/summary.json"))
		var loaded_cards: Variant = _read_json(candidate.path_join("catalog/cards.json"))
		var loaded_duelists: Variant = _read_json(candidate.path_join("catalog/duelists.json"))
		if typeof(loaded_manifest) != TYPE_DICTIONARY or typeof(loaded_summary) != TYPE_DICTIONARY or typeof(loaded_cards) != TYPE_DICTIONARY or typeof(loaded_duelists) != TYPE_DICTIONARY:
			continue
		var candidate_cards: Variant = loaded_cards.get("cards", [])
		var candidate_duelists: Variant = loaded_duelists.get("duelists", [])
		if typeof(candidate_cards) != TYPE_ARRAY or typeof(candidate_duelists) != TYPE_ARRAY:
			continue
		manifest = loaded_manifest
		summary = loaded_summary
		cards = candidate_cards
		duelists = candidate_duelists
		cache_dir = candidate
		if _cache_contract_is_exact():
			cache_valid = true
			break
	for card_value: Variant in cards:
		if typeof(card_value) == TYPE_DICTIONARY:
			cards_by_id[str(card_value.get("id", ""))] = card_value
	sound.remastered = AppSettings.data.get("music_profile")=="remastered"
	sound.configure(cache_dir if cache_valid else "",bool(AppSettings.data.get("muted",false)),_find_importer())
	if cache_valid:
		AppSettings.data["cache_dir"] = cache_dir
		retail_ui_status = retail_ui.open(cache_dir)
		retail_ui_valid = bool(retail_ui_status.get("ok", false))
		if bridge.available():
			var catalog_result := bridge.retail_catalog(cache_dir)
			if bool(catalog_result.get("ok", false)):
				bridge_catalog = catalog_result
				for entry in bridge_catalog.get("cards",[]):
					if cards_by_id.has(entry.id):
						cards_by_id[entry.id].playable = entry.get("playable",entry.kind=="monster")
						if entry.has("ritual_recipe"):
							cards_by_id[entry.id].ritual_recipe = entry.ritual_recipe
	_refresh_status()


func _cache_contract_is_exact() -> bool:
	if str(manifest.get("extraction_status", "")) != "complete":
		return false
	var source: Dictionary = manifest.get("source", {})
	var support: Dictionary = manifest.get("support", {})
	if str(source.get("bin_sha256", "")) != EXPECTED_HASH or not bool(support.get("supported", false)):
		return false
	if cards.size() != EXPECTED_CARD_COUNT or duelists.size() != EXPECTED_DUELIST_COUNT:
		return false
	if int(_summary_count("fusions")) != EXPECTED_FUSION_COUNT:
		return false
	return FileAccess.file_exists(cache_dir.path_join("catalog/fusions.json")) and FileAccess.file_exists(cache_dir.path_join("images/full/0001.png"))


func _native_ready() -> bool:
	return cache_valid and bridge.available() and bool(bridge_catalog.get("ok", false))


func _retail_title_ready() -> bool:
	if not retail_ui_valid or retail_ui == null:
		return false
	if not retail_ui.has_exact_screen("title-screen"):
		return false
	for asset_id in ["title-background-page", "title-logo-page", "title-copyright-page", "title-push-start-page"]:
		if not retail_ui.has_asset(asset_id):
			return false
	return true


func _retail_main_menu_ready() -> bool:
	return _retail_title_ready() and retail_ui.has_asset(FMRetailMainMenu.ATLAS_ASSET_ID)


func _refresh_status() -> void:
	if title_status == null:
		return
	if _native_ready():
		var presentation_status := "DISC MENU ATLAS READY  ·  OBSERVED LAYOUT" if _retail_main_menu_ready() else "EXACT TITLE VERIFIED  ·  MENU UPGRADE REQUIRED" if _retail_title_ready() else "STATIC RETAIL UI PAGES VERIFIED" if retail_ui_valid else "RETAIL UI UPGRADE REQUIRED"
		title_status.text = "NATIVE READY  ·  " + presentation_status
		title_status.add_theme_color_override("font_color", FMUITheme.MINT)
	elif cache_valid:
		title_status.text = "RETAIL DATA READY  ·  NATIVE CORE MISSING"
		title_status.add_theme_color_override("font_color", FMUITheme.GOLD)
	else:
		title_status.text = "RETAIL DATA IMPORT REQUIRED"
		title_status.add_theme_color_override("font_color", FMUITheme.GOLD)


func _default_cache_path() -> String:
	var home_dir := OS.get_environment("HOME")
	match OS.get_name():
		"macOS":
			return home_dir.path_join("Library/Application Support/FM Port/retail-cache-v1")
		"Windows":
			var local_data := OS.get_environment("LOCALAPPDATA")
			if local_data.is_empty():
				local_data = OS.get_environment("APPDATA")
			return local_data.path_join("FM Port/retail-cache-v1")
		_:
			var xdg_data := OS.get_environment("XDG_DATA_HOME")
			if xdg_data.is_empty():
				xdg_data = home_dir.path_join(".local/share")
			return xdg_data.path_join("fm-port/retail-cache-v1")


func _session_path() -> String:
	var directory := ProjectSettings.globalize_path("user://native-saves")
	DirAccess.make_dir_recursive_absolute(directory)
	return directory.path_join("free-duel.fmduel")


func _campaign_path() -> String:
	return two_player.slot_path(two_player.active)


## The save in the first memory card slot.
func first_save() -> String:
	var explicit := OS.get_environment("FM_NATIVE_CAMPAIGN_FILE").strip_edges()
	if not explicit.is_empty():
		var explicit_parent := explicit.get_base_dir()
		if not explicit_parent.is_empty():
			DirAccess.make_dir_recursive_absolute(explicit_parent)
		return explicit
	var directory := ProjectSettings.globalize_path("user://native-saves")
	DirAccess.make_dir_recursive_absolute(directory)
	return directory.path_join("campaign.fmprofile")


func _active_session_path() -> String:
	var current_path := str(current_duel.get("session_file", ""))
	return current_path if not current_path.is_empty() else _session_path()


func _find_core_bridge() -> String:
	var explicit := OS.get_environment("FMCORE_BRIDGE_BIN")
	if not explicit.is_empty() and FileAccess.file_exists(explicit):
		return explicit
	var custom_build := OS.get_environment("FM_BUILD_DIR")
	if not custom_build.is_empty():
		for relative in ["components/fmcore/fmcore-bridge", "fmcore-bridge", "Debug/fmcore-bridge.exe", "Release/fmcore-bridge.exe"]:
			var candidate := custom_build.path_join(relative)
			if FileAccess.file_exists(candidate):
				return candidate
	for root in _support_roots():
		for relative in ["build/components/fmcore/fmcore-bridge", "build/components/fmcore/fmcore-bridge.exe", "build/fmcore-bridge", "bin/fmcore-bridge", "fmcore-bridge", "bin/fmcore-bridge.exe", "fmcore-bridge.exe"]:
			var candidate := root.path_join(relative).simplify_path()
			if FileAccess.file_exists(candidate):
				return candidate
	return ""


func _find_importer() -> String:
	var explicit := OS.get_environment("FM_IMPORT_BIN")
	if not explicit.is_empty() and FileAccess.file_exists(explicit):
		return explicit
	for root in _support_roots():
		for relative in ["build/components/fmimport/fm-import", "build/components/fmimport/fm-import.exe", "build/fm-import", "bin/fm-import", "fm-import", "bin/fm-import.exe", "fm-import.exe"]:
			var candidate := root.path_join(relative).simplify_path()
			if FileAccess.file_exists(candidate):
				return candidate
	return ""


func _support_roots() -> PackedStringArray:
	var repo_root := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var executable_dir := OS.get_executable_path().get_base_dir()
	var roots := PackedStringArray([repo_root, executable_dir, executable_dir.path_join("support"), executable_dir.path_join("../Resources"), executable_dir.path_join("../Resources/support")])
	var explicit := OS.get_environment("FM_SUPPORT_ROOT")
	if not explicit.is_empty():
		roots.insert(0, explicit)
	return roots


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	return JSON.parse_string(file.get_as_text())


func _summary_count(key: String) -> int:
	var counts: Dictionary = summary.get("counts", {})
	return int(counts.get(key, 0))


func _card_for_id(card_id: String) -> Dictionary:
	var value: Variant = cards_by_id.get(card_id, {})
	return value if typeof(value) == TYPE_DICTIONARY else {}


func _card_name(card_id: String) -> String:
	if _uses_studio() and card_id.begins_with("mod:"):
		return str(studio._lookup(card_id).get("name", card_id))
	return str(_card_for_id(card_id).get("name", card_id))


func _duelist_index(duelist_id: String) -> int:
	for index in duelists.size():
		if str(duelists[index].get("id", "")) == duelist_id:
			return index
	return -1


func _duelist_name(duelist_id: String) -> String:
	if _uses_studio() and duelist_id.begins_with("mod:"):
		for record in studio.pack.duelists:
			if record.id==duelist_id:
				return record.name
	var index := _duelist_index(duelist_id)
	return str(duelists[index].get("name", duelist_id)) if index >= 0 else duelist_id


func _duelist_pool_stats(duelist: Dictionary) -> Dictionary:
	var weights: Array = duelist.get("deck_weights", [])
	var eligible := 0
	var strongest_attack := -1
	var strongest_name := "Unknown"
	var strongest_id := "retail:0001"
	for index in mini(weights.size(), cards.size()):
		if int(weights[index]) <= 0:
			continue
		eligible += 1
		var card: Dictionary = cards[index]
		if int(card.get("attack", 0)) > strongest_attack:
			strongest_attack = int(card.get("attack", 0))
			strongest_name = str(card.get("name", "Unknown"))
			strongest_id = str(card.get("id", "retail:0001"))
	return {"eligible": eligible, "strongest_name": strongest_name, "strongest_id": strongest_id}


func _bridge_opponent_ai(opponent_id: String) -> String:
	var values: Variant = bridge_catalog.get("opponents", [])
	if typeof(values) == TYPE_ARRAY:
		for value: Variant in values:
			if typeof(value) == TYPE_DICTIONARY and str(value.get("id", "")) == opponent_id:
				return "Level %d · deterministic" % int(value.get("ai_level", 0))
	return "Deterministic native AI"


func _nested_name(value: Variant) -> String:
	return str(value.get("name", "Unknown")) if typeof(value) == TYPE_DICTIONARY else str(value)


func _card_art(card_id: String, minimum: Vector2) -> Control:
	var holder := PanelContainer.new()
	holder.custom_minimum_size = minimum
	holder.add_theme_stylebox_override("panel", FMUITheme.box(Color("#09101b"), 10, Color("#33435c"), 1, 8, 8))
	var card := _card_for_id(card_id)
	var relative := ""
	if not card.is_empty():
		var images: Variant = card.get("images", {})
		if typeof(images) == TYPE_DICTIONARY:
			relative = str(images.get("full", ""))
	var path := cache_dir.path_join(relative) if not relative.is_empty() else ""
	if not path.is_empty() and FileAccess.file_exists(path):
		var image := Image.new()
		if image.load(path) == OK:
			var texture_rect := TextureRect.new()
			texture_rect.name = "NativeTitleRetailArt"
			texture_rect.texture = ImageTexture.create_from_image(image)
			texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			texture_rect.set_meta("card_art",int(card.get("retail_id",0)))
			texture_rect.set_meta("original_art",texture_rect.texture)
			holder.add_child(texture_rect)
			return holder
	var empty := _label("RETAIL ART\nNOT LOADED", 12, FMUITheme.DIM)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(empty)
	return holder


func _bridge_message(result: Dictionary) -> String:
	var error: Variant = result.get("error", {})
	if typeof(error) == TYPE_DICTIONARY and not error.is_empty():
		return str(error.get("message", error.get("code", "Unknown native-core error")))
	var errors: Variant = result.get("errors", [])
	if typeof(errors) == TYPE_ARRAY and not errors.is_empty() and typeof(errors[0]) == TYPE_DICTIONARY:
		return str(errors[0].get("message", errors[0].get("code", "Unknown native-core error")))
	return "Unknown native-core error"


func _show_bridge_error(title: String, result: Dictionary) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.dialog_text = _bridge_message(result)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 220))


func _run_native_self_test() -> void:
	var lifecycle: Dictionary = {}
	var test_root := OS.get_environment("FM_TEST_OUTPUT_DIR")
	if test_root.is_empty():
		test_root = OS.get_cache_dir().path_join("fm-native-self-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(test_root)
	var self_session := test_root.path_join("native-self-test.fmduel")
	var self_campaign_path := test_root.path_join("native-self-test-campaign.fmprofile")
	if FileAccess.file_exists(self_campaign_path):
		DirAccess.remove_absolute(self_campaign_path)
	var campaign_opened: Dictionary = {}
	var campaign_lifecycle: Dictionary = {}
	if cache_valid and bridge.available() and not duelists.is_empty():
		lifecycle = bridge.autoplay(cache_dir, str(duelists[0].get("id", "retail:duelist:01")), 305419896, self_session, str(bridge_catalog.get("default_player_template", "")))
		campaign_opened = bridge.new_campaign(cache_dir, "SELF TEST DUELIST", 305419896, self_campaign_path)
		if bool(campaign_opened.get("ok", false)):
			campaign_lifecycle = bridge.autoplay_campaign(cache_dir, self_campaign_path)
	var state: Dictionary = lifecycle.get("state", {})
	var players: Array = state.get("players", [])
	var result_value: Variant = lifecycle.get("result", null)
	var replay: Dictionary = lifecycle.get("replay", {})
	var save: Dictionary = lifecycle.get("save", {})
	var result := {
		"schema": "fm.native-app-self-test.v1",
		"native_only": true,
		"exact_retail_cache": cache_valid,
		"cards": cards.size(),
		"opponents": duelists.size(),
		"fusions": _summary_count("fusions"),
		"retail_art": FileAccess.file_exists(cache_dir.path_join("images/full/0001.png")),
		"bridge_found": bridge.available(),
		"catalog_loaded": bool(bridge_catalog.get("ok", false)),
		"duel_lifecycle": bool(lifecycle.get("ok", false)),
		"player_state": players.size() == 2,
		"duel_complete": result_value != null and typeof(result_value) == TYPE_DICTIONARY and state.get("winner", null) != null and int(state.get("winner")) >= 0,
		"rank": str(result_value.get("rank", "")) if typeof(result_value) == TYPE_DICTIONARY else "",
		"reward": str(result_value.get("reward_card_id", "")) if typeof(result_value) == TYPE_DICTIONARY else "",
		"replay_verified": bool(replay.get("verified", false)),
		"save_reloaded": bool(save.get("reloaded", false)),
		"state_hash": str(lifecycle.get("state_hash", "")),
		"campaign_created": bool(campaign_opened.get("ok", false)),
		"campaign_id": str(campaign_lifecycle.get("campaign_id", "")),
		"campaign_phase": str(campaign_lifecycle.get("phase", "")),
		"campaign_profile": str(campaign_lifecycle.get("profile_name", "")),
		"campaign_duels": int(campaign_lifecycle.get("completed_duels", 0)),
		"campaign_rewards": campaign_lifecycle.get("rewards", []).size(),
		"campaign_reloaded": bool(campaign_lifecycle.get("save", {}).get("reloaded", false)),
		"campaign_source_status": str(campaign_opened.get("node", {}).get("source_status", ""))
	}
	var ok := bool(result["native_only"]) and bool(result["exact_retail_cache"]) and int(result["cards"]) == EXPECTED_CARD_COUNT and int(result["opponents"]) == EXPECTED_DUELIST_COUNT and int(result["fusions"]) == EXPECTED_FUSION_COUNT and bool(result["retail_art"]) and bool(result["bridge_found"]) and bool(result["catalog_loaded"]) and bool(result["duel_lifecycle"]) and bool(result["player_state"]) and bool(result["duel_complete"]) and not str(result["rank"]).is_empty() and not str(result["reward"]).is_empty() and bool(result["replay_verified"]) and bool(result["save_reloaded"]) and not str(result["state_hash"]).is_empty() and bool(result["campaign_created"]) and str(result["campaign_id"]) == "native:provisional-trial" and str(result["campaign_phase"]) == "complete" and str(result["campaign_profile"]) == "SELF TEST DUELIST" and int(result["campaign_duels"]) > 0 and int(result["campaign_rewards"]) > 0 and bool(result["campaign_reloaded"]) and str(result["campaign_source_status"]) == "provisional"
	result["ok"] = ok
	print("FM_NATIVE_SELF_TEST " + JSON.stringify(result, "", false))
	if FileAccess.file_exists(self_session):
		DirAccess.remove_absolute(self_session)
	if FileAccess.file_exists(self_campaign_path):
		DirAccess.remove_absolute(self_campaign_path)
	_close_player(0 if ok else 1)


func _scroll_column(name_value: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name_value
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_host.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 16)
	scroll.add_child(column)
	return column


func _screen_header(parent: VBoxContainer, eyebrow: String, heading: String, body: String) -> void:
	parent.add_child(_label(eyebrow, 10, FMUITheme.MINT))
	parent.add_child(_label(heading, 31, FMUITheme.INK))
	var description := _label(body, 13, FMUITheme.MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(0, 40)
	parent.add_child(description)


func _path_field(parent: VBoxContainer, label_text: String, value: String, button_text: String, callback: Callable) -> LineEdit:
	parent.add_child(_label(label_text, 9, FMUITheme.DIM))
	var row := HBoxContainer.new()
	parent.add_child(row)
	var edit := LineEdit.new()
	edit.text = value
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var button := Button.new()
	button.text = button_text
	button.pressed.connect(callback)
	row.add_child(button)
	return edit


func _menu_button(heading: String, detail: String) -> Button:
	var button := Button.new()
	button.text = heading + "\n" + detail
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 54)
	button.add_theme_font_size_override("font_size", 13)
	return button


func _back_button() -> Button:
	var button := Button.new()
	button.text = "←  RETURN TO MAIN MENU" if _retail_main_menu_ready() else "←  RETURN TO TITLE"
	if _uses_studio():
		button.text = "←  RETURN TO CARD STUDIO"
	button.pressed.connect(_show_main_menu_or_title)
	button.add_to_group("fm_back")
	return button


func _panel(accent: Color = Color("#40506a")) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#101a2a"), 13, accent, 1, 0, 0))
	return panel


func _panel_column(panel: PanelContainer, margin_size: int = 16) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, margin_size)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return column


func _label(text_value: String, size_value: int = 14, color: Color = FMUITheme.INK) -> Label:
	var value := Label.new()
	value.text = text_value
	value.add_theme_font_size_override("font_size", size_value)
	value.add_theme_color_override("font_color", color)
	return value


func _retail_label(text_value: String, size_value: int = 14, color: Color = Color.WHITE) -> Label:
	var value := _label(text_value, size_value, color)
	value.add_theme_constant_override("outline_size", 3)
	value.add_theme_color_override("font_outline_color", Color("#050505"))
	return value


func _anchor_control(value: Control, left: float, top: float, right: float, bottom: float) -> void:
	value.anchor_left = left
	value.anchor_top = top
	value.anchor_right = right
	value.anchor_bottom = bottom
	value.offset_left = 0
	value.offset_top = 0
	value.offset_right = 0
	value.offset_bottom = 0


func _pill(text_value: String, color: Color, background: Color) -> Control:
	return _pill_control(_label(text_value, 9, color), background, color.darkened(0.45))


func _pill_control(control: Control, background: Color, border: Color) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", FMUITheme.box(background, 99, border, 1, 12, 6))
	panel.add_child(control)
	return panel


func _callout(title: String, body: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#111d2b"), 10, color.darkened(0.45), 1, 14, 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	box.add_child(_label(title, 10, color))
	var body_label := _label(body, 11, FMUITheme.MUTED)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(body_label)
	return panel


func _key_values(values: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 7)
	for row_value: Variant in values:
		var row: Array = row_value
		grid.add_child(_label(str(row[0]).to_upper(), 9, FMUITheme.DIM))
		var value_label := _label(str(row[1]), 11, FMUITheme.INK)
		value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(value_label)
	return grid


func _mini_state(title: String, value: String, color: Color) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(150, 58)
	panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#111c2c"), 9, Color("#2f3e55"), 1, 10, 7))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	box.add_child(_label(title, 8, FMUITheme.DIM))
	var value_label := _label(value, 10, color)
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(value_label)
	return panel


func _format_number(value: int) -> String:
	var raw := str(value)
	var result := ""
	for index in raw.length():
		if index > 0 and (raw.length() - index) % 3 == 0:
			result += ","
		result += raw[index]
	return result


func _short_hash(value: String) -> String:
	return value if value.length() <= 14 else value.left(8) + "…" + value.right(6)
