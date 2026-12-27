extends SceneTree

## The main menu and its pages, played with a controller: the rows slide, the
## boxes ask before LOAD and SAVE, each page fades and has its own music.
## Needs FM_CACHE, FMCORE_BRIDGE_BIN and a writable FM_TEST_OUTPUT_DIR.
## With the argument "film" it also keeps a picture of every field shown.
var app
var failures := 0
var cache := OS.get_environment("FM_CACHE")
var out := OS.get_environment("FM_TEST_OUTPUT_DIR")
var film := "film" in OS.get_cmdline_user_args()
var shots := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
	return ok


func button(index: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func pad(index: int) -> void:
	button(index,true)
	await process_frame
	button(index,false)
	await process_frame


func find(title: String) -> Node:
	return app.find_child(title,true,false)


func menu() -> FMRetailMainMenu:
	return app.retail_main_menu if is_instance_valid(app.retail_main_menu) and app.retail_main_menu.is_inside_tree() else null


## Wait until `ready` holds.
func until(ready: Callable, label: String, limit := 8.0) -> bool:
	var end := Time.get_ticks_msec()+int(limit*1000)
	while not ready.call():
		if Time.get_ticks_msec()>end:
			return check(false,label)
		await process_frame
		_shoot()
	return true


func _shoot() -> void:
	if film and DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(out.path_join("f%05d.png"%shots))
		shots += 1


func idle(in_profile: bool, label: String) -> bool:
	await process_frame
	await process_frame
	return await until(func(): return menu()!=null and menu().profile==in_profile and menu().act==menu().Act.IDLE and menu().echoes.is_empty() and not find("SaveBox"),label)


func row(id: String) -> void:
	menu().point_at(menu().ordered_action_ids().find(id))


func lit(title: String) -> bool:
	var page: Node = find(title)
	return page!=null and FMPageCurtain.over(page)==null


func score() -> int:
	return app.sound.track


func _run() -> void:
	root.size = Vector2i(960,720)
	var settings := root.get_node("AppSettings")
	settings.data = settings.defaults()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.sound.muted = true
	if not check(app.bridge.new_campaign(cache,"MENU",77,app._campaign_path(),true,1).ok,"no save"):
		quit(1)
		return
	await rows()
	await boxes()
	await pages()
	if failures:
		print("FM_MENU_FAILED %d"%failures)
	else:
		print("FM_MENU_OK")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)


func rows() -> void:
	app._show_title()
	await process_frame
	await pad(JOY_BUTTON_START)
	check(menu()==null,"START does not darken the title first")
	await until(func(): return menu()!=null,"START does not open the menu")
	check(menu().act==menu().Act.ENTER,"the rows do not slide in")
	check(menu().offset(0)<0 and menu().offset(1)>0,"the rows do not come from both sides")
	await idle(false,"the rows never arrive")
	check(score()==0,"the menu plays piece %d"%score())
	button(JOY_BUTTON_DPAD_DOWN,true)
	await create_timer(0.75).timeout
	button(JOY_BUTTON_DPAD_DOWN,false)
	await process_frame
	var reached: int = menu().selected_index()
	check(reached!=1,"a held direction does not repeat")
	await create_timer(0.3).timeout
	check(menu().selected_index()==reached,"the menu moves on without a button")


func boxes() -> void:
	row("load")
	await pad(JOY_BUTTON_A)
	var box: FMSaveBox = find("SaveBox")
	if not check(box!=null,"LOAD does not ask"):
		return
	await until(func(): return box.box.row==0,"no question")
	check(box.box.ask=="LOAD?","LOAD asks "+box.box.ask)
	await pad(JOY_BUTTON_B)
	check(box.step==box.Step.ASK,"Circle answers the question")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(box.box.row==1,"NO cannot be chosen")
	await pad(JOY_BUTTON_A)
	await until(func(): return box.step==box.Step.TOLD,"NO is not answered")
	check(box.box.lines[1][0]=="LOAD INCOMPLETE!","NO says "+str(box.box.lines))
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_START)
	check(box.step==box.Step.TOLD,"Circle or START closes the message")
	await pad(JOY_BUTTON_X)
	await idle(false,"the menu does not return after NO")
	# Without a save the box says so.
	var aside: String = app._campaign_path()+".aside"
	DirAccess.rename_absolute(app._campaign_path(),aside)
	await pad(JOY_BUTTON_A)
	box = find("SaveBox")
	if check(box!=null,"LOAD does not ask without a save"):
		await until(func(): return box.box.row==0,"no question without a save")
		await pad(JOY_BUTTON_A)
		await until(func(): return box.step==box.Step.TOLD,"an empty card is not answered")
		check(box.box.lines[1][0]=="NO DATA!","an empty card says "+str(box.box.lines))
		await pad(JOY_BUTTON_A)
	await idle(false,"the menu does not return without a save")
	DirAccess.rename_absolute(aside,app._campaign_path())
	await pad(JOY_BUTTON_A)
	box = find("SaveBox")
	await until(func(): return box.box.row==0,"no second question")
	await pad(JOY_BUTTON_A)
	await until(func(): return box.step==box.Step.TOLD,"YES is not answered")
	check(box.box.lines[1][0]=="LOAD COMPLETE!","YES says "+str(box.box.lines))
	await pad(JOY_BUTTON_A)
	await until(func(): return menu()!=null and menu().profile,"LOAD does not open the second menu")
	check(menu().echoes.size()>0,"the first menu leaves no trail")
	await idle(true,"the second menu never settles")
	row("save")
	await pad(JOY_BUTTON_A)
	box = find("SaveBox")
	for question in ["SAVE?","OVERWRITE?"]:
		await until(func(): return box.box.row==0 and box.box.ask==question,"no "+question)
		await pad(JOY_BUTTON_A)
	await until(func(): return box.step==box.Step.TOLD,"SAVE has no end")
	check(box.box.lines[1][0]=="SAVE COMPLETE!","SAVE says "+str(box.box.lines))
	await pad(JOY_BUTTON_A)
	await idle(true,"the menu does not return after SAVE")
	await pad(JOY_BUTTON_B)
	await idle(false,"Circle does not go back to the first menu")
	check(menu().selected_action_id()=="load","the first menu forgets LOAD")
	app._load_profile()
	await idle(true,"the second menu does not open at once")


func pages() -> void:
	row("free_duel")
	await pad(JOY_BUTTON_A)
	check(menu()!=null and menu().act==menu().Act.LEAVE,"the rows do not leave")
	if await until(lit.bind("FreeDuelFramebuffer"),"FREE DUEL does not open"):
		check(score()==44,"FREE DUEL plays piece %d"%score())
		var grid = find("FreeDuelFramebuffer")
		await pad(JOY_BUTTON_A)
		button(JOY_BUTTON_DPAD_RIGHT,true)
		await process_frame
		check(grid.cursor==0,"the frame jumps")
		await until(func(): return grid.cursor==2,"the frame does not glide on")
		button(JOY_BUTTON_DPAD_RIGHT,false)
		await until(func(): return not grid.way,"the frame does not stop")
		await until(func(): return grid.echoes.is_empty(),"the trail stays")
		check(grid.cursor in [2,3],"the frame went to %d"%grid.cursor)
		grid._move(-9,-9)
		await pad(JOY_BUTTON_A)
		await until(func(): return app.has_node("CampaignDeck"),"FREE DUEL does not open the deck")
		var deck = app.get_node("CampaignDeck")
		await until(func(): return deck.mode==deck.Screen.LIST,"the deck does not appear")
		check(score()==14,"the deck plays piece %d"%score())
		await pad(JOY_BUTTON_B)
		await until(func(): return not app.has_node("CampaignDeck"),"the deck does not close")
		await until(lit.bind("FreeDuelFramebuffer"),"the deck does not lead back to FREE DUEL")
		check(not grid.prompt,"FREE DUEL greets twice")
		await pad(JOY_BUTTON_B)
		await idle(true,"Circle does not leave FREE DUEL")
		check(menu().selected_action_id()=="free_duel","the menu forgets FREE DUEL")
	row("password")
	await pad(JOY_BUTTON_A)
	if await until(lit.bind("PasswordFramebuffer"),"PASSWORD does not open"):
		check(score()==53,"PASSWORD plays piece %d"%score())
		var page = find("PasswordFramebuffer")
		button(JOY_BUTTON_DPAD_UP,true)
		await create_timer(0.7).timeout
		button(JOY_BUTTON_DPAD_UP,false)
		await process_frame
		check(int(page.digits[0])>=3,"a held direction counts to "+page.digits[0])
		await pad(JOY_BUTTON_DPAD_RIGHT)
		check(page.cursor==1,"the pointer does not move")
		await until(func(): return not page.way,"the pointer does not arrive")
		await pad(JOY_BUTTON_B)
		await idle(true,"Circle does not leave PASSWORD")
	row("library")
	await pad(JOY_BUTTON_A)
	if await until(func(): return find("CardLibrary")!=null and find("CardLibrary").mode==find("CardLibrary").Screen.GRID,"LIBRARY does not open"):
		check(score()==45,"LIBRARY plays piece %d"%score())
		await pad(JOY_BUTTON_B)
		await idle(true,"Circle does not leave LIBRARY")
	row("build_deck")
	await pad(JOY_BUTTON_A)
	await until(func(): return app.has_node("CampaignDeck") and app.get_node("CampaignDeck").mode==0,"BUILD DECK does not open")
	await pad(JOY_BUTTON_B)
	await idle(true,"Circle does not leave BUILD DECK")
	check(menu().selected_action_id()=="build_deck" and score()==0,"after BUILD DECK the menu is on %s and plays %d"%[menu().selected_action_id(),score()])
	await pad(JOY_BUTTON_B)
	await idle(false,"the first menu does not return")
	row("new_game")
	await pad(JOY_BUTTON_A)
	await until(func(): return find("RetailNameEntry")!=null,"NEW GAME does not open")
	await process_frame
	check(score()==1,"the name page plays piece %d"%score())
