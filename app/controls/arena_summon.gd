extends RefCounted

## Opening sweep and ritual grids, USA. Each worker owns its projection
## buffers. Only the reference parameters are shared, never screen pixels.
const Tracks := preload("res://controls/summon_tracks.gd")
const Stage := preload("res://controls/arena_stage.gd")
const Flight := preload("res://controls/arena_flight.gd")
# The panorama comes to rest here, and the entrance begins.
const HALT := 79
var flight: Flight
var shift: int
var merge: int
var approach: int
var count: int
var params := PackedByteArray()
var seeds := PackedByteArray()
var camera := PackedByteArray()
var offset: int
var cache := {}
var arena_view: Transform3D
var center: Vector3
var angle: Basis
var spin: Basis


func prepare(id: int) -> bool:
	if not Tracks.CARDS.has(id):
		return false
	var row: Array = Tracks.CARDS[id]
	shift = row[0]
	merge = row[1]
	approach = 220+shift
	count = 189+shift
	offset = approach*25
	var size := offset+584+9*count
	params = Marshalls.base64_to_raw(row[3]).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	seeds = Marshalls.base64_to_raw(Tracks.PATTERNS[row[2]]).decompress(1312,FileAccess.COMPRESSION_DEFLATE)
	if params.size()!=size or seeds.size()!=1312:
		return false
	camera.resize(approach*24)
	for axis in 12:
		var v := 0
		for i in approach:
			v += params.decode_s16((axis*approach+i)*2)
			camera.encode_s16(i*24+axis*2,v)
	return true


func stage(arena, t: int) -> void:
	var step := t+Flight.lead(arena.field)
	if not flight:
		flight = Flight.new()
		var dark: bool = arena.field==Stage.DARKNESS
		flight.prepare(arena.rigs[0],arena.field,arena._arrived(0) if dark else 0,arena.arrival() if dark else -1)
	if t<0 or (arena.field==Stage.DARKNESS and t<HALT):
		arena._camera(flight.rows,24*step)
	else:
		arena._camera(camera,24*t)
	# Forest, wasteland, mountain and meadow stand still with the camera.
	var cell := params[approach*24+(t if t>=0 else posmod(t,12))]
	var still: bool = t>=91 and t<208 and arena.field not in [Stage.SEA,Stage.DARKNESS]
	if still and cache.has(cell) and not FMDuelRaster.lost(cache[cell]):
		arena.bring(cache[cell])
		return
	arena.torch = cell
	var since := step-Flight.LEAD
	if since<12:
		# The light comes up, and with it the glow around the coliseum.
		var light := maxi(0,72+since)
		var green := (21*light+5)>>5
		var tint := [light*3/2+0x10100*light,light+0x10100*green,light/2+0x10100*(green/2),0] if light else []
		arena.stage_mesh.draw(arena,32*(24-2*since),tint,0,flight.clock(step))
	else:
		arena.stage_mesh.draw(arena,0,Stage.TINT,0,flight.clock(step))
	arena.torch = 0
	if still:
		cache[cell] = arena.keep()


func _xz(at: int) -> Vector3:
	return Vector3(params.decode_s16(offset+at),0,params.decode_s16(offset+at+2))


func _vec(at: int) -> Vector3:
	return Vector3(seeds.decode_s16(at),seeds.decode_s16(at+2),seeds.decode_s16(at+4))


func _origin(v: Vector3) -> Vector3:
	return arena_view.origin+(arena_view.basis*v).floor()


func _point(arena, v: Vector3) -> Vector3i:
	var z := int(v.z)
	var scale: int = arena._perspective(z)
	return Vector3i(160+((int(v.x)*scale)>>16),120+((int(v.y)*scale)>>16),z)


# In additive mode the order within each side of the monster doesn't
# affect the output. Cull overflow and fully offscreen planes first.
func _quad(arena, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i,
		u: int, v: int, du: int, dv: int, tint: int, flame := false) -> void:
	if mini(mini(a.z,b.z),mini(c.z,d.z))<=150:
		return
	var x0 := mini(mini(a.x,b.x),mini(c.x,d.x))
	var x1 := maxi(maxi(a.x,b.x),maxi(c.x,d.x))
	if x1<=0 or x0>=320 or x0< -1024 or x1>1023:
		return
	var y0 := mini(mini(a.y,b.y),mini(c.y,d.y))
	var y1 := maxi(maxi(a.y,b.y),maxi(c.y,d.y))
	if y1<=0 or y0>=240 or y0< -1024 or y1>1023:
		return
	var colored := tint>255
	if tint==0:
		return
	var plane := [0x6da00 if flame else 0x6d800,
		a.x,a.y,u,v,tint, b.x,b.y,u+du,v,tint,
		c.x,c.y,u,v+dv,tint, d.x,d.y,u+du,v+dv,tint]
	if arena._summon_sort:
		var depth := (a.z+b.z+c.z+d.z)>>4
		arena._ordered.append([(depth<<20)+arena._ordered.size()-65536,0,plane,colored,flame])
	else:
		arena.colored = colored
		arena._polygon(plane)


func _sheet(arena, flame: bool) -> void:
	arena.surface = arena.su
	arena.additive = true
	arena.surface_base = 0x76000 if flame else 0x6e000
	arena.surface_8bit = not flame


func reveal_tick(t: int) -> int:
	return int(params[offset+536+6*count+t-79])-merge-96


func opacity(t: int) -> int:
	var strength := int(params[offset+536+8*count+t-79])
	return strength if strength<128 else -1


func flush(arena) -> void:
	arena._ordered.sort_custom(func(a,b):return a[0]>b[0])
	for item in arena._ordered:
		if item[1]==4:
			arena._clear_plane()
			arena.surface = arena.rigs[item[3]].data
			arena.surface_base = item[4]
			arena.surface_8bit = item[5]
			arena._lit_face(item[2],item[6],item[7],item[8])
		else:
			_sheet(arena,item[4])
			arena.colored = item[3]
			arena._polygon(item[2])
	arena._clear_plane()
	arena._ordered.clear()


func _grid(arena, shift_by: Vector3, unit: int, tint: int) -> void:
	var base := _origin(center)
	var points: Array[Vector3i] = []
	for z in range(-4,5):
		for x in range(-4,5):
			var v := shift_by+Vector3(x*unit,0,z*unit)
			points.append(_point(arena,base+(angle*v).floor()))
	for z in range(-4,4):
		var j := z if z>=0 else -z-1
		var dz := -9 if z>=0 else 9
		for x in range(-4,4):
			var i := x if x>=0 else -x-1
			var dx := -1 if x>=0 else 1
			var p := (4+z+int(z>=0))*9+4+x+int(x>=0)
			_quad(arena,points[p],points[p+dx],points[p+dz],points[p+dz+dx],
					(3-i)*16,(3-j)*16,15,15,tint)


func _billboard(arena, base: Vector3, uv: int, tint: int) -> void:
	_quad(arena,_point(arena,base+Vector3(-32,-32,0)),_point(arena,base+Vector3(32,-32,0)),
		_point(arena,base+Vector3(-32,32,0)),_point(arena,base+Vector3(32,32,0)),
		32*(uv&1),64+32*((uv>>1)&1),31,31,tint)


static func _rgb(r: int, g: int, b: int) -> int:
	# A high bit distinguishes pure red from a scalar brightness.
	return 0x1000000+maxi(0,r)+256*maxi(0,g)+65536*maxi(0,b)


static func _shade(channel: int, high: int, low: int) -> int:
	return _rgb(high if channel==0 else low,high if channel==1 else low,high if channel==2 else low)


func _sparks(arena, age: int, final: bool) -> void:
	var base := _origin(center+Vector3(0,-544 if final else 0,0))
	var fade := 15*age
	if final:
		for sx in [-128,128]:
			for sy in [-128,128]:
				var a := _point(arena,base+Vector3(sx,sy,0))
				var b := _point(arena,base+Vector3(0,sy,0))
				var c := _point(arena,base+Vector3(sx,0,0))
				var d := _point(arena,base)
				for pass_id in 2:
					var tint := _rgb(maxi(128-fade,0)>>pass_id,maxi(64-fade,0)>>pass_id,maxi(121-fade,0)>>pass_id)
					_quad(arena,a,b,c,d,64,pass_id*64,63,63,tint)
		var tint := _rgb(maxi(128-fade,0)/4,maxi(64-fade,0)/4,maxi(121-fade,0)/4)
		for j in 32:
			var tip := base+_vec(736+6*j)
			_quad(arena,_point(arena,base+Vector3(-4,0,0)),_point(arena,base+Vector3(4,0,0)),
				_point(arena,tip+Vector3(-2,0,0)),_point(arena,tip+Vector3(2,0,0)),
				0,128,31,127,tint)
	for j in 64:
		if final:
			var pos := _vec(928+6*j)*age
			pos.y += age*(age-1)
			_billboard(arena,base+pos,seeds[96+j]+age,_rgb(128-fade,64-fade,121-fade))
		else:
			var pos := _xz(152+4*j)+_vec(160+6*j)*age
			if age==0:
				var right := base+(spin*(pos+32*Vector3.RIGHT)).floor()
				var left := base+(spin*(pos+32*Vector3.LEFT)).floor()
				var uv := int(seeds[j])
				_quad(arena,_point(arena,left-32*Vector3.UP),_point(arena,right-32*Vector3.UP),
					_point(arena,left+32*Vector3.UP),_point(arena,right+32*Vector3.UP),
					32*(uv&1),64+32*((uv>>1)&1),31,31,_shade(j%3,128,32))
				continue
			_billboard(arena,base+pos,seeds[j]+age,_shade(j%3,128-fade,32-fade))


func _flames(arena, age: int) -> void:
	_sheet(arena,true)
	var lift := clampi(age-96,0,31)
	var burst := maxi(age-127,0)
	for j in mini(32,age/3+1):
		var local := age-3*j
		var tint := mini(128,1+31*local)-8*burst
		var v := center+_xz(24+j*4)+_xz(408+j*4)*lift+_vec(544+j*6)*burst
		v.y += -16*lift+burst*(burst-1)
		var pos := _origin(v)
		_quad(arena,_point(arena,pos+Vector3(-64,-256,0)),_point(arena,pos+Vector3(64,-256,0)),
			_point(arena,pos+Vector3(-64,0,0)),_point(arena,pos+Vector3(64,0,0)),
			32*((seeds[64+j]+local)&7),0,31,63,tint,true)


func draw(arena, t: int) -> void:
	var i := t-79
	var p := offset+536
	var clock := p+6*count
	var tick := int(params[clock+i])
	var age := tick-merge
	var unit := params.decode_u16(p+2*(2*count+i))/4
	center = Vector3(params.decode_s16(p+2*i),0,params.decode_s16(p+2*(count+i)))
	arena_view = arena.camera_space
	angle = arena_view.basis
	_sheet(arena,false)
	if age<=0:
		var rotation := (tick*160%4096)*TAU/4096
		var c := roundi(cos(rotation)*4096)/4096.0
		var s := roundi(sin(rotation)*4096)/4096.0
		spin = Basis(Vector3(c,0,-s),Vector3.UP,Vector3(s,0,c))
		angle *= spin
		for axis in 3:
			angle[axis] = (angle[axis]*4096).floor()/4096
		var locked := false
		for j in 3:
			var v := _xz(4*j)+_xz(12+4*j)*tick
			_grid(arena,v,unit,_shade(j,128 if locked else mini(127,31+8*tick),mini(32,8+8*tick)))
			if maxf(absf(v.x),absf(v.z))<=32:
				locked = true
	if age>=0:
		_grid(arena,Vector3.ZERO,unit,params[clock+count+i])

		if age<9:
			_sparks(arena,age,false)
		if age>=127 and age<136:
			_sparks(arena,age-127,true)
		_flames(arena,age)
	arena._clear_plane()
