extends SceneTree

# Exercise real hand, back row and terrain inputs against an isolated
# New Game + Duel Master K, with the bridge saving after every move.
var table := FMDuelScreen.new()
var bridge := FMNativeBridge.new(OS.get_environment("FMCORE_BRIDGE_BIN"))
var cache := OS.get_environment("FM_IMPORT_CACHE")
var slot := ""
var profile: Dictionary
var failed := false
var catalog := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failed = true

func show_duel() -> void:
	var data: Dictionary = profile.rematch
	var state: Dictionary = data.state
	state.chains = data.chains
	state.mounts = data.get("mounts",[])
	table.sync(state,data.legal_actions,0)

func play(id: String) -> void:
	var next := bridge.profile_duel(cache,slot,int(profile.revision),"rematch",id)
	check(next.ok,"Rejected "+id)
	if not next.ok:
		return
	profile = bridge.campaign_status(cache,slot)
	check(profile.ok and profile.rematch.state_hash==next.rematch.state_hash,"Reload "+id)
	show_duel()

func run() -> void:
	var folder := OS.get_environment("FM_TEST_OUTPUT_DIR")
	if not folder.is_absolute_path() or not bridge.available() or not table.raster.open(cache):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	slot = folder.path_join("magic-%s.fmprofile"%Time.get_ticks_usec())
	var cards := bridge.retail_catalog(cache)
	for entry in cards.cards:
		catalog[entry.id] = entry
	check(catalog.size()==722 and cards.cards.all(func(c: Dictionary): return c.playable),"Card capability")
	table.lookup = func(id: String): return catalog[id]
	root.add_child(table)
	table.submit.connect(play)
	profile = bridge.new_campaign(cache,"FIELD",49,slot,true)
	check(profile.ok and profile.starting_deck_source_status=="disc-pools-v1","New Game")
	profile = bridge.profile_duel(cache,slot,int(profile.revision),"challenge","retail:duelist:39")
	show_duel()
	table.settle()
	check(table.state.players[0].hand[4].id=="retail:0333","Starter shuffle")
	table._select(4)
	table._accept()
	table._process(1)
	table._process(1)
	check(table.phase=="turn" and table.face_up,"Magic default")
	table._direction(1,0)
	table._process(1)
	table._accept()
	check(table.phase=="place_magic","No set choice")
	table._direction(1,0)
	table._accept()
	check(table.phase=="back_row" and table.choice==1,"Missing set card")
	check(table.state.players[0].back_row[1].id=="retail:0333","Lost back row")
	table._accept()
	check(int(table.state.terrain)==4 and table.state.players[0].back_row[1]==null,"Activation")
	play("end")
	# USA script, #39, empty board, RNG f5b87c6c. The first play
	# exchanges slot 10 into hand slot 1 to set #659 face down.
	var mirror: Dictionary = table.state.players[1]
	check(mirror.field.is_empty() and int(mirror.hand_count)==4 and
		mirror.back_row[0]=={"face_down":true},"Mirror opening set")
	play("end")
	mirror = table.state.players[1]
	check(mirror.field.size()==1 and mirror.back_row[0]=={"face_down":true},"Mirror follow-up")
	table._select(1)
	table._accept()
	table._process(1)
	table._process(1)
	table._accept()
	check(table.state.players[1].field.is_empty() and int(table.state.terrain)==4,"Raigeki")
	# Mixed chains: one no-guardian result, one equip in reverse order.
	# Reload the committed state through the bridge, never write a user's save.
	for seed in [49,12]:
		slot = folder.path_join("chain-%d-%s.fmprofile"%[seed,Time.get_ticks_usec()])
		profile = bridge.new_campaign(cache,"FIELD",seed,slot,true)
		profile = bridge.profile_duel(cache,slot,int(profile.revision),"challenge","retail:duelist:39")
		show_duel()
		table.settle()
		for index in ([1,4] if seed==49 else [4,2]):
			table._select(index)
			table._direction(0,-1)
		table._accept()
		check(table.phase=="zone","Missing chain target")
		var revision := int(profile.revision)
		table._accept()
		if seed==49:
			check(int(table.state.terrain)==4 and table.state.players[0].field.is_empty(),"Mixed field spell")
		else:
			check(table.phase=="merging" and int(profile.revision)==revision,"Early equip")
			table._process(5)
			check(table.phase=="guardian" and table.result.attack==800 and table.result.defense==700,
					"Equipment preview")
			check(int(catalog["retail:0395"].attack)==300,"Modified catalog")
			table._direction(0,1)
			table._accept()
			var unit: Dictionary = table.state.players[0].field[0]
			check(unit.guardian=="sun" and unit.card.attack==800,"Equipment result")
		check(table.state.players[0].hand.size()==3 and int(profile.revision)==revision+1,"Chain action count")
	# An equip card on a monster that already lies there. One that fits is
	# added and the star stays; one that does not lets the player choose again.
	for way in [[213,"play:4:jupiter",2,"jupiter",500],[13,"play:2:mercury",0,"uranus",0]]:
		slot = folder.path_join("mount-%d-%s.fmprofile"%[way[0],Time.get_ticks_usec()])
		profile = bridge.new_campaign(cache,"FIELD",way[0],slot,true)
		profile = bridge.profile_duel(cache,slot,int(profile.revision),"challenge","retail:duelist:39")
		show_duel()
		table.settle()
		play(way[1])
		play("end")
		table.settle()
		var before: Dictionary = table.state.players[0].field[0]
		var revision := int(profile.revision)
		table._select(way[2])
		table._accept()
		table._process(1)
		table._process(1)
		table._accept()
		check(table.phase=="equip","No monster to equip")
		table._accept()
		if way[4]==0:
			check(table.phase=="merging" and int(profile.revision)==revision,"Early rejection")
			table._accept()
			check(table.phase=="guardian","No second star choice")
			table._direction(0,1)
			table._accept()
		var after: Dictionary = table.state.players[0].field[0]
		check(after.card.attack==before.card.attack+way[4] and after.guardian==way[3] and after.get("face_down",false)==before.get("face_down",false),"Equipped monster %d"%way[0])
		check(table.state.players[0].hand.size()==4 and int(profile.revision)==revision+1,"Equip action count")
	table.submit.disconnect(play)
	var picked: Array = []
	table.submit.connect(func(key: String): picked.append(key))
	var options := []
	for star in [1,3]:
		options.append({"id":"cast:0:-1:%d"%star,"type":"cast","source":0,"target":-1,"ritual_result":"retail:0380"})
	var ritual_state: Dictionary = table.state.duplicate(true)
	ritual_state.players[0].hand = [catalog["retail:0675"]]
	table.sync(ritual_state,options,0)
	table._play()
	table._process(1)
	table._process(1)
	table._accept()
	check(table.phase=="ritual" and picked.is_empty(),"Ritual auto committed")
	table._accept()
	check(table.phase=="guardian" and table.entrance_queue==null,"Missing ritual choice")
	table._back()
	check(table.phase=="turn" and picked.is_empty(),"Ritual cancellation")
	table._accept()
	table._process(10)
	table._direction(0,1)
	table._accept()
	check(picked==["cast:0:-1:3"],"Wrong ritual guardian")
	# A committed opposing ritual should play once and never enter
	# player guardian selection. Its result can attack during this turn.
	var events := [{"type":"card_played","detail":"ritual","actor":1,"card_id":"retail:0675"}]
	ritual_state.players[1].field.clear()
	for i in 3:
		ritual_state.players[1].field.append({"card":catalog["retail:0001"],"slot":i})
		events.append({"type":"monster_destroyed","detail":"sacrifice","actor":1,
				"card_id":"retail:0001","value":2-i})
	events.append({"type":"card_played","actor":1,"card_id":"retail:0380",
			"detail":"ritual_summon","value":0})
	var completed := []
	var finish := func(): completed.append(true)
	table.sync(ritual_state,options,0)
	table.play_events({"events":events},"end",finish)
	check(table.phase=="animation" and table.clips.size()==1 and table.clips[0].kind=="ritual"
			and table.clips[0].card.id=="retail:0380","Opponent ceremony")
	table._process(10)
	check(completed.size()==1 and table.phase=="" and not table.entrance_queue,"Opponent ritual completion")
	events.append({"type":"attack_declared","actor":1,"detail":"direct","card_id":"retail:0380"})
	table.play_events({"events":events,"opponent_actions":[{"type":"attack","id":"attack:0:-1"}]},"end",finish)
	table._back()
	check(table.phase=="animation" and table.clips[0].kind=="battle"
			and table.clips[0].cards[0].id=="retail:0380" and table.entrance_queue and not table.entrance_queue.battles.is_empty(),"Ritual attacker")
	table._accept()
	check(not table.entrance_queue and completed.size()==2 and picked.size()==1 and ritual_state.players[1].field.size()==3,
			"Queued ritual changed inputs")
	if not failed:
		print("FM_MAGIC_OK · seven groups, set, reload, activate, mirror, Raigeki, mixed chains, opposing ritual")
	quit(1 if failed else 0)
