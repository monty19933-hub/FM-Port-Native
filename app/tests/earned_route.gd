extends SceneTree

## Replay a private fmcore_journey trace through the game. Each line is an
## input, revision and post-input profile SHA, never a board or prize to load.
## Requires a writable isolated test directory. No user slot is opened.
const Player := preload("res://tests/table_player.gd")
var app
var player := Player.new()
var slot: String
var scenes := {}
var shops := 0
var preparations := 0
var rematches := 0
var travel_steps := 0
var reports := 0
var cards := 0
var retries := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("FM_TEST_OUTPUT_DIR")
	var fixture := OS.get_environment("FM_EARNED_FIXTURE")
	if not out.is_absolute_path() or not fixture.is_absolute_path():
		quit(1)
		return
	out = out.path_join("earned-%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(out)!=OK:
		quit(1)
		return
	slot = out.path_join("test.fmprofile")
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",slot)
	OS.set_environment("FM_TEST_OUTPUT_DIR",out)
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	app = load("res://main.tscn").instantiate()
	# Its own test covers the fades and walks between the pages.
	app.story_steps = false
	root.add_child(app)
	await process_frame
	app.sound.muted = true
	var commands := FileAccess.get_file_as_string(fixture.path_join("route.txt")).split("\n",false)
	var ok := await _replay(commands)
	if not ok:
		printerr("Campaign divergence at ",app.campaign_state.get("node",{}).get("id","")," revision ",app.campaign_state.get("revision")," ",out)
		var story := _find("OpeningStory") as FMOpeningStory
		if story: printerr(story.scene_id," ",story.page," ",story.local_action," ",story.selected)
		if app.native_table:
			printerr(app.native_table.phase," ",app.native_table.cursor," ",app.native_table.marked)
	app.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)


func _find(id: String) -> Node:
	return app.screen_host.find_child(id,true,false)


func _replay(commands: PackedStringArray) -> bool:
	if commands.size()<100 or app._campaign_path()!=slot: return false
	for i in commands.size():
		var cols := commands[i].split(" ",true,3)
		if cols.size()!=4: return false
		var expected := int(cols[0])
		if not await _submit(cols[2],cols[3]) or int(app.campaign_state.get("revision",-1))!=expected or FileAccess.get_sha256(slot)!=cols[1]:
			printerr("Step ",i," expected revision ",expected," ",cols[2]," ",cols[3].left(36))
			return false
		if i%50==0 or cols[2]=="choose" and cols[3]!="retry":
			print("CHECK ",i," ",cols[2]," ",cols[3].left(28)," ",app.campaign_state.completed_duels)
		await process_frame
	var credits = _find("EndingFramebuffer")
	if not credits or credits.rows.size()!=153 or credits.rigs.size()!=13 or app.campaign_state.phase!="complete":
		return false
	if not scenes.has("epilogue") or not scenes.has("maze-win1") or not scenes.has("valley7") or not scenes.has("papyrus-found"):
		return false
	if app.campaign_state.completed_duels!=30 or shops!=9 or rematches!=170 or preparations!=31+retries or reports!=rematches+preparations:
		return false
	# Each win brings one card, which takes two presses: to turn it, and on.
	if cards!=2*app.campaign_state.rewards.size() or not root.get_node("AppSettings").data.campaign_beaten:
		return false
	print("FM_EARNED_ROUTE_OK · ",commands.size()," checkpoints, ",shops," shops, ",rematches," rematches, ",preparations," preparations, ",reports," reports, ",travel_steps," links, ",scenes.size()," scenes · ",FileAccess.get_sha256(slot))
	return true


# The replay belongs to the seed of the save that was recorded with it.
func _seed() -> int:
	for line in FileAccess.get_file_as_string(OS.get_environment("FM_EARNED_FIXTURE").path_join("start.fmprofile")).split("\n"):
		if line.begins_with("state "):
			return int(line.get_slice(" ",1))
	return 0


func _submit(kind: String, value: String) -> bool:
	match kind:
		"start":
			root.get_node("AppSettings").data.campaign_seed = _seed()
			app._on_retail_main_menu_action("new_game")
			var editor := _find("RetailNameEntry") as FMRetailNameEntry
			if not editor: return false
			editor.dismiss_prompt()
			for letter in "PLAYER": editor.insert_character(letter)
			editor.select_end()
			editor.activate_selection()
			var count := _find("DropCount")
			if not count: return false
			count.accept()
			while not _find("OpeningStory"): await process_frame
		"play":
			if not _play(value): return false
		"choose":
			if value=="retry": retries += 1
			if not await _story(value): return false
		"challenge":
			if not _find("FreeDuelFramebuffer"):
				app._load_profile(1)
				app._on_profile_action("free_duel")
			var grid = _find("FreeDuelFramebuffer")
			if not grid: return false
			if grid.prompt: grid._accept()
			var stop := int(value.right(2))
			grid._move(stop%5-grid.cursor%5,stop/5-grid.cursor/5)
			grid._accept()
			# The deck comes first, as before a duel of the story.
			while not _find("BattlePreparation"): await process_frame
			_find("BattlePreparation")._leave()
			rematches += 1
			if app.duel_context!="rematch" or app.current_duel.opponent_id!=value: return false
		"leave":
			var report := _find("FreeDuelReport") as FMOpeningStory
			if not report or not report.report: return false
			reports += 1
			_show_cards(report)
			report._accept()
			if not _find("FreeDuelFramebuffer"): return false
		"buy":
			app._load_profile(4)
			app._on_profile_action("password")
			var panel = _find("PasswordFramebuffer")
			if not panel: return false
			for pos in value.length():
				panel.cursor = pos
				panel._digit(int(value[pos]))
			panel._accept()
			panel._process(1)
			if panel.item.is_empty(): return false
			panel.selected = 0
			panel._accept()
			if panel.waiting or not panel.item.id in panel.owned: return false
			panel.closed.emit()
		"equip":
			app._load_profile(2)
			app._on_profile_action("build_deck")
			var list = app.get_node_or_null("CampaignDeck")
			if not list: return false
			var cards := Array(value.split(",",false))
			if cards.size()!=40: return false
			# Reorder in acquisition order via the two lists, not a direct save.
			list.side = 0
			for n in 40: list._transfer(list._current())
			if not list.deck.is_empty(): return false
			list.side = 1
			for id in cards:
				list.cursor[1] = list.indices[1].find(id)
				if list.cursor[1]<0: return false
				list._transfer(id)
			if list.deck!=cards: return false
			list._leave()
		_: return false
	return true


# Plays the move with the buttons of the table. Scenes are skipped.
func _play(cmd: String) -> bool:
	var board := app.native_table as FMSoloScreen
	if not board: return false
	if player.table!=board:
		player.quick = true
		player.gone = func() -> bool: return app.native_table==null
		player.sit(board)
	player.problems.clear()
	player.settle()
	player.perform(cmd)
	for problem in player.problems: printerr(cmd," ",problem)
	return player.problems.is_empty() and player.asked==[cmd]


# The cards that were won come before the results.
func _show_cards(story: FMOpeningStory) -> void:
	while story.report.sheet()<0:
		cards += 1
		story._accept()


# Follow reachable edges, including the short pre-papyrus world map.
func _toward(story: FMOpeningStory, goal: int) -> bool:
	var queue := [[story.selected,-1]]
	var seen := {}
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		if seen.has(item[0]): continue
		seen[item[0]] = true
		if item[0]==goal:
			var event := InputEventAction.new()
			event.action = FMOpeningStory.DIRECTIONS[item[1]]
			event.pressed = true
			story._unhandled_input(event)
			travel_steps += 1
			if not story.temple_menu: story._city_tick(story.prompt_frame+6)
			return true
		var links: Array = story.city.links[item[0]]
		for i in links.size():
			if links[i]>=0: queue.append([links[i],i if item[1]<0 else item[1]])
	return false


func _story(value: String) -> bool:
	if _find("FreeDuelFramebuffer") or _find("NativeRetailMainMenuScreen"):
		app._load_profile()
		app._on_profile_action("campaign")
	var start: int = app.campaign_state.revision
	for _step in 220:
		if start!=app.campaign_state.revision: return true
		var list = _find("BattlePreparation")
		if list:
			if list.deck.size()!=40 or list.deck!=app.campaign_state.equipped_deck: return false
			preparations += 1
			list._leave()
			continue
		var story := _find("OpeningStory") as FMOpeningStory
		if not story or story.locked: return false
		scenes[story.scene_id] = true
		if story.report:
			reports += 1
			_show_cards(story)
		if story.travel:
			var limit := Time.get_ticks_msec()+15000
			while story.travel and Time.get_ticks_msec()<limit:
				story._process(0.05)
				if story.travel: OS.delay_msec(2)
			if story.travel: return false
			continue
		if story.city and story._palace.is_empty():
			var dest := -1
			if story.temple_menu:
				if value in ["palace-guard","search-room","meet-shopkeeper"]: dest = 0
				else: dest = FMOpeningStory.WORLD_CHOICES.find(story.destinations.get(value,-1))
			elif story.world_open:
				if value=="visit-valley":
					var back := InputEventKey.new()
					back.keycode = KEY_Z
					back.pressed = true
					story._unhandled_input(back)
					continue
				dest = 4 if value=="meet-shopkeeper" else 1
			else:
				dest = story.destinations.get(value,-1)
			if dest<0: return false
			if story.selected!=dest:
				if not _toward(story,dest): return false
				continue
		elif story.page==story.shop_page:
			story.selected = 3
			shops += 1
		elif story._menu():
			story.selected = 0
			if story.local_action=="hide": story.selected = 1
			for i in story.choices.size():
				if story.choices[i].id==value: story.selected = i
		if story.local_action=="city" and int(app.campaign_state.get("arrival",0))==2:
			scenes["papyrus-found"] = true
		story._accept()
		if _step%12==11: await process_frame
	return false
