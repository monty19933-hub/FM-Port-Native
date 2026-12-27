extends SceneTree

var out := OS.get_environment("FM_TEST_OUTPUT_DIR")
const Player := preload("res://tests/table_player.gd")
var app
var studio: FMCardStudio


# The reference frames were taken while the table was already dark and had
# turned to a known position. The arrows blink with a cycle of 20 fields.
const SETTLED := 20

func _at_pose(page: FMOpeningStory, pose: int) -> void:
	page.report.start_pose = pose-SETTLED
	page.report.project(SETTLED)
	page._turn_report(0)


func _initialize() -> void:
	if out.is_empty():
		out = OS.get_cache_dir()
	out = out.path_join("pack-story-%d" % OS.get_process_id())
	OS.set_environment("FM_TEST_OUTPUT_DIR",out)
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",out.path_join("original.fmprofile"))
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if not value:
		printerr("FAIL: ", label, " / ", studio.status.text)
		quit(1)
		assert(false, label)


## Choose the opponent under the frame and keep the deck.
func face(grid: Control) -> void:
	grid._accept()
	while not app.find_child("BattlePreparation",true,false):
		await process_frame
	app.find_child("BattlePreparation",true,false)._leave()


## Let the deck page run until its list stands still.
func rest(list: Control) -> void:
	for n in 400:
		if list.mode==list.Screen.LIST and list._ready_to_move() and list.shade==0:
			return
		list.advance()
	check(false,"The deck never rests")


func click(dialog: AcceptDialog, label: String) -> void:
	for b in dialog.find_children("*", "Button", true, false):
		if b.text == label:
			b.pressed.emit()
			return
	check(false,"Missing " + label)


func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label+".png"))


func graphics(frame: TextureRect) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F4
	app._set_graphics("original")
	var raw: PackedByteArray = frame.texture.get_image().get_data()
	await capture("original")
	var geometry := frame.get_global_rect()
	app._input(key)
	check(frame.material!=null and frame.get_global_rect()==geometry,"Upscale not attached or changed geometry")
	var settings := root.get_node("AppSettings") as AppSettingsStore
	check(settings.load_from(settings.settings_path()).graphics_profile=="modern","Profile not saved")
	await capture("modern")
	app._input(key)
	check(frame.material==null and frame.texture.get_image().get_data()==raw,"Original raster changed")
	await capture("restored")
	if DisplayServer.get_name()!="headless":
		var baseline := FileAccess.get_sha256(out.path_join("original.png"))
		check(baseline!=FileAccess.get_sha256(out.path_join("modern.png")),"No upscale effect")
		check(baseline==FileAccess.get_sha256(out.path_join("restored.png")),"Original not pixel identical")


func frame_sha(pixels: PackedInt32Array) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(pixels.to_byte_array())
	return digest.finish().hex_encode()


func profile_flow(path: String) -> void:
	studio.closed.emit()
	# The previous Studio deck dialog queues itself for removal on hide.
	# Headless capture() does not advance a frame like the GPU path does.
	await process_frame
	app._show_retail_main_menu()
	app._load_profile()
	check(app.retail_main_menu.profile,"Missing six-option menu")
	if DisplayServer.get_name()!="headless":
		for i in 6:
			await process_frame
			await RenderingServer.frame_post_draw
			var raw: Image = app.retail_main_menu.get_node("RetailMainMenuRawViewport").get_texture().get_image()
			raw.save_png(out.path_join("tm%dnew.png"%i))
			app.retail_main_menu.move_selection(1)
	app.retail_main_menu.move_selection(1)
	app._on_profile_action("free_duel")
	var grid = app.find_child("FreeDuelFramebuffer",true,false)
	check(grid and grid.choices.size()==1,"New roster")
	grid._accept()
	check(frame_sha(grid.raster.pixels)=="210704250fbc1c86bf358feb7543b521da898e82c8ad562b6346b025aadabca6","Grid origin")
	grid._move(4,7)
	check(frame_sha(grid.raster.pixels)=="e04815b25e3644e963b4a7e078861ac39e99678def77a058fd03fa1cb894d7ef","Mirror slot")
	await face(grid)
	check(app.duel_context=="rematch" and app.current_duel.starting_decks[0]==app.current_duel.starting_decks[1],"Mirror deck")
	app._leave_rematch()
	app.find_child("FreeDuelFramebuffer",true,false).closed.emit()
	app.retail_main_menu.move_selection(3)
	app._on_profile_action("password")
	var panel = app.find_child("PasswordFramebuffer",true,false)
	# The moment of the recorded picture.
	for i in 66:
		panel._process(1.0/FMRetailTitleScreen.PRESENTATION_FRAME_RATE)
	check(int(panel.elapsed)==66,"Password clock %f"%panel.elapsed)
	check(frame_sha(panel.raster.pixels)=="85881e27b21725f6180f72d922bc3c6be243210235ef82cb11311936e3112e5b","Password entry")
	panel.closed.emit()
	var progress: Dictionary = app.bridge.autoplay_campaign(app.cache_dir,path)
	check(progress.ok and progress.phase=="complete" and progress.star_chips>=10,"Campaign earnings")
	app._load_profile(4)
	app._on_profile_action("password")
	panel = app.find_child("PasswordFramebuffer",true,false)
	panel.digits = "32274490"
	panel._accept()
	panel._process(1)
	check(panel.page==panel.Page.OFFER,"The card is not on offer")
	await capture("exchange")
	panel._accept()
	panel._process(2)
	check(panel.page==panel.Page.ASK and panel.item.is_empty(),"The page does not return")
	check(panel.balance==int(progress.star_chips)-10 and panel.owned==["retail:0024"],"Exchange")
	var after := FileAccess.get_sha256(path)
	check(not app.bridge.exchange(app.cache_dir,path,int(progress.revision),"08131171").ok,"Stale exchange")
	check(not app.bridge.exchange(app.cache_dir,path,int(progress.revision)+1,"32274490").ok,"Repeated exchange")
	check(FileAccess.get_sha256(path)==after,"Bad payment changed file")
	panel.closed.emit()
	app._campaign_deck()
	var deck = app.get_node("CampaignDeck")
	check("retail:0024" in deck.trunk,"Purchased card missing")
	deck.hide()
	app._load_profile(1)
	app._on_profile_action("free_duel")
	grid = app.find_child("FreeDuelFramebuffer",true,false)
	grid._accept()
	var rival: String = progress.unlocked_opponents[0]
	var slot := int(rival.right(2))
	grid._move(slot%5,slot/5)
	await capture("rematch")
	await face(grid)
	check(app.duel_context=="rematch" and app.current_duel.opponent_id==rival,"Challenge")
	for n in 120:
		if app.current_duel.get("result") is Dictionary:
			break
		var action_id := "end"
		for action in app.current_duel.legal_actions:
			if action.id.begins_with("attack:") or action.id.begins_with("play:"):
				action_id = action.id
				break
		app._apply_native_action(action_id)
		app.native_table.skip()
		if n==0:
			var checkpoint: String = app.current_duel.state_hash
			app._save_checkpoint()
			check("RELOADED" in app.save_status.text,"Free Duel checkpoint")
			app._show_title()
			app._load_profile()
			check(app.duel_context=="rematch" and app.current_duel.state_hash==checkpoint,"Free Duel resume")
		await process_frame
	var result: Dictionary = app.current_duel.result
	var gain := int(result.winner==0)
	var report = app.find_child("FreeDuelReport",true,false)
	if gain:
		check(report!=null,"Missing win report")
		while report.report.sheet()<0:
			report._accept()
		report._accept()
	else:
		app._leave_rematch()
	var end: Dictionary = app._campaign_command("status")
	check(end.ok and end.rematch==null and end.node.id==progress.node.id and end.completed_nodes==progress.completed_nodes,"Story changed")
	check(end.rewards.size()==progress.rewards.size()+int(progress.drops)*gain and end.purchases==["retail:0024"],"Collection changed")
	check(end.rematch_records[rival][int(result.winner)]==1,"Match record")
	check(end.star_chips==progress.star_chips-10+gain*int(result.get("star_chips",0)),"Balance")
	print("FM_PROFILE_OK ",rival," ",end.rematch_records[rival]," ",end.star_chips)


func _run() -> void:
	app = load("res://main.tscn").instantiate()
	# Its own test covers the fades and walks between the pages.
	app.story_steps = false
	root.add_child(app)
	await process_frame
	app._show_studio()
	app.sound.muted = true
	studio = app.studio
	studio.closed.emit()
	app._show_card_library()
	var watch := app.find_child("BattlePreviewButton",true,false) as Button
	check(watch!=null,"Missing battle preview")
	watch.pressed.emit()
	var gallery := app.find_child("LibraryMonster",true,false) as FMDuelScreen
	check(gallery and gallery.gallery and gallery.clips.size()==6,"Missing battle clips")
	gallery.set_process(false)
	gallery._accept()
	gallery._accept()
	gallery.tick = 89
	gallery._refresh()
	await capture("battle")
	check(gallery.clips[0].shot+gallery.tick==720,"Wrong attack tick")
	gallery._back()
	check(not gallery.is_inside_tree() and gallery.entrance_queue==null,"Preview not released")
	watch.pressed.emit()
	gallery = app.find_child("LibraryMonster",true,false)
	for i in 5:
		gallery._accept()
	check(gallery.clips[0].shot==1484 and gallery.clips[0].track==FMMonsterRig.VICTORY,"Missing victory")
	gallery.tick = 37
	gallery._refresh()
	await capture("victory")
	gallery._accept()
	check(not gallery.is_inside_tree() and app.card_list.is_visible_in_tree(),"Library did not resume")
	var blue := app.find_child("DragonPreviewButton",true,false) as Button
	check(blue!=null,"Missing second battle")
	blue.pressed.emit()
	gallery = app.find_child("LibraryMonster",true,false)
	gallery.set_process(false)
	check(gallery.arena.dragon_pair and gallery.clips[0].lead==271 and gallery.clips[2].reaction.lead==165,"Dragon timing")
	gallery._accept()
	gallery._accept()
	gallery.tick = 186
	gallery._refresh()
	await capture("dragon")
	check(gallery.clips[0].shot+gallery.tick==913,"Wrong dragon attack tick")
	gallery._accept()
	gallery._accept()
	check(gallery.clips[0].track==FMMonsterRig.VICTORY,"Victory missing")
	gallery._accept()
	check(not gallery.is_inside_tree() and app.card_list.is_visible_in_tree(),"Dragon viewer did not exit")
	for sample in [[2,"WatchAttack",0,65],[0,"WatchDefense",1,837],[8,"WatchAttack",2,595]]:
		app.card_list.select(sample[0])
		app.card_list.item_selected.emit(sample[0])
		if sample[0]==2:
			await capture("pair-library")
		var action := app.find_child(sample[1],true,false) as Button
		check(action!=null,"Missing matchup button")
		action.pressed.emit()
		gallery = app.find_child("LibraryMonster",true,false)
		check(gallery and gallery.clips.size()==3 and gallery.clips[2].get("finish",false),"Missing survey battle")
		gallery.set_process(false)
		gallery._accept()
		gallery._accept()
		check(gallery.arena.finale.meta[1]==sample[2],"Wrong recorded outcome")
		gallery.tick = sample[3]
		gallery._refresh()
		await capture("pair-"+str(sample[2]))
		gallery._accept()
		check(not gallery.is_inside_tree() and gallery.entrance_queue==null and app.card_list.is_visible_in_tree(),"Matchup still running")
	app.card_list.select(0)
	app.card_list.item_selected.emit(0)
	var pin := app.find_child("SetRival",true,false) as Button
	check(pin!=null and not pin.disabled,"Missing rival selector")
	pin.pressed.emit()
	for example in [[1,1,false],[0,2,false],[9,1,true]]:
		app.card_list.select(example[0])
		app.card_list.item_selected.emit(example[0])
		var versus := app.find_child("WatchMatchup",true,false) as Button
		check(versus and "001" in versus.text,"Rival lost on selection")
		versus.pressed.emit()
		gallery = app.find_child("LibraryMonster",true,false)
		gallery.set_process(false)
		check(gallery.arena.finale.meta[1]==example[1] and gallery.arena.finale.composed==example[2],"Incorrect pairing")
		gallery._accept()
		gallery._accept()
		gallery.tick = gallery.arena.finale.meta[3]+24
		gallery._refresh()
		await capture("custom-pair-"+str(example[0]))
		gallery._back()
		check(gallery.entrance_queue==null and app.card_list.is_visible_in_tree(),"Matchup renderer leaked")
	app.card_list.select(674)
	app.card_list.ensure_current_is_visible()
	app.card_list.item_selected.emit(674)
	check(app.cards[674].get("ritual_recipe",[]).size()==4,"Missing ritual recipe")
	await capture("ritual-library")
	app.card_list.item_activated.emit(674)
	gallery = app.find_child("LibraryMonster",true,false)
	check(gallery and gallery.phase=="ritual" and gallery.result.id=="retail:0380","Missing ritual animation")
	if gallery:
		gallery.set_process(false)
		gallery._process(3.74)
		await create_timer(0.65).timeout
		gallery._process(0.12)
		await capture("ritual-spiral")
		gallery._back()
		check(not gallery.is_inside_tree() and gallery.entrance_queue==null and app.card_list.is_visible_in_tree(),"Ritual still running")
	app._show_studio()
	var path := out.path_join("Trial.fmpack")
	var original: String = app._campaign_path()
	check(app.bridge.new_campaign(app.cache_dir,"BASE",87,original,true).ok,"Original campaign creation")
	var before := FileAccess.get_sha256(original)
	studio.pack.cards[0].attack = 9999
	check(studio.specials.size()==101 and not studio.retail.has("retail:0686"),"Deck-only spell/trap library")
	studio._free_duel()
	var dialog := studio.get_child(-1) as AcceptDialog
	click(dialog,"Fill to 40")
	var name_edit := dialog.find_children("*","LineEdit",true,false)[0] as LineEdit
	name_edit.text = "Chronicle"
	click(dialog,"+ Add to pack")
	check(studio.pack.duelists.size()==1,"Add player deck")
	await capture("deck")
	dialog.hide()
	studio._choose(false,0)
	studio._add()
	studio.pack.cards[1].name = "Skykeeper"
	studio.pack.cards[1].artwork = studio.pack.cards[0].artwork
	studio.deck_ids.clear()
	for i in 40:
		studio.deck_ids.append(studio.pack.cards[1].id)
	check(studio._store_roster("Guest",2)==1,"Add rival")
	studio.deck_ids[32]="retail:0686"
	studio.deck_ids[33]="retail:0348"
	studio.deck_ids[34]="retail:0675"
	check(studio._store_roster("Sable",2,1)==1,"Update rival")
	studio._namespace_changed("chronicle")
	check(studio.save_pack(path),"Save pack")
	studio.new_pack()
	check(studio.open_pack(path),"Reopen pack")
	var records: Array = studio.pack.duelists
	check(records[0].deck[0]==studio.pack.cards[0].id and records[1].name=="Sable","Reloaded roster")
	var broken := studio.pack.duplicate(true)
	broken.duelists[1].deck.pop_back()
	broken.content_hash = studio.service.compute_hash(broken)
	check(not studio._validate(broken),"Short deck accepted")
	check(not app.bridge.studio("validate", app.cache_dir, studio._write_manifest(broken)).ok,"Core accepted short deck")
	studio.pack_campaign.pressed.emit()
	dialog = studio.get_child(-1) as AcceptDialog
	var picker := dialog.find_children("*","OptionButton",true,false)[0] as OptionButton
	picker.select(1)
	(dialog.find_child("PackCampaignDrops",true,false) as SpinBox).value = 3
	await capture("setup")
	click(dialog,"New campaign")
	check(not app.story_session.is_empty(),"Pack launch")
	var slot: String = app.story_session
	var manifest: String = app.story_manifest
	check(app.campaign_state.starting_deck == records[0].deck,"Selected deck missing")
	for node in ["simon","escape","city","plaza","guest1"]:
		app._commit_campaign_choice("node:native:story-v2:"+node)
		check(app.campaign_state.node.id.ends_with(":"+node),node)
		if node=="plaza":
			var plaza := app.find_child("OpeningStory",true,false) as FMOpeningStory
			check(plaza!=null and plaza.guest_menu,"Guest list didn't use city artwork")
			while not plaza._menu():
				plaza._accept()
			plaza.selected = 1
			# Exercise the pulsing highlight first, then hold its phase for
			# the three captures. Only the display shader should change.
			plaza._render()
			# Headless Godot has no texture readback. Use the CPU image.
			var previous := plaza.raster.image().get_data()
			plaza._process(0.25)
			check(previous!=plaza.raster.image().get_data(),"Highlight not animated")
			plaza.set_process(false)
			await graphics(plaza)
			plaza.set_process(true)
	check(app.current_duel.starting_decks[1]==records[1].deck,"Rival deck")
	check(app.player_field_host!=null and app.hand_host.get_child(0).artwork!=null,"Missing Studio art")
	await capture("duel")
	var player := Player.new()
	player.quick = true
	player.sit(app.native_table)
	player.settle()
	player.perform("play:0:sun")
	check(player.problems.is_empty(),"Table: "+"; ".join(player.problems))
	var defense := InputEventKey.new()
	defense.pressed = true
	defense.keycode = KEY_D
	app.native_table._input(defense)
	app.native_table.skip()
	check(app.current_duel.state.players[0].field[0].defending,"D didn't switch to defense")
	await capture("defense")
	var hash_before: String = app.current_duel.state_hash
	app._show_studio()
	check(app.story_session.is_empty() and not app._uses_studio(),"Custom session leaked")
	check(studio.open_pack(slot.get_basename()+".fmpack"),"Restore private snapshot")
	studio._campaign_dialog()
	dialog = studio.get_child(-1) as AcceptDialog
	click(dialog,"Continue campaign")
	check(app.current_duel.state_hash==hash_before,"Resume mismatch")
	check(app.current_duel.state.players[0].field[0].defending,"Lost defense on reload")
	player.sit(app.native_table)
	player.settle()
	player.to_table(int(app.native_table.spaces[0][0]),0)
	var shoulder := InputEventJoypadButton.new()
	shoulder.pressed = true
	shoulder.button_index = JOY_BUTTON_LEFT_SHOULDER
	app.native_table._input(shoulder)
	app.native_table.skip()
	check(not app.current_duel.state.players[0].field[0].defending,"L1 didn't switch to attack")
	var altered := studio.pack.duplicate(true)
	altered.version = "0.1.1"
	altered.content_hash = studio.service.compute_hash(altered)
	var immutable := FileAccess.get_sha256(slot)
	check(not app.bridge.pack_campaign("action",app.cache_dir,studio._write_manifest(altered),slot,["end"]).ok,"Changed pack accepted")
	check(not app.bridge.campaign_status(app.cache_dir,slot).ok and FileAccess.get_sha256(slot)==immutable,"Missing pack accepted or save changed")
	var progress: Dictionary = app._campaign_command("status")
	for turn in 30:
		if progress.phase!="duel":
			break
		var id := "end"
		for action in progress.duel.legal_actions:
			if action.id.begins_with("attack:") or action.id.begins_with("play:"):
				id = action.id
				break
		progress = app._campaign_command("action",id)
		check(progress.ok,"Pack action " + id)
	check(progress.phase=="reward" and progress.rewards[0]==records[1].deck[0],"Guest prize")
	check(progress.drops==3 and progress.rewards.size()==3 and progress.last_duel_result.rewards==progress.rewards,"Three cards for a win")
	for id in progress.rewards:
		check(id in records[1].deck,"Guest prize from outside the deck")
	app._present_campaign_response(progress)
	var panel := app.find_child("OpeningStory",true,false) as FMOpeningStory
	check(panel.scene_id=="result","Missing result")
	check(panel.report!=null and progress.star_chips==progress.last_duel_result.star_chips,"Missing results or chips")
	check(app._campaign_command("status").star_chips==progress.star_chips,"Star chips changed on reload")
	var cards: Array = panel.report.won
	check(cards[0].card.artwork!=null and cards.reduce(func(n,entry): return n+entry.count,0)==3,"Won cards")
	panel._accept()
	check(panel.report.page==0,"The first card did not turn over")
	var initial := panel.raster.pixels.duplicate()
	await capture("won")
	for n in range(1,cards.size()+3)+[0]:
		panel._turn_report(1)
		check(n==panel.report.page and (panel.raster.pixels==initial)==(n==0),"Result page cycle")
	# Controlled USA frame: six versus five drawn, one set, one
	# surviving card, winning 7800 to zero on the second player's round.
	var reference := FMOpeningStory.new()
	var reference_duel := {"state":{"terrain":0,"players":[
		{"deck_remaining":34,"field":[{}],"life_points":7800,"statistics":{}},
		{"deck_remaining":35,"life_points":0,"statistics":{}}]},
		"result":{"winner":0,"rank":"S-POW","star_chips":5,
			"reward_card_id":"retail:0393","reward_name":app._duel_definition("retail:0393").name}}
	check(reference.configure_report(app.cache_dir,reference_duel),"Reference result")
	_at_pose(reference,862)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(reference.raster.pixels.to_byte_array())
	check(digest.finish().hex_encode()=="aa32c8a350ebec525676ab5fabc73424ffa6fcd556cc1f95a291b1b6e9464279","USA results raster")
	reference.free()
	var defeated := {"opponent_name":"Heishin","state":{"terrain":6,"players":[
		{"deck_remaining":40,"field":[],"life_points":0,"statistics":{"turns":0,"combat":[586,0,0,498,0,0],"arts":[0,0,0,0,0,1,0]}},
		{"deck_remaining":35,"life_points":7000,"statistics":{"turns":1,"combat":[1875,0,0,1696,0,0],"arts":[0,0,0,0,0,1,0]}}]},
		"result":{"winner":1.0,"star_chips":0}}
	var failed_report := FMOpeningStory.new()
	check(failed_report.configure_report(app.cache_dir,defeated),"USA defeat report")
	_at_pose(failed_report,2047)
	var expected_loss := ["04a168fadbb6f3fb4312076a721bc5b1008e0e065f5997105fbec057019bb149",
		"a632701bb30c8fccd17fb37016e2686e6224f7cca3a4a1cb8466f861c1ae12a9",
		"30c1af3b54baff6d2ad67d91449d292098822c830327b92a07fb2dd2063aa10f"]
	for index in 3:
		failed_report.report.project(SETTLED+42*index)
		failed_report._turn_report(0 if index==0 else 1)
		digest.start(HashingContext.HASH_SHA256)
		digest.update(failed_report.raster.pixels.to_byte_array())
		check(digest.finish().hex_encode()==expected_loss[index],"USA defeat frame "+str(index))
	if OS.get_environment("FM_FULL_RESULTS")=="1":
		digest.start(HashingContext.HASH_SHA256)
		failed_report.report.page = 0
		for frame in 2048:
			failed_report.report.project(SETTLED+frame+1)
			failed_report.report.draw()
			digest.update(failed_report.raster.pixels.to_byte_array())
		check(digest.finish().hex_encode()=="911c0f3e1ed7d8479f59567a4b0517c960c89e26635ccb3001f1a465ad012b05","USA 2048-frame results orbit")
	failed_report.free()
	await capture("prize")
	var defeat := progress.duplicate(true)
	defeat.last_duel_result.winner = 1
	defeat.available_choices = [{"id":"retry"},{"id":"loaner"}]
	var loss := FMOpeningStory.new()
	check(loss.configure_result(app.cache_dir,defeat,app._duel_definition),"Loss presentation")
	loss.raster.image().save_png(out.path_join("loss.png"))
	check(loss.result_rows.size()==2,"No loaner on loss")
	var background := loss.raster.pixels.duplicate()
	loss.free()
	defeat.node.id = "native:story-v2:duel8"
	defeat.available_choices = [{"id":"node:native:story-v2:shatter"}]
	var scripted := FMOpeningStory.new()
	check(scripted.configure_result(app.cache_dir,defeat,app._duel_definition),"Scripted loss")
	check(scripted.result_rows==["Continue"] and scripted.raster.pixels!=background,"Game over during Heishin loss")
	scripted.free()
	while panel.report.confirm():
		pass
	panel._accept()
	check(app.campaign_state.node.id.ends_with(":plaza"),"Return to plaza")
	app._commit_campaign_choice("node:native:story-v2:city")
	app._commit_campaign_choice("node:native:story-v2:shop")
	var shop := app.find_child("OpeningStory",true,false) as FMOpeningStory
	for i in 4:
		if shop._menu():
			break
		shop._accept()
	check(shop.shop_rows.split("\n").size()==4 and shop._menu(),"Card Shop menu missing")
	var before_shop := FileAccess.get_sha256(slot)
	shop.selected = 0
	shop._accept()
	check(shop.shop.panel==shop.shop.Mode.SAVE,"Shop save prompt")
	shop._accept()
	check(shop.shop.panel==shop.shop.Mode.SAVED and FileAccess.get_sha256(slot)==before_shop,"Verify shop save")
	shop._accept()
	shop.selected = 2
	shop._accept()
	shop._accept()
	check(shop.shop.panel==shop.shop.Mode.MENU and shop.is_visible_in_tree(),"Decline exit")
	shop.selected = 1
	shop._accept()
	var editor = app.get_node("CampaignDeck")
	check(editor.trunk == progress.rewards,"Missing prize")
	await capture("shop")
	if DisplayServer.get_name()!="headless":
		check(editor.size.y<=900 and editor.size.x<=1440,"Shop exceeds design bounds")
	var invalid: Array = editor.deck.duplicate()
	# One copy more than the player owns.
	for i in editor.trunk.count(editor.trunk[0])+1:
		invalid[1+i] = editor.trunk[0]
	var unchanged := FileAccess.get_sha256(slot)
	check(not app.bridge.equip_deck(app.cache_dir,slot,int(app.campaign_state.revision),invalid,manifest).ok,"Overdraft accepted")
	check(FileAccess.get_sha256(slot)==unchanged,"Invalid edit changed the save")
	rest(editor)
	editor.side = 0
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_I
	root.push_input(key)
	check(editor.mode==editor.Screen.INSPECT,"Inspection key")
	for n in 90:
		editor.advance()
	key.keycode = KEY_Z
	root.push_input(key)
	check(editor.closing,"Inspection cannot be closed")
	rest(editor)
	editor.side = 0
	key.keycode = KEY_X
	root.push_input(key)
	rest(editor)
	check(editor.deck.size()==39 and editor.trunk.size()==4,"Deck removal")
	editor._exit()
	check(editor.mode==editor.Screen.SHORT and FileAccess.get_sha256(slot)==unchanged,"Saved incomplete deck")
	editor.advance()
	editor._accept()
	rest(editor)
	editor.side = 1
	editor._sort(1)
	editor.cursor[1] = editor.indices[1].find(records[1].deck[0])
	check(editor.cursor[1]>=0,"Missing guest row")
	editor._accept()
	rest(editor)
	check(editor.deck.size()==40 and editor.deck.back()==records[1].deck[0],"Guest card not equipped")
	editor._leave()
	check(not editor.visible,"Commit deck")
	progress = app._campaign_command("status")
	check(progress.equipped_deck.back()==records[1].deck[0] and progress.starting_deck==records[0].deck,"Lost swap or starter")
	for node in ["city","plaza","guest1"]:
		app._commit_campaign_choice("node:native:story-v2:"+node)
	check(app.current_duel.starting_decks[0]==progress.equipped_deck,"Next duel ignored equipment")
	check(not app.bridge.equip_deck(app.cache_dir,slot,int(app.campaign_state.revision),records[0].deck,manifest).ok,"Edited during duel")
	var ending: Dictionary = app.bridge.pack_campaign("autoplay",app.cache_dir,manifest,slot)
	# A guest win makes autoplay choose Go outside on the first
	# Teana menu. The two guest rewards count as one unique encounter.
	check(ending.ok and ending.phase=="complete" and ending.completed_duels==31,"Campaign end " + str(ending.get("errors",[])))
	var visited: Array = ending.completed_nodes
	check(not "native:story-v2:duel1" in visited,"Guest campaign was forced to duel Teana")
	for required in ["guest1","festival","match3","match7","duel8","match18","match31","match38","epilogue","end"]:
		check("native:story-v2:"+required in visited,"Guest campaign skipped "+required)
	check(ending.rewards.size()==3*32 and ending.rewards[0]==records[1].deck[0] and ending.rewards[3]==records[1].deck[0],"Lost guest prizes")
	check(FileAccess.get_sha256(original)==before,"Base profile changed")
	app._show_studio()
	await profile_flow(original)
	app._show_retail_main_menu()
	app._on_retail_main_menu_action("option")
	var options := app.get_child(-1) as AcceptDialog
	check(options and options.visible,"Graphics menu")
	options.hide()
	app.queue_free()
	await process_frame
	await process_frame
	print("FM_PACK_CAMPAIGN_OK ", ending.completed_duels, " wins · ",out)
	quit()
