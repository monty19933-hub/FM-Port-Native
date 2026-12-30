extends RefCounted

## The seven places where monsters fight, one for each terrain of a duel:
## coliseum, forest, wasteland, mountain, meadow, sea and darkness. Every
## model, texture and movement is read from the verified local SU archive.
## Unlike the card rigs, these meshes store a normal for each corner.
const Maths := preload("res://controls/battle_math.gd")
const MODEL := 0x7e000
const BLOCK := 0x29200
const BLOCKS := [0x7e000,0x1a0000,0xf2000,0x166000,0x44000,0x12c000,0xb8000]
const COLISEUM := 0
const SEA := 5
const DARKNESS := 6
# Height of the ground, and of the shadows. Four of the grounds show none.
const GROUND := [150,100,100,50,100,150,50]
const SHADE := [150,200,-1,-1,250,-1,-1]
# The picture that turns behind the arena: how far it reaches around in
# tenths of a pixel, its height, its place in the texture memory (column,
# first texel, depth) and that of its colors. The coliseum's is invisible.
const SKIES := [[],[2560,127,2,0,true,512,241],[2560,240,3,0,false,624,263],[2560,256,2,0,true,512,241],
	[1280,128,3,128,false,640,290],[2560,240,3,0,false,560,320],[1280,240,3,0,false,624,330]]
const HORIZON := 48
# Where the panorama stands as the attacker's entrance begins.
const TURNED := 1225
const TURNED_DARK := 894
# The sea's surface runs through five cells and back, ten fields each.
const WAVES := [0,1,2,3,4,3,2,1]
const TINT := [0x54547e,0x373754,0x1b1b2a,0]
var terrain := COLISEUM
var vertices := PackedVector3Array()
var owners := PackedInt32Array()
var faces := []
var horizon := PackedVector3Array()
# The rigid parts: parent, resting place and, for some, their movement.
var parents := PackedInt32Array()
var places: Array[Vector3i] = []
var courses := {}
var _known := {}
var _lights := []


static func _vector(data: PackedByteArray, p: int) -> Vector3:
	return Vector3(data.decode_s16(p),data.decode_s16(p+2),data.decode_s16(p+4))


func prepare(arena) -> void:
	if not vertices.is_empty():
		return
	terrain = arena.field
	var data: PackedByteArray = arena.land
	var at: int = arena.land_at
	var blocks := data.decode_u32(at+12)
	var first := 5+blocks
	for i in data.decode_u32(at+4*(4+blocks)):
		var p := at+4*(first+20*i)
		var over := data.decode_u32(p+76)
		parents.append((over-first)/20 if over else -1)
		places.append(Vector3i(data.decode_s32(p+24),data.decode_s32(p+28),data.decode_s32(p+32)))
		if not over:
			places[i] = Vector3i(0,GROUND[terrain],0)
	_read_courses(data,at,data.decode_u32(at+16))
	for i in parents.size():
		_lights.append(_light(_world(i,0,false)))
	for i in range(1,blocks):
		var p := data.decode_u32(at+16+4*i)
		while p and p!=0xffffffff:
			_read_faces(data,at,p,i-1)
			p = data.decode_u32(at+4*p)
	_known.clear()
	if terrain!=COLISEUM:
		return
	# Four rings at world height 450. Truncate after multiplying the
	# Q12 sine and cosine, including on the negative half of the ring.
	for i in 16:
		var x := roundi(4096*cos(i*PI/8))
		var z := roundi(4096*sin(i*PI/8))
		for j in 4:
			var radius := 1000+600*j
			horizon.append(Vector3((x*radius)/4096,450,(z*radius)/4096))


# Keys of a movement: steps from the key before, shift, turn and size.
func _read_courses(data: PackedByteArray, at: int, chain: int) -> void:
	while chain and chain!=0xffffffff:
		var p := at+4*chain
		var head := at+4*(data.decode_u32(p+4)&0xffffff)
		if (data.decode_u32(p+8)&0xffff)>0 and data.decode_u32(p+12)&0xffffff00==0x3800000:
			var orders := at+4*(data.decode_u32(head+12)&0xffffff)
			var values := at+4*(data.decode_u32(head+16)&0xffffff)
			for j in data.decode_u16(p+18)&0x7fff:
				var part := p+20+28*j
				var keys := []
				var order := orders+4*data.decode_u32(part+24)
				while data.decode_u32(order)>>31==0:
					var v := values+4*data.decode_u16(order)
					var key := PackedInt32Array([data[order+2]])
					for n in 9:
						key.append(data.decode_s16(v+2*n))
					keys.append(key)
					order += 4
				courses[((data.decode_u32(part)&0xffffff)-1)/20] = keys
		chain = data.decode_u32(p)


# Shift, turn about the vertical and size of a part after so many steps.
func _moved(part: int, step: int) -> PackedInt32Array:
	var keys: Array = courses[part]
	var cycle := 0
	for key in keys:
		cycle += key[0]
	var left := posmod(step,maxi(1,cycle))
	var before: PackedInt32Array = keys[0]
	for key: PackedInt32Array in keys.slice(1):
		if left<key[0]:
			var now := PackedInt32Array()
			for i in range(1,10):
				now.append((before[i]*(key[0]-left)+key[i]*left)/key[0])
			return now
		left -= key[0]
		before = key
	return before.slice(1)


# A part in the world: three rows of a matrix in 1/4096 and its place.
func _world(part: int, step: int, sized := true) -> Array:
	var c := 4096
	var s := 0
	var size := 4096
	var place := places[part]
	if courses.has(part):
		var now := _moved(part,step)
		place = Vector3i(now[0],now[1],now[2])
		c = Maths.cosine(now[4])
		s = Maths.sine(now[4])
		size = now[6] if sized else 4096
	var own := [Vector3i((c*size)>>12,0,(s*size)>>12),Vector3i(0,size,0),Vector3i((-s*size)>>12,0,(c*size)>>12),place]
	return own if parents[part]<0 else _chain(_world(parents[part],step,sized),own)


static func _chain(over: Array, own: Array) -> Array:
	var out := []
	var shift := Vector3i.ZERO
	for i in 3:
		var row: Vector3i = over[i]
		out.append(Vector3i((row.x*own[0].x+row.y*own[1].x+row.z*own[2].x)>>12,
			(row.x*own[0].y+row.y*own[1].y+row.z*own[2].y)>>12,(row.x*own[0].z+row.y*own[1].z+row.z*own[2].z)>>12))
		shift[i] = ((row.x*own[3].x+row.y*own[3].y+row.z*own[3].z)>>12)+over[3][i]
	return out+[shift]


# The three lamps as a turned part sees them, whatever its size.
static func _light(world: Array) -> Basis:
	var lamps := [Vector3i(-2000,-3333,-1333),Vector3i(2000,-3333,1333),Vector3i(0,4104,0)]
	var rows := _chain(lamps+[Vector3i.ZERO],world)
	return Basis(Vector3(rows[0].x,rows[1].x,rows[2].x),Vector3(rows[0].y,rows[1].y,rows[2].y),Vector3(rows[0].z,rows[1].z,rows[2].z))


func _vertex(data: PackedByteArray, points: int, index: int, part: int) -> int:
	var key := Vector3i(points,index,part)
	if not _known.has(key):
		_known[key] = vertices.size()
		vertices.append(_vector(data,points+8*index))
		owners.append(part)
	return _known[key]


func _read_faces(data: PackedByteArray, at: int, chain: int, part: int) -> void:
	var p := at+4*chain
	var head := at+4*(data.decode_u32(p+4)&0xffffff)
	var types := data.decode_u32(p+8)&0xffff
	var shared := data.decode_u32(head)==5
	var polygons := at+4*(data.decode_u32(head+4)&0xffffff)
	var points := at+4*(data.decode_u32(head+8)&0xffffff)
	var normals := at+4*(data.decode_u32(head+(16 if shared else 12))&0xffffff)
	p += 12
	for i in types:
		var flags := data.decode_u32(p)
		var count := data.decode_u16(p+6)&0x7fff
		if shared and not flags&0x18:
			# This part's share of the points that all faces draw from.
			for j in 2:
				_known[[part,j]] = Vector2i(data.decode_u32(p+16+12*j),data.decode_u32(p+8+12*j))
		elif flags&1:
			_read_group(data,polygons+4*data.decode_u32(p+8),count,flags,points,normals,-1 if shared else part)
		p += 4+4*data.decode_u16(p+4)


func _share(index: int, kind: int) -> int:
	for part in parents.size():
		var span: Vector2i = _known.get([part,kind],Vector2i.ZERO)
		if index>=span.x and index<span.x+span.y:
			return part
	return 0


func _read_group(data: PackedByteArray, p: int, count: int, flags: int, points: int, normals: int, part: int) -> void:
	var n := 4 if flags&16 else 3
	var stride := 4*(n+int((n+1)/2)+int(bool(flags&4)))
	for face in count:
		var mask := 0
		if flags&512:
			mask = data.decode_u32(p)&0xfffff
			p += 4
		var vs := PackedInt32Array()
		var page := data.decode_u16(p+6)
		var parts := [_palette(data.decode_u16(p+2),page)]
		var facing := []
		for i in n:
			var v := p+8+n*2+2*i
			var normal := p+6+n*2
			if flags&4:
				if n==4:
					v = p+14+4*i
					normal = p+10 if i==0 else v-2
				else:
					v = p+14+4*i
					normal = v-2
			var index := data.decode_u16(v)
			vs.append(_vertex(data,points,index,part if part>=0 else _share(index,0)))
			index = data.decode_u16(normal)
			var side := _vector(data,normals+8*index)/4096.0
			var from := part if part>=0 else _share(index,1)
			facing.append([side,from])
			parts.append_array([0,0,data[p+4*i],data[p+4*i+1],FMMonsterArena._intensity(_lights[from],side)])
		if not facing.any(func(corner): return _moving(corner[1])):
			facing.clear()
		faces.append([vs,page,mask,parts,facing,_is_wave(page,parts)])
		p += stride


func _moving(part: int) -> bool:
	return part>=0 and ((courses.has(part) and courses[part].any(func(key): return key[5]!=courses[part][0][5])) or _moving(parents[part]))


# Four-bit colors are stored among the textures, the others in a row of
# their own. Both are given relative to the arena's part of the archive.
static func _palette(code: int, page: int) -> int:
	return 0x29000 if page&384 else _ink((code&63)*16,code>>6)


static func _ink(x: int, y: int) -> int:
	return 0x9000+((x-512)/64)*0x8000+(y-256)*128+(x%64)*2


func _is_wave(page: int, parts: Array) -> bool:
	if terrain!=SEA or page!=24:
		return false
	for i in range(1,parts.size(),5):
		if parts[i+2]<128 or parts[i+3]<104 or parts[i+3]>127:
			return false
	return true


func _project(arena, view: Transform3D, points: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in points.size():
		result[i] = _seen(arena,view,points[i])
	return result


static func _seen(arena, view: Transform3D, point: Vector3) -> Vector3:
	var p := (view*point).floor()
	var scale: int = arena._perspective(int(p.z))
	return Vector3(clampi(160+((int(p.x)*scale)>>16),-1024,1023),
		clampi(120+((int(p.y)*scale)>>16),-1024,1023),p.z)


# The mesh as the camera sees it, each part from its own place.
func _stand(arena, step: int) -> PackedVector3Array:
	var view: Transform3D = arena.camera_space
	var rows := []
	for i in 3:
		rows.append(Vector3i(roundi(view.basis.x[i]*4096),roundi(view.basis.y[i]*4096),roundi(view.basis.z[i]*4096)))
	rows.append(Vector3i(view.origin))
	var views: Array[Transform3D] = []
	for part in parents.size():
		var m := _chain(rows,_world(part,step))
		views.append(Transform3D(Basis(Vector3(m[0].x,m[1].x,m[2].x)/4096.0,Vector3(m[0].y,m[1].y,m[2].y)/4096.0,
			Vector3(m[0].z,m[1].z,m[2].z)/4096.0),Vector3(m[3])))
	var result := PackedVector3Array()
	result.resize(vertices.size())
	for i in vertices.size():
		result[i] = _seen(arena,views[owners[i]],vertices[i])
	return result


func _glow(arena, camera: Transform3D, tint: Array) -> void:
	var points := _project(arena,camera,horizon)
	arena.surface_base = -1
	for k in range(47,-1,-1):
		var ring := k%3
		var i := (k/3)*4+ring
		var t := [0]
		for j in [i,(i+4)%64,i+1,(i+5)%64]:
			t.append_array([int(points[j].x),int(points[j].y),0,0,tint[j%4]])
		arena._triangle(t,1,6,11,-1,128,-1,-3)
		arena._triangle(t,6,11,16,-1,128,-1,-3)


# How far the panorama has turned and how low the horizon stands, for a
# camera whose way there is not known.
func _bearing(view: Transform3D) -> Vector2i:
	var d := -4096*Vector3(view.basis.x.z,view.basis.y.z,view.basis.z.z)
	var yaw := Maths.circle(Maths.bearing(int(d.z),int(d.x)))
	var pitch := Maths.circle(Maths.bearing(int(d.y),int(Vector2(d.x,d.z).length())))
	return Vector2i(TURNED+(yaw-2560)*1280/384,row_of(pitch))


static func row_of(pitch: int) -> int:
	var p := pitch-4096 if pitch>2048 else pitch
	return (313 if p>0 else -313) if absi(p)>=1024 else p*26/85


# The panorama follows the camera around, one step at a time.
static func turned(scroll: int, by: int, land: int) -> int:
	var way := by-4096 if by>2048 else (by+4096 if by<-2048 else by)
	return (scroll+way*1280/384+around(land))%around(land)


static func around(land: int) -> int:
	return 2560 if land==COLISEUM else SKIES[land][0]


func _sky(arena, place: Vector2i, level: Vector3i) -> void:
	var sky: Array = SKIES[terrain]
	if sky.is_empty():
		return
	var height: int = sky[1]
	if place.y<-height or place.y-HORIZON<-height:
		return
	var page: int = arena.land_at+0x9000+sky[2]*0x8000
	var eight: bool = sky[4]
	var clut: int = arena.land_at+(0x29000 if eight else _ink(sky[5],sky[6]))
	var data: PackedByteArray = arena.land
	var inks := PackedInt32Array()
	for i in (256 if eight else 16):
		var color := data.decode_u16(clut+2*i)
		inks.append((mini(31,((color&31)*level.x)>>7) | mini(31,((color>>5&31)*level.y)>>7)<<5 | mini(31,((color>>10&31)*level.z)>>7)<<10) if color else -1)
	var v := maxi(0,HORIZON-place.y)
	var h := mini(height-v,240)
	var u := 0
	var x: int = place.x/10-160*(sky[0]/1280)
	while x<320:
		if x>-64 and h>0:
			_tile(arena,data,page,inks,eight,x,sky[3]+u,v,h)
			if arena.hd:
				var most := maxi(level.x,maxi(level.y,level.z))
				arena.hd.sprite(data,page,clut,x,0,sky[3]+u,v,64,h,eight,most,false,false,128,false,false,arena.source_id(data),Color(level.x,level.y,level.z)/maxi(1,most))
		x += 64
		u = (u+64)%(sky[0]/10)


func _tile(arena, data: PackedByteArray, page: int, inks: PackedInt32Array, eight: bool, x: int, u: int, v: int, h: int) -> void:
	var out: PackedInt32Array = arena.pixels
	arena.pixels = PackedInt32Array()
	for y in h:
		var from := page+(v+y)*128
		var to := y*320+x
		for i in range(maxi(0,-x),mini(64,320-x)):
			var s := u+i
			var ink := inks[data[from+(s&127)+(s>>7)*32768] if eight else (data[from+(s>>1)]>>((s&1)*4))&15]
			if ink>=0:
				out[to+i] = ink
	arena.pixels = out


# The darkness lowers the ambient light before the sum is reduced to a
# displayed level, so `dim` counts 1/32 of a level. `reddened` is what
# green and blue lose on top. `clock` tells how far the panorama has
# turned, where its horizon stands and the steps since the arena appeared.
func draw(arena, dim := 0, tint: Array = TINT, reddened := 0, clock := Vector3i(0,0,-1)) -> void:
	prepare(arena)
	arena.clear()
	arena.surface = arena.land
	var step := maxi(clock.z,0)
	if terrain!=COLISEUM:
		var place := _bearing(arena.camera_space) if clock.z<0 else Vector2i(clock.x,clock.y)
		var most := maxi(0,3040-dim)
		var least := maxi(0,most-reddened)
		_sky(arena,place,Vector3i(most,least,least)/32)
	elif not tint.is_empty():
		_glow(arena,arena.camera_space,tint)
	var points := _stand(arena,step)
	var lights := []
	for part in parents.size():
		lights.append(_light(_world(part,step,false)) if _moving(part) else _lights[part])
	var wave: int = WAVES[(step/5)%8]
	var queue := PackedInt32Array()
	for i in faces.size():
		var vs: PackedInt32Array = faces[i][0]
		var a := points[vs[0]]
		var b := points[vs[1]]
		var c := points[vs[2]]
		if (b.x-a.x)*(c.y-a.y)<=(b.y-a.y)*(c.x-a.x):
			continue
		var d := points[vs[-1]]
		if minf(minf(a.x,b.x),minf(c.x,d.x))>=320 or maxf(maxf(a.x,b.x),maxf(c.x,d.x))<=0:
			continue
		if minf(minf(a.y,b.y),minf(c.y,d.y))>=240 or maxf(maxf(a.y,b.y),maxf(c.y,d.y))<=0:
			continue
		var total := int(a.z+b.z+c.z)
		var depth := (total*341)>>16 if vs.size()==3 else (total+int(d.z))>>8
		if depth>0:
			queue.append((depth<<10)+i)
	queue.sort()
	arena.colored = reddened>0
	for index in range(queue.size()-1,-1,-1):
		var face: Array = faces[queue[index]&1023]
		var vs: PackedInt32Array = face[0]
		var t: Array = face[3].duplicate()
		var facing: Array = face[4]
		for j in vs.size():
			var pos := points[vs[j]]
			t[j*5+1] = int(pos.x)
			t[j*5+2] = int(pos.y)
			var full: int = t[j*5+5] if facing.is_empty() else arena._intensity(lights[facing[j][1]],facing[j][0])
			var light := full-dim
			t[j*5+5] = mini(255,maxi(0,light)>>5)
			if reddened>0:
				t[j*5+5] += 0x10100*mini(255,maxi(0,light-reddened)>>5)
		var page: int = face[1]
		var column := (page&31)-24
		if face[5]:
			# The cells lie below each other on the next page.
			column += 1
			for j in vs.size():
				t[j*5+4] += 24+24*wave
		if terrain==COLISEUM and page==59:
			arena._floor_plane(page,face[2],t)
			continue
		arena._repeat(face[2])
		arena.additive = false
		arena.surface_8bit = bool(page&384)
		arena.surface_base = arena.land_at+0x9000+column*0x8000
		t[0] += arena.land_at
		arena._polygon(t)
	arena._clear_plane()


# USA 80054ac0: the raw extents approach the current pose by at most
# 20 units per tick, BEFORE applying the card minima and floor limits.
static func shadow_span(rig: FMMonsterRig, previous: Vector2i) -> Vector2i:
	var lo := Vector3i(32767,32767,32767)
	var hi := -lo
	for j in rig.casters:
		var point := Vector3i(rig.bones[j].origin)
		lo = lo.min(point)
		hi = hi.max(point)
	var target := Vector2i(hi.x-lo.x+50,hi.z-lo.z+50)
	if previous==Vector2i.ZERO:
		return target
	return previous+(target-previous).clampi(-20,20)


# The centre follows the average of the geometry-bearing joints without
# smoothing. The eight-triangle fan has signed per-card offsets. Only the
# coliseum ends where its floor does.
func shadow(arena, rig: FMMonsterRig, opposite: bool, span: Vector2i, strength := 128) -> void:
	var ground: int = SHADE[arena.field]
	if rig.casters.is_empty() or strength<=0 or ground<0:
		return
	var center := Vector3i.ZERO
	for j in rig.casters:
		center += Vector3i(rig.bones[j].origin)
	center /= rig.casters.size()
	var sign_xz := -16 if opposite else 16
	center.x += sign_xz*rig.data.decode_s8(0x89904)
	center.y = ground
	center.z += sign_xz*rig.data.decode_s8(0x89906)
	var x := clampi(maxi(span.x,rig.data[0x89907]*16),300,800)/2
	var z := clampi(maxi(span.y,rig.data[0x89909]*16),300,800)/2
	var most := 1200 if arena.field==COLISEUM else 32767
	var points := PackedVector3Array([Vector3(center)])
	for j in 8:
		var dx := roundi(cos(j*PI/4)*4096)*x/4096
		var dz := roundi(sin(j*PI/4)*4096)*z/4096
		points.append(Vector3(clampi(center.x+dx,-most,most),ground,clampi(center.z+dz,-most,most)))
	points = _project(arena,arena.camera_space,points)
	for j in range(7,-1,-1):
		var t := [0]
		var skip := false
		for k in [0,(j+1)%8+1,j+1]:
			if points[k].z<=150:
				skip = true
				break
			t.append_array([int(points[k].x),int(points[k].y),0,0,strength if k==0 else strength/16])
		if not skip:
			arena._triangle(t,1,6,11,-1,128,-1,-2)
