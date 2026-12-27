extends RefCounted

## Project the 16 face groups of the USA battle stage, using only the
## verified local SU archive. Unlike the card rigs, this mesh has one
## rigid transform and stores normals per corner, not per vertex.
const MODEL := 0x7e000
const TINT := [0x54547e,0x373754,0x1b1b2a,0]
var vertices := PackedVector3Array()
var faces := []
var horizon := PackedVector3Array()


static func _vector(data: PackedByteArray, p: int) -> Vector3:
	return Vector3(data.decode_s16(p),data.decode_s16(p+2),data.decode_s16(p+4))


func prepare(arena) -> void:
	if not vertices.is_empty():
		return
	var data: PackedByteArray = arena.su
	var points := MODEL+4*(data.decode_u32(MODEL+0x7c)&0xffff)
	var normals := MODEL+4*(data.decode_u32(MODEL+0x80)&0xffff)
	var polygons := MODEL+4*(data.decode_u32(MODEL+0x78)&0xffff)
	for i in (normals-points)/8:
		vertices.append(_vector(data,points+8*i))
	var basis := Basis(Vector3(-2000,2000,0),Vector3(-3333,-3333,4104),Vector3(-1333,1333,0))
	for group in data.decode_u32(MODEL+0x9c)&0xffff:
		var g := MODEL+0xa0+12*group
		var flags := data.decode_u32(g)
		if not flags&1:
			continue
		var count := data.decode_u16(g+6)&0x7fff
		var n := 4 if flags&16 else 3
		var stride := 4*(n+int((n+1)/2)+int(bool(flags&4)))
		var p := polygons+4*data.decode_u32(g+8)
		for face in count:
			var mask := 0
			if flags&512:
				mask = data.decode_u32(p)&0xfffff
				p += 4
			var vs := PackedInt32Array()
			var parts := [data.decode_u16(p+2)]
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
				vs.append(data.decode_u16(v))
				var light: int = arena._intensity(basis,_vector(data,normals+8*data.decode_u16(normal))/4096.0)
				parts.append_array([0,0,data[p+4*i],data[p+4*i+1],light])
			faces.append([vs,data.decode_u16(p+6),mask,parts])
			p += stride
	# Four rings at world height 450. Truncate after multiplying the
	# Q12 sine and cosine, including on the negative half of the ring.
	for i in 16:
		var x := roundi(4096*cos(i*PI/8))
		var z := roundi(4096*sin(i*PI/8))
		for j in 4:
			var radius := 1000+600*j
			horizon.append(Vector3((x*radius)/4096,450,(z*radius)/4096))


func _project(arena, view: Transform3D, points: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in points.size():
		var p := (view*points[i]).floor()
		var scale: int = arena._perspective(int(p.z))
		result[i] = Vector3(clampi(160+((int(p.x)*scale)>>16),-1024,1023),
			clampi(120+((int(p.y)*scale)>>16),-1024,1023),p.z)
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


# The darkness lowers the ambient light before the sum is reduced to a
# displayed level, so `dim` counts 1/32 of a level.
func draw(arena, dim := 0, tint: Array = TINT) -> void:
	prepare(arena)
	arena.clear()
	arena.surface = arena.su
	var view: Transform3D = arena.camera_space
	if not tint.is_empty():
		_glow(arena,view,tint)
	view.origin += (view.basis.y*150).floor()
	var points := _project(arena,view,vertices)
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
	for index in range(queue.size()-1,-1,-1):
		var face: Array = faces[queue[index]&1023]
		var vs: PackedInt32Array = face[0]
		var t: Array = face[3].duplicate()
		for j in vs.size():
			var pos := points[vs[j]]
			t[j*5+1] = int(pos.x)
			t[j*5+2] = int(pos.y)
			t[j*5+5] = mini(255,maxi(0,t[j*5+5]-dim)>>5)
		arena._floor_plane(face[1],face[2],t)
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
# smoothing. The eight-triangle fan has signed per-card offsets.
func shadow(arena, rig: FMMonsterRig, opposite: bool, span: Vector2i, strength := 128) -> void:
	if rig.casters.is_empty() or strength<=0:
		return
	var center := Vector3i.ZERO
	for j in rig.casters:
		center += Vector3i(rig.bones[j].origin)
	center /= rig.casters.size()
	var sign_xz := -16 if opposite else 16
	center.x += sign_xz*rig.data.decode_s8(0x89904)
	center.y = 150
	center.z += sign_xz*rig.data.decode_s8(0x89906)
	var x := clampi(maxi(span.x,rig.data[0x89907]*16),300,800)/2
	var z := clampi(maxi(span.y,rig.data[0x89909]*16),300,800)/2
	var points := PackedVector3Array([Vector3(center)])
	for j in 8:
		var dx := roundi(cos(j*PI/4)*4096)*x/4096
		var dz := roundi(sin(j*PI/4)*4096)*z/4096
		points.append(Vector3(clampi(center.x+dx,-1200,1200),150,clampi(center.z+dz,-1200,1200)))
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
