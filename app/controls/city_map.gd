class_name FMCityMap
extends RefCounted

# In campaign choice order. Direction keys are left, right, up, down.
const NAMES := [0x1c9662,0x1c9694,0x1c9645,0x1c9680,0x1c95b2]
const ANCHORS := [Vector2i(66,138),Vector2i(108,60),Vector2i(160,104),Vector2i(260,148),Vector2i(252,48)]
const LINKS := [[-1,2,1,-1],[-1,4,-1,0],[0,3,-1,-1],[2,-1,4,-1],[1,-1,-1,3]]
const FRAME := [[32,16,0,0,128,32],[160,16,0,32,128,32],[92,20,0,64,128,24],[220,20,0,88,8,24]]
const ICONS := 0x1033000
const CLUT := 0x103b000
static var _city := PackedInt32Array()
static var _views := {}
static var _world_vram := PackedByteArray()
const WORLD := preload("res://controls/world_projection.gd")
const WORLD_NAMES := [0x1c959d,0x1c9625,0x1c95ff,0x1c95ec,0x1c95de,0x1c95cd,0x1c95bc,0x1c95ab,0x1c9636]
const EARLY_LINKS := [[3,-1,8,-1],[],[],[5,0,-1,-1],[],[-1,3,-1,-1],[],[],[-1,-1,-1,0]]
const WORLD_LINKS := [[1,7,8,-1],[2,0,-1,-1],[3,1,-1,-1],[4,2,-1,-1],[5,3,-1,-1],[6,4,-1,-1],[7,5,-1,-1],[0,6,-1,-1],[-1,-1,-1,0]]
var world := -1
var labels: Array[String] = []
var ruined := false
var anchors := ANCHORS
var links := LINKS


func build(r: FMDuelRaster) -> PackedInt32Array:
	var cached: PackedInt32Array = _views.get(world,PackedInt32Array()) if ruined else _city
	if not cached.is_empty() and not r.lost(cached):
		return cached
	if ruined and not _world_vram.is_empty():
		r.map_vram = _world_vram
	else:
		_transfer(r)
		if ruined:
			_world_vram = r.map_vram
	var faces := _projection(r.wa,0x103e800,world+1) if ruined else FMCityProjection.FACES
	_paint(r,faces)
	r.map_vram = PackedByteArray()
	if ruined:
		_views[world] = r.keep()
	else:
		_city = r.keep()
	return r.pixels


func _transfer(r: FMDuelRaster) -> void:
	# Texture and CLUT transfers use separate word-relative offsets. The
	# textures include packed, overlapping rectangles on multiple pages.
	r.map_vram.resize(1048576)
	if ruined:
		# The map's texture transfers end at row 368, then resume at
		# 370. Face 306 can sample the resident 4bpp strip between them
		# on the Vast Shrine approach. Seed that row before transfers.
		for i in 128:
			r.map_vram[369*2048+384*2+i] = r.wa[0x1afa500+i]
	var model := 0x103e800 if ruined else 0xfef800
	var directory := model+4*r.wa.decode_u32(model+16)+12
	var count := r.wa.decode_u16(directory-4)
	for i in count:
		for bank in 2:
			var p := directory+i*32+8+bank*12
			var dst := 2048*r.wa.decode_u16(p+2)+2*r.wa.decode_u16(p)
			var width := 2*r.wa.decode_u16(p+4)
			var src := model+4*((r.wa.decode_u32(model+140+bank*4)&0x7fffffff)+r.wa.decode_u32(p+8))
			for y in r.wa.decode_u16(p+6):
				for x in width:
					# The loader marks nonzero palette slots opaque in VRAM.
					# The ruined map also samples CLUT (0,480) as texels.
					var mark := 128 if ruined and bank==1 and x>1 and x%2==1 else 0
					r.map_vram[(dst+x)&0xfffff] = r.wa[src+x] | mark
				dst += 2048
				src += width


func _paint(r: FMDuelRaster, faces: Array, iris := PackedByteArray(), view := world) -> void:
	r.clear()
	r.map_id = 3 if view>=0 or not iris.is_empty() else 2
	for face in faces:
		r._triangle(face,2,7,12,-1,128,-1,face[1])
		if face.size()>17:
			r._triangle(face,7,12,17,-1,128,-1,face[1])
	if view>=0 or not iris.is_empty():
		_vignette(r,iris)
	for i in FRAME.size():
		var f: Array = FRAME[i]
		r._sprite(ICONS,CLUT+32*int(i>=2),f[0],f[1],f[2],f[3],f[4],f[5])


func destination(r: FMDuelRaster, stop: int) -> PackedInt32Array:
	r.map_vram = _world_vram
	_paint(r,_projection(r.wa,0x103e800,stop+1),PackedByteArray(),stop)
	return r.keep()


func paint_step(r: FMDuelRaster, record: PackedByteArray, origin := -1) -> void:
	var iris := PackedByteArray()
	if origin>=0:
		iris = record.slice(0,40)
		record = record.slice(40)
	else:
		origin = world
	r.map_vram = _world_vram
	var model := 0x103e800
	var base := model+4*(r.wa.decode_u32(model+120)&0x7fffffff)
	var triangles := r.wa.decode_u16(model+166)&32767
	var cursor := 735*4
	var faces := []
	while cursor<record.size():
		var id := record.decode_u16(cursor)
		cursor += 2
		var group := int(id>=triangles)
		var n := 3+group
		var p := base+r.wa.decode_u32(model+168+group*12)*4+4*(n+3)*(id-group*triangles)
		var face := [r.wa.decode_u16(p+2),r.wa.decode_u16(p+6)]
		for j in n:
			var v := r.wa.decode_u16(p+14+j*4)*4
			face.append_array([record.decode_s16(v),record.decode_s16(v+2),r.wa[p+4*j],r.wa[p+4*j+1],record[cursor]])
			cursor += 1
		faces.append(face)
	_paint(r,faces,iris)
	r.text(labels[origin],160-labels[origin].length()*4,26)


## WA primitive indices, vertex indices, texture pages and UVs. Only
## screen positions, ordering and per-corner light depend on the camera.
func _projection(wa: PackedByteArray, model: int, view: int) -> Array:
	var base := model+4*(wa.decode_u32(model+120)&0x7fffffff)
	var triangles := wa.decode_u16(model+166)&32767
	var xy: Array = WORLD.XY[view]
	var draws: Array = WORLD.DRAW[view]
	var result := []
	var cursor := 0
	while cursor<draws.size():
		var face_id: int = draws[cursor]
		var group := int(face_id>=triangles)
		var n := 3+group
		var start := base+wa.decode_u32(model+168+group*12)*4
		var p := start+4*(n+3)*(face_id-group*triangles)
		var face := [wa.decode_u16(p+2),wa.decode_u16(p+6)]
		for j in n:
			var v := wa.decode_u16(p+14+j*4)*2
			face.append_array([xy[v],xy[v+1],wa[p+4*j],wa[p+4*j+1],draws[cursor+1+j]])
		cursor += n+1
		result.append(face)
	return result


## Four mirrored pairs of Gouraud-shaded subtractive quads. The outer
## band is already saturated black outside the interpolated region.
func _vignette(r: FMDuelRaster, iris: PackedByteArray) -> void:
	const INNER := [Vector2i(0,32),Vector2i(15,29),Vector2i(27,22),Vector2i(36,12),Vector2i(40,0)]
	const OUTER := [Vector2i(0,192),Vector2i(91,177),Vector2i(168,135),Vector2i(221,73),Vector2i(240,0)]
	# Top corners outside the inner eight polygons fall in the black band.
	if r.hd:
		for x in [0,320]:
			r.hd.polygon([Vector2(x,0),Vector2(absf(x-10),0),Vector2(x,10)],[Color.BLACK,Color.BLACK,Color.BLACK])
	for y0 in (10 if iris.is_empty() else 0):
		for x0 in 10:
			if (168-(160-x0))*42<77*(9-y0):
				r.pixels[320*y0+x0] = 0
			if (168-(160-x0))*42<77*(9-y0):
				r.pixels[320*y0+319-x0] = 0
	for x in [1,-1]:
		for y in [1,-1]:
			for i in 4:
				if not iris.is_empty() and iris.decode_s16(6)<205:
					const RIM := [Vector2i(0,240),Vector2i(113,221),Vector2i(211,169),Vector2i(276,91),Vector2i(300,0)]
					var rim := [0]
					for k in [i+1,i]:
						var p: int = k*8+4
						rim.append_array([160+x*iris.decode_s16(p),144+y*iris.decode_s16(p+2),0,0,255])
						rim.append_array([160+x*RIM[k].x,144+y*RIM[k].y,0,0,255])
					r._triangle(rim,1,6,11,-1,128,-1,-2)
					r._triangle(rim,6,11,16,-1,128,-1,-2)
				var t := [0]
				for j in [i+1,i]:
					for outer in [false,true]:
						var d: Vector2i = OUTER[j] if outer else INNER[j]
						if not iris.is_empty():
							var offset: int = j*8+int(outer)*4
							d = Vector2i(iris.decode_s16(offset),iris.decode_s16(offset+2))
						t.append_array([160+x*d.x,144+y*d.y,0,0,255 if outer else 0])
				r._triangle(t,1,6,11,-1,128,-1,-2)
				r._triangle(t,6,11,16,-1,128,-1,-2)


# One step every two fields. Motion is symmetric for opposite inputs.
# The two cities share the palace link but use different shop anchors.
const PATHS := {
	Vector2i(42,78): [Vector2i(3,6),Vector2i(11,20),Vector2i(21,39),Vector2i(31,58),Vector2i(39,72)],
	Vector2i(94,34): [Vector2i(7,3),Vector2i(24,9),Vector2i(47,17),Vector2i(70,25),Vector2i(87,31)],
	Vector2i(100,44): [Vector2i(7,3),Vector2i(25,11),Vector2i(50,22),Vector2i(74,32),Vector2i(93,41)],
	Vector2i(8,100): [Vector2i(1,7),Vector2i(2,25),Vector2i(4,50),Vector2i(5,74),Vector2i(7,93)],
	Vector2i(144,12): [Vector2i(10,1),Vector2i(36,3),Vector2i(72,6),Vector2i(107,8),Vector2i(134,11)],
	Vector2i(194,10): [Vector2i(13,1),Vector2i(49,3),Vector2i(97,5),Vector2i(145,7),Vector2i(180,9)],
	Vector2i(136,32): [Vector2i(10,3),Vector2i(34,8),Vector2i(68,16),Vector2i(101,23),Vector2i(126,29)],
	Vector2i(16,56): [Vector2i(2,4),Vector2i(4,14),Vector2i(8,28),Vector2i(11,41),Vector2i(14,52)]
}


## Once a place is `chosen` only its name stays.
func draw(r: FMDuelRaster, place: int, tick: int, arrow_age: int, dest := -1, step := 0, chosen := false) -> void:
	if chosen:
		var label: String = labels[world if world>=0 else place]
		r.text(label,160-label.length()*4-4*int(world<0 and place==3 and not ruined),26)
		return
	var pos: Vector2i = anchors[place] if world<0 else Vector2i(160,120)
	var moving := dest>=0 and step<5
	if moving and step>=0:
		var delta: Vector2i = anchors[dest]-pos
		var offset: Vector2i = PATHS[delta.abs()][step]
		pos += offset*delta.sign()
	var phase := (maxi(arrow_age,0)/4+6)%10
	var shift: int = [0,1,2,1,0,-1,0,1,2,1][phase]
	var h: Array = [[72,88],[88,88],[240,48],[104,88],[128,0],[144,0],[8,88],[24,88],[40,88],[56,88]][phase]
	var v: Array = [[184,32],[208,32],[232,32],[160,48],[184,48],[208,48],[184,16],[208,16],[232,16],[160,32]][phase]
	var up: Array = [[96,112],[160,0],[184,0],[208,0],[232,0],[160,16],[0,112],[24,112],[48,112],[72,112]][phase]
	if world>=0:
		if links[world][0]>=0:
			r._sprite(ICONS,CLUT+96,16-shift,108,h[0],h[1],16,24,false,128,false,true)
		if links[world][1]>=0:
			r._sprite(ICONS,CLUT+96,292+shift,108,h[0],h[1],16,24)
		if world==0:
			r._sprite(ICONS,CLUT+96,148,56-shift,up[0],up[1],24,16)
		if world==8:
			r._sprite(ICONS,CLUT+96,148,184+shift,v[0],v[1],24,16)
		r.text(labels[world],160-labels[world].length()*4,26)
		return
	var gap := 16 if place in [0,2,4] else 20
	for i in 4:
		if arrow_age<0 or links[place][i]<0:
			continue
		if i<2:
			r._sprite(ICONS,CLUT+96,pos.x+(-16-gap-shift if i==0 else gap+shift),pos.y-12,h[0],h[1],16,24,false,128,false,i==0)
		else:
			var cell := up if i==2 else v
			r._sprite(ICONS,CLUT+96,pos.x-12,pos.y+(-16-gap-shift if i==2 else gap+shift),cell[0],cell[1],24,16)
	var frame := (tick/6)%16
	var col := 3-frame%4 if frame&4 else frame%4
	r._sprite(ICONS,CLUT+64,pos.x-16,pos.y-16,col*32,128+(frame/4)*32,32,32)
	r.text(labels[place],160-labels[place].length()*4-4*int(place==3 and not ruined),26)
