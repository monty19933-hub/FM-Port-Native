class_name FMSpellShow
extends RefCounted

## What a magic card does on the table: light, falling cards, a vortex.
## Traced from the original at 60 fields a second. A show is planned once and
## can then be drawn from any moment on. Its clock starts with the field in
## which the large card begins to fade.
##
## Effects without targets are one recorded track. The others are put
## together from tracks for each column and from the rules below.
const FILE := "res://controls/spell_keys.fmfx"
const EFFECTS := 0xb99000
const PALETTES := 0xb98000
const MONSTERS := 0
const BACK := 1
## Where light goes: behind the far monsters, behind the near ones, over
## the table, over the panels, behind everything that lies there.
enum Layer { FAR, NEAR, TABLE, PANELS, BEHIND }
enum Blend { AVERAGE, ADD, SUBTRACT, QUARTER }

const DARK_HOLE := 336
const RAIGEKI := 337
const JAR := 329
const SWORDS := 348
const FEATHER := 672
const BINDING := [349,669]
const REMOVAL := [653,656,660,661,662,663,664]
## One track for the whole effect: the field in which the camera leaves.
const SINGLE := {330:195,331:195,332:181,333:194,334:194,335:125,338:135,339:122,340:118,341:117,342:118,
	343:135,344:115,345:122,346:135,347:164,348:65,350:125,320:145,655:115}
## These are drawn over the panels.
const BRIGHT := [338,339,340,341,342,343,344,345,346,347,350]
const RECORDED := 35
const NOTHING := 35
## The large card of the Swords stays for a while before it fades.
const LINGER := 32
## The land changes under the white.
const WHITE := {330:162,331:162,332:163,333:161,334:161,335:107}
const VORTEX := 370
const SWEEP := [62,71,88,106,123]
## Light that turns monsters face up: when, and whether on both sides.
const TAILS := {348:15,655:22}
const TURNS := {348:[46,[1]],350:[90,[0,1]]}
## The light on such a card in sixteenths, sixteen fields from its back to its
## front.
const TURNING := [2694,2660,2563,2404,2203,1955,1801,1676,1520,1451,1361,1308,1380,1448,1500,1524,1537]
## A vortex: when the light goes, when the first card leaves the table, how
## often another one follows and how long it flies.
const DUSK := 45
const FIRST := 108
const NEXT := 8
const FLIGHT := 16
## The rings: size, turn a field (4096 for a full one), color, and how the
## light starts, brightens and fades.
const SIZES := [60,110,160]
const SPEEDS := [40,24,8]
const HOLE_LIGHT := [[32,42,32],[48,64,48],[96,128,96]]
const JAR_LIGHT := [[42,21,42],[64,32,64],[128,64,128]]
const RINGS := [[11,2,1.0,1],[8,3,1.5,1],[0,6,3.0,3]]
const SPARKS := 64
const LIFE := 36
const DEPTH := 616

## A trap of the other player answers. The camera goes over to it and comes
## back: fields for the whole way, and when on it the card is gone and its
## fire starts.
const TRIP := 91
const CAUGHT := 35
const BURST := 37
## A sound starts four fields before its picture.
const EAR := 4
## A burn that turns against its user: from the way to the trap to the end.
const BACKFIRE := {343:234,344:201,345:209,346:226,347:243}
const WEAKENED := 177
## Sounds that repeat at a steady pace: name, how often, every how many fields.
const SOUNDS := {330:["land",1,0],331:["land",1,0],332:["land",1,0],333:["land",1,0],334:["land",1,0],335:["land",1,0],
	338:["heal",1,0],339:["heal",1,0],340:["heal",1,0],341:["heal",1,0],342:["heal",1,0],
	343:["blaze",1,0],344:["blaze",1,0],345:["blaze",1,0],346:["blaze",1,0],347:["blaze",1,0],
	348:["swords",1,0],350:["land",1,0],320:["sweep",5,22],655:["heal",5,16],672:["gust",6,21]}

static var _file := PackedByteArray()
static var _index := {}
static var _materials := []
static var _tracks := {}
static var _guard := Mutex.new()


## The effect of a card as the original numbers them. Cards made in the
## studio borrow the effect that does the same.
static func effect_of(card: Dictionary, detail := "", ground := 0) -> int:
	var id := int(card.get("retail_id",0))
	if SINGLE.has(id) or id in [DARK_HOLE,RAIGEKI,JAR,FEATHER] or id in BINDING or id in REMOVAL:
		return id
	match detail:
		"terrain": return 329+clampi(ground,1,6)
		"dark_hole": return DARK_HOLE
		"raigeki": return RAIGEKI
		"recover": return 340
		"burn": return 345
	return 0


## before, after: the two players around the effect, the one who used the
## card first. snare: the space of the trap that turned a card with life
## points around, or -1.
static func plan(id: int, before: Array, after: Array, snare := -1) -> Dictionary:
	var show := {"id":id,"tracks":[],"gone":[],"flights":[],"camera":NOTHING,"linger":0,"cues":[]}
	if SOUNDS.has(id):
		var pace: Array = SOUNDS[id]
		for i in pace[1]:
			show.cues.append([(74 if id==FEATHER else RECORDED)-EAR+pace[2]*i,pace[0]])
	if snare>=0 and id>=338 and id<=347:
		var heals := id<=342
		show.leave = SINGLE[id]+6 if heals else 82
		show.camera = show.leave+(164 if heals else BACKFIRE[id])
		show.tracks.append(["%dt"%(id if heals else 343),RECORDED,Layer.PANELS])
		show.tracks.append(["%dr"%id,show.leave+TRIP,Layer.PANELS])
		show.cues.append([show.leave+TRIP+(28 if heals else 18),"reject" if heals else "blaze"])
		_spring(show,snare,show.leave)
	elif SINGLE.has(id):
		show.camera = SINGLE[id]
		show.tracks.append([str(id),0 if id==SWORDS else RECORDED,Layer.PANELS if id in BRIGHT else Layer.TABLE])
		if id==SWORDS:
			show.linger = LINGER
			show.tracks.append(["348a",-LINGER,Layer.PANELS])
			show.cues.append([-LINGER-EAR,"vanish"])
		if TAILS.has(id):
			# The last lights go on while the camera moves away.
			show.tail = TAILS[id]
			show.tracks.append(["%db"%id,show.camera,show.tracks[0][2]])
		if WHITE.has(id):
			show.white = WHITE[id]
		if TURNS.has(id):
			show.turns = TURNS[id]
			if id==350:
				show.cues.append([TURNS[id][0]-1,"reveal"])
	elif id in REMOVAL:
		var t := 79
		show.cues.append([RECORDED-EAR,"glyph"])
		for column in 5:
			var place := [1,MONSTERS,4-column]
			if _left(place,before,after):
				show.tracks.append(["burst%d"%column,t,Layer.TABLE])
				show.gone.append([place,t])
				show.cues.append([t-EAR,"altar"])
				t += 27
				show.tracks.append(["glyph%d"%column,RECORDED,Layer.TABLE])
		show.camera = t
	elif id==RAIGEKI:
		var hits := []
		var end := 53
		for column in 5:
			var place := [1,MONSTERS,4-column]
			if _left(place,before,after):
				var k := 5+8*column
				show.tracks.append(["burst%d"%column,BOLTS+k,Layer.TABLE])
				show.gone.append([place,BOLTS+k])
				hits.append(k)
				end = maxi(end,k+29)
		# The glare of the bolts lies over the pieces of the cards.
		show.tracks.append(["bolts",BOLTS,Layer.TABLE])
		_labor(show,BOLTS,end,hits,_count(before),BOLT_LOAD,BURST_LOAD,26,[0.74,0.23])
		show.cues.append([RECORDED-EAR,"bolt"])
		for k in hits:
			show.cues.append([_field(show,k)-EAR,"altar"])
			if k!=hits[0]:
				show.cues.append([_field(show,k)-EAR,"bolt"])
	elif id in BINDING:
		var hits := []
		var end := 64
		for column in 5:
			if _holds([1,MONSTERS,4-column],before):
				show.tracks.append(["spell%d_%d"%[id,column],BIND+16*column,Layer.TABLE])
				hits.append(16*column)
				end = maxi(end,16*column+57)
		_labor(show,BIND,end,hits,_count(before),[],BIND_LOAD,56,[0.57,0.6])
		for k in hits:
			show.cues.append([_field(show,k)-EAR,"bind"])
	elif id==FEATHER:
		show.camera = 183
		show.tracks.append(["feather",36,Layer.TABLE])
		for slot in 5:
			var place := [1,BACK,slot]
			if _left(place,before,after):
				show.tracks.append(["down%d"%slot,SWEEP[slot],Layer.TABLE])
				show.gone.append([place,SWEEP[slot]])
	elif id in [DARK_HOLE,JAR]:
		show.camera = VORTEX
		for row in 2:
			for slot in 5:
				for side in 2:
					var place := [side,row,slot]
					if _left(place,before,after):
						var t: int = FIRST+NEXT*show.flights.size()
						show.flights.append([place,t])
						show.gone.append([place,t+1])
		show.last = FIRST+FLIGHT+NEXT*(show.flights.size()-1) if show.flights.size() else FIRST-20
	return show


# Fire takes the trap away. In front of the far cards it also lies on them.
static func _spring(show: Dictionary, slot: int, at: int) -> void:
	show.tracks.append(["trapf%d"%slot,at+BURST,Layer.BEHIND])
	show.tracks.append(["trap%d"%slot,at+BURST,Layer.TABLE])
	show.gone.append([[1,BACK,slot],at+CAUGHT])
	show.cues.append([at+BURST-EAR,"snare"])


## The way to a trap alone. weak: the space of the monster whose equip card
## it turns around, or -1.
static func spring(slot: int, weak := -1) -> Dictionary:
	var show := {"id":-1,"tracks":[],"gone":[],"cues":[]}
	_spring(show,slot,0)
	if weak>=0:
		show.tracks.append(["weak%d"%weak,TRIP,Layer.TABLE])
		show.cues.append([109,"bind"])
	return show


## Camera position on this way, 0 to 16.
static func trip(e: int) -> int:
	return clampi(mini(e+1,TRIP-e),0,16)


# The field in which a step of the effect is on the screen.
static func _field(show: Dictionary, step: int) -> int:
	var i: int = show.clock.find(step)
	return int(show.start)+(i if i>=0 else step)


# The console cannot draw these effects at full speed. How many fields a step
# takes follows from what is on the screen: the table with its cards, the
# bolts and every column by its age. Fitted to the original; over a whole
# effect it is right to within eight fields.
const BOLTS := 44
const BIND := 36
const BOLT_LOAD := [0.17,0.31,0.48,0.52,0.57,0.06,-0.23]
const BURST_LOAD := [0.6,0.53,0.67,0.5,-0.06]
const BIND_LOAD := [0.14,0.21,0.34,0.46,0.02,0.13,0.35]

static func _labor(show: Dictionary, first: int, end: int, hits: Array, cards: int, common: Array, each: Array, life: int, base: Array) -> void:
	var clock := PackedInt32Array()
	var time := 0.0
	for k in end:
		var load: float = base[0]+base[1]*cards/19.0
		if k/8<common.size():
			load += common[k/8]
		for hit in hits:
			if k>=hit and k<hit+life:
				load += each[(k-hit)*each.size()/life]
		time += maxf(1,load)
		while clock.size()<roundi(time):
			clock.append(k)
	show.start = first
	show.clock = clock
	show.camera = first+clock.size()


static func _count(players: Array) -> int:
	var sum := 0
	for player in players:
		sum += player.field.size()+player.get("back_row",[]).filter(func(card): return card!=null).size()
	return sum


static func _holds(place: Array, players: Array) -> bool:
	if place[1]==BACK:
		var row: Array = players[place[0]].get("back_row",[])
		return place[2]<row.size() and row[place[2]]!=null
	return players[place[0]].field.any(func(item): return int(item.slot)==place[2])


static func _left(place: Array, before: Array, after: Array) -> bool:
	return _holds(place,before) and not _holds(place,after)


## The step of the effect in field t. With cards on their way into the jar
## the console only managed every other field.
static func step_of(show: Dictionary, t: int) -> int:
	if show.has("clock"):
		var i: int = t-show.start
		return t if i<0 or show.clock.is_empty() else show.start+(show.clock[i] if i<show.clock.size() else show.clock[-1]+i-show.clock.size()+1)
	if show.id!=JAR or show.flights.is_empty() or t<=94:
		return t
	var slow: int = 2*(show.last+26-94)
	return 94+(t-94)/2 if t<94+slow else show.last+26+t-94-slow


## Cards that are no longer on the table.
static func lifted(show: Dictionary, t: int) -> Array:
	var k := step_of(show,t)
	var list := []
	for entry in show.gone:
		if k>=entry[1]:
			list.append(entry[0])
	return list


## 0 to 16: how far a monster has turned face up by now.
static func turned(show: Dictionary, t: int, side: int) -> int:
	return clampi(t-int(show.turns[0]),0,16) if show.has("turns") and side in show.turns[1] else 0


## How bright the empty table is: 0 to 128.
static func ground(show: Dictionary, t: int) -> int:
	if not show.has("last"):
		return 128
	var k := step_of(show,t)
	return 128-8*clampi(k-DUSK,0,16)+8*clampi(k-int(show.last)-19,0,16)


static func draw(r: FMBattleRaster, show: Dictionary, t: int, layer: Layer) -> void:
	if show.id==0 or not _load():
		return
	var k := step_of(show,t)
	for entry in show.tracks:
		var i: int = k-entry[1]
		if i>=0 and (layer if layer in [Layer.PANELS,Layer.BEHIND] else Layer.TABLE)==entry[2]:
			_play(r,entry[0],i,layer)
	if show.has("last") and not layer in [Layer.PANELS,Layer.BEHIND]:
		_vortex(r,show,k,layer)
	_plain(r)


# ---- Recorded tracks

static func _load() -> bool:
	_guard.lock()
	if _file.is_empty():
		var file := FileAccess.get_file_as_bytes(FILE)
		if file.size()>8 and file.slice(0,4).get_string_from_ascii()=="FMSP":
			var tracks := file.decode_u16(4)
			for i in tracks:
				var at := 8+24*i
				_index[file.slice(at,at+12).get_string_from_ascii()] = [file.decode_u32(at+12),file.decode_u32(at+16),file.decode_u32(at+20)]
			for i in file.decode_u16(6):
				var at := 8+24*tracks+8*i
				_materials.append(_material(file[at],file.decode_u16(at+2),file.decode_u16(at+4)))
			_file = file
	_guard.unlock()
	return not _file.is_empty()


static func _track(name: String) -> PackedByteArray:
	_guard.lock()
	if not _tracks.has(name):
		var place: Array = _index.get(name,[])
		_tracks[name] = PackedByteArray() if place.is_empty() else _file.slice(place[0],place[0]+place[1]).decompress(place[2],FileAccess.COMPRESSION_DEFLATE)
	var bytes: PackedByteArray = _tracks[name]
	_guard.unlock()
	return bytes


# code, corners, has a picture, shaded, clut in the disc's file, base of the
# picture (-1: the page with the small cards), 8 bits, blend (-1: opaque)
static func _material(code: int, clut: int, page: int) -> Array:
	var line := code&0xe0==0x40
	var small := page&15==14
	return [code,2 if line else (4 if code&8 else 3),not line and bool(code&4),bool(code&16),
		FMDuelRaster.GOLD if small else PALETTES+0x200*((clut>>6)-240)+32*(clut&63),
		-1 if small else EFFECTS+0x8000*((page&15)-8),bool(page&128),(page>>5)&3 if line or code&2 else -1]


static func _play(r: FMBattleRaster, name: String, i: int, layer: Layer) -> void:
	var bytes := _track(name)
	if bytes.is_empty():
		return
	var count := bytes.decode_u16(0)
	if i>=count:
		return
	var entry := 4+16*i
	var start := 4+16*count+bytes.decode_u32(entry)
	var pos := start
	var end := start+bytes.decode_u32(entry+12)
	match layer:
		Layer.FAR: end = start+bytes.decode_u32(entry+4)
		Layer.NEAR:
			pos = start+bytes.decode_u32(entry+4)
			end = start+bytes.decode_u32(entry+8)
		Layer.TABLE: pos = start+bytes.decode_u32(entry+8)
	while pos<end:
		var m: Array = _materials[bytes[pos]]
		var corners: int = m[1]
		var colors := pos+1
		pos += 1+3*(corners if m[3] else 1)
		var t := [m[4]]
		for j in corners:
			var c := colors+(3*j if m[3] else 0)
			t.append_array([bytes.decode_s16(pos),bytes.decode_s16(pos+2),0,0,bytes[c]|bytes[c+1]<<8|bytes[c+2]<<16])
			pos += 4
			if m[2]:
				t[-3] = bytes[pos]
				t[-2] = bytes[pos+1]
				pos += 2
		_shape(r,m,t)


static func _shape(r: FMBattleRaster, m: Array, t: Array) -> void:
	r.average_texture = m[7]==Blend.AVERAGE
	r.additive = m[7]==Blend.ADD
	r.subtract_texture = m[7]==Blend.SUBTRACT
	r.quarter_texture = m[7]==Blend.QUARTER
	r.colored = true
	if r.shift!=Vector2i.ZERO:
		for i in m[1]:
			t[1+5*i] += r.shift.x
			t[2+5*i] += r.shift.y
	if m[1]==2:
		_line(r,t)
		return
	var small := FMDuelRaster.SMALL if m[2] and m[5]<0 else -1
	var plain := -1
	if m[2]:
		r.surface = PackedByteArray() if small>=0 else r.wa
		r.surface_base = m[5]
		r.surface_8bit = m[6]
	else:
		plain = -5 if m[3] else -6
	for a in [1,6] if m[1]==4 else [1]:
		# The console drops shapes that are too large before it clips them.
		var low := Vector2i(mini(t[a],mini(t[a+5],t[a+10])),mini(t[a+1],mini(t[a+6],t[a+11])))
		var high := Vector2i(maxi(t[a],maxi(t[a+5],t[a+10])),maxi(t[a+1],maxi(t[a+6],t[a+11])))
		if high.x-low.x<1024 and high.y-low.y<512:
			r._triangle(t,a,a+5,a+10,small,128,-1,plain)


static func _plain(r: FMBattleRaster) -> void:
	r.average_texture = false
	r.additive = false
	r.subtract_texture = false
	r.quarter_texture = false
	r.colored = false
	r.surface_8bit = false
	r.surface_base = -1
	r.surface = PackedByteArray()


# A shaded line as the console steps along it. All of them add light.
static func _line(r: FMBattleRaster, t: Array) -> void:
	var from := Vector3i(t[1],t[2],t[5])
	var to := Vector3i(t[6],t[7],t[10])
	var steps := maxi(absi(to.x-from.x),absi(to.y-from.y))
	if absi(to.x-from.x)>=1024 or absi(to.y-from.y)>=512:
		return
	if r.hd:
		r.hd.line(Vector2(from.x,from.y),Vector2(to.x,to.y),_shade(from.z),_shade(to.z))
	if from.x>=to.x and steps>0:
		var other := from
		from = to
		to = other
	var dx := _part(to.x-from.x,steps)
	var dy := _part(to.y-from.y,steps)
	var x := (from.x<<32)+(1<<31)-1024
	var y := (from.y<<32)+(1<<31)-(1024 if dy<0 else 0)
	var level := PackedInt32Array()
	var slope := PackedInt32Array()
	for channel in 3:
		var a := (from.z>>(8*channel))&255
		level.append((a<<12)+2048)
		slope.append(((((to.z>>(8*channel))&255)-a)<<12)/maxi(1,steps))
	var p := r.pixels
	for i in steps+1:
		var px := x>>32
		var py := y>>32
		if px>=0 and px<320 and py>=0 and py<240:
			var d: int = FMRetailTitleScreen.DITHER_MATRIX[(py&3)*4+(px&3)]
			var at := py*320+px
			var under := p[at]
			p[at] = mini(31,(under&31)+clampi(((level[0]>>12)+d)>>3,0,31)) \
				| mini(31,(under>>5&31)+clampi(((level[1]>>12)+d)>>3,0,31))<<5 \
				| mini(31,(under>>10&31)+clampi(((level[2]>>12)+d)>>3,0,31))<<10
		x += dx
		y += dy
		for channel in 3:
			level[channel] += slope[channel]


static func _part(way: int, steps: int) -> int:
	if steps==0:
		return 0
	var wide := way<<32
	return (wide-(steps-1) if way<0 else (wide+steps-1 if way>0 else 0))/steps


static func _shade(c: int) -> Color:
	return Color((c&255)/255.0,(c>>8&255)/255.0,(c>>16&255)/255.0)


# ---- Dark Hole and Dragon Capture Jar

# Any whole number, the same for every drawing thread.
static func _chance(a: int, b: int, c: int) -> int:
	var h := (a*73856093)^(b*19349663)^(c*83492791)^0x5bd1e995
	h = ((h^(h>>13))*1274126177)&0x7fffffff
	return h^(h>>16)


static func _vortex(r: FMBattleRaster, show: Dictionary, k: int, layer: Layer) -> void:
	var jar: bool = show.id==JAR
	if layer!=Layer.FAR and k>DUSK:
		var over: int = k-show.last-17
		if layer==Layer.NEAR:
			# Cards from the far side fly in front of their row, those from
			# the near side come down over the light.
			_cards(r,show,k,1)
			_plain(r)
			_swirl(r,jar,k,over)
			_plain(r)
			_cards(r,show,k,0)
	if show.flights.is_empty() or k<=DUSK:
		return
	_sparks(r,show,k,layer)
	if jar and layer==Layer.NEAR:
		if k<122:
			_all(r,"strand_in",k-65)
		elif k<show.last+18:
			_all(r,"strand_go",(k-122)%24)
		else:
			_all(r,"strand_out",k-show.last-18)
	if layer==Layer.NEAR and k>=FIRST+FLIGHT+2 and k<=show.last+18:
		_core(r,k-FIRST-FLIGHT-2,58 if jar else 74,0x50507f if jar else 0x607f60)


static func _all(r: FMBattleRaster, name: String, i: int) -> void:
	if i>=0:
		for layer in [Layer.FAR,Layer.NEAR,Layer.TABLE]:
			_play(r,name,i,layer)


# Three rings of light, each of four arms with two copies trailing behind.
# An arm is a square that turns about one of its corners.
static func _swirl(r: FMBattleRaster, jar: bool, k: int, over: int) -> void:
	if over>36:
		return
	var m := _material(0x3e,0x3c4f,121)
	for ring in 3:
		var side: float = SIZES[ring]*(0.5*320/603 if jar else 320/616.0)
		var speed: Array = RINGS[ring]
		var tint := 0
		for channel in 3:
			var full: int = (JAR_LIGHT if jar else HOLE_LIGHT)[ring][channel]
			# The jar's blue starts as low as its green.
			var from: int = JAR_LIGHT[ring][1] if jar and channel==2 else full
			var level := mini(full,(from+speed[0])/8+(k-DUSK-1)*speed[1])
			if over>0:
				level = clampi(floori(full+(0 if ring==0 and full<40 else speed[3])-over*speed[2]),0,level)
			tint |= level<<(8*channel)
		for arm in 12:
			var turn: float = TAU*(3008-SPEEDS[ring]*(2 if jar else 1)*(k-DUSK-1)+1024*(arm/3)+32*(arm%3))/4096
			var out := Vector2.from_angle(turn)*side
			var next := Vector2(-out.y,out.x)
			var middle := Vector2(160,58.4 if jar else 74.5)
			var t := [m[4]]
			for j in 4:
				var at: Vector2 = middle+[out+next,out,next,Vector2.ZERO][j]
				t.append_array([floori(at.x),floori(at.y),96+63*(j&1),63*(j>>1),0 if j==3 else tint])
			_shape(r,m,t)


static func _cards(r: FMBattleRaster, show: Dictionary, k: int, side: int) -> void:
	var table := r as FMVersusRaster
	if not table:
		return
	for i in range(show.flights.size()-1,-1,-1):
		var place: Array = show.flights[i][0]
		var j: int = k-show.flights[i][1]
		if place[0]!=side or j<1 or j>FLIGHT:
			continue
		var name := "hole"
		if show.id==JAR and side==1 and place[1]==MONSTERS:
			name = "jar"
			j *= 2
		var bytes := _track("%s_%s%d%d"%[name,["own","foe"][side],place[1],place[2]])
		if not bytes.is_empty():
			table.sucked(place,_corners(bytes,0),_corners(bytes,j),1.0-j/float(2*FLIGHT if name=="jar" else FLIGHT))


static func _corners(bytes: PackedByteArray, i: int) -> Array:
	var count := bytes.decode_u16(0)
	var pos := 4+16*count+bytes.decode_u32(4+16*mini(i,count-1))+4
	var c := []
	for j in 4:
		c.append_array([bytes.decode_s16(pos+6*j),bytes.decode_s16(pos+6*j+2)])
	return c


# Sparks are drawn to the middle from everywhere around it while all of them
# turn about the line of sight. Every fourth one glows.
static func _sparks(r: FMBattleRaster, show: Dictionary, k: int, layer: Layer) -> void:
	var jar: bool = show.id==JAR
	var base: int = 0x404080 if jar else 0x608060
	var high := -120 if jar else -88
	var turn := 0.1+TAU/64*(k-DUSK-2)
	var c := cos(turn)
	var s := sin(turn)
	var star := _material(0x2e,0x3c41,56)
	var halo := _material(0x2e,0x3c00,184)
	for i in SPARKS:
		var age := k-DUSK-1-i
		if age<0:
			continue
		var life := age/LIFE
		age %= LIFE
		if life and k-age>show.last+1:
			continue
		var p := Vector3i.ZERO
		for axis in 3:
			var from := _chance(i,life,axis)%641-320
			p[axis] = from-from/32*age
		var depth := p.z+DEPTH
		if layer!=(Layer.FAR if depth>667 else (Layer.NEAR if depth>503 else Layer.TABLE)):
			continue
		var tint := 0
		for channel in 3:
			var full := (base>>(8*channel))&255
			tint |= clampi(mini(full,full/8+31*age)-31*maxi(0,age-LIFE+5),0,255)<<(8*channel)
		var at := Vector2(160+320*(p.x*c-p.y*s)/depth,120+320*(p.x*s+p.y*c+high)/depth)
		var frame := _chance(i,k,7)
		_spark(r,star,at,8.1*160/depth,Vector2(c,s),Vector2i(160+32*(frame&1),16*(frame&2)),31,tint)
		if i%4==3:
			_spark(r,halo,at,32*160.0/depth,Vector2(c,s),Vector2i.ZERO,63,(tint>>1)&0x7f7f7f)
			_spark(r,halo,at,16*160.0/depth,Vector2(c,s),Vector2i.ZERO,63,tint)


static func _spark(r: FMBattleRaster, m: Array, at: Vector2, half: float, turn: Vector2, uv: Vector2i, size: int, tint: int) -> void:
	var t := [m[4]]
	for j in 4:
		var x := half if j&1 else -half
		var y := half if j>1 else -half
		t.append_array([floori(at.x+x*turn.x-y*turn.y),floori(at.y+x*turn.y+y*turn.x),uv.x+size*(j&1),uv.y+size*(j>>1),tint])
	_shape(r,m,t)


# Every eighth field sixteen new rays shoot out of the middle.
static func _core(r: FMBattleRaster, i: int, y: int, base: int) -> void:
	var m := _material(0x32,0,32)
	var tint := 0
	for channel in 3:
		tint |= maxi(0,int(((base>>(8*channel))&255)+0.5-7.5*(i%8)))<<(8*channel)
	for ray in 16:
		var p := Vector3i.ZERO
		for axis in 3:
			p[axis] = _chance(i/8,ray,axis+11)%257-128
		_shape(r,m,[0,160+320*p.x/(p.z+DEPTH),y+320*p.y/(p.z+DEPTH),0,0,0,158,y,0,0,tint,161,y,0,0,tint])
