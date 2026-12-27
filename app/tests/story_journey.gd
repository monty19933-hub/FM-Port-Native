extends SceneTree

## Drive the real Godot campaign transitions, not the bridge's autoplay.
## Artificial deck and animation skips make this a navigation test only.
var app
var out: String
var scenes := {}
var shops := 0
var preparations := 0
var invasion_pass := false
var moves := 0
var rescue := true
var guest := false
var farewell := false
var maze := false
var map_first := false
var valley := false

## The game itself plays every fade, walk and change of place. Wait for them
## without spending the time they take.
func settle() -> void:
	for guard in 600:
		var story := app.find_child("OpeningStory",true,false) as FMOpeningStory
		if not story or not (story.stage or story.parting):
			return
		if story.stage:
			story._process(0.2)
		for child in story.get_children():
			if child is FMPageCurtain:
				child._process(0.2)
		if story.parting:
			await process_frame


func _initialize() -> void:
	rescue = not "--late" in OS.get_cmdline_user_args()
	guest = "--guest" in OS.get_cmdline_user_args()
	farewell = "--farewell" in OS.get_cmdline_user_args()
	maze = "--maze" in OS.get_cmdline_user_args()
	map_first = "--map-first" in OS.get_cmdline_user_args()
	valley = map_first or "--drawing-first" in OS.get_cmdline_user_args()
	out = OS.get_environment("FM_TEST_OUTPUT_DIR")
	if out.is_empty():
		out = OS.get_cache_dir()
	out = out.path_join("journey-%d" % OS.get_process_id())
	OS.set_environment("FM_TEST_OUTPUT_DIR",out)
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",out.path_join("test.fmprofile"))
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	call_deferred("_run")


func choose(story: FMOpeningStory, state: Dictionary) -> int:
	var done: Array = state.completed_nodes
	if story.page == story.shop_page:
		shops += 1
		return 3
	if story.temple_menu:
		var stop := 8
		if valley and ((scenes.has("valley11") and not scenes.has("valley14")) or
				(scenes.has("valley7") and not scenes.has("valley20"))):
			if story.selected!=5 or story.city.world!=5: return -1
			return 5
		if not scenes.has("valley7"):
			if "native:story-v2:refuge" not in done: return 0
			if not rescue and story.destinations.has("palace-guard"): return 0
			if not scenes.has("valley10"): return 5
			return 0 if story.destinations.has("search-room") or story.destinations.has("palace-guard") else 5
		if farewell and "native:story-v2:match24" in done and not scenes.has("empty-return"):
			if not scenes.has("empty22"):
				return 4 # Sea Shrine, from the second high mage.
			if story.selected!=4 or story.city.world!=4:
				return -1
			scenes["empty-return"] = true
		for i in 5:
			if story.choices[i].kind == "duel":
				stop = FMOpeningStory.WORLD_CHOICES.find(i)
				break
		if not state.get("rescued",false) and ("native:story-v2:match24" if rescue else "native:story-v2:match30") in done:
			stop = 0
		story._show_world(stop)
		return stop
	if story.city:
		if story.world_open:
			if guest and not scenes.has("shop-rival"):
				if story.selected!=3: return -1
				return 3
			if guest and int(state.get("arrival",0))==6 and story.selected==3:
				scenes["shop-return"] = true
			var marker := "rescue-return" if state.get("rescued",false) else "shop-exit"
			if int(state.get("arrival",0))==5 and (marker=="rescue-return" or not story.destinations.has("old-ground")) and not scenes.has(marker):
				if story.selected!=4:
					printerr("Wrong return cursor")
					return 0
				var back := InputEventKey.new()
				back.keycode = KEY_Z
				back.pressed = true
				story._unhandled_input(back)
				scenes[marker] = true
				if story.travel:
					return story.selected
				if story.temple_menu:
					return choose(story,state)
			if state.get("rescued",false):
				story._show_world(0)
				return choose(story,state)
			if not scenes.has("valley7"):
				if not rescue and not scenes.has("friend5"): return 4
				if story.destinations.has("old-ground"): return 0
				if story.destinations.has("palace-guard") or story.destinations.has("search-room"): return 1
				story._show_world(5)
				return 5
			return 4
		if farewell and not scenes.has("shrine"): return 4
		if "native:story-v2:festival" in done:
			if not scenes.has("plaza-live"):
				if story.selected==2: scenes["festival-cursor"] = true
				return 2
			if farewell and not scenes.has("shrine-repeat"): return 4
			if "native:story-v2:match7" in done:
				if not scenes.has("plaza-over"): return 2
				if not scenes.has("late-teana-bye"): return 0
		return int(story.city.ruined or "native:story-v2:duel0" not in done or "native:story-v2:match7" in done)
	if story.guest_menu and story.local_action=="shop-guests":
		if not scenes.has("shop-decline"):
			scenes["shop-decline"] = true
			return 0
		if "Local Guest" in story._guest_rows() and story.choices[1].id=="shop-guest1":
			scenes["shop-rival"] = true
			return 1
		return 0
	if not story.local_action.is_empty():
		if farewell and story.local_action in ["enter","duel","search"]:
			var declined := "declined-"+story.local_action
			if not scenes.has(declined):
				scenes[declined] = true
				return 1
		return int(story.local_action=="hide")
	if story.scene_id.begins_with("friend"):
		if story.scene_id=="friend5": return 1
		return 0
	if valley:
		match story.scene_id:
			"valley1": return int(not scenes.has("valley17"))
			"valley2": return int(not map_first)
			"valley4": return 1
			"valley21": return 0
			"valley3","valley22": return 1
			"valley6": return 0
			"valley5": return 2
			"valley12": return 0
			"valley13": return 1
			"valley15": return int(not scenes.has("reload-17-true"))
			"valley16": return 1
			"valley19": return 0
			"valley18": return 2
	if maze and (story.scene_id=="match31" or story.scene_id.begins_with("maze-win")):
		# Fail a different turn on each visit. After victory five,
		# fail once more and check the saturated greeting.
		var wins := int(state.maze_wins)
		var turn := int(state.junction)
		var target: int = [-2,-1,0,1,2,-1][wins] if not scenes.has("sixth-visit") else -2
		var wrong := turn==target
		if wrong:
			scenes["misstep-"+str(wins)] = true
			if wins==5:
				scenes["sixth-visit"] = true
		return int((turn==1)!=wrong)
	match story.scene_id:
		"won4","shatter","late-jono","later-jono","quick-game","late-v1","late-v2": return 1
		"after-seto": return int(rescue)
		"late-home","late-teana": return int(scenes.has("later-jono"))
		"procession","jono": return int(not rescue)
		"refuge":
			if "native:story-v2:match19" not in done: return 0
			if "native:story-v2:match20" not in done: return 1
			return 2
		"valley1": return int(farewell and not scenes.has("farewell-reload"))
		"valley3": return 2
		"valley8": return 0
		"valley9": return 1
		"valley10": return 2
		"match31": return int(int(state.get("junction",0))==1)
		"offer": return 1 # refuse once and reload the follow-up offer
		"reconsider": return 0
	return 0


func play_turn(state: Dictionary) -> void:
	var action := "end"
	for item in state.duel.legal_actions:
		if invasion_pass and state.node.id.ends_with(":duel8"):
			break
		if item.id.begins_with("attack:") or item.id.begins_with("play:"):
			action = item.id
			break
	moves += 1
	app._apply_native_action(action)
	if app.native_table:
		app.native_table.skip()


func _run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app._show_studio()
	app.sound.muted = true
	var studio: FMCardStudio = app.studio
	studio.pack.cards[0].attack = 9999
	studio.deck_ids.clear()
	for i in 40:
		studio.deck_ids.append(studio.pack.cards[0].id)
	if studio._store_roster("Test",0)!=0:
		quit(1)
		return
	if guest:
		studio.deck_ids.fill("retail:0009")
		if studio._store_roster("Local Guest",2)!=1:
			quit(1)
			return
	if not studio._prepare():
		printerr("Cannot create route test deck")
		quit(1)
		return
	app._start_pack_campaign(studio._write_manifest(studio.pack),out.path_join("route.fmstory"),
		"TEST",424242,studio.pack.duelists[0].id,false)
	var session: String = app.story_session
	var manifest: String = app.story_manifest
	var last := -1
	var stale := 0
	for step in 2600:
		var state: Dictionary = app.campaign_state
		var credits = app.find_child("EndingFramebuffer",true,false)
		if credits:
			if state.phase!="complete" or not scenes.has("epilogue") or credits.rows.size()!=153 or credits.rigs.size()!=13:
				break
			credits._present(254)
			credits._process(190.0)
			if credits.tick!=credits.LENGTH-1 or credits.done or credits.is_processing():
				break
			var confirm := InputEventKey.new()
			confirm.pressed = true
			confirm.keycode = KEY_ENTER
			credits._gui_input(confirm)
			scenes["credits"] = true
		if studio.visible and scenes.has("credits"):
			var check: Dictionary = app.bridge.pack_campaign("status",app.cache_dir,manifest,session)
			state = check
			if guest and (not scenes.has("shop-return") or not scenes.has("rival-reload") or "native:story-v2:plaza" not in check.completed_nodes): break
			if not invasion_pass or preparations<37 or not scenes.has("shatter") or not scenes.has("loss-report"): break
			if valley:
				var expected := range(1,21)
				if map_first: expected.erase(4)
				expected.append(22 if map_first else 21)
				if not expected.all(func(n): return scenes.has("valley"+str(n))): break
				if not [7,12,13,18,19,21,22].all(func(n): return scenes.has("speaker-"+str(n))): break
				if not scenes.has("reload-17-true") or not scenes.has("reload-17-false"): break
				for n in [5,6,18,19,22 if map_first else 21]:
					if not scenes.has("back-valley"+str(n)):
						printerr("Missing chamber return: ",n)
						quit(1)
						return
			if farewell and not ["farewell-reload","shrine-reload","shrine-repeat","empty-return","declined-enter","declined-duel","declined-search","discovery-reload","papyrus","glory-reload","glory-visit"].all(func(id): return scenes.has(id)): break
			if not scenes.has("valley7") or not scenes.has("shop-exit") or not scenes.has("friend5"): break
			if scenes.has("rescue-return")!=rescue or not scenes.has("teana-farewell"): break
			if not rescue and not ["offer","offer-reload","reconsider","ahead","secret-door"].all(func(n): return scenes.has(n)): break
			if not ["festival-cursor","plaza-live","plaza-over","late-rest3","later-jono","late-jono-next","late-home","late-teana-bye"].all(func(id): return scenes.has(id)): break
			if not scenes.has("finish-games" if rescue else "quick-bye"): break
			if maze and not [1,2,3,4,5].all(func(n):
				return scenes.has("misstep-"+str(n)) and scenes.has("maze-win"+str(n)) and scenes.has("maze-reload-"+str(n)) and scenes.has("maze-again"+str(mini(n,4)))): break
			if not scenes.has("match21") or scenes.has("warned21") or not scenes.has("maze-win1"): break
			if not ["23","25","27","29"].all(func(n): return scenes.has("warned"+n) and not scenes.has("match"+n)): break
			if not check.ok or check.phase!="complete" or check.revision!=last+1 or not app.story_session.is_empty() or shops!=9 or not scenes.has("epilogue") or int(state.completed_duels)!=(38 if rescue else 36)+int(guest) or not "native:story-v2:match38" in state.completed_nodes or state.get("rescued",false)!=rescue:
				break
			var digest := FileAccess.get_sha256(session)
			app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
			var ending := app.find_child("OpeningStory",true,false) as FMOpeningStory
			if not ending or ending.scene_id!="epilogue":
				break
			for i in 32:
				# The last page is gone as soon as the credits have taken over.
				if not is_instance_valid(ending) or ending.locked:
					break
				ending._accept()
				await settle()
			var again = app.find_child("EndingFramebuffer",true,false)
			if not again:
				break
			again._finish()
			if not studio.visible or FileAccess.get_sha256(session)!=digest:
				break
			print("FM_JOURNEY_OK ",state.completed_duels," wins, ",moves," moves, ",shops," shops, ",preparations," preparations, ",scenes.size()," scenes. ",out)
			app.queue_free()
			await process_frame
			await process_frame
			quit()
			return
		if state.is_empty(): break
		var setup = app.find_child("BattlePreparation",true,false)
		if setup:
			if setup.side!=1 or setup.deck.size()!=40: break
			preparations += 1
			if state.node.id.ends_with(":duel8"):
				if state.phase!="reward" or not scenes.has("heishin-again") or not state.last_duel_result.reward_card_id in setup.trunk: break
				invasion_pass = true
				var prize: String = state.last_duel_result.reward_card_id
				setup.side = 0
				setup._transfer(setup._current())
				setup.side = 1
				setup.cursor[1] = setup.indices[1].find(prize)
				if setup.cursor[1]<0 or setup.deck.size()!=39: break
				setup._transfer(prize)
				if setup.deck.size()!=40 or not prize in setup.deck: break
				setup._leave()
				var status: Dictionary = app.bridge.pack_campaign("status",app.cache_dir,manifest,session)
				if not status.ok or not prize in status.equipped_deck or status.duel.state_hash!=app.campaign_state.duel.state_hash: break
			else:
				setup._leave()
			if app.campaign_state.phase!="duel": break
			await process_frame
			continue
		stale = stale+1 if last==int(state.revision) else 0
		last = int(state.revision)
		if stale>100: break
		if state.phase=="duel":
			if app.native_table==null: break
			if state.node.id.ends_with(":guest1") and not scenes.has("rival-reload"):
				var restored: Dictionary = app.bridge.pack_campaign("status",app.cache_dir,manifest,session)
				if not restored.ok or restored.duel.state_hash!=state.duel.state_hash or restored.duel.starting_decks[1]!=studio.pack.duelists[1].deck: break
				scenes["rival-reload"] = true
			play_turn(state)
		else:
			var story := app.find_child("OpeningStory",true,false) as FMOpeningStory
			if not story or story.locked: break
			if story.travel:
				stale = 0
				# Await real workers, including the final upload, without
				# spending the whole headless frame budget on zooms.
				var deadline := Time.get_ticks_msec()+15000
				while story.travel and Time.get_ticks_msec()<deadline:
					story._process(0.05)
					if story.travel: OS.delay_msec(2)
				if story.travel: break
				continue
			if story.chamber_cut:
				var before: int = state.revision
				var back := story.chamber_cut.returning and not story.chamber_cut.seto
				var speaker := story.chamber_cut.seto or story.chamber_cut.exchange!=0
				var target := story.page
				story._accept()
				await settle()
				if story.chamber_cut or story.locked or app.campaign_state.revision!=before or story._menu()!=back: break
				if story.page!=target: break
				if speaker:
					scenes["speaker-"+str(target)] = true
				elif valley:
					scenes[("back-" if back else "cut-")+story.scene_id] = true
				continue
			if valley and story.scene_id.begins_with("valley") and story.page==0:
				var checkpoint := int(state.valley)
				var key := "reload-"+str(checkpoint)+"-"+str(state.shrines_open)
				if story.scene_id!="valley"+str(checkpoint) or state.world_cursor!=5: break
				if not scenes.has(key):
					if checkpoint in [3,4,5,6,18,19,21,22] and not scenes.has("cut-"+story.scene_id): break
					var id_before := story.scene_id
					var hash_before := FileAccess.get_sha256(session)
					app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
					await process_frame
					var fresh := app.find_child("OpeningStory",true,false) as FMOpeningStory
					if not fresh or fresh.chamber_cut or fresh.scene_id!=id_before or fresh.page!=0: break
					if hash_before!=FileAccess.get_sha256(session) or app.campaign_state.revision!=state.revision: break
					scenes[key] = true
					continue
			if farewell and story.temple_menu and not scenes.has("glory-visit"):
				if story.selected!=3 or state.world_cursor!=3 or state.shrines_open: break
				if not scenes.has("glory-reload"):
					if story._palace.is_empty(): break
					scenes["glory-reload"] = true
					app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
					await process_frame
					continue
				if not story._palace.is_empty() or story.music_id()!=11: break
				story._accept()
				await settle()
				if story.local_action!="world" or story.music_id()!=13: break
				scenes["glory-visit"] = true
				continue
			if farewell and story.scene_id=="shrine-council" and not scenes.has("shrine-reload"):
				if state.council_seen or state.city_cursor!=4 or story.pages.size()!=7:
					break
				scenes["shrine-reload"] = true
				app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
				await process_frame
				continue
			if farewell and story.scene_id=="shrine" and state.council_seen:
				if not scenes.has("shrine-council") or state.city_cursor!=4: break
				scenes["shrine-repeat"] = true
			if farewell and story.local_action=="world" and story.world_place==4:
				if story.settings[0]!=Vector2i(22,-1) or state.world_cursor==4: break
				scenes["empty22"] = true
			if farewell and int(state.get("arrival",0))==2 and story.local_action=="city":
				if not scenes.has("discovery-reload"):
					if story.page!=0 or story.pages[0]!="!" or story.illustrations.has(0): break
					scenes["discovery-reload"] = true
					app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
					await process_frame
					continue
				if story.page==1 and story.illustrations.get(1,-1)==23 and story.pages[1].begins_with("TEST"):
					scenes["papyrus"] = true
			if story.scene_id=="reconsider" and not scenes.has("offer-reload"):
				var restored: Dictionary = app.bridge.pack_campaign("status",app.cache_dir,manifest,session)
				if not restored.ok or not restored.offer or restored.junction!=3: break
				scenes["offer-reload"] = true
				app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
				await process_frame
				continue
			if story.scene_id in ["ahead","passage"]:
				var first := 5 if story.scene_id=="ahead" else 2
				if story.pages.size()!=first+8: break
				if story.page>=first and story.page<first+3:
					if story.illustrations.get(story.page)!=25 or story.speaker_insets.get(story.page)!=3 or story.music_id()!=22: break
					if story.page==first+2: scenes["secret-door"] = true
			if maze and story.scene_id.begins_with("maze-win"):
				var key := "maze-reload-"+str(int(state.maze_wins))
				if not scenes.has(key):
					var restored: Dictionary = app.bridge.pack_campaign("status",app.cache_dir,manifest,session)
					if not restored.ok or restored.junction!=-1 or restored.maze_wins!=state.maze_wins: break
					if restored.available_choices.size()!=2 or restored.available_choices[1].kind!="duel": break
					scenes[key] = true
					app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
					await process_frame
					continue
			if farewell and story.scene_id=="valley17" and not scenes.has("farewell-reload"):
				var restored: Dictionary = app.bridge.pack_campaign("status",app.cache_dir,manifest,session)
				if not restored.ok or restored.shrines_open or restored.valley!=17 or restored.world_cursor!=5:
					break
				if restored.available_choices.size()!=1 or restored.available_choices[0].id!="outside":
					break
				scenes["farewell-reload"] = true
				app._start_pack_campaign(manifest,session,"TEST",424242,"auto",true)
				await process_frame
				continue
			if story.page==0:
				scenes[story.scene_id] = true
				if state.phase=="failed" and state.node.id.ends_with(":duel8") and story.report:
					story._turn_report(1)
					story._turn_report(1)
					story._turn_report(1)
					scenes["loss-report"] = true
			if story._menu() or story.city:
				var selection := choose(story,state)
				if selection<0: break
				# Test shortcuts can jump between stops. Install the
				# correct view and labels before sending confirm.
				if story.temple_menu and not story.travel and story.world_place!=selection:
					story._show_world(selection)
				story.selected = selection
			story.shown = story.pages[story.page].length()
			story._accept()
			await settle()
		if step%5==0:
			await process_frame
	var end: Dictionary = app.campaign_state
	printerr("Journey failed: ",end.get("node",{})," ",end.get("phase","")," ",end.get("completed_duels",0)," wins ",shops," shops ",scenes.keys())
	quit(1)
