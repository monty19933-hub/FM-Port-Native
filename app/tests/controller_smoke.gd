extends SceneTree

## Goes from the title to a won duel and through every menu with nothing but
## the events of a controller. No key, mouse or call moves the game on.
## Needs FM_CACHE, FMCORE_BRIDGE_BIN and a writable FM_TEST_OUTPUT_DIR.
var app
var failures := 0
var cache := OS.get_environment("FM_CACHE")
var out := OS.get_environment("FM_TEST_OUTPUT_DIR").path_join("controller-%d"%OS.get_process_id())
var slot := ""


## The duel player, holding a controller.
class PadPlayer extends "res://tests/table_player.gd":
	const BUTTONS := {"up":JOY_BUTTON_DPAD_UP,"down":JOY_BUTTON_DPAD_DOWN,"left":JOY_BUTTON_DPAD_LEFT,"right":JOY_BUTTON_DPAD_RIGHT,
		"cross":JOY_BUTTON_A,"circle":JOY_BUTTON_B,"square":JOY_BUTTON_X,"triangle":JOY_BUTTON_Y,
		"l1":JOY_BUTTON_LEFT_SHOULDER,"r1":JOY_BUTTON_RIGHT_SHOULDER,"start":JOY_BUTTON_START,"select":JOY_BUTTON_BACK}
	var send: Callable
	func press(button: String, _player := -1) -> void:
		if is_instance_valid(table):
			send.call(BUTTONS[button])
			settle()


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
	return ok


func give(event: InputEvent) -> void:
	event.device = 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func button(index: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = down
	give(event)


func tap(index: JoyButton) -> void:
	button(index,true)
	button(index,false)


func pad(index: JoyButton, times := 1) -> void:
	for i in times:
		tap(index)
		await process_frame
		await process_frame
		await settle()


## Like a player, wait until the rows, fades and boxes have stopped.
func settle() -> void:
	var end := Time.get_ticks_msec()+9000
	while moving() and Time.get_ticks_msec()<end:
		await process_frame


func moving() -> bool:
	if app.find_child("PageCurtain",true,false):
		return true
	if menu() and menu().act!=menu().Act.IDLE:
		return true
	var naming := find("RetailNameEntry") as FMRetailNameEntry
	if naming and naming.is_visible_in_tree() and naming.moving():
		return true
	var title = find("NativeExactRetailTitle")
	if title and title._handover>=0:
		return true
	for page in [app.get_node_or_null("CampaignDeck"),find("BattlePreparation"),find("CardLibrary")]:
		if page and page.mode in [page.Screen.OPEN,page.Screen.LEAVE]:
			return true
		if page and page.name!="CardLibrary":
			if page.mode==page.Screen.LIST and not page._ready_to_move():
				return true
			if page.mode==page.Screen.INSPECT and (page.closing or page.since<80):
				return true
	for page in [find("FreeDuelFramebuffer"),find("PasswordFramebuffer")]:
		if page and page.way:
			return true
	var told := find("OpeningStory") as FMOpeningStory
	var box := find("SaveBox") as FMSaveBox
	if told and not box and (told.stage!=null or told.parting):
		return true
	return box!=null and (box.box.moving() or not (box.step==box.Step.TOLD or (box.step in [box.Step.ASK,box.Step.AGAIN] and box.box.row>=0)))


func stick(axis: JoyAxis, values: Array) -> void:
	for value: float in values:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = value
		give(event)
		await process_frame
	await process_frame


func find(id: String) -> Node:
	return app.screen_host.find_child(id,true,false)


func until(ready: Callable, label: String, limit := 8.0) -> bool:
	var end := Time.get_ticks_msec()+int(limit*1000)
	while not ready.call():
		if Time.get_ticks_msec()>end:
			return check(false,label)
		await process_frame
	return true


func menu() -> FMRetailMainMenu:
	return app.retail_main_menu if is_instance_valid(app.retail_main_menu) and app.retail_main_menu.is_visible_in_tree() else null


func go_to(id: String) -> void:
	for n in 6:
		if menu() and menu().ordered_action_ids()[menu().selected_index()]!=id:
			await pad(JOY_BUTTON_DPAD_DOWN)


func dialog(kind := "") -> AcceptDialog:
	for child in app.find_children(kind if kind else "*","AcceptDialog",true,false):
		if child.visible:
			return child
	return null


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	slot = out.path_join("campaign.fmprofile")
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",slot)
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	var settings := root.get_node("AppSettings")
	settings.data = settings.defaults()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.sound.muted = true
	# Each part stands alone: -- --part=start, menus, win or options.
	var part := "all"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.get_slice("=",1)
	check(part in ["all","start","menus","win","options"],"no part called "+part)
	if part in ["all","start"]:
		await new_game()
		await story()
	if part in ["all","menus"]:
		await menus()
	if part in ["all","win"]:
		await win()
	if part in ["all","options"]:
		await options()
	print("FM_CONTROLLER_FAILED %d"%failures if failures else "FM_CONTROLLER_OK")
	app.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)


func new_game() -> void:
	await pad(JOY_BUTTON_A)
	if not check(menu()!=null,"Cross does not leave the title"):
		return
	await pad(JOY_BUTTON_B)
	check(menu()!=null and dialog()==null,"Circle leaves the main menu")
	await go_to("new_game")
	await pad(JOY_BUTTON_A)
	var editor := find("RetailNameEntry") as FMRetailNameEntry
	if not check(editor!=null,"Cross does not choose NEW GAME"):
		return
	await settle()
	await pad(JOY_BUTTON_A)
	check(not editor._prompt,"Cross does not close the box")
	await pad(JOY_BUTTON_A)
	await stick(JOY_AXIS_LEFT_X,[0.3,0.7,0.9,1.0,0.8,0.0])
	await settle()
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	var title := editor.entered_name()
	check(title==editor.ROWS[0][0]+editor.ROWS[0][1]+editor.ROWS[1][1],"the letters came out as %s"%title)
	await pad(JOY_BUTTON_START)
	# NO goes back to the letters.
	await pad(JOY_BUTTON_A)
	check(editor._asking,"END does not ask")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(find("DropCount")==null and not editor._asking and editor.entered_name()==title,"NO does not go back to the letters")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await until(func(): return find("DropCount")!=null,"START and Cross do not finish the name")
	var page := find("DropCount")
	if page==null:
		return
	# Some sticks report many steps on their way. That is one press.
	await stick(JOY_AXIS_LEFT_X,[0.4,0.62,0.75,0.9,1.0,0.7,0.5,0.1,0.0])
	check(page.count==2,"one push of the stick changed the number to %d"%page.count)
	await stick(JOY_AXIS_LEFT_X,[-1.0,0.0])
	check(page.count==1,"the stick does not go left")
	await pad(JOY_BUTTON_B)
	check(find("DropCount")==null and editor.is_visible_in_tree() and editor.entered_name()==title,"Circle does not go back to the name")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await until(func(): return find("DropCount")!=null,"the name cannot be given again")
	page = find("DropCount")
	button(JOY_BUTTON_DPAD_RIGHT,true)
	await create_timer(0.9).timeout
	button(JOY_BUTTON_DPAD_RIGHT,false)
	await process_frame
	var reached: int = page.count
	check(reached>=6,"a held direction does not repeat, the number is %d"%reached)
	await create_timer(0.3).timeout
	check(page.count==reached,"the direction repeats after it was let go")
	page.change(4)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await until(func(): return find("OpeningStory")!=null,"the story does not open")
	var state: Dictionary = app.bridge.campaign_status(cache,slot)
	check(state.ok and state.get("drops")==5 and state.profile_name==title and find("OpeningStory")!=null,"Cross does not begin the campaign")


func story() -> void:
	# The first answer of every question leads to the first duel or the map.
	var first: int = app.campaign_state.get("revision",0)
	var fought := 0
	for n in 400:
		if app.native_table:
			fought = await duel(4)
			break
		var page := find("OpeningStory") as FMOpeningStory
		if app.has_node("CampaignDeck") or find("BattlePreparation"):
			await pad(JOY_BUTTON_B)
		elif page and page.city:
			break
		elif page and page.locked:
			await process_frame
		else:
			await pad(JOY_BUTTON_A)
	check(int(app.campaign_state.revision)>first or fought>0,"Cross does not go through the story")
	check(app.native_table!=null or find("OpeningStory")!=null,"the story leads nowhere")
	var page := find("OpeningStory") as FMOpeningStory
	if page and page.city:
		var before: int = page.selected
		for direction in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT]:
			if page.selected==before:
				await pad(direction)
				await create_timer(0.7).timeout
		check(page.selected!=before,"the directions do not move on the map")
		await create_timer(0.5).timeout
		await pad(JOY_BUTTON_BACK)
		check(menu()!=null and menu().profile,"SELECT does not open the menu from the story")
		await go_to("campaign")
		await pad(JOY_BUTTON_A)
		page = find("OpeningStory") as FMOpeningStory
		if check(page!=null,"CAMPAIGN does not go back to the story"):
			await shop()


## Walks to the card shop on the map, saves there and looks at the deck.
func shop() -> void:
	var page := find("OpeningStory") as FMOpeningStory
	for n in 200:
		page = find("OpeningStory") as FMOpeningStory
		if page==null or page.page==page.shop_page:
			break
		if page.city and not page.locked and page._city_from<0:
			var goal := page.choices.find_custom(func(c: Dictionary) -> bool: return "shop" in str(c.id))
			if goal<0:
				break
			var way := route(page.city.links,page.selected,goal)
			await pad(way if way>=0 else JOY_BUTTON_A)
		else:
			await pad(JOY_BUTTON_A)
	if not check(page!=null and page.page==page.shop_page,"the card shop was not reached"):
		return
	# SAVE asks in the same yellow box as the main menu, twice.
	var from: int = app.campaign_state.revision
	await pad(JOY_BUTTON_A)
	var box := find("SaveBox") as FMSaveBox
	if check(box!=null,"Cross does not choose SAVE"):
		for step in [FMSaveBox.Step.ASK,FMSaveBox.Step.AGAIN]:
			await until(func(): return box.step==step and box.row_ready(),"the box does not ask")
			await pad(JOY_BUTTON_A)
		await until(func(): return box.step==FMSaveBox.Step.TOLD and not box.box.moving(),"Cross does not save",12)
		check(box.done,"the shop does not save")
		await pad(JOY_BUTTON_A)
		await until(func(): return find("SaveBox")==null,"Cross does not close the message")
	check(app.campaign_state.revision==from and not page.parting,"saving changes the campaign")
	await stick(JOY_AXIS_LEFT_Y,[0.7,1.0,0.2,0.0])
	check(page.selected==1,"the stick does not move in the shop")
	await pad(JOY_BUTTON_A)
	check(app.has_node("CampaignDeck"),"the shop does not open the deck")
	await pad(JOY_BUTTON_B)
	check(not app.has_node("CampaignDeck"),"Circle does not leave the deck")
	page = find("OpeningStory") as FMOpeningStory
	for n in 8:
		# The keeper greets the player again.
		if page.page==page.shop_page:
			break
		await pad(JOY_BUTTON_A)
	check(page.page==page.shop_page and page.selected==0,"the shop does not come back after the deck")
	await pad(JOY_BUTTON_DPAD_DOWN,5)
	check(page.selected==3,"the menu does not end at its last row")
	await pad(JOY_BUTTON_A)
	for n in 60:
		page = find("OpeningStory") as FMOpeningStory
		if page and page.city:
			break
		await pad(JOY_BUTTON_A)
	check(page!=null and page.city!=null,"the shop cannot be left")


## The direction button for the first step from one place to another.
func route(links: Array, from: int, to: int) -> int:
	var first := {from:-1}
	var open := [from]
	while open:
		var at: int = open.pop_front()
		for i in links[at].size():
			var next: int = links[at][i]
			if next>=0 and not first.has(next):
				first[next] = [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN][i] if at==from else first[at]
				open.append(next)
	return first.get(to,-1)


## Plays with the buttons of the table, as far as it goes.
func duel(moves: int) -> int:
	var table := app.native_table as FMSoloScreen
	var player := PadPlayer.new()
	player.quick = true
	player.send = tap
	var id_of_table := table.get_instance_id()
	player.gone = func() -> bool: return not is_instance_id_valid(id_of_table) or app.native_table==null or app.native_table.get_instance_id()!=id_of_table
	player.sit(table)
	var done := 0
	for n in moves:
		player.settle()
		if player.gone.call() or not app.current_duel.get("result")==null:
			break
		var id := move(app.current_duel)
		player.perform(id)
		check(player.asked==[id],"the table asked for %s and not %s"%[player.asked,id])
		done += 1
		await process_frame
	check(player.problems.is_empty(),"at the table: "+", ".join(player.problems))
	return done


# As on the original, a turn begins with a card from the hand. On a full
# field it is laid on one of the monsters.
func move(duel_now: Dictionary) -> String:
	var kinds := ["attack:"]
	if not duel_now.state.get("played",false):
		kinds = ["play:"]
		if duel_now.state.players[0].field.size()==5:
			for chain in duel_now.chains:
				if str(chain[2]).begins_with("field:") and str(chain[2]).get_slice(":",2).length()==1:
					return chain[2]
	for kind in kinds:
		for action in duel_now.legal_actions:
			if str(action.id).begins_with(kind):
				return action.id
	return "end"


func first_duel(file: String, seed: int) -> Dictionary:
	var state: Dictionary = app.bridge.new_campaign(cache,"WIN",seed,file,true,5)
	if state.ok:
		state = app.bridge.campaign_status(cache,file)
	for n in 40:
		if not state.ok or state.phase!="story":
			break
		state = app.bridge.choose_campaign(cache,file,state.available_choices[0].id)
	return state


## Puts a save in the slot and loads it with the controller.
func insert(file: String, profile := true) -> void:
	check(DirAccess.copy_absolute(file,slot)==OK,"no save to insert")
	app._clear_screen()
	app._show_title()
	await process_frame
	await pad(JOY_BUTTON_START)
	await go_to("load")
	await pad(JOY_BUTTON_START)
	check(find("SaveBox")!=null,"LOAD does not ask")
	await pad(JOY_BUTTON_START)
	var box := find("SaveBox") as FMSaveBox
	check(box==null or box.step==FMSaveBox.Step.ASK,"START answers the question")
	await pad(JOY_BUTTON_A,2)
	check(not profile or menu()!=null and menu().profile,"LOAD does not open the profile")


func menus() -> void:
	var free := out.path_join("free.fmprofile")
	if not check(app.bridge.new_campaign(cache,"FREE",22,free,true,2).ok,"no save"):
		return
	await insert(free)
	await go_to("free_duel")
	await pad(JOY_BUTTON_A)
	var grid = find("FreeDuelFramebuffer")
	if check(grid!=null,"FREE DUEL does not open"):
		await pad(JOY_BUTTON_A)
		check(not grid.prompt,"Cross does not close the greeting")
		var before: int = grid.cursor
		await pad(JOY_BUTTON_DPAD_RIGHT)
		check(grid.cursor==before+1,"the directions do not move in FREE DUEL")
		button(JOY_BUTTON_DPAD_DOWN,true)
		await create_timer(0.8).timeout
		button(JOY_BUTTON_DPAD_DOWN,false)
		check(grid.cursor>=before+16,"a held direction does not scroll the opponents")
		await pad(JOY_BUTTON_B)
		check(menu()!=null and menu().profile,"Circle does not leave FREE DUEL")
	await go_to("free_duel")
	await pad(JOY_BUTTON_A)
	grid = find("FreeDuelFramebuffer")
	await pad(JOY_BUTTON_A)
	for n in 60:
		if grid.choices.has(grid.cursor):
			break
		await pad(JOY_BUTTON_DPAD_RIGHT if n%5<4 else JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(find("BattlePreparation")!=null,"the deck does not appear before the duel")
	await pad(JOY_BUTTON_B)
	if check(app.native_table!=null,"Cross does not choose an opponent"):
		check(await duel(3)==3,"the duel stopped")
		# SELECT lists the moves, and the list works with a controller, too.
		await pad(JOY_BUTTON_BACK)
		if check(app.command_panel.visible and not app.native_table.visible,"SELECT does not list the moves"):
			check(root.gui_get_focus_owner()!=null,"nothing is selected in the list")
			await pad(JOY_BUTTON_START)
			check(app.native_table.visible,"START does not return to the table")
			await pad(JOY_BUTTON_BACK)
			var hash_before := str(app.current_duel.state_hash)
			for n in 3:
				if str(app.current_duel.state_hash)==hash_before:
					await pad(JOY_BUTTON_A)
			check(str(app.current_duel.state_hash)!=hash_before,"Cross does not carry out a move from the list")
	await insert(free)
	await go_to("password")
	await pad(JOY_BUTTON_A)
	var panel = find("PasswordFramebuffer")
	if check(panel!=null,"PASSWORD does not open"):
		var digits: String = str(panel.digits)
		await pad(JOY_BUTTON_DPAD_UP)
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await pad(JOY_BUTTON_DPAD_UP)
		check(str(panel.digits)!=digits,"the directions do not change the password")
		await pad(JOY_BUTTON_B)
		check(menu()!=null and menu().profile,"Circle does not leave PASSWORD")
	await go_to("build_deck")
	await pad(JOY_BUTTON_A)
	var list = app.get_node_or_null("CampaignDeck")
	if check(list!=null,"BUILD DECK does not open"):
		await pad(JOY_BUTTON_DPAD_RIGHT)
		check(list.side==0,"RIGHT does not show the deck")
		var at: int = list.cursor[list.side]
		await pad(JOY_BUTTON_DPAD_DOWN)
		check(list.cursor[list.side]==at+1,"the directions do not move in the deck")
		await stick(JOY_AXIS_LEFT_Y,[0.5,0.7,0.8,1.0,0.6,0.0])
		check(list.cursor[list.side]==at+2,"the stick moved %d lines in the deck"%(list.cursor[list.side]-at-1))
		await pad(JOY_BUTTON_Y)
		check(list.mode==list.Screen.INSPECT,"Triangle does not show the card")
		await pad(JOY_BUTTON_B)
		check(list.mode==list.Screen.LIST,"Circle does not close the card")
		var cards: int = list.deck.size()
		var chest: int = list.side
		await pad(JOY_BUTTON_A)
		check(list.deck.size()!=cards or list.side!=chest or list.mode!=list.Screen.LIST,"Cross does not move a card")
		for n in 4:
			if not app.has_node("CampaignDeck"):
				break
			if list.mode==list.Screen.LIST:
				await pad(JOY_BUTTON_B)
			else:
				await pad(JOY_BUTTON_DPAD_DOWN)
				await pad(JOY_BUTTON_A)
		check(not app.has_node("CampaignDeck"),"the deck cannot be left")
	await insert(free)
	await go_to("library")
	await pad(JOY_BUTTON_A)
	var album = find("CardLibrary")
	if check(album!=null,"LIBRARY does not open"):
		await pad(JOY_BUTTON_DPAD_DOWN)
		await create_timer(0.2).timeout
		check(album._index()==10,"the directions chose cell %d"%album._index())
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await create_timer(0.5).timeout
		check(album.row>=8,"R1 does not turn a page, row %d"%album.row)
		album.mark(album.found.keys().filter(func(i): return album.raster.type_index(album.cards[i])<20)[0])
		await pad(JOY_BUTTON_A)
		await create_timer(3.0).timeout
		check(album.mode==album.Screen.CARD,"Cross does not show the card")
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await create_timer(0.5).timeout
		check(album.mode==album.Screen.ROOM,"RIGHT does not show the monster")
		for n in 40:
			if album.mode==album.Screen.GRID:
				break
			await pad(JOY_BUTTON_B)
			await create_timer(0.1).timeout
		check(album.mode==album.Screen.GRID,"Circle does not put the card back")
		await pad(JOY_BUTTON_B)
		check(menu()!=null and menu().profile,"Circle does not leave the library")
	await insert(free)
	await go_to("save")
	await pad(JOY_BUTTON_A)
	if check(find("SaveBox")!=null,"SAVE says nothing"):
		await pad(JOY_BUTTON_A,3)
		check(find("SaveBox")==null,"Cross does not close the message")
	await pad(JOY_BUTTON_BACK)
	if check(dialog("AutosaveList")!=null,"SELECT does not list the autosaves"):
		await pad(JOY_BUTTON_B)
		check(dialog()==null and menu()!=null and menu().profile,"Circle does not close the autosaves")
	await pad(JOY_BUTTON_B)
	check(menu()!=null and not menu().profile,"Circle does not leave the profile")


## The first duel of the story from its first card to its last blow, then every
## card that was won, the results and back to the story.
func win() -> void:
	var file := out.path_join("win.fmprofile")
	# The first seed wins with these moves. The others are for changed rules.
	var best := 0
	for seed in [2,6,23,13,22]+range(24,40):
		var state := first_duel(file,seed)
		while state.ok and state.phase=="duel":
			state = app.bridge.apply_campaign_action(cache,file,move(state.duel))
		if state.ok and state.phase=="reward":
			best = seed
			break
	if not check(best>0,"no duel can be won"):
		return
	first_duel(file,best)
	await insert(file,false)
	if menu() and menu().profile:
		await go_to("campaign")
		await pad(JOY_BUTTON_A)
	if not check(app.native_table!=null,"the duel does not go on"):
		return
	print("moves by controller: %d"%await duel(80))
	for n in 10:
		if find("OpeningStory"):
			break
		await process_frame
	var page := find("OpeningStory") as FMOpeningStory
	if not check(page!=null and page.report!=null and page.report.get("won") is Array and page.report.won.size()>0,"the won cards do not appear"):
		return
	var different: int = page.report.won.size()
	var seen := {}
	for n in 3*different:
		if page.report.sheet()>=0:
			break
		seen[page.report.page] = true
		await pad(JOY_BUTTON_A)
	check(seen.size()==different and page.report.sheet()==0,"Cross showed %d of %d cards"%[seen.size(),different])
	await pad(JOY_BUTTON_DPAD_LEFT)
	check(page.report.page==different-1,"LEFT does not go back to the last card")
	await stick(JOY_AXIS_LEFT_X,[0.65,0.8,1.0,0.5,0.0])
	check(page.report.sheet()==0,"the stick does not turn exactly one page")
	await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_B)
	check(page.report.sheet()==0,"Circle does not lead to the results")
	var revision: int = app.campaign_state.revision
	await create_timer(0.6).timeout
	for n in 6:
		if app.campaign_state.revision==revision and is_instance_valid(page) and page.report:
			await pad(JOY_BUTTON_A)
			await create_timer(0.1).timeout
	check(app.campaign_state.revision>revision or not is_instance_valid(page) or page.report==null,"Cross does not close the results")


func options() -> void:
	if not FileAccess.file_exists(slot):
		app.bridge.new_campaign(cache,"OLD",22,slot,true,1)
	app._clear_screen()
	app._show_title()
	await process_frame
	await pad(JOY_BUTTON_START)
	await go_to("option")
	await pad(JOY_BUTTON_A)
	if check(dialog()!=null,"OPTION does not open"):
		await pad(JOY_BUTTON_DPAD_DOWN)
		await pad(JOY_BUTTON_A)
		check(app.graphics=="modern","Cross does not choose the graphics")
		await pad(JOY_BUTTON_B)
		check(dialog()==null and menu()!=null,"Circle does not close OPTION")
	await pad(JOY_BUTTON_BACK)
	if check(dialog("MemoryCards")!=null,"SELECT does not show both saves"):
		await pad(JOY_BUTTON_B)
		check(dialog()==null,"Circle does not close the saves")
	# NEW GAME asks before it replaces a save.
	var before := FileAccess.get_sha256(slot)
	await go_to("new_game")
	await pad(JOY_BUTTON_A,3)
	await pad(JOY_BUTTON_START)
	await pad(JOY_BUTTON_A,3)
	if check(dialog()!=null,"NEW GAME does not ask about the old save"):
		await pad(JOY_BUTTON_B)
		check(dialog()==null and FileAccess.get_sha256(slot)==before and find("DropCount")!=null,"Circle does not keep the old save")
		await pad(JOY_BUTTON_A)
		await pad(JOY_BUTTON_A)
		check(dialog()==null and FileAccess.get_sha256(slot)!=before and find("OpeningStory")!=null,"Cross does not begin the new game")
	# Player 2 has no save: the offer, then the same pages for them.
	app._clear_screen()
	app._show_title()
	await process_frame
	await pad(JOY_BUTTON_START)
	await go_to("trade")
	await pad(JOY_BUTTON_A)
	for n in 120:
		if dialog("SecondSaveDialog"):
			break
		await pad(JOY_BUTTON_A)
		await create_timer(0.05).timeout
	if check(dialog("SecondSaveDialog")!=null,"TRADE does not offer a second save"):
		await pad(JOY_BUTTON_A)
		await process_frame
		check(find("RetailNameEntry")!=null,"Cross does not begin player 2's save")
