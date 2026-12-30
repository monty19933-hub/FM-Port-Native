extends SceneTree

## Compares the Remastered display list with the software framebuffer it was
## recorded from. Both use the same 1x textures here, so a missing or
## misplaced primitive shows up as a large difference. Needs a real renderer
## (not --headless). Options: --out=DIR saves pairs, --scale=N, --only=TEXT,
## --pack uses the private remastered textures, --limit=N mean levels.
var output := ""
var zoom := 1
var only := ""
var packed := false
var limit := 5.0
var holder: SubViewport
var target: TextureRect
var catalog: Array
var cache := ""
var failures := 0
var count := 0
var worst := []


func _initialize() -> void:
	call_deferred("_run")


func sample(name: String, picture: Image) -> void:
	if not only.is_empty() and not name.contains(only):
		return
	count += 1
	FMHdView.put(target,picture)
	holder.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var shown := holder.get_texture().get_image()
	shown.convert(Image.FORMAT_RGBA8)
	if not output.is_empty():
		picture.save_png(output.path_join(name+"-original.png"))
		shown.save_png(output.path_join(name+"-remastered.png"))
	if not picture.has_meta("hd"):
		printerr("No display list: ",name)
		failures += 1
		return
	if zoom!=1 or packed:
		return
	var a := picture.get_data()
	var b := shown.get_data()
	var total := 0
	var far := 0
	for i in range(0,a.size(),4):
		var d := absi(a[i]-b[i])+absi(a[i+1]-b[i+1])+absi(a[i+2]-b[i+2])
		total += d
		if d>120:
			far += 1
	var mean := total/float(a.size()/4*3)
	worst.append([mean,name,far])
	if mean>limit:
		printerr("HD_DIFFERENCE %s mean %.2f, %d far pixels"%[name,mean,far])
		failures += 1


func option(name: String, fallback := "") -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--"+name+"="):
			return argument.get_slice("=",1)
		if argument=="--"+name:
			return "1"
	return fallback


func _run() -> void:
	cache = OS.get_environment("FM_IMPORT_CACHE")
	output = option("out")
	zoom = int(option("scale","1"))
	only = option("only")
	packed = not option("pack").is_empty()
	limit = float(option("limit","5"))
	if packed and not FMHdPack.open():
		printerr("No remastered pack")
		quit(1)
		return
	FMDuelRaster.remaster = true
	holder = SubViewport.new()
	holder.size = Vector2i(320,240)*zoom
	holder.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(holder)
	target = TextureRect.new()
	target.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	target.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	target.size = holder.size
	holder.add_child(target)
	catalog = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("catalog/cards.json"))).cards
	var groups := {"duel":duel,"combine":combining,"story":story,"menus":menus,"arena":arena,"versus":versus,"moving":moving}
	var chosen := option("group")
	for name in groups:
		if chosen.is_empty() or chosen==name:
			await groups[name].call()
	worst.sort_custom(func(a,b): return a[0]>b[0])
	for row in worst.slice(0,12):
		print("%6.2f %5d %s"%[row[0],row[2],row[1]])
	FMHdView.forget()
	if failures:
		printerr("FM_HD_PARITY_FAILED %d of %d"%[failures,count])
	else:
		print("FM_HD_PARITY_OK · %d frames"%count)
	quit(int(failures>0))


func duel() -> void:
	var raster := FMBattleRaster.new()
	raster.open(cache)
	var hand: Array = []
	for id in [475,314,558,161,174]:
		hand.append(catalog[id-1])
	var state := {"players":[{"life_points":8000,"deck_remaining":35,"hand":hand,"field":[]},{"life_points":7300,"deck_remaining":34,"hand":[],"field":[]}]}
	for s in [["deal","deal",0,14],["hand","hand",0,28],["turn","turn",0,10],["inspect","inspect",0,12],["inspect-equip","inspect",1,0],
			["zone","zone",2,0],["guardian","guardian",0,0]]:
		await sample("duel-"+s[0],raster.render(state,s[2],s[1],s[3]))
	for t in 7:
		await sample("duel-flip%d"%t,raster.render(state,0,"flip",t))
	await sample("duel-flip-magic",raster.render(state,1,"flip",1,0,true))
	var field := state.duplicate(true)
	field.players[0].field = [{"card":hand[0],"slot":0,"guardian":"neptune"},{"card":hand[2],"slot":2,"guardian":"mars","defending":true}]
	field.players[1].field = [{"card":catalog[0],"slot":1,"guardian":"sun"},{"card":catalog[34],"slot":4,"guardian":"moon","face_down":true,"defending":true}]
	field.players[0].back_row = [catalog[332],null,null,null,null]
	for s in [["board","hand",1],["field","field",0],["target","target",0],["place","place_magic",1],["row","back_row",0]]:
		await sample("duel-"+s[0],raster.render(field,s[2],s[1],20))
	for t in range(0,7):
		field.terrain = t
		await sample("duel-terrain%d"%t,raster.render(field,0,"hand",4))
	field.terrain = 0
	await sample("duel-magic",raster.magic(field,catalog[332],50))
	await sample("duel-magic-small",raster.magic(field,catalog[332],4))
	var results := spoils(raster)
	results.draw()
	await sample("duel-results-opening",raster.image())
	for i in [11,35,53,60,66,71]:
		await sample("duel-summon%d"%i,raster.summon(field,hand[0],3,i,false))
	# New Game's row of card backs. The console doubles a row and a column in
	# the middle of each back, which Remastered leaves out.
	var question := preload("res://controls/drop_count.gd").new()
	question.configure(cache)
	for count in [1,15]:
		question.count = count
		question._draw_page()
		await sample("duel-drops%d"%count,question.raster.image())
	question.free()
	var clip := {"cards":[catalog[8],hand[0]],"lost":[false,true],"seed":0x6745e39d,"damage":200}
	raster.clash(clip,0)
	for i in range(0,int(clip.cut),9):
		await sample("duel-clash%03d"%i,raster.clash(clip,i))
	var ritual := preload("res://controls/ritual_raster.gd").new()
	ritual.open(cache)
	for t in [10,45,80,120,180,240,300,350,375,400,425]:
		await sample("duel-ritual%03d"%t,ritual.render_ritual(field,catalog[667],catalog[363],t))


## The large card swings open in these. The original bends its picture where
## two flat triangles meet; Remastered draws it in perspective. That is most
## of the difference here, so the group has a limit of its own.
func combining() -> void:
	var raster := FMBattleRaster.new()
	raster.open(cache)
	var hand: Array = []
	for id in [475,314,558,161,174]:
		hand.append(catalog[id-1])
	var state := {"players":[{"life_points":8000,"deck_remaining":35,"hand":hand,"field":[]},{"life_points":7300,"deck_remaining":34,"hand":[],"field":[]}]}
	# A fusion, an equip card, one of the swords and a pair that fails.
	var strong: Dictionary = hand[0].duplicate()
	strong.attack += 500
	strong.defense += 500
	for way in [["merge",hand[2],catalog[0],true,false,[20,45,58,68,76,100,118,125,140,165,178,186,200]],
			["equip",catalog[302],strong,true,true,[75,86,97,113,150]],["sword",catalog[300],strong,true,true,[95,109,120]],
			["fail",hand[2],hand[2],false,false,[70,98]]]:
		var steps: Array[Dictionary] = [{"first":hand[0],"next":way[1],"result":way[2],"success":way[3],"equip":way[4]}]
		var whole := FMMergeShow.plan(steps,FMMergeShow.Tail.STAR)
		for t in way[5]:
			await sample("combine-%s%03d"%[way[0],t],raster.merge(state,[0,2] as Array[int],steps,t,whole))


func scene(id: String, choices := 1, extra := {}) -> FMOpeningStory:
	var out := FMOpeningStory.new()
	var options := []
	for i in choices:
		options.append({"id":str(i)})
	var args := {"node":{"id":"native:story-v2:"+id},"profile_name":"Player","available_choices":options,"completed_nodes":[]}
	args.merge(extra,true)
	if not out.configure(cache,args):
		printerr("Cannot open scene ",id)
		failures += 1
		out.free()
		return null
	return out


func pages(id: String, choices := 1, extra := {}, step := 1) -> void:
	var out := scene(id,choices,extra)
	if not out:
		return
	for page in range(0,out.pages.size(),step):
		out.page = page
		out.shown = 999
		out.prompt_frame = 1
		out.menu_time = 40
		out.pan_time = 30
		out._background()
		out._render()
		await sample("story-%s-%02d"%[id,page],out.raster.image())
	out.free()


func story() -> void:
	for id in ["simon","servant","teana","jono","invasion","guards","shatter","sleep","tournament","match21","epilogue","shrine-council"]:
		await pages(id,1,{},3)
	await pages("city",5)
	var out := scene("city",5)
	if out:
		out._ruins()
		await sample("story-ruins",out.raster.image())
		for i in [0,3,8]:
			out._show_world(i)
			await sample("story-world%d"%i,out.raster.image())
		out.city.paint_step(out.raster,preload("res://controls/world_travel.gd").route(0,1)[7])
		await sample("story-travel",out.raster.image())
		out.free()
	out = scene("sleep")
	if out:
		out.dialogue_tick = 0
		for t in [3,9,22,40]:
			out._dialogue_at(t,true)
			await sample("story-typing%d"%t,out.raster.image())
		out.free()
	out = scene("prologue")
	if out:
		out.begin_prologue()
		for shot in 6:
			for t in [20,140,700,1200]:
				if t<[258,216,216,216,216,1344][shot]:
					out.prologue.stage = shot
					out.prologue.render(out,shot,t,0)
					await sample("story-prologue%d-%04d"%[shot,t],out.raster.image())
		out.free()


func spoils(raster: FMDuelRaster) -> RefCounted:
	var results := preload("res://controls/duel_results.gd").new()
	var player := {"deck_remaining":20,"life_points":5000,"field":[{"card":catalog[0]}],"statistics":{"turns":7,"combat":range(12),"arts":range(12)}}
	results.setup(raster,{"state":{"terrain":0,"players":[player,player]},"result":{"winner":0,"rank":"S-POW","star_chips":5,"reward_card_id":"retail:35","reward_name":"Dark Magician"}})
	return results


func menus() -> void:
	var deck := preload("res://controls/deck_raster.gd").new()
	deck.open(cache)
	var rows := []
	for i in 8:
		rows.append([catalog[i*37],1,2])
	for chest in [false,true]:
		deck.draw_inventory(rows,chest,0,2,40,40,60,1,90,0)
		await sample("menu-deck%d"%int(chest),deck.image())
	var password := preload("res://controls/password_screen.gd").new()
	password.configure(cache,catalog,{"star_chips":120})
	# The card back is in the moving group: Remastered shows its pieces whole,
	# where the original leaves out a texel at each join.
	password._turn(catalog[34],0)
	for i in 30:
		password._advance()
	password._render()
	await sample("menu-password-card",password.raster.image())
	password.free()
	FMCardTurn.finish()
	var grid := preload("res://controls/free_duel_grid.gd").new()
	var rivals := []
	for i in range(1,40):
		rivals.append({"id":"retail:duelist:%02d"%i,"retail_id":i,"name":"DUELIST %d"%i})
	grid.configure(cache,rivals,{"unlocked_opponents":rivals.map(func(r): return r.id),"rematch_records":{}})
	await sample("menu-free-prompt",grid.raster.image())
	grid.prompt = false
	grid.cursor = 7
	grid._render()
	await sample("menu-free",grid.raster.image())
	grid.free()
	var raster := FMDuelRaster.new()
	raster.open(cache)
	var results := spoils(raster)
	# The table has become dark by now. The duel group has the bright opening.
	results.project(200)
	for i in 3:
		results.page = i
		results.draw()
		await sample("menu-results%d"%i,raster.image())
	for amount in [1,5,15]:
		var won := preload("res://controls/won_cards.gd").new()
		var duel := {"state":{"terrain":0,"players":results.players},"result":{"winner":0,"star_chips":3,"rewards":[]}}
		for i in amount:
			duel.result.rewards.append(str([34,335,34,34,3][i%5]+20*(i/5)))
		won.setup(raster,duel)
		won.collect(func(id: String): return catalog[int(id)])
		won.project(200)
		won.confirm()
		won.draw()
		await sample("menu-won%d-card"%amount,raster.image())
		won.skip()
		won.draw()
		await sample("menu-won%d"%amount,raster.image())
	FMCardTurn.finish()
	var credits := preload("res://controls/ending_credits.gd").new()
	if credits.has_method("configure") and credits.configure(cache):
		for t in [200,900,2500]:
			credits._present(t)
			await sample("menu-credits%d"%t,credits.raster.image())
	credits.free()


func arena() -> void:
	# Four wins, a defense behind each kind of shield, and a tie.
	for item in [[1,35,0],[558,119,0],[72,366,0],[9,1,0],[156,32,3],[156,128,3],[3,3,2]]:
		var pair: Array = item.slice(0,2)
		var stage := FMMonsterArena.new()
		if not stage.prepare(cache,pair) or not stage.prepare_live(item[2]):
			printerr("Cannot prepare arena ",pair)
			failures += 1
			continue
		var tag := "arena-%d-%d-"%pair
		for t in [20,120,200,230,260,300,340,380]:
			await sample(tag+"%03d"%t,stage.directed(t))
		var last := stage.finale.length()
		for i in 18:
			var t := i*(last-1)/17
			await sample(tag+"end%03d"%t,stage.resolution(t))
	# Solid spikes and pillars, a beam of slices, sparks, the red arena and
	# monsters that the arena shows through.
	for item in [[152,138,[150,164]],[58,481,[30,45]],[387,605,[70,100]],[159,186,[150]],[168,187,[60,120]],[144,69,[20,60]]]:
		var stage := FMMonsterArena.new()
		if not stage.prepare(cache,item.slice(0,2)) or not stage.prepare_live(1):
			printerr("Cannot prepare arena ",item)
			failures += 1
			continue
		for t in item[2]:
			await sample("arena-%d-%d-live%03d"%[item[0],item[1],t],stage.resolution(t))
	# The six other arenas: on the way in, both monsters, the attack and its end.
	for ground in range(1,7):
		var stage := FMMonsterArena.new()
		if not stage.prepare(cache,[72,366],ground) or not stage.prepare_live(0):
			printerr("Cannot prepare the arena ",ground)
			failures += 1
			continue
		for t in [20,120,230,340]:
			await sample("ground-%d-%03d"%[ground,t],stage.directed(t))
		for t in [60,140]:
			await sample("ground-%d-live%03d"%[ground,t],stage.resolution(t))


## 2P DUEL and TRADE: the table from every side, cards on the move, spells
## and traps, the pages before and after a duel, and the exchange.
## The signs before the opening movie, then the moving pages of the profile
## menu, at chosen fields.
## The page for a name: its boxes, the cursor, flying and breaking letters.
func naming() -> void:
	var assets := FMPrivateRetailAssets.new()
	assets.open(cache)
	var page := FMRetailNameEntry.new()
	page.configure(assets)
	root.add_child(page)
	page.set_process(false)
	page.hide()
	var watch := func(name: String, fields: Array) -> void:
		var clock := 0
		for stop in fields:
			while clock<stop:
				page.advance()
				clock += 1
			quietly(page._redraw_frame)
			await sample("page-name-%s-%d"%[name,stop],page._frame)
	page.arrive()
	await watch.call("rise",[12,30,54,62])
	page.press("confirm")
	await watch.call("ask",[6,16])
	page.walk(Vector2i.DOWN)
	await watch.call("glide",[4,9])
	page.press("confirm")
	await watch.call("type",[3,7,10,16])
	page.move_caret(-1)
	page.press("confirm")
	await watch.call("break",[10,16,24,40])
	page.press("start")
	await watch.call("end",[4,9])
	page.press("confirm")
	await watch.call("push",[4,18,40])
	page.press("confirm")
	await watch.call("yes",[8,16,40])
	page.queue_free()


func moving() -> void:
	var opening := FMOpeningMovie.new()
	opening.cache_dir = cache
	quietly(opening._paint_signs)
	for scene in [["in",13],["in",20],["mix",3],["mix",9],["mix",16],["out",9]]:
		await sample("page-sign-%s-%d"%scene,opening.frames[scene])
	opening.free()
	var album := preload("res://controls/library_screen.gd").new()
	var all := catalog.map(func(card): return card.id)
	album.configure({"starting_deck":all.slice(0,40),"rewards":all.slice(100,240),"inventory":all.slice(0,150)},cache,catalog)
	var watch := func(name: String, fields: Array) -> void:
		var clock := 0
		for stop in fields:
			while clock<stop:
				album.advance()
				clock += 1
			quietly(album._draw)
			await sample("page-library-%s-%d"%[name,stop],album.raster.image())
	album._enter(album.Screen.GRID)
	await watch.call("grid",[1,9,17])
	album._walk("down")
	await watch.call("walk",[2,5])
	album.mark(34)
	await watch.call("mark",[1])
	album._open_card()
	await watch.call("card",[4,14,24,40,52,70,90,170])
	album._loaded()
	album._open_room()
	if check_room(album):
		await watch.call("room",[1,8,20,60,130])
		album._press("circle")
		await watch.call("return",[4,12])
	album.mode = album.Screen.CARD
	album.since = 170
	album._press("circle")
	await watch.call("back",[3,12,24,36,50])
	album._loaded()
	album.free()
	var deck := all.slice(0,20)+all.slice(330,350)
	var list := preload("res://controls/story_deck.gd").new()
	list.configure({"starting_deck":deck,"equipped_deck":deck,"rewards":all.slice(40,70)},cache,catalog,Callable(),Callable())
	var run := func(name: String, fields: Array) -> void:
		var clock := 0
		for stop in fields:
			while clock<stop:
				list.advance()
				clock += 1
			quietly(list._draw)
			await sample("page-deck-%s-%d"%[name,stop],list.raster.image())
	await run.call("open",[4,30,60])
	list._change_side()
	await run.call("side",[4,9,20])
	list._accept()
	await run.call("send",[2,8,14,40])
	list._inspect()
	await run.call("card",[10,24,40,100])
	list._close_card()
	await run.call("close",[8,20,60])
	list._exit()
	await run.call("short",[6,30])
	list.free()
	for saving in [false,true]:
		var box := FMSaveBox.new()
		box.configure(cache,saving,func(): return {"ok":true})
		var clock := 0
		for stop in [4,12,30,60]:
			while clock<stop:
				box.advance()
				clock += 1
			quietly(box.box._draw_box)
			await sample("page-box%d-%d"%[int(saving),stop],box.box.raster.image())
		box.free()
	await naming()
	var password := preload("res://controls/password_screen.gd").new()
	password.configure(cache,catalog,{"star_chips":120})
	password._glide(1)
	password._process(0.09)
	quietly(password._render)
	await sample("page-password",password.raster.image())
	password._turn(catalog[34],0)
	for i in 50:
		password._advance()
		if i in [4,11]:
			quietly(password._render)
			await sample("page-password-turn%d"%i,password.raster.image())
	password._turn({},0)
	for i in 34:
		password._advance()
	quietly(password._render)
	await sample("page-password-text",password.raster.image())
	password.free()
	FMCardTurn.finish()
	var grid := preload("res://controls/free_duel_grid.gd").new()
	var rivals := []
	for i in range(1,40):
		rivals.append({"id":"retail:duelist:%02d"%i,"retail_id":i,"name":"DUELIST %d"%i})
	grid.configure(cache,rivals,{"unlocked_opponents":rivals.map(func(r): return r.id),"rematch_records":{}})
	grid.prompt = false
	grid._start(Vector2i(0,1))
	for i in 5:
		grid.advance()
	quietly(grid._render)
	await sample("page-free",grid.raster.image())
	grid.free()


## Only record the page. Its own display is not in the window.
func quietly(draw: Callable) -> void:
	var before := FMHdPack.survey
	FMHdPack.survey = true
	draw.call()
	FMHdPack.survey = before


func check_room(album: Control) -> bool:
	if album.mode==album.Screen.ROOM:
		return true
	printerr("The monster room does not open")
	failures += 1
	return false


func versus() -> void:
	var r := FMVersusRaster.new()
	if not r.open(cache) or not FMTableViews.ready():
		printerr("Cannot open the table")
		failures += 1
		return
	var monster := func(id: int, slot: int, defending := false, face_down := false) -> Dictionary:
		return {"card":catalog[id-1],"slot":slot,"guardian":"mars","defending":defending,"face_down":face_down,"has_attacked":slot==3}
	var hand: Array = [35,1,336,302,690].map(func(id): return catalog[id-1])
	var us := {"index":0,"life_points":8000,"deck_remaining":31,"hand_count":5,"hand":hand,"hand_numbers":[3,9,12,30,7],
		"field":[monster.call(35,0),monster.call(1,1,true),monster.call(9,2,false,true),monster.call(22,3)],"back_row":[catalog[682],null,catalog[336],null,null]}
	var them := {"index":1,"life_points":6400,"deck_remaining":28,"hand_count":0,"hand":[],
		"field":[monster.call(2,0),monster.call(15,2,true),monster.call(41,4,true,true)],"back_row":[null,catalog[686],null,null,catalog[330]]}
	var players := [us,them]
	var clip := {"kind":"table","mover":0,"terrain":0,"players":players,"after":players}
	for t in [10,90,180,260,300,340]:
		await sample("versus-opening%03d"%t,r.clash(clip.merged({"scene":"opening"}),t))
	for side in 2:
		var v := {"phase":"hand","mover":side,"terrain":2*side,"players":players,"tick":12,"dots":12,"age":4,"clock":12,"selected":1,"card":hand[1],"marks":[],
			"arrows":4,"turning":-1,"choice":0,"face_up":true,"back":false,"frame":Vector2i(137,53),"slot":1,"stars":["mars","moon"],"under":us.field[1].card}
		for way in ["hand","turn","place","zone","guardian","table","target","raised"]:
			v.phase = way
			await sample("versus-%s%d"%[way,side],r.standing(v))
		for across in [3,8,13]:
			v.phase = "table"
			v.across = across
			await sample("versus-across%d-%02d"%[side,across],r.standing(v))
	var plain: Array = players.duplicate(true)
	plain[1].field = []
	plain[1].back_row = [null,null,null,null,null]
	for way in [[330,players,[20,90,150]],[336,plain,[60,110,180,300,380]],[337,plain,[45,80,100]],[338,players,[60,100]],[343,players,[60,110]],
			[348,players,[-10,20,60]],[349,players,[60,120]],[350,players,[60,110]],[655,players,[50,100]],[660,plain,[60,90,120]],[672,plain,[50,90,130]]]:
		var show := FMSpellShow.plan(way[0],players,way[1])
		var spell := clip.merged({"scene":"use","from":"cut","skip":0,"card":catalog[way[0]-1],"shown":catalog[way[0]-1],"show":show,"to":"field"})
		spell.after = way[1]
		if way[0]==330:
			spell.next_terrain = 1
		for t in way[2]:
			await sample("versus-spell%d-%03d"%[way[0],t],r.clash(spell,t+int(show.linger)))
	# The end of a duel: the lit panels over the returning table, the letters
	# in flight, at rest and turning away.
	for way in ["2P","win","lose"]:
		var last := clip.merged({"scene":"victory","winner":int(way=="lose"),"bright":false})
		if way!="2P":
			last.letters = way
		var leaves: int = FMVersusRaster.parting(last).y
		for t in [0,8,25,190,240,leaves-20,leaves+12]:
			await sample("versus-end-%s-%03d"%[way,t],r.clash(last,t))
	for step in [6,17,20,23,26]:
		r.standing({"phase":"table","mover":0,"terrain":0,"players":players,"tick":4,"age":4,"selected":0,"card":hand[0],"frame":Vector2i(12,53),"marks":[],"back":false})
		FMCardTurn.opening(r,catalog[34],step)
		await sample("versus-card%02d"%step,r.image())
	FMCardTurn.closing(r,catalog[34],5)
	await sample("versus-card-leaves",r.image())
	FMCardTurn.finish()
	var names := ["JOHN","MAI"]
	var rules := FMDuelRules.new()
	if rules.configure(cache,names):
		for field in [12,60]:
			rules.phase = FMDuelRules.Phase.FADE_IN if field==12 else FMDuelRules.Phase.SET
			rules.tick = field
			rules._draw_page()
			await sample("versus-rules%d"%field,rules.raster.image())
	rules.free()
	var report := preload("res://controls/versus_results.gd").new()
	var page := FMDuelRaster.new()
	page.open(cache)
	report.open(page,{"state":{"terrain":0,"winner":0,"players":players},"result":{"winner":0,"rank":"S-TEC"}},names,players)
	for field in [2,30,200]:
		report.current_pose = (report.POSES[0]+field)%2048
		report.draw()
		await sample("versus-results%d"%field,page.image())
	var saves := []
	for i in 2:
		var deck: Array = range(40).map(func(k): return catalog[99+k].id)
		saves.append({"inventory":range(60).map(func(k): return catalog[(7+k)*(9+i)%700].id)+deck,"equipped_deck":deck})
	var trade := FMTradeScreen.new()
	if trade.configure(cache,saves,catalog,Callable(),func(_a,_b): return {"ok":false}):
		root.add_child(trade)
		trade.set_process(false)
		for side in trade.sides:
			side.scroll = 330
			side.cursor = 3
		trade.sides[1].stats = true
		for step in [["help",FMTradeScreen.Phase.HELP,0],["page",FMTradeScreen.Phase.PICK,0],["ask",FMTradeScreen.Phase.ASK,0],["fade",FMTradeScreen.Phase.FADE_OUT,20]]:
			trade.phase = step[1]
			trade.tick = step[2]
			if step[0]=="ask":
				for side in trade.sides:
					side.picks = [side.slots.filter(func(id): return id!="")[0]]
					side.settled = true
			trade._draw_page()
			await sample("versus-trade-"+step[0],trade.raster.image())
		trade.queue_free()
	page.clear()
	FMCardBox.paint(page,FMCardBox.BEGIN)
	await sample("versus-box",page.image())
	page.clear()
	FMCardBox.paint(page,FMCardBox.message("LOAD COMPLETE!"),2)
	await sample("versus-box-message",page.image())
