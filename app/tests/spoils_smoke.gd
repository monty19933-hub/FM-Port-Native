extends SceneTree

## Cards for each win: the question in New Game, the cards that follow a won
## duel, and Card Studio, which stays closed until the campaign is beaten.
## Needs FM_CACHE, FMCORE_BRIDGE_BIN and a writable FM_TEST_OUTPUT_DIR.
const Won := preload("res://controls/won_cards.gd")
const Original := preload("res://controls/duel_results.gd")
var app
var settings: Node
var failures := 0
var cache := OS.get_environment("FM_CACHE")
var out := OS.get_environment("FM_TEST_OUTPUT_DIR").path_join("spoils-%d"%OS.get_process_id())
var slot := ""


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
	return ok


func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	slot = out.path_join("campaign.fmprofile")
	OS.set_environment("FM_NATIVE_CAMPAIGN_FILE",slot)
	OS.set_environment("FM_SETTINGS_FILE",out.path_join("settings.json"))
	settings = root.get_node("AppSettings")
	settings.data = settings.defaults()
	app = load("res://main.tscn").instantiate()
	# Its own test covers the fades and walks between the pages.
	app.story_steps = false
	root.add_child(app)
	await process_frame
	app.sound.muted = true
	await new_game()
	await studio()
	cards()
	losses()
	await story()
	await rematch()
	FMCardTurn.finish()
	print("FM_SPOILS_FAILED %d"%failures if failures else "FM_SPOILS_OK")
	app.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)


func question() -> Control:
	return app.screen_host.find_child("DropCount",true,false)


func new_game() -> void:
	app._show_retail_name_entry()
	await process_frame
	var editor := app.screen_host.find_child("RetailNameEntry",true,false) as FMRetailNameEntry
	if not check(editor!=null,"no name screen"):
		return
	editor.dismiss_prompt()
	for letter in "MAI":
		editor.insert_character(letter)
	editor.select_end()
	editor.activate_selection()
	await process_frame
	var page := question()
	if not check(page!=null,"New Game did not ask for the number of cards"):
		return
	check(page.count==1,"the suggestion is not one card")
	key(KEY_RIGHT)
	key(KEY_UP)
	check(page.count==7,"the arrow keys do not change the number")
	key(KEY_LEFT)
	check(page.count==6,"LEFT does not take one away")
	# Escape goes back to the name, not to the desktop menu.
	key(KEY_ESCAPE)
	await process_frame
	check(question()==null and editor.is_visible_in_tree() and editor.entered_name()=="MAI","BACK lost the name")
	editor.activate_selection()
	await process_frame
	page = question()
	for i in 4:
		key(KEY_RIGHT)
	# A click on a card picks its number.
	page.display.size = Vector2(640,480)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(page._left(2)+4,120)*2
	page._pointer(click)
	check(page.count==3,"a click on the third card picked %d"%page.count)
	check(not FileAccess.file_exists(slot),"the campaign began before the answer")
	# With no save in the way X begins the campaign. The page darkens first.
	key(KEY_X)
	for field in 90:
		if app.screen_host.find_child("OpeningStory",true,false):
			break
		await create_timer(0.02).timeout
	check(app.screen_host.find_child("OpeningStory",true,false)!=null and question()==null,"the story does not follow")
	var state: Dictionary = app.bridge.campaign_status(cache,slot)
	check(state.ok and state.drops==3 and state.profile_name=="MAI","the campaign did not begin with three cards")
	check(app.bridge.campaign_status(cache,slot).starting_deck.size()==40,"the starting deck changed size")
	# Player 2 is asked in the same way.
	app.two_player._new_game(2)
	await process_frame
	editor = app.screen_host.find_child("RetailNameEntry",true,false)
	editor.dismiss_prompt()
	editor.insert_character("J")
	editor.select_end()
	editor.activate_selection()
	page = question()
	if check(page!=null,"player 2 was not asked"):
		page.change(15)
		page.display.size = Vector2(640,480)
		click.position = Vector2(110,220)*2
		page._pointer(click)
		await process_frame
		var second: Dictionary = app.bridge.campaign_status(cache,app.two_player.slot_path(2))
		check(second.ok and second.drops==15,"player 2 did not get fifteen cards")
	for wrong in [0,16,-1]:
		check(not app.bridge.new_campaign(cache,"NO",1,out.path_join("no.fmprofile"),true,wrong).ok,"%d cards were accepted"%wrong)


func message() -> AcceptDialog:
	return app.get_node_or_null("StudioMessage")


func dismiss() -> void:
	if message():
		message().confirmed.emit()
	await process_frame


func studio() -> void:
	app._show_native_hub()
	await process_frame
	var button: Button = app.screen_host.find_child("NativeCardStudioButton",true,false)
	check("LOCKED" in str(button.text),"the menu does not say that Card Studio is locked")
	button.pressed.emit()
	check(app.studio==null and message()!=null,"the menu opened Card Studio")
	await dismiss()
	key(KEY_F2)
	check(app.studio==null and message()!=null,"F2 opened Card Studio")
	await dismiss()
	# Neither another campaign nor an unfinished one opens it.
	for state in [{"phase":"story","campaign_id":"native:story-v2"},{"phase":"complete","campaign_id":"native:provisional-trial"},{}]:
		check(not app._note_ending(state) and not app._studio_unlocked(),"Card Studio opened too early")
	app.story_manifest = "pack.json"
	check(not app._note_ending({"phase":"complete","campaign_id":"native:story-v2"}),"a pack campaign opened Card Studio")
	app.story_manifest = ""
	# An older version may have left a beaten campaign behind.
	var kept := FileAccess.get_file_as_bytes(slot)
	check(app.bridge._run(PackedStringArray(["retail-campaign","autoplay",cache,slot]),"fmcore.retail-campaign.v1").ok,"the campaign could not be finished")
	app._studio_checked = ""
	check(app._studio_unlocked(),"a beaten campaign does not open Card Studio")
	app._show_native_hub()
	await process_frame
	button = app.screen_host.find_child("NativeCardStudioButton",true,false)
	check(not "LOCKED" in button.text,"the menu still shows the lock")
	# It stays open, also for a new game and when an older copy of the
	# settings is written by the other app.
	var file := FileAccess.open(slot,FileAccess.WRITE)
	file.store_buffer(kept)
	file.close()
	settings.data.campaign_beaten = false
	settings.save({"muted":true})
	check(settings.data.campaign_beaten and settings.load_from(settings.settings_path()).campaign_beaten,"Card Studio was locked again")
	key(KEY_F2)
	check(app.studio!=null and app.studio.visible and message()==null,"F2 does not open Card Studio")
	app.studio.closed.emit()
	await process_frame
	# The first ending announces it, later ones do not.
	settings.data.campaign_beaten = false
	DirAccess.remove_absolute(settings.settings_path())
	var ending := {"ok":true,"phase":"complete","campaign_id":"native:story-v2","node":{"id":"native:story-v2:end"},"available_choices":[],"events":[]}
	for first in [true,false]:
		app._present_campaign_response(ending)
		app._exit_ending()
		check((message()!=null)==first,"the news about Card Studio came %s"%("not at all" if first else "twice"))
		await dismiss()


func duel(rewards: Array, winner := 0) -> Dictionary:
	var player := {"deck_remaining":20,"life_points":5000,"field":[],"statistics":{"turns":7,"combat":range(12),"arts":range(12)}}
	return {"opponent_name":"Heishin","state":{"terrain":0,"players":[player,player]},"result":{"winner":winner,"rank":"S-POW","star_chips":5,
		"rewards":rewards,"reward_card_id":rewards[0] if rewards else "","reward_name":app._card_name(rewards[0]) if rewards else ""}}


func picture(report: Original) -> PackedInt32Array:
	report.draw()
	return report.r.pixels.duplicate()


func cards() -> void:
	var raster := FMDuelRaster.new()
	raster.open(cache)
	var report := Won.new()
	report.setup(raster,duel(["retail:0035","retail:0336","retail:0035","retail:0004","retail:0035"]))
	report.collect(app._duel_definition)
	check(report.won.map(func(e): return [e.card.id,e.count,e.first])==[["retail:0035",3,0],["retail:0336",1,3],["retail:0004",1,4]],"copies were not counted together")
	# The card arrives face down and turns over by itself.
	var start := picture(report)
	check(not report.tick(1) and report.tick(2),"the card does not move every second field")
	report.tick(10)
	check(picture(report)!=start,"the card did not arrive")
	report.tick(2*FMCardTurn.SETTLED+20)
	var shown := picture(report)
	check(not report.tick(400) and picture(report)==shown,"the card never came to rest")
	# The picture on the page is the whole card, as the game draws it.
	var plain := FMDuelRaster.new()
	plain.open(cache)
	plain.clear()
	plain._full(app._duel_definition("retail:0035"))
	var same := true
	for y in range(60,200):
		same = same and plain.pixels.slice(y*320+10,y*320+135)==shown.slice(y*320+10,y*320+135)
	check(same,"the page does not show the real card")
	# Confirm turns a card over at once, then goes on. The last page closes.
	var seen := [report.page]
	for i in 2:
		check(report.confirm() and report._step()==0 and report.confirm() and report._step()==FMCardTurn.SETTLED,"confirm did not turn the next card over")
		seen.append(report.page)
	check(report.confirm() and report.sheet()==0 and not report.confirm() and seen==[0,1,2],"confirm did not show every card")
	# A card that was seen does not turn over again.
	report.turn(-1)
	check(report.page==2 and report._step()==FMCardTurn.SETTLED,"a card turned over twice")
	report.turn(1)
	for sheet in [1,2]:
		report.turn(1)
		check(report.sheet()==sheet,"the statistics are missing")
	report.turn(1)
	check(report.page==0 and picture(report)==shown,"the pages do not go round")
	check(report.skip() and report.sheet()==0 and not report.skip(),"Circle does not lead to the results")
	# The statistics are the original's, and the first page has no rank.
	var original := Original.new()
	original.setup(plain,duel(["retail:0035"]))
	for sheet in 3:
		original.page = sheet
		var expected := picture(original)
		var now := picture(report)
		if sheet:
			check(now==expected,"statistics page %d changed"%sheet)
		else:
			check(now.slice(0,126*320)==expected.slice(0,126*320) and now!=expected,"the upper half of the results changed")
			var changed := duel([])
			changed.result.rank = "D-TEC"
			report.result.rank = changed.result.rank
			check(picture(report)==now,"the rank still shows")
		report.turn(1)
	# One card and fifteen, and an older duel that only names its first card.
	for amount in [1,15]:
		var ids := range(1,amount+1).map(func(i): return "retail:%04d"%(i*40))
		var other := Won.new()
		other.setup(raster,duel(ids))
		other.collect(app._duel_definition)
		check(other.won.size()==amount and other.total==amount,"%d cards were not collected"%amount)
		for i in amount:
			check(other.page==i,"card %d is missing"%i)
			other.confirm()
			other.confirm()
		picture(other)
		check(other.sheet()==0,"%d cards do not end at the results"%amount)
	var older := duel(["retail:0100"])
	older.result.erase("rewards")
	var single := Won.new()
	single.setup(raster,older)
	single.collect(app._duel_definition)
	check(single.won.size()==1 and single.won[0].card.id=="retail:0100","an older duel shows no card")


func losses() -> void:
	var raster := FMDuelRaster.new()
	raster.open(cache)
	var report := Won.new()
	report.setup(raster,duel([],1))
	report.collect(app._duel_definition)
	check(report.won.is_empty() and report.sheet()==0 and not report.confirm() and not report.skip(),"a lost duel shows cards")
	picture(report)


# A real duel of the story, won with the campaign's own number of cards.
func story() -> void:
	var state := {}
	# The first seed wins with these moves. The others are for changed rules.
	for seed in [29,39,30,14]+range(1,14):
		var file := out.path_join("win-%d.fmprofile"%seed)
		if not app.bridge.new_campaign(cache,"WIN",seed,file,false,5).ok:
			break
		state = app.bridge.choose_campaign(cache,file,app.bridge.campaign_status(cache,file).available_choices[0].id)
		while state.ok and state.phase=="duel":
			state = app.bridge.apply_campaign_action(cache,file,move(state.duel.legal_actions))
		if state.phase=="reward":
			break
	if not check(state.get("phase")=="reward","no duel could be won"):
		return
	var won: Array = state.last_duel_result.rewards
	check(won.size()==5 and state.rewards==won and state.last_duel_result.reward_card_id==won[0],"a win did not bring five cards")
	check(state.star_chips==int(state.last_duel_result.star_chips),"star chips were paid for every card")
	var screen := FMOpeningStory.new()
	check(screen.configure_report(cache,state.duel,app._duel_definition),"the results did not open")
	app.screen_host.add_child(screen)
	await process_frame
	var closed := [0]
	screen.advance.connect(func(_id): closed[0] += 1)
	var pages: int = screen.report.won.size()
	# Look at every card with the keys, forward and back, then leave.
	for i in pages:
		check(screen.report.page==i,"RIGHT does not show card %d"%i)
		key(KEY_RIGHT)
	check(screen.report.sheet()==0,"the results do not follow the cards")
	for i in range(pages-1,-1,-1):
		key(KEY_LEFT)
		check(screen.report.page==i,"LEFT does not go back to card %d"%i)
	key(KEY_Z)
	check(screen.report.sheet()==0 and closed[0]==0,"Circle did not lead to the results")
	for i in 30:
		screen._process(1.0/60)
	key(KEY_X)
	check(closed[0]==1,"X did not close the results")
	screen.queue_free()
	await process_frame


func move(legal: Array) -> String:
	for kind in ["attack:","play:"]:
		for action in legal:
			if str(action.id).begins_with(kind):
				return action.id
	return "end"


# Free Duel gives the same number.
func rematch() -> void:
	var rival := "retail:duelist:39"
	for seed in [22]+range(1,22):
		var file := out.path_join("free-%d.fmprofile"%seed)
		if not app.bridge.new_campaign(cache,"FREE",seed,file,true,2).ok:
			break
		var state: Dictionary = app.bridge.campaign_status(cache,file)
		state = app.bridge.profile_duel(cache,file,int(state.revision),"challenge",rival)
		if not check(state.ok,"Free Duel did not begin"):
			return
		while state.ok and state.rematch.get("result")==null:
			state = app.bridge.profile_duel(cache,file,int(state.revision),"rematch",move(state.rematch.legal_actions))
		if state.ok and state.rematch.result.winner==0:
			check(state.rematch.result.rewards.size()==2 and state.rewards==state.rematch.result.rewards,"Free Duel did not bring two cards")
			return
	check(false,"no Free Duel could be won")
