extends SceneTree

var output := OS.get_environment("FM_TEST_OUTPUT_DIR")
var failures := PackedStringArray()
const Player := preload("res://tests/table_player.gd")
var app


func _initialize() -> void:
	if output.is_empty():
		output = OS.get_cache_dir().path_join("fm-studio-test-%d" % OS.get_process_id())
		OS.set_environment("FM_TEST_OUTPUT_DIR", output)
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")


func check(test: bool, description: String) -> void:
	if not test:
		failures.append(description)
		printerr(description)


func snapshot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))


# Sits down at the duel that has just begun.
func _table(hands: Player) -> FMSoloScreen:
	var table := app.native_table as FMSoloScreen
	table.set_process(false)
	hands.quick = true
	hands.sit(table)
	hands.settle()
	return table


func _run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app._show_studio()
	var studio: FMCardStudio = app.studio
	check(studio.pack.fusions.size() == 1 and studio.preview.artwork != null, "Starter recipe or art missing")
	await snapshot("cards")
	studio._choose(true, 0)
	await snapshot("fusions")
	var path := output.path_join("Authored pack.fmpack")
	studio._choose(false, 0)
	studio._add()
	var card: Dictionary = studio.pack.cards[1]
	card.name = "Silver Quill"
	card.description = "Ink & snow."
	card.attack = 1234
	card.guardian_stars = ["venus", "mercury"]
	studio.namespace_edit.text = "test.pack"
	studio._namespace_changed("test.pack")
	studio._choose(true, 0)
	var recipe: Dictionary = studio.pack.fusions[0]
	recipe.left_card_id = card.id
	recipe.right_card_id = "retail:0002"
	check(recipe.result_card_id == studio.pack.cards[0].id, "Broken namespace migration")
	if not studio.save_pack(path):
		printerr("Cannot export: ", studio.status.text)
		quit(1)
		return
	var zip_hash := FileAccess.get_sha256(path)
	studio.pack.fusions.append({"id": "mod:test.pack:duplicate", "left_card_id": recipe.right_card_id, "right_card_id": recipe.left_card_id, "result_card_id": card.id})
	check(not studio.save_pack(path), "Duplicate reversed recipe accepted")
	studio.pack.fusions.pop_back()
	recipe.left_card_id = "retail:0008"
	check(not studio.save_pack(path) and studio.status.text.contains("recipe"), "Retail conflict accepted or unreported: " + studio.status.text)
	check(FileAccess.get_sha256(path) == zip_hash, "Failed export clobbered pack")
	studio.new_pack()
	check(studio.open_pack(path), "Reopen failed: " + studio.status.text)
	check(studio.pack.cards[1].name == card.name and studio.preview.artwork != null, "Art or monster lost")
	studio._choose(true, 0)
	studio.test_button.pressed.emit()
	if app.duel_context != "workshop":
		printerr("Preview launch failed: ", studio.status.text)
		quit(1)
		return
	var player: Dictionary = app.current_duel.state.players[0]
	check(player.hand[0].id == card.id and player.hand[1].id == "retail:0002", "Wrong opening hand")
	app._toggle_commands(true)
	app.hand_host.get_child(1).grab_focus()
	var confirm := InputEventAction.new()
	confirm.action = "ui_accept"
	confirm.pressed = true
	app.hand_host.get_child(1)._gui_input(confirm)
	check(app.legal_actions_host.get_child(0).has_focus(), "Hand confirmation did not enter commands")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	app.legal_actions_host.get_child(0).gui_input.emit(cancel)
	check(app.hand_host.get_child(1).has_focus(), "Cancel did not return to the selected card")
	await snapshot("before")
	var selected := false
	for button in app.legal_actions_host.get_children():
		if button.get_meta("action_id", "") == "fuse:0:1:moon":
			button.pressed.emit()
			selected = true
			break
	if not selected:
		printerr("Missing fusion button: ", app.current_duel.legal_actions)
		quit(1)
		return
	await snapshot("after")
	player = app.current_duel.state.players[0]
	check(player.hand.size() == 3 and player.field.size() == 1, "Wrong fusion hand/field")
	check(player.field[0].card.id == recipe.result_card_id and player.field[0].guardian == "moon", "Wrong result")
	check(app.player_field_host.get_child(0).artwork != null, "Custom field texture missing")
	var state_hash: String = app.current_duel.state_hash
	app._save_checkpoint()
	check(app.save_status.text.begins_with("SAVED + RELOADED") and app.current_duel.state_hash == state_hash, "Reload failed")
	var before := FileAccess.get_sha256(app.test_session)
	var missing: Dictionary = app.bridge.load_duel(app.cache_dir, app.test_session)
	check(not missing.ok, "Save accepted without pack")
	var changed := studio.pack.duplicate(true)
	changed.cards[1].defense = 2500
	changed.content_hash = studio.service.compute_hash(changed)
	var stale: Dictionary = app.bridge.studio("action", app.cache_dir, studio._write_manifest(changed), app.test_session, "end")
	check(not stale.ok and before == FileAccess.get_sha256(app.test_session), "Changed pack accepted or save overwritten")
	app._show_studio()
	check(studio.visible and app.current_duel.is_empty(), "Test duel leaked into game")
	studio._choose(true,0)
	studio.test_button.pressed.emit()
	var hands := Player.new()
	var table := _table(hands)
	for slot in [0,1,3,2,4]:
		hands.to_card(slot)
		hands.press("up")
	check(table.marked==[0,1,3,2,4],"Wrong marker order")
	hands.to_card(3)
	hands.press("down")
	check(table.marked==[0,1,2,4],"Down didn't remove the third mark")
	for slot in [0,1,2,4]:
		hands.to_card(slot)
		hands.press("down")
	check(table.marked.is_empty(),"Down didn't remove every mark")
	for slot in [1,0,2]:
		hands.to_card(slot)
		hands.press("up")
	hands.press("cross")
	check(table.phase=="place","Multi-card zone missing")
	table.handle(0,"cross",true)
	# The table answers a field later. Then the cards come together before
	# they combine.
	while table._held>0:
		table._process(1.0/60)
	table.skip()
	check(table.phase=="merging" and table.merge_steps.size()==2,"Cards don't combine")
	check(table.merge_steps[0].result.id==recipe.result_card_id,"Intermediate custom fusion missing")
	var expected: String = table.result.id
	for tick in 100:
		table._process(1.0/60)
	await snapshot("chain")
	hands.settle()
	check(table.phase=="guardian","Skipped past result guardian")
	hands.press("cross")
	var merged: Dictionary = app.current_duel.state.players[0]
	check(merged.hand.size()==2 and merged.field[0].card.id==expected,"Chain applied incorrectly")
	var hash_before: String = app.current_duel.state_hash
	app._save_checkpoint()
	check(app.current_duel.state_hash==hash_before and app.current_duel.replay.verified,"Chain replay failed")
	# Play custom material first, then combine with the remaining
	# ingredient next turn. Step back from the table before committing.
	app._show_studio()
	studio._choose(true,0)
	studio.test_button.pressed.emit()
	table = _table(hands)
	hands.perform("play:0:venus")
	hands.perform("end")
	if table.facts.players[0].field.size()!=1:
		printerr("Field ingredient did not survive the opening turn")
		quit(1)
		return
	hands.to_card(0)
	hands.press("cross")
	hands.turn_to(false)
	hands.press("cross")
	check(table.phase=="place","A single card found no space")
	hands.press("circle")
	check(table.phase=="turn","The card did not stay raised")
	hands.press("circle")
	check(table.phase=="hand" and hands.asked==["end"],"Cancel did not lead back to the hand")
	hands.press("cross")
	hands.turn_to(false)
	hands.press("cross")
	hands.to_column(int(table.spaces[0][0]))
	table.handle(0,"cross",true)
	# The table answers a field later. Then the cards come together before
	# they combine.
	while table._held>0:
		table._process(1.0/60)
	table.skip()
	check(table.phase=="merging" and table.result.id==recipe.result_card_id,"Occupied zone ignored recipe")
	for tick in 100:
		table._process(1.0/60)
	await snapshot("field-chain")
	hands.settle()
	check(table.phase=="guardian","No guardian star for the field fusion")
	hands.press("cross")
	check(hands.problems.is_empty(),"Table: "+"; ".join(hands.problems))
	var placed: Array = app.current_duel.state.players[0].field
	check(placed.size()==1 and placed[0].card.id==recipe.result_card_id and not placed[0].face_down,"Field fusion didn't replace material")
	hash_before = app.current_duel.state_hash
	app._save_checkpoint()
	check(app.current_duel.state_hash==hash_before and app.current_duel.replay.verified,"Field replay failed")
	app._show_studio()
	studio._choose(false, 1)
	studio._play()
	check(app.current_duel.state.players[0].hand[0].id == card.id, "Card probe failed")
	app._apply_native_action("play:0:venus")
	check(app.current_duel.state.players[0].field[0].card.attack == 1234, "Edited stats missing")
	app._show_studio()
	studio.opponent_index = 38
	studio.deck_ids = [card.id, "retail:0002", "retail:0008"]
	studio._free_duel()
	var dialog := studio.get_child(-1) as AcceptDialog
	await snapshot("deck")
	check(dialog != null and dialog.visible, "Missing pack duel dialog")
	var active_save: String = studio.duel_directory.path_join(studio.pack.content_hash + ".fmtest")
	if FileAccess.file_exists(active_save):
		# Test isolation: never replace an earlier run's duel.
		dialog.hide()
		studio.duel_directory = studio.scratch
		studio._free_duel()
		dialog = studio.get_child(-1) as AcceptDialog
	for button in dialog.find_children("*", "Button", true, false):
		if button.text == "Start duel":
			button.pressed.emit()
			break
	if app.duel_context != "workshop":
		printerr("Free duel failed: ", studio.status.text)
		quit(1)
		return
	check(app.current_duel.opponent_id == "retail:duelist:39", "Wrong selected opponent")
	check(app.current_duel.starting_decks[0].size() == 40, "Deck should fill to 40")
	check(app.current_duel.starting_decks[0][0] == card.id, "Deck order before shuffle incorrect")
	app._apply_native_action("end")
	var resume_hash: String = app.current_duel.state_hash
	app._show_studio()
	studio._free_duel()
	dialog = studio.get_child(-1) as AcceptDialog
	for button in dialog.find_children("*", "Button", true, false):
		if button.text == "Resume duel":
			button.pressed.emit()
			break
	check(app.duel_context == "workshop" and app.current_duel.state_hash == resume_hash, "Pack duel did not resume")
	app._show_studio()
	# Studio restarts the menu music after the last duel. Let the audio
	# mixer retire these playbacks before shutting down the test process.
	app.sound.stop_all()
	if DisplayServer.get_name() != "headless":
		await create_timer(0.4).timeout
	app.queue_free()
	await process_frame
	if failures.is_empty():
		print("FM_WORKSHOP_SMOKE_OK")
	quit(0 if failures.is_empty() else 1)
