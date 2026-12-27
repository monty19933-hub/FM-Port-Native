extends SceneTree

## Main menu TRADE and 2P DUEL through the real app and real key events.
## Uses isolated files only. With -- --pads every key becomes the same button
## on one of two controllers.
var app
var out: String
var one: String
var two: String
var failures := 0
var pads := "--pads" in OS.get_cmdline_user_args()


func _initialize() -> void:
	out = OS.get_environment("FM_TEST_OUTPUT_DIR")
	if out.is_empty():
		out = OS.get_cache_dir()
	out = out.path_join("two-player-%d"%OS.get_process_id())
	one = out.path_join("test.fmprofile")
	two = out.path_join("test-2.fmprofile")
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",one)
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	FMTwoPads.seats = {0:0,1:1}
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("TWO PLAYER: "+message)


## Give a save some spare cards, the way won duels would.
func enrich(path: String, numbers: Array) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for i in lines.size():
		if lines[i].begins_with("rewards "):
			lines[i] = "rewards %d"%numbers.size()
			for n in numbers:
				lines[i] += " "+("retail:%04d"%n).to_ascii_buffer().hex_encode()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()


func button(player: int, title: String) -> void:
	for down in [true,false]:
		var event: InputEvent
		if title in ["l2","r2"]:
			event = InputEventJoypadMotion.new()
			event.axis = JOY_AXIS_TRIGGER_LEFT if title=="l2" else JOY_AXIS_TRIGGER_RIGHT
			event.axis_value = 1.0 if down else 0.0
		else:
			event = InputEventJoypadButton.new()
			event.button_index = FMTwoPads.BUTTONS.find_key(title)
			event.pressed = down
		event.device = player
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func key(code: Key) -> void:
	if pads and FMTwoPads.KEYS.has(code):
		button(FMTwoPads.KEYS[code][0],FMTwoPads.KEYS[code][1])
		return
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)


func page(id: String) -> Node:
	return app.screen_host.get_node_or_null(id)


## Fields pass without waiting for the clock.
func fields(node: Node, count: int) -> void:
	for i in count:
		if is_instance_valid(node) and node.is_inside_tree():
			node.advance()


func menu(mode: String) -> void:
	app._show_retail_main_menu()
	await process_frame
	app.retail_main_menu.move_selection(2 if mode=="2p_duel" else 3)
	app.retail_main_menu.activate_selection()
	await process_frame
	check(is_instance_valid(app.two_player.loader),"%s did not ask for the memory cards"%mode)
	if is_instance_valid(app.two_player.loader):
		app.two_player.loader.set_process(false)
		app.retail_main_menu.set_process(false)


## Press X on the question, then let the messages run. As in the original
## the rows start two fields after the box is gone, and eighteen fields
## later it gets dark.
func load_cards() -> void:
	var loader: FMCardLoader = app.two_player.loader
	var menu: FMRetailMainMenu = app.retail_main_menu
	fields(loader,20)
	# The cards are the first player's business.
	key(KEY_H)
	key(KEY_A)
	check(loader.step==FMCardLoader.Step.ASK,"the loader listens to the wrong button")
	key(KEY_X)
	var seen := {}
	for field in 400:
		if not is_instance_valid(loader) or not loader.is_inside_tree():
			break
		menu.advance()
		var curtain := FMPageCurtain.over(menu._display)
		if curtain:
			curtain.set_process(false)
			curtain.advance()
		if is_instance_valid(loader) and loader.is_inside_tree():
			loader.advance()
			if loader.step!=FMCardLoader.Step.OVER and loader.after!="loaded":
				continue
			if loader.box.move==FMCardBox.Move.GONE:
				seen.get_or_add("gone",field)
			if menu.offset(0)!=0:
				seen.get_or_add("rows",field)
			if curtain and curtain.level(0)>0:
				seen.get_or_add("dark",field)
	if not seen.is_empty():
		check(seen.get("rows",0)-seen.gone==2 and seen.get("dark",0)-seen.gone==20,"the menu leaves with %s"%seen)
	await process_frame


func state(path: String) -> Dictionary:
	return app.bridge.campaign_status(app.cache_dir,path)


func _run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not app._native_ready():
		printerr("TWO PLAYER: native data is not ready")
		quit(1)
		return
	await saves()
	await trading()
	await dueling()
	await memory_cards()
	print("FM_TWO_PLAYER_FAILED %d"%failures if failures else "FM_TWO_PLAYER_OK")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)


func saves() -> void:
	check(app.two_player.slot_path(1)==one and app.two_player.slot_path(2)==two,"slots are not next to each other")
	app._start_campaign_values("YUGI",424242)
	await menu("trade")
	await load_cards()
	var loader: FMCardLoader = app.two_player.loader
	check(is_instance_valid(loader) and loader.step==FMCardLoader.Step.REFUSED and loader.box.lines==FMCardBox.message("NO DATA!"),"a missing second save was not reported")
	key(KEY_X)
	fields(loader,30)
	await process_frame
	var dialog := app.get_node_or_null("SecondSaveDialog") as ConfirmationDialog
	check(dialog!=null,"no way to add player 2")
	if dialog:
		dialog.hide()
		dialog.queue_free()

	# The same duelist twice is refused, by the slot and by the original rule.
	check(app.two_player.insert(one)!="","player 1's own save was accepted")
	check(app.two_player.copy(one,out.path_join("copy.fmprofile"))=="","a save could not be copied")
	check(app.two_player.insert(out.path_join("copy.fmprofile"))!="","a copy of player 1 was accepted")
	check(not FileAccess.file_exists(two),"a refused save was written")
	app.two_player.copy(one,two)
	await menu("trade")
	await load_cards()
	loader = app.two_player.loader
	check(is_instance_valid(loader) and loader.box.lines.size()==2 and loader.box.lines[0][0]=="YOU CANNOT TRADE WITH","the same duelist was not refused")
	app.two_player._close_loader()
	DirAccess.remove_absolute(two)

	check(app.two_player.create(2,"KAIBA",99)=="","player 2 could not start")
	check(state(two).ok and state(two).duelist_code!=state(one).duelist_code,"both players are the same duelist")
	check(state(two).starting_deck!=state(one).starting_deck,"both players got the same cards")
	var before := FileAccess.get_sha256(two)
	check(app.two_player.create(2,"MAI",100)=="","player 2 could not start over")
	check(app.autosave.entries(two)[0].sha256==before,"player 2's old save was not kept")

	# Circle leaves without touching anything.
	await menu("trade")
	loader = app.two_player.loader
	fields(loader,20)
	key(KEY_Z)
	fields(loader,30)
	await process_frame
	check(app.retail_main_menu.is_inside_tree() and not app.two_player.busy(),"circle did not return to the menu")


func trading() -> void:
	enrich(one,[1,2,2,301])
	enrich(two,[3,350])
	await menu("trade")
	await load_cards()
	var trade := page("TradeScreen") as FMTradeScreen
	check(trade!=null,"the trade page did not open")
	if trade==null:
		return
	trade.set_process(false)
	check(app.sound.track==45 or DisplayServer.get_name()=="headless" and app.two_player.score()==45,"wrong music")
	fields(trade,FMPageFade.FIELDS)
	key(KEY_S)
	check(trade.phase==FMTradeScreen.Phase.HELP,"Triangle closes the instructions")
	key(KEY_G)
	fields(trade,2*(1+FMTradeScreen.SLIDE)+2)
	check(trade.phase==FMTradeScreen.Phase.PICK,"the instructions did not close")
	check(trade.sides[0].slots[0]=="retail:0001" and trade.sides[1].slots[2]=="retail:0003","cards are not in number order")

	# Player 1 offers 001 and 002, player 2 offers 003.
	key(KEY_X)
	key(KEY_DOWN)
	key(KEY_X)
	key(KEY_K)
	key(KEY_K)
	key(KEY_H)
	check(trade.sides[0].picks==["retail:0001","retail:0002"] and trade.sides[1].picks==["retail:0003"],"wrong offers: %s %s"%[trade.sides[0].picks,trade.sides[1].picks])
	check(int(trade.sides[0].left["retail:0002"])==1,"the copy was not taken from the list")
	key(KEY_H)
	check(trade.sides[1].picks.size()==1,"a card was offered twice")
	key(KEY_S)
	check(trade.phase==FMTradeScreen.Phase.CARD,"the card did not open")
	fields(trade,2*(1+FMCardTurn.SETTLED)+2)
	key(KEY_Z)
	fields(trade,2*(2+FMCardTurn.CLOSED)+2)
	check(trade.phase==FMTradeScreen.Phase.PICK,"the card did not close")

	var sums := [FileAccess.get_sha256(one),FileAccess.get_sha256(two)]
	key(KEY_A)
	key(KEY_T)
	fields(trade,2)
	check(trade.phase==FMTradeScreen.Phase.ASK,"no question after both are ready")
	key(KEY_X)
	fields(trade,60+2*FMCardLoader.MESSAGE)
	check(trade.box.lines==FMCardBox.message("TRADE COMPLETE!"),"the trade did not finish")
	var a := state(one)
	var b := state(two)
	check(a.inventory.count("retail:0001")==0 and a.inventory.count("retail:0002")==1 and a.inventory.count("retail:0003")==1,"player 1 has the wrong cards")
	check(b.inventory.count("retail:0001")==1 and b.inventory.count("retail:0002")==1 and b.inventory.count("retail:0003")==0,"player 2 has the wrong cards")
	check(app.autosave.entries(one)[0].sha256==sums[0] and app.autosave.entries(two)[0].sha256==sums[1],"the saves were not kept before the trade")
	key(KEY_X)
	fields(trade,40)
	check(trade.phase==FMTradeScreen.Phase.PICK and trade.sides[0].picks.is_empty() and trade.sides[1].slots[0]=="retail:0001","the lists did not change after the trade")

	# A second trade on the same page, then back to the menu.
	key(KEY_DOWN)
	key(KEY_X)
	key(KEY_A)
	key(KEY_T)
	fields(trade,2)
	key(KEY_X)
	fields(trade,60+2*FMCardLoader.MESSAGE)
	check(state(one).inventory.count("retail:0003")==0 or state(one).inventory.size()==a.inventory.size()-1,"the second trade did not work")
	key(KEY_X)
	fields(trade,40)
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("trade.png"))
	key(KEY_Z)
	# The page waits for one step before it gets dark.
	fields(trade,2+FMPageFade.FIELDS)
	await process_frame
	await process_frame
	check(is_instance_valid(app.retail_main_menu) and app.retail_main_menu.is_inside_tree() and app.retail_main_menu.selected_action_id()=="trade","trade did not return to its menu entry")
	# The campaign continues with the traded cards.
	app._continue_campaign()
	check(app.campaign_state.get("ok",false) and app.campaign_state.inventory==state(one).inventory,"the campaign lost the traded cards")


## From the menu through the rules page into a duel and out again.
func dueling() -> void:
	var sums := [FileAccess.get_sha256(one),FileAccess.get_sha256(two)]
	await menu("2p_duel")
	await load_cards()
	var rules := page("DuelRules") as FMDuelRules
	check(rules!=null,"the rules page did not open")
	if rules==null:
		return
	rules.set_process(false)
	check(app.two_player.score()==44,"wrong music on the rules page")
	fields(rules,FMPageFade.FIELDS)
	# Player 2 gives away 1000 life points, player 1 chooses OPEN CARD.
	for n in 2:
		key(KEY_J)
		fields(rules,8)
	key(KEY_UP)
	fields(rules,FMDuelRules.TRAVEL+2)
	key(KEY_RIGHT)
	fields(rules,4)
	key(KEY_E)
	fields(rules,FMPageFade.FIELDS+2)
	await process_frame
	var duel := page("VersusDuel") as FMVersusDuel
	check(duel!=null,"the duel did not start")
	if duel==null:
		return
	duel.set_process(false)
	var table: FMVersusScreen = duel.table
	table.set_process(false)
	await process_frame
	check(app.two_player.score()==39,"wrong music in the duel")
	check(app.two_player.busy(),"the menu could be used during a duel")
	var points: Array = duel.duel.state.players.map(func(p): return int(p.life_points))
	if int(duel.duel.state.players[0].index)==1:
		points.reverse()
	check(points==[8000,7000],"wrong life points %s"%[points])
	check(table.open_cards,"the cards are not open")
	# A sound waits until its picture was shown, so let the pictures appear.
	for n in 600:
		if table.phase=="hand":
			break
		table.elapsed += 2
		table._process(1.0/FMRetailTitleScreen.PRESENTATION_FRAME_RATE)
		await process_frame
	check(table.phase=="hand","the first turn did not begin but %s"%table.phase)
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("duel.png"))
	# Whoever begins asks to leave. The other player has no say.
	var first: bool = table.mover==0
	key(KEY_BRACKETRIGHT if first else KEY_TAB)
	check(table.phase=="hand","the waiting player could leave")
	key(KEY_TAB if first else KEY_BRACKETRIGHT)
	check(table.phase=="quit","select did not ask")
	key(KEY_DOWN if first else KEY_K)
	key(KEY_X if first else KEY_H)
	for n in 200:
		if not is_instance_valid(table) or not table.is_inside_tree():
			break
		table.elapsed += 1
		table._process(1.0/FMRetailTitleScreen.PRESENTATION_FRAME_RATE)
	await process_frame
	await process_frame
	check(app.retail_main_menu.is_inside_tree() and app.retail_main_menu.selected_action_id()=="2p_duel","the duel did not return to its menu entry")
	check(sums==[FileAccess.get_sha256(one),FileAccess.get_sha256(two)],"a duel between two players changed a save")


## F8: play with the other save for a while.
func memory_cards() -> void:
	var names := [str(state(one).profile_name),str(state(two).profile_name)]
	for slot in [2,1]:
		app._show_memory_cards()
		await process_frame
		var panel: Node = app.get_node_or_null("MemoryCards")
		check(panel!=null,"F8 shows no memory cards")
		if panel==null:
			return
		var button := panel.find_child("PlaySlot%d"%slot,true,false) as Button
		check(button!=null and not button.disabled,"save %d cannot be chosen"%slot)
		button.pressed.emit()
		await process_frame
		await process_frame
		check(app.two_player.active==slot and app._campaign_path()==[one,two][slot-1],"save %d is not in use"%slot)
		app._continue_campaign()
		check(str(app.campaign_state.get("profile_name",""))==names[slot-1],"save %d does not continue"%slot)
		app._show_retail_main_menu()
		await process_frame
