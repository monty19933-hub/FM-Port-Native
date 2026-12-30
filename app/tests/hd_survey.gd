extends "res://tests/hd_parity.gd"

## Lists the textures each screen uses, for tools/hd/build_pack.py: the
## palette and page of each, the area drawn as polygons, and how rectangular
## pieces sit next to each other on screen. Coordinates only, no pictures.
## Options: --file=OUT.json --group=NAME --shard=I/N
var textures := {}
## Piece -> [neighbours, layout]. Keeps the most complete surroundings.
var best := {}
var layouts := {}
var frames := 0
var shard := 0
var shards := 1
var flat := true


static func label(key: Vector4i) -> String:
	return "%d,%d,%d,%d"%[key.x,key.y,key.z,key.w]


func entry(slot) -> Dictionary:
	var name := label(slot.key)
	if not textures.has(name):
		textures[name] = {"mesh":[],"blend":0,"stp":slot.stp,"window":slot.window}
	return textures[name]


func sample(_name: String, picture: Image) -> void:
	frames += 1
	if picture and picture.has_meta("hd"):
		walk(picture.get_meta("hd"))


## Rectangles drawn as two triangles count as pieces, like sprites.
func rectangles(op: FMHdList.Op) -> Array:
	var out := []
	if not flat or op.points.size()%6:
		return []
	for i in range(0,op.points.size(),6):
		var to := Rect2(op.points[i],Vector2.ZERO)
		var from := Rect2(op.uvs[i],Vector2.ZERO)
		for j in range(i,i+6):
			to = to.expand(op.points[j])
			from = from.expand(op.uvs[j])
		for j in range(i,i+6):
			var p: Vector2 = (op.points[j]-to.position)/to.size
			var q: Vector2 = (op.uvs[j]-from.position)/from.size
			if not p.is_equal_approx(q) or not (p*2).round().is_equal_approx(p*2):
				return []
		from.position = from.position*op.source.region.size+op.source.region.position
		from.size *= op.source.region.size
		from.position = from.position.round()
		from.size = from.size.round()
		if from.size.x<2 or from.size.y<2 or not from.size.is_equal_approx(to.size):
			return []
		out.append([to,from])
	return out


func walk(list: FMHdList) -> void:
	var groups := []
	# Every piece in drawing order, to find what a patch is drawn over.
	var drawn := []
	for op in list.ops:
		if op.source is FMHdList.Capture:
			walk(op.source.list)
			continue
		if not op.source is FMHdPack.Slot:
			continue
		var slot: FMHdPack.Slot = op.source
		var info := entry(slot)
		info.blend |= 1<<op.blend
		var parts := []
		if op.kind==FMHdList.Kind.RECT:
			parts = [[op.to,op.from]]
		elif op.kind==FMHdList.Kind.TRIANGLES:
			parts = rectangles(op)
			if parts.is_empty():
				var low := Vector2(256,256)
				var high := Vector2.ZERO
				for uv in op.uvs:
					var at: Vector2 = uv*slot.region.size+slot.region.position
					low = low.min(at)
					high = high.max(at)
				if info.mesh.is_empty():
					info.mesh = [low.x,low.y,high.x,high.y]
				else:
					info.mesh = [minf(low.x,info.mesh[0]),minf(low.y,info.mesh[1]),maxf(high.x,info.mesh[2]),maxf(high.y,info.mesh[3])]
		for part in parts:
			var to: Rect2 = part[0]
			var from: Rect2 = part[1]
			var mirrored := from.size.x<0
			from = Rect2(from.position,from.size.abs())
			var natural := to.size.is_equal_approx(from.size) and not mirrored
			var piece := [label(slot.key),int(from.position.x),int(from.position.y),int(from.size.x),int(from.size.y),int(to.position.x),int(to.position.y)]
			if slot.key.y==FMDuelRaster.FONT or not natural:
				groups.append({"area":[],"pieces":[piece],"first":0})
				continue
			drawn.append([to,piece])
			var joined := {}
			for g in range(groups.size()-1,-1,-1):
				var group: Dictionary = groups[g]
				var touches := false
				var overlaps := false
				for other: Rect2 in group.area:
					if other.intersects(to):
						overlaps = true
						break
					if other.intersects(to,true):
						touches = true
				if overlaps:
					break
				if touches:
					if joined.is_empty():
						joined = group
						group.area.append(to)
						group.pieces.append(piece)
					else:
						joined.area.append_array(group.area)
						joined.pieces.append_array(group.pieces)
						joined.first = mini(joined.first,group.first)
						groups.remove_at(g)
			if joined.is_empty():
				groups.append({"area":[to],"pieces":[piece],"first":drawn.size()-1})
	for group in groups:
		var fresh := false
		for piece in group.pieces:
			var id := "%s/%d,%d,%d,%d"%piece.slice(0,5)
			if not best.has(id) or best[id][0]<group.pieces.size():
				fresh = true
		if not fresh:
			continue
		var pieces: Array = group.pieces
		pieces.sort()
		var id := hash(pieces)
		var under := []
		if group.first:
			var area: Rect2 = group.area[0]
			for part: Rect2 in group.area:
				area = area.merge(part)
			area = area.grow(12)
			for i in group.first:
				if area.intersects(drawn[i][0]):
					under.append(drawn[i][1])
		layouts[id] = {"pieces":pieces,"under":under}
		for piece in pieces:
			var name := "%s/%d,%d,%d,%d"%piece.slice(0,5)
			if not best.has(name) or best[name][0]<pieces.size():
				best[name] = [pieces.size(),id]


func mine(i: int) -> bool:
	return i%shards==shard


func _run() -> void:
	cache = OS.get_environment("FM_IMPORT_CACHE")
	var parts := option("shard","0/1").split("/")
	shard = int(parts[0])
	shards = int(parts[1])
	FMDuelRaster.remaster = true
	FMHdPack.survey = true
	catalog = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("catalog/cards.json"))).cards
	await call(option("group"))
	var used := {}
	for id in best:
		used[best[id][1]] = layouts[best[id][1]]
	# Map scenes and credits assemble their pages at run time. The builder
	# needs those bytes; they stay beside the private survey.
	for key: Vector4i in FMHdPack.slots:
		var number := key.x>>1
		var at := option("file").get_base_dir().path_join("source-%d.bin"%number)
		if number>1 and number<10 and not FileAccess.file_exists(at):
			var raw := FileAccess.open(at,FileAccess.WRITE)
			raw.store_buffer(FMHdPack.slots[key].bytes)
			raw.close()
	var file := FileAccess.open(option("file"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"textures":textures,"layouts":used.values()}))
	file.close()
	print("FM_HD_SURVEY_OK · %s %d/%d · %d frames, %d textures, %d layouts"%[option("group"),shard,shards,frames,textures.size(),used.size()])
	quit()


func basics() -> void:
	await duel()
	await menus()
	var raster := FMBattleRaster.new()
	raster.open(cache)
	for case in [[9,475,200,false,true,3],[558,9,100,true,false,7],[9,0,500,false,false,3],[558,9,2500,false,true,1],[9,475,0,true,true,5],[9,475,100,false,false,5]]:
		var clip := {"cards":[catalog[case[0]-1],catalog[case[1]-1] if case[1] else {}],"lost":[case[3],case[4]],"damage":case[2],"seed":case[5],"returned":case[3]}
		raster.clash(clip,0)
		for i in range(0,int(clip.cut),3):
			await sample("",raster.clash(clip,i))
	var card: Dictionary = catalog[474]
	for id in ["mars","jupiter","saturn","uranus","pluto","neptune","mercury","sun","moon","venus"]:
		var other := card.duplicate(true)
		other.guardian_1 = {"id":id,"name":id}
		for i in 2:
			await sample("",raster.render({"players":[{"life_points":8000,"deck_remaining":35,"hand":[other],"field":[]},{"life_points":7300,"deck_remaining":34,"hand":[],"field":[]}]},0,"guardian",i*4,i))
	await inventory()
	await results()


func results() -> void:
	var raster := FMDuelRaster.new()
	raster.open(cache)
	var rank := 0
	for winner in 2:
		for grade in ["S","A","B","C","D"]:
			for art in ["POW","TEC"]:
				for page in 3:
					rank += 1
					var player := {"deck_remaining":rank,"life_points":rank*123,"field":[],"statistics":{"turns":rank,"combat":range(12),"arts":range(12)}}
					var screen := preload("res://controls/duel_results.gd").new()
					screen.setup(raster,{"state":{"terrain":rank%7,"players":[player,player]},"result":{"winner":winner,"rank":grade+"-"+art,"star_chips":5,"reward_card_id":"retail:35","reward_name":"Dark Magician"}})
					screen.page = page
					screen.draw()
					await sample("",raster.image())


func inventory() -> void:
	var ids := [8,9,9,50,157,158,161,174,197,198,200,202,227,237,237,238,240,243,261,271,
		289,298,298,314,333,336,410,411,422,436,475,527,540,546,549,558,558,573,604,635]
	var deck := ids.map(func(i):return catalog[i-1].id)
	var screen := preload("res://controls/story_deck.gd").new()
	if screen.configure({"starting_deck":deck,"equipped_deck":deck,"rewards":[]},cache,catalog,Callable(),Callable()):
		for mode in [-1,screen.Screen.LIST]:
			if mode>=0:
				screen.mode = mode
			for i in 28:
				screen.side = i%2
				screen.clock = i*3
				screen.start[screen.side] = mini(i,32)
				screen.cursor[screen.side] = mini(i,32)+i%8
				screen._rebuild()
				screen._draw(i%4)
				await sample("",screen.raster.image())
	screen.free()
	var story := scene("temples",8)
	if story:
		story._visit([],"shop")
		for i in 24:
			story.selected = i%4
			story.shop.panel = i%5
			story.shop.option = i%2
			story.menu_time = i*5
			story._render()
			await sample("",story.raster.image())
		story.free()


## Screens built from the imported pages without the rasterizer.
func screens() -> void:
	var assets := FMPrivateRetailAssets.new()
	assets.open(cache)
	walk(FMHdScreens.title(assets,1))
	for i in 5:
		walk(FMHdScreens.menu(assets,false,i))
	for i in FMRetailMainMenu.PROFILE_FRAGMENTS.size():
		walk(FMHdScreens.menu(assets,true,i))
	var entry_screen := FMRetailNameEntry.new()
	entry_screen.configure(assets)
	root.add_child(entry_screen)
	walk(entry_screen._frame.get_meta("hd"))
	entry_screen.dismiss_prompt()
	entry_screen.press("confirm")
	entry_screen._flying = " "
	entry_screen._redraw_frame()
	walk(entry_screen._frame.get_meta("hd"))
	entry_screen.free()
	frames = 7+FMRetailMainMenu.PROFILE_FRAGMENTS.size()


func cards() -> void:
	var raster := FMBattleRaster.new()
	raster.open(cache)
	for i in catalog.size():
		if not mine(i):
			continue
		var state := {"players":[{"life_points":8000,"deck_remaining":35,"hand":[catalog[i]],"field":[]},{"life_points":7300,"deck_remaining":34,"hand":[],"field":[]}]}
		await sample("",raster.render(state,0,"hand",4))
		await sample("",raster.render(state,0,"inspect",12))
		FMHdList._memory.clear()
		FMHdList._order.clear()


func tales() -> void:
	var names := {}
	for table in [FMOpeningStory.SCENES,FMCampaignPages.GROUPS]:
		for id in table:
			names[id] = true
	for i in range(1,39):
		for kind in ["match","won","lost","gate","warned","return","round"]:
			names[kind+str(i)] = true
	var number := 0
	for id in names:
		if not (FMOpeningStory.SCENES.has(id) or FMCampaignPages.GROUPS.has(id)):
			continue
		number += 1
		if not mine(number):
			continue
		for choices in [1,2,3]:
			var out := scene(id,choices)
			if not out:
				continue
			for page in out.pages.size():
				out.page = page
				out.shown = 999
				for blink in (3 if choices==1 else 1):
					out.prompt_frame = blink
					out.menu_time = 40
					out.pan_time = [0,30,120][blink]
					out._background()
					out._render()
					await sample("",out.raster.image())
				if choices==1:
					# Eyes and mouths while somebody speaks.
					out.shown = 0
					out.blink_due = 30
					for t in range(16,64,2):
						out._dialogue_at(t,true)
						await sample("",out.raster.image())
					out.dialogue_tick = -1
			out.free()
	failures = 0


func places() -> void:
	await story()
	for i in range(1,29):
		var out := scene("temples",3,{"valley":i})
		if out:
			for page in out.pages.size():
				out.page = page
				out.shown = 999
				for t in [0,20,60]:
					out.pan_time = t
					out._background()
					out._render()
					await sample("",out.raster.image())
			out.free()
	var first := scene("temples",3,{"valley":2})
	var second := scene("temples",3,{"valley":4})
	if first and second:
		first.page = first.pages.size()-1
		first._background()
		second.begin_chamber(first)
		if second.chamber_cut:
			for t in range(0,second.chamber_cut.times[2],6):
				second.chamber_cut.present(second,t)
				await sample("",second.raster.image())
	if first: first.free()
	if second: second.free()
	var town := scene("city",5)
	if town:
		for ruined in [false,true]:
			if ruined:
				town._ruins()
			for i in 5:
				town.selected = i
				town._render()
				await sample("",town.raster.image())
		for i in 9:
			town._show_world(i)
			await sample("",town.raster.image())
		for i in 5:
			town.ruins_place = i
			town._ruins()
			town.selected = i
			town.destinations = {}
			town._visit_ruins()
			for page in town.pages.size():
				town.page = page
				town.shown = 999
				town._background()
				town._render()
				await sample("",town.raster.image())
		town.free()
	var opening := scene("prologue")
	if opening:
		opening.begin_prologue()
		for shot in 6:
			for t in range(0,[258,216,216,216,216,1344][shot],9):
				opening.prologue.stage = shot
				opening.prologue.render(opening,shot,t,0)
				await sample("",opening.raster.image())
		opening.free()
	var grid := preload("res://controls/free_duel_grid.gd").new()
	var rivals := []
	for i in range(1,40):
		rivals.append({"id":"retail:duelist:%02d"%i,"retail_id":i,"name":"DUELIST %d"%i})
	grid.configure(cache,rivals,{"unlocked_opponents":rivals.map(func(r): return r.id),"rematch_records":{}})
	grid.prompt = false
	for i in 40:
		grid.cursor = i
		grid._render()
		await sample("",grid.raster.image())
	grid.free()


func models() -> void:
	flat = false
	var ids := []
	for card in catalog:
		if int(card.type.id)<20:
			ids.append(int(card.retail_id))
	for i in ids.size():
		if not mine(i):
			continue
		var id: int = ids[i]
		var stage := FMMonsterArena.new()
		if not stage.prepare(cache,[id,ids[(i+1)%ids.size()]]):
			printerr("Cannot prepare ",id)
			failures += 1
			continue
		var rig: FMMonsterRig = stage.rigs[0]
		for face in rig.faces:
			if face[2]<0:
				continue
			var page: int = face[3]
			var slot := FMHdPack.slot(Vector4i((10+id)*2+int(bool(page&128)),0x30000+((page&15)-10)*32768,0x48000+(int(face[2])>>6)*512+((int(face[2])&63)-40)*32,128|(int(face[8])<<12)),rig.data)
			var info := entry(slot)
			info.blend |= 1
			# A small pattern that repeats is remastered as a whole.
			if int(face[8]):
				continue
			var box: Array = info.mesh if not info.mesh.is_empty() else [256,256,0,0]
			for uv: Vector2 in face[1]:
				box = [minf(box[0],uv.x),minf(box[1],uv.y),maxf(box[2],uv.x+1),maxf(box[3],uv.y+1)]
			info.mesh = box
		if not stage.prepare_live(0):
			continue
		var last := stage.finale.length()
		for t in range(0,last,maxi(1,last/int(option("steps","24")))):
			await sample("",stage.resolution(t))
		if i<4:
			for t in range(0,400,10):
				await sample("",stage.directed(t))


## The places of the battles in 3D, but for the coliseum, which the models
## stand in: every face and the picture behind, whatever a battle shows of it.
func arenas() -> void:
	for ground in range(1,FMMonsterArena.Stage.BLOCKS.size()):
		var arena := FMMonsterArena.new()
		if not arena.prepare(cache,[1,9],ground):
			printerr("Cannot prepare the arena ",ground)
			failures += 1
			continue
		var stage: FMMonsterArena.Stage = arena.stage_mesh
		stage.prepare(arena)
		var id := arena.source_id(arena.land)
		for face in stage.faces:
			var page: int = face[1]
			for cell in (5 if face[5] else 1):
				var column := (page&31)-24+int(face[5])
				var window: int = face[2] if face[2]&1023 else 0
				var slot := FMHdPack.slot(Vector4i(id*2+int(bool(page&384)),0x9000+column*0x8000,int(face[3][0]),128|(window<<12)),arena.land)
				var info := entry(slot)
				info.blend |= 1
				if window:
					continue
				var box: Array = info.mesh if not info.mesh.is_empty() else [256,256,0,0]
				for i in range(1,face[3].size(),5):
					var u: int = face[3][i+2]
					var v: int = face[3][i+3]+(24+24*cell if face[5] else 0)
					box = [mini(box[0],u),mini(box[1],v),maxi(box[2],u+1),maxi(box[3],v+1)]
				info.mesh = box
		var sky: Array = FMMonsterArena.Stage.SKIES[ground]
		var clut: int = 0x29000 if sky[4] else FMMonsterArena.Stage._ink(sky[5],sky[6])
		var behind := entry(FMHdPack.slot(Vector4i(id*2+int(sky[4]),0x9000+sky[2]*0x8000,clut,128),arena.land))
		behind.blend |= 1
		# It closes around the arena: no seam where both ends meet.
		behind.around = [sky[3],0,sky[3]+sky[0]/10,sky[1]]
		frames += 1
