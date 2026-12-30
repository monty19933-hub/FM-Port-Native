class_name FMTwoPlayer
extends Node

## Main menu, 2P DUEL and TRADE. The PlayStation version reads player 1
## from the memory card in slot 1 and player 2 from slot 2. Here the slots
## are two campaign files. Slot 2 can hold a new game or a friend's save.
# Loaded when somebody trades. Preloaded here, Godot finds it in the middle of
# a ring of scripts and never frees any of them.
const TRADE := "res://controls/trade_screen.gd"
var main: Control
var mode := ""
## Which save NEW GAME and LOAD use. Always slot 1 after a restart.
var active := 1
var loader: FMCardLoader


func slot_path(slot: int) -> String:
	var first: String = main.first_save()
	return first if slot==1 else first.get_basename()+"-2."+first.get_extension()


func start(next: String) -> void:
	if is_instance_valid(loader):
		return
	mode = next
	loader = FMCardLoader.new()
	if not loader.configure(main.cache_dir,_read,_check):
		loader.free()
		main._set_retail_main_menu_notice("MEMORY CARD SCREEN ASSETS UNAVAILABLE")
		return
	loader.sound = main.sound
	loader.loaded.connect(_loaded)
	loader.cancelled.connect(_close_loader)
	loader.failed.connect(_failed)
	main.retail_main_menu.set_notice("")
	main.screen_host.add_child(loader)


func _close_loader() -> void:
	if is_instance_valid(loader):
		loader.queue_free()
	loader = null


func _read(slot: int) -> Dictionary:
	if not FileAccess.file_exists(slot_path(slot)):
		return {"ok":false}
	var state: Dictionary = main.bridge.campaign_status(main.cache_dir,slot_path(slot))
	if not state.ok or state.campaign_id!="native:story-v2":
		return {"ok":false,"message":"ILLEGAL DATA!"}
	return {"ok":true,"state":state}


func _check(saves: Array) -> Array:
	if saves[0].duelist_code!=saves[1].duelist_code:
		return []
	return [["YOU CANNOT TRADE WITH" if mode=="trade" else "YOU CANNOT COMPETE WITH",12],["SAME DUELIST CODES!",12]]


func _failed(slot: int) -> void:
	_close_loader()
	if slot==1 and not FileAccess.file_exists(slot_path(1)):
		main._set_retail_main_menu_notice("PLAYER 1 NEEDS A SAVE. START WITH NEW GAME.")
	elif slot==2 and not FileAccess.file_exists(slot_path(2)):
		_offer_second_save()
	elif slot==0:
		main._set_retail_main_menu_notice("BOTH SAVES ARE THE SAME DUELIST. F8 CHANGES PLAYER 2.")
	else:
		main._set_retail_main_menu_notice("THIS SAVE CANNOT BE USED. PRESS F8 FOR BOTH SAVES.")


# The rows slide out and the menu goes dark before the next page appears.
# Until then the loader keeps the buttons away from both.
func _loaded(saves: Array) -> void:
	main.retail_main_menu.depart(func():
		_close_loader()
		if mode=="trade":
			_open_trade(saves)
		else:
			_open_rules(saves),true)


func _open_trade(saves: Array) -> void:
	var page: ColorRect = load(TRADE).new()
	if not page.configure(main.cache_dir,saves,main.cards,main._duel_definition,_trade.bind(saves)):
		page.free()
		main._set_retail_main_menu_notice("TRADE ASSETS UNAVAILABLE")
		return
	page.sound = main.sound
	page.closed.connect(_back_to_menu)
	main._clear_screen()
	main._set_retail_duel_mode(true)
	main.screen_host.add_child(page)


func _open_rules(saves: Array) -> void:
	var names := saves.map(func(save): return str(save.profile_name))
	var page := FMDuelRules.new()
	if not page.configure(main.cache_dir,names):
		page.free()
		main._set_retail_main_menu_notice("2P DUEL ASSETS UNAVAILABLE")
		return
	page.sound = main.sound
	page.closed.connect(_back_to_menu)
	page.begin.connect(_duel.bind(names))
	main._clear_screen()
	main._set_retail_duel_mode(true)
	main.screen_host.add_child(page)


# Neither save changes in a two-player duel. Nobody wins a card.
func _duel(points: Array, open_cards: bool, names: Array) -> void:
	var file: String = slot_path(1).get_base_dir().path_join("two-player.fmduel")
	var answer: Dictionary = main.bridge.new_versus(main.cache_dir,slot_path(1),slot_path(2),points,randi(),file)
	var page := FMVersusDuel.new()
	if not answer.ok or not page.configure(main.cache_dir,answer,names,open_cards,main._duel_definition):
		page.free()
		_back_to_menu()
		main._set_retail_main_menu_notice("THIS DUEL CANNOT START" if answer.ok else str(main._bridge_message(answer)).to_upper().left(60))
		return
	page.bridge = main.bridge
	page.sound = main.sound
	page.closed.connect(_back_to_menu)
	page.score_changed.connect(main._update_music)
	main._clear_screen()
	main._set_retail_duel_mode(true)
	main.screen_host.add_child(page)


# Keeps a copy of both saves first, then changes both or neither.
func _trade(first: Array, second: Array, saves: Array) -> Dictionary:
	for player in 2:
		if not _keep(player+1,saves[player],"Before a trade"):
			return {"ok":false}
	var answer: Dictionary = main.bridge.trade(main.cache_dir,slot_path(1),slot_path(2),
		int(saves[0].revision),int(saves[1].revision),first,second)
	if answer.ok:
		for player in 2:
			saves[player] = answer.players[player]
		main.campaign_state = answer.players[active-1]
	return answer


func _keep(slot: int, state: Dictionary, label: String) -> bool:
	var saved: String = main.autosave.checkpoint(slot_path(slot),{
		"label":label, "revision":int(state.get("revision",0)),
		"profile_name":str(state.get("profile_name","")),
		"wins":int(state.get("completed_duels",0)),
		"star_chips":int(state.get("star_chips",0)),
		"campaign_id":str(state.get("campaign_id","")),
	})
	if saved.is_empty():
		main.autosave.notify("AUTOSAVE FAILED   ·   "+main.autosave.last_error,FMUITheme.RED)
	return not saved.is_empty()


func _back_to_menu() -> void:
	var row := 3 if mode=="trade" else 2
	main._show_retail_main_menu(-1,"fade")
	if main.retail_main_menu:
		main.retail_main_menu.point_at(row)


## A trade or a two-player duel is on screen.
func busy() -> bool:
	return is_instance_valid(loader) or main.screen_host.has_node("TradeScreen") or main.screen_host.has_node("DuelRules") or main.screen_host.has_node("VersusDuel")


func hushed() -> bool:
	var duel := main.screen_host.get_node_or_null("VersusDuel") as FMVersusDuel
	return duel!=null and duel.hushed()


func score() -> int:
	if main.screen_host.has_node("TradeScreen"):
		return 45
	if main.screen_host.has_node("DuelRules"):
		return 44
	var duel := main.screen_host.get_node_or_null("VersusDuel") as FMVersusDuel
	return duel.score() if duel else -1


func _offer_second_save() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.name = "SecondSaveDialog"
	dialog.title = "Player 2 needs a save"
	dialog.dialog_text = "The PlayStation game reads player 2 from a second memory card.\n\nStart a new game for player 2, or choose a save from another computer."
	dialog.ok_button_text = "NEW GAME"
	dialog.add_button("CHOOSE A SAVE",true,"import")
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_new_game(2,true))
	dialog.custom_action.connect(func(_action):
		dialog.queue_free()
		_choose_file(true))
	dialog.canceled.connect(dialog.queue_free)
	main.add_child(dialog)
	dialog.popup_centered(Vector2i(620,240))


# Player 2 gets their own starting deck, so the deal is not repeated.
func _new_game(slot: int, resume := false) -> void:
	main._clear_screen()
	main._set_retail_duel_mode(true)
	var editor := FMRetailNameEntry.new()
	editor.configure(main.retail_ui)
	editor.sound = main.sound
	editor.canceled.connect(main._show_retail_main_menu)
	editor.name_confirmed.connect(func(title: String):
		main.ask_drops(editor,func(drops: int, page: Control):
			var message := create(slot,title,randi(),drops)
			if message.is_empty():
				main._show_retail_main_menu()
				if resume:
					_back_to_menu()
					start(mode)
				else:
					main.autosave.notify("%s IS READY AS PLAYER %d"%[title.to_upper(),slot])
			else:
				main._show_bridge_error("Player %d could not start"%slot,{"error":{"message":message}})
				page.resume_editing()))
	main.screen_host.add_child(editor)
	editor.arrive()


func create(slot: int, title: String, seed: int, drops := 1) -> String:
	if FileAccess.file_exists(slot_path(slot)):
		var old: Dictionary = main.bridge.campaign_status(main.cache_dir,slot_path(slot))
		if not _keep(slot,old if old.ok else {},"Before starting a new game"):
			return main.autosave.last_error
	var made: Dictionary = main.bridge.new_campaign(main.cache_dir,title,seed,slot_path(slot),true,drops)
	return "" if made.ok else main._bridge_message(made)


func _choose_file(resume := false) -> void:
	var dialog := FileDialog.new()
	dialog.name = "SecondSaveFile"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.use_native_dialog = true
	dialog.title = "Choose player 2's save"
	dialog.filters = PackedStringArray(["*.fmprofile ; Forbidden Memories save"])
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		var message := insert(path)
		if not message.is_empty():
			main._show_bridge_error("This save cannot be used",{"error":{"message":message}})
		elif resume:
			start(mode)
		else:
			main.autosave.notify("PLAYER 2'S SAVE WAS COPIED"))
	dialog.canceled.connect(dialog.queue_free)
	main.add_child(dialog)
	dialog.popup_centered_ratio(0.7)


## Copy someone's save into slot 2. The chosen file itself never changes.
func insert(path: String) -> String:
	var target := slot_path(2)
	if path.simplify_path() in [target.simplify_path(),slot_path(1).simplify_path()]:
		return "This save is already in use."
	var state: Dictionary = main.bridge.campaign_status(main.cache_dir,path)
	if not state.ok:
		return main._bridge_message(state)
	if state.campaign_id!="native:story-v2":
		return "Only story saves can duel or trade."
	var first: Dictionary = main.bridge.campaign_status(main.cache_dir,slot_path(1)) if FileAccess.file_exists(slot_path(1)) else {"ok":false}
	if first.ok and first.duelist_code==state.duelist_code:
		return "This is a copy of player 1's save."
	if FileAccess.file_exists(target):
		var old: Dictionary = main.bridge.campaign_status(main.cache_dir,target)
		if not _keep(2,old if old.ok else {},"Before changing player 2"):
			return main.autosave.last_error
	return copy(path,target)


static func copy(from: String, to: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(from)
	var file := FileAccess.open(to+".tmp",FileAccess.WRITE)
	if bytes.is_empty() or file==null:
		return "The file could not be copied."
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(to+".tmp")!=bytes or DirAccess.rename_absolute(to+".tmp",to)!=OK:
		DirAccess.remove_absolute(to+".tmp")
		return "The file could not be copied."
	return ""


## F8: which save is in which slot, and which one to play with.
func show_cards() -> void:
	if busy() or main.has_node("MemoryCards"):
		return
	var panel := AcceptDialog.new()
	panel.name = "MemoryCards"
	panel.title = "Memory cards   /   F8"
	panel.get_ok_button().text = "Done"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",14)
	box.custom_minimum_size.x = 600
	panel.add_child(box)
	for slot in [1,2]:
		var exists := FileAccess.file_exists(slot_path(slot))
		var state: Dictionary = main.bridge.campaign_status(main.cache_dir,slot_path(slot)) if exists else {"ok":false}
		var title := "Player %d"%slot
		var detail := "No save yet"
		if state.ok:
			title += "   ·   "+str(state.profile_name)
			detail = "%d story duels won   ·   %d star chips   ·   %d cards"%[int(state.get("completed_duels",0)),int(state.get("star_chips",0)),state.inventory.size()]
		elif exists:
			detail = "This save cannot be read"
		box.add_child(main._label(title,18,FMUITheme.INK if slot!=active else FMUITheme.MINT))
		box.add_child(main._label(detail,14,FMUITheme.MUTED))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		box.add_child(row)
		_button(row,"PlaySlot%d"%slot,"PLAYING NOW" if slot==active else "PLAY THIS SAVE",state.ok and slot!=active,func():
			panel.hide()
			play(slot))
		if slot==2:
			_button(row,"NewSlot2","NEW GAME",true,func():
				panel.hide()
				_confirm_new(exists))
			_button(row,"InsertSlot2","CHOOSE A SAVE",true,func():
				panel.hide()
				_choose_file())
		_button(row,"ExportSlot%d"%slot,"SAVE A COPY",state.ok,func():
			panel.hide()
			_export(slot))
	box.add_child(main._label(FMTwoPads.HELP,13,FMUITheme.MUTED))
	panel.visibility_changed.connect(func():
		if not panel.visible:
			panel.queue_free())
	main.add_child(panel)
	panel.popup_centered()


func _button(row: HBoxContainer, id: String, text: String, enabled: bool, action: Callable) -> void:
	var button := Button.new()
	button.name = id
	button.text = text
	button.disabled = not enabled
	button.pressed.connect(action)
	row.add_child(button)


func play(slot: int) -> void:
	active = slot
	main.campaign_state = {}
	main._show_main_menu_or_title.call_deferred()
	main.autosave.notify("NOW PLAYING PLAYER %d'S SAVE"%slot)


func _confirm_new(exists: bool) -> void:
	if not exists:
		_new_game(2)
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Replace player 2?"
	dialog.dialog_text = "A new game replaces player 2's save. The current one is kept as an autosave."
	dialog.ok_button_text = "NEW GAME"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_new_game(2))
	dialog.canceled.connect(dialog.queue_free)
	main.add_child(dialog)
	dialog.popup_centered(Vector2i(620,200))


func _export(slot: int) -> void:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.use_native_dialog = true
	dialog.title = "Save a copy of player %d"%slot
	dialog.current_file = "player-%d.fmprofile"%slot
	dialog.filters = PackedStringArray(["*.fmprofile ; Forbidden Memories save"])
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		if path.simplify_path() in [slot_path(1).simplify_path(),slot_path(2).simplify_path()]:
			main._show_bridge_error("The copy was not saved",{"error":{"message":"Choose another place for the copy."}})
			return
		var message := copy(slot_path(slot),path)
		if message.is_empty():
			main.autosave.notify("COPY SAVED")
		else:
			main._show_bridge_error("The copy was not saved",{"error":{"message":message}}))
	dialog.canceled.connect(dialog.queue_free)
	main.add_child(dialog)
	dialog.popup_centered_ratio(0.7)
