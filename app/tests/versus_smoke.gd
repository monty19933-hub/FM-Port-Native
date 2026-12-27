extends SceneTree

## 2P DUEL: plays whole duels with the buttons of both players. Every move
## is a random legal choice of the engine, carried out on the screen. The
## screen must ask for exactly that move, and show what the engine says.
## Uses isolated files only.  -- --seeds=1,2,3 --moves=80 --life=4000
## --aim=rituals and --aim=traps use other decks, and both players work
## towards a ritual or one runs into the traps of the other.
const RATE := FMRetailTitleScreen.PRESENTATION_FRAME_RATE
const Player := preload("res://tests/table_player.gd")
var out: String
var cache: String
var bridge: FMNativeBridge
var cards := {}
var duel: FMVersusDuel
var player := Player.new()
var over := false
var failures := 0
var done := {}
var scenes := {}
var rng := RandomNumberGenerator.new()
var aim := ""


func _initialize() -> void:
	out = OS.get_environment("FM_TEST_OUTPUT_DIR")
	if out.is_empty():
		out = OS.get_cache_dir()
	out = out.path_join("versus-%d"%OS.get_process_id())
	call_deferred("_run")


func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		printerr("VERSUS: "+message)
	return ok


func lookup(id: String) -> Dictionary:
	return cards.get(id,{})


# A deck that meets every kind of card, at most three of each.
func stock(path: String, first: bool) -> void:
	var numbers := []
	var wa := FileAccess.open(cache.path_join("files/DATA/WA_MRG.MRG"),FileAccess.READ)
	if wa==null:
		wa = FileAccess.open(cache.path_join("files/WA_MRG.MRG"),FileAccess.READ)
	if wa:
		wa.seek(0xb97800)
		var recipe := []
		for i in 24:
			var row := []
			for j in 5:
				row.append(wa.get_16())
			if row[0]==(670 if first else 679):
				recipe = row
		for i in recipe.size()-1:
			for copy in 3:
				numbers.append(recipe[i])
	numbers.append_array([301,301,302,657,657,658,330,334,335,336,337,340,345,348] if first else
		[302,304,657,657,307,331,333,336,337,341,346,350,672,690])
	numbers.append_array([681,683,684,686,686,686] if first else [682,685,686,686,687,688])
	if aim=="rituals":
		# Healing and new land leave the table free.
		numbers = numbers.slice(0,12)
		for i in 28:
			numbers.append([338,339,340,341,342,330,331,332,333,334][i%10])
	elif aim=="traps":
		numbers.clear()
		if not first:
			for i in 30:
				numbers.append(681+i%10)
	var next := 30 if first else 100
	while numbers.size()<40:
		next += 7
		if cards.get("retail:%04d"%next,{}).get("kind","")=="monster":
			numbers.append(next)
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for i in lines.size():
		if lines[i].begins_with("starting_deck "):
			lines[i] = "starting_deck 40"
			for n in numbers:
				lines[i] += " "+("retail:%04d"%int(n)).to_ascii_buffer().hex_encode()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()


# Long scenes are sampled, not watched.
func watch(clip: Dictionary) -> void:
	var t := duel.table
	var title := str(clip.get("scene",clip.kind))
	scenes[title] = scenes.get(title,0)+1
	if clip.kind=="ritual":
		return
	for part in [rng.randf(),rng.randf()]:
		var k := int(part*(int(clip.get("length",2))-1))
		match clip.kind:
			"table","battle": check(t.raster.clash(clip,k)!=null,"no picture of "+str(clip.get("scene","battle")))
			"merge": check(t.raster.merge(t.state,t.merge_order,t.merge_steps,maxi(38,k),t.merge_duration)!=null,"no picture of a merge")


# What is on the table belongs to what the engine said.
func compare(id: String) -> void:
	var t := duel.table
	for side in duel.duel.state.players:
		var row: Array = t.spaces[int(side.index)]
		check(row.size()==side.field.size(),"%s: %d monsters on %d spaces"%[id,side.field.size(),row.size()])
		var unique := {}
		for space in row:
			unique[space] = true
			check(space>=0 and space<5,"%s: space %s"%[id,space])
		check(unique.size()==row.size(),"%s: two monsters on one space %s"%[id,row])


func choices() -> Array:
	var t := duel.table
	var rituals: Array = t.actions.filter(func(a): return str(a.get("ritual_result",""))!="")
	if not rituals.is_empty():
		return rituals.map(func(a): return a.id)
	var hand: Array = t.facts.players[0].hand
	if aim=="rituals":
		if t.facts.played:
			return ["end"]
		var there: Array = t.facts.players[0].field.map(func(item): return item.card.id)
		var needed: Array = t.actions.filter(func(a): return a.type=="play" and not there.has(hand[int(a.source)].id))
		var spare: Array = t.actions.filter(func(a): return a.type=="cast" and int(a.target)<0)
		for some in [needed,spare]:
			if not some.is_empty():
				return some.map(func(a): return a.id)
	elif aim=="traps":
		var kinds := ["attack"] if t.facts.played else ["play"]
		if t.mover==1:
			var laid: int = t.facts.players[0].back_row.filter(func(c): return c!=null).size()
			kinds = [] if t.facts.played else (["set_magic","play"] if laid<3 else ["play","set_magic"])
		for kind in kinds:
			var some: Array = t.actions.filter(func(a): return a.type==kind)
			if not some.is_empty() and (kind!="play" or t.spaces[t.mover].size()<5):
				return some.map(func(a): return a.id)
		if t.facts.played:
			return ["end"]
	return player.choices()


# Buttons that must not do anything, and views that change nothing.
func idle(first: bool) -> void:
	var t := duel.table
	player.asked.clear()
	player.press("cross",1-t.mover)
	player.press("start",1-t.mover)
	check(player.asked.is_empty(),"the waiting player could play")
	if t.phase=="hand":
		player.press("start")
		player.press("triangle")
		check(t.phase=="card","no card view")
		player.press("circle")
		player.press("select")
		check(t.phase=="quit","no question before leaving")
		player.press("circle")
		check(t.phase=="quit","the question went away without an answer")
		player.press("cross")
		check(t.phase=="hand","No did not lead back but %s"%t.phase)
		player.press("cross")
		player.press("left" if first else "right")
		player.press("circle")
		check(t.phase=="hand","a raised card did not go back but %s"%t.phase)
	check(player.asked.is_empty(),"looking around played something")


func play(seed: int, moves: int, life: int, open: bool) -> void:
	var one := out.path_join("one.fmprofile")
	var two := out.path_join("two.fmprofile")
	rng.seed = seed
	for made in [bridge.new_campaign(cache,"ANN",seed,one,true),bridge.new_campaign(cache,"BOB",seed+500,two,true)]:
		check(made.ok,"no test save: "+str(made.get("error","")))
	stock(one,true)
	stock(two,false)
	var answer := bridge.new_versus(cache,one,two,[life,life],seed,out.path_join("two.fmduel"))
	if not check(answer.ok,"no duel: "+str(answer.get("error",""))):
		return
	duel = FMVersusDuel.new()
	duel.bridge = bridge
	over = false
	if not check(duel.configure(cache,answer,["ANN","BOB"],open,lookup),"the duel screen has no pictures"):
		return
	player.sit(duel.table)
	player.rng = rng
	player.watch = watch
	player.gone = func() -> bool: return over or duel.report!=null
	duel.closed.connect(func(): over = true)
	root.add_child(duel)
	duel.set_process(false)
	duel.table.set_process(false)
	await process_frame
	await process_frame
	player.settle()
	for move in moves:
		if duel.report or failures>8:
			break
		if move<6:
			idle(move%2==0)
		var list := choices()
		if list.is_empty():
			list = ["end"] if duel.table.facts.played else []
		if not check(not list.is_empty(),"nothing to choose"):
			break
		var id: String = list[rng.randi()%list.size()]
		player.perform(id)
		for problem in player.problems:
			check(false,problem)
		player.problems.clear()
		done[id.get_slice(":",0)] = done.get(id.get_slice(":",0),0)+1
		if not check(player.asked==[id],"seed %d move %d: %s was asked as %s in %s"%[seed,move,id,player.asked,duel.table.phase]):
			print("  hand ",duel.table.facts.players[0].hand.map(func(c): return c.name)," spaces ",duel.table.spaces," cursor ",duel.table.cursor)
			break
		if duel.report==null:
			compare(id)
			duel.table._refresh()
	if duel.report:
		check(not over,"the results left by themselves")
		var winner: int = duel.report.result.winner
		var losing: Array = duel.report.players.filter(func(p): return int(p.index)!=winner)
		check(int(losing[0].life_points)<=0 or int(losing[0].deck_remaining)==0,"the wrong player won")
		duel.press(1-winner,"right")
		check(duel.report.page==0,"the loser turned the results")
		duel.press(winner,"right")
		check(duel.report.page==1,"the winner could not turn the results")
		duel.press(winner,"cross")
		for n in 90:
			duel._process(1.0/RATE)
		check(over,"the results did not close")
		done["result"] = done.get("result",0)+1
	print("seed %d: turn %d, life points %s"%[seed,int(duel.duel.state.turn),duel.duel.state.players.map(func(p): return int(p.life_points))])
	duel.queue_free()
	await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	cache = OS.get_environment("FM_IMPORT_CACHE")
	if cache.is_empty():
		cache = OS.get_environment("FM_CACHE")
	bridge = FMNativeBridge.new(OS.get_environment("FMCORE_BRIDGE_BIN"))
	var catalog := bridge.retail_catalog(cache)
	if not check(catalog.ok,"no card data"):
		quit(1)
		return
	for card in catalog.cards:
		cards[card.id] = card
	var seeds := [3,9]
	var moves := 80
	var life := 4000
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seeds="):
			seeds = Array(argument.trim_prefix("--seeds=").split(","))
		elif argument.begins_with("--moves="):
			moves = int(argument.trim_prefix("--moves="))
		elif argument.begins_with("--life="):
			life = int(argument.trim_prefix("--life="))
		elif argument.begins_with("--aim="):
			aim = argument.trim_prefix("--aim=")
	for seed in seeds:
		await play(int(seed),moves,life,int(seed)%4==3)
	if aim!="":
		check(scenes.has(aim.trim_suffix("s")),"none of the "+aim+" was shown")
	print("moves ",done)
	print("scenes ",scenes)
	for file in DirAccess.get_files_at(out):
		DirAccess.remove_absolute(out.path_join(file))
	DirAccess.remove_absolute(out)
	if failures==0:
		print("FM_VERSUS_OK")
	quit(0 if failures==0 else 1)
