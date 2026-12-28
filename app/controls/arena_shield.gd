extends RefCounted

## What surrounds a defender that holds its ground: a turning crystal
## with a colour at each point, or a disc of light around spellcasters.
## Everything is computed from the size of the monster and the number of
## steps, so that any picture can be drawn on its own.
const Maths := preload("res://controls/battle_math.gd")
const CASTERS := [
	2,16,17,18,19,20,21,34,35,42,44,104,106,114,115,128,129,142,143,144,145,174,179,183,184,190,213,216,220,253,
	259,268,284,363,372,387,428,433,486,493,495,525,530,532,551,574,578,612,619,622,628,631,707,708,720,722,
]
# Steps that it takes to go out, once it is told to.
const STAYS := 99
const CRYSTAL := 46
const DISC := 10
const TINTS := [Vector3i(160,160,160),Vector3i(160,0,0),Vector3i(0,160,0),Vector3i(0,0,160),Vector3i(160,160,0),Vector3i(0,160,160)]
const HEART := Vector3i(153,255,238)
const RIM := Vector3i(32,32,32)
var disc := false
var radius := 300
var corners: Array[Vector3i] = []
var tints: Array[Vector3i] = []
var points: Array[Vector3i] = []


func prepare(caster: bool, size: Vector3i) -> void:
	disc = caster
	corners.clear()
	tints.clear()
	points.clear()
	var extent := maxi(size.x,maxi(size.y,size.z))
	if disc:
		radius = clampi(extent*5/4,300,700)
		points.append(Vector3i(radius/3,radius/3,0))
		for i in 33:
			var a := Maths.sine(i*128)*radius
			var b := Maths.cosine(i*128)*radius
			points.append(Vector3i(a/4096,b/4096,b/32768))
		return
	radius = clampi(extent/2,300,700)
	points.assign([Vector3i(0,-radius,0),Vector3i(0,0,-radius),Vector3i(-radius,0,0),
			Vector3i(0,0,radius),Vector3i(radius,0,0),Vector3i(0,radius,0)])
	for i in 8:
		var f := _face(i)
		_split(points[f.x],points[f.y],points[f.z],TINTS[f.x],TINTS[f.y],TINTS[f.z],2)


static func _face(i: int) -> Vector3i:
	var from := i%4+1
	var to := from%4+1
	return Vector3i(0,from,to) if i<4 else Vector3i(5,to,from)


func _split(a: Vector3i, b: Vector3i, c: Vector3i, p: Vector3i, q: Vector3i, r: Vector3i, depth: int) -> void:
	if depth==0:
		corners.append_array([a,b,c])
		tints.append_array([p,q,r])
		return
	var ab := (a+b)/2
	var bc := (b+c)/2
	var ca := (c+a)/2
	var pq := (p+q)/2
	var qr := (q+r)/2
	var rp := (r+p)/2
	_split(a,ab,ca,p,pq,rp,depth-1)
	_split(b,bc,ab,q,qr,pq,depth-1)
	_split(c,ca,bc,r,rp,qr,depth-1)
	_split(bc,ca,ab,qr,rp,pq,depth-1)


static func _place(arena, p: Vector3i) -> Vector3i:
	var scale: int = arena._perspective(p.z)
	return Vector3i(clampi(160+((p.x*scale)>>16),-1024,1023),clampi(120+((p.y*scale)>>16),-1024,1023),p.z)


static func _dimmed(tint: Vector3i, level: int, whole: int) -> Vector3i:
	return tint*level/whole


static func _pack(tint: Vector3i) -> int:
	return tint.x|(tint.y<<8)|(tint.z<<16)


# How many steps the shield has been up, and how many it has left.
func enqueue(arena, center: Vector3i, step: int, left: int) -> bool:
	if step<=0 or left==0:
		return false
	var first: int = arena._ordered.size()
	var origin := Vector3i((arena.camera_space*Vector3(center)).floor())
	if disc:
		_enqueue_disc(arena,origin,step,left)
	else:
		_enqueue_crystal(arena,origin,step,left)
	return arena._ordered.size()>first


func _enqueue_crystal(arena, origin: Vector3i, step: int, left: int) -> void:
	var angle := step*64
	var c := Maths.cosine(angle)
	var s := Maths.sine(angle)
	var view: Basis = arena.camera_space.basis
	# The camera times the turn, in 4096ths like everything else here.
	var x := Vector3i((view.x*4096).round())
	var y := Vector3i((view.y*4096).round())
	var z := Vector3i((view.z*4096).round())
	var turned: Array[Vector3i] = [Vector3i.ZERO,y,Vector3i.ZERO]
	for axis in 3:
		turned[0][axis] = (x[axis]*c-z[axis]*s)>>12
		turned[2][axis] = (x[axis]*s+z[axis]*c)>>12
	var shown: Array[Vector3i] = []
	for p in corners:
		shown.append(_seen(arena,turned,origin,p))
	var whole := 10
	var level := mini(step*2,10)
	var going := left<CRYSTAL
	if going:
		whole = 90
		level = (left-1)*2
	for i in range(0,corners.size(),3):
		var depth := _facing(shown[i],shown[i+1],shown[i+2])
		if depth<0:
			continue
		var p := _dimmed(tints[i],level,whole)
		var q := _dimmed(tints[i+1],level,whole)
		var r := _dimmed(tints[i+2],level,whole)
		if not going and level<whole:
			# While it comes up the third corner has the second one's colour.
			r = q
		_queue(arena,depth,shown[i],shown[i+1],shown[i+2],_pack(p),_pack(q),_pack(r))
	var edge := 32*level/whole
	if edge<8:
		return
	var ends: Array[Vector3i] = []
	for p in points:
		ends.append(_seen(arena,turned,origin,p))
	for i in 8:
		var f := _face(i)
		var depth := _facing(ends[f.x],ends[f.y],ends[f.z])
		if depth<0:
			continue
		for pair in [[f.x,f.y],[f.z,f.y],[f.z,f.x]]:
			arena._ordered.append([((depth+366)<<20)+0x20000+arena._ordered.size(),8,ends[pair[0]],ends[pair[1]],edge])


func _enqueue_disc(arena, origin: Vector3i, step: int, left: int) -> void:
	# It swells in five steps, and beats once in four.
	var size: int = mini(step*2,10)*4096/10+[256,0,-256,0][(step-1)&3]
	var level := mini(step*2,10)
	var going := mini(left,DISC)*2
	var heart := _pack(_dimmed(_dimmed(HEART,going,20),level,10))
	var rim := _pack(_dimmed(_dimmed(RIM,going,20),level,10))
	var shown: Array[Vector3i] = []
	for p in points:
		shown.append(_place(arena,Vector3i((p.x*size)>>12,(p.y*size)>>12,(p.z*size)>>12)+origin))
	for i in 32:
		var a := shown[0]
		var b := shown[i+1]
		var c := shown[i+2]
		if mini(a.z,mini(b.z,c.z))<=150:
			continue
		_queue(arena,(((a.z+b.z+c.z)*341)>>12)/2,a,b,c,heart,rim,rim)


static func _seen(arena, turned: Array[Vector3i], origin: Vector3i, p: Vector3i) -> Vector3i:
	var at := origin
	for axis in 3:
		at[axis] += (turned[0][axis]*p.x+turned[1][axis]*p.y+turned[2][axis]*p.z)>>12
	return _place(arena,at)


# Only the near side is drawn. Its average depth, or -1.
static func _facing(a: Vector3i, b: Vector3i, c: Vector3i) -> int:
	if (b.x-a.x)*(c.y-a.y)-(c.x-a.x)*(b.y-a.y)<=0 or mini(a.z,mini(b.z,c.z))<=150:
		return -1
	return ((a.z+b.z+c.z)*341)>>12


static func _queue(arena, depth: int, a: Vector3i, b: Vector3i, c: Vector3i, p: int, q: int, r: int) -> void:
	if (p|q|r)==0 or maxi(a.x,maxi(b.x,c.x))<0 or mini(a.x,mini(b.x,c.x))>=320 or maxi(a.y,maxi(b.y,c.y))<0 or mini(a.y,mini(b.y,c.y))>=240:
		return
	arena._ordered.append([((depth+366)<<20)+0x20000+arena._ordered.size(),8,[0,a.x,a.y,0,0,p,b.x,b.y,0,0,q,c.x,c.y,0,0,r]])


static func paint(arena, item: Array) -> void:
	if item.size()==5:
		_edge(arena,item[2],item[3],item[4])
		return
	arena.colored = true
	arena.additive = true
	arena._triangle(item[2],1,6,11,-1,128,-1,-5)
	arena._clear_plane()


# A thin line of light, the same all along.
static func _edge(arena, from: Vector3i, to: Vector3i, level: int) -> void:
	var a := Vector2i(from.x,from.y)
	var b := Vector2i(to.x,to.y)
	var delta := b-a
	var count := maxi(absi(delta.x),absi(delta.y))
	var pixels: PackedInt32Array = arena.pixels
	if arena.hd:
		var tint := Color8(level,level,level)
		arena.hd.line(a,b,tint,tint)
	var add := level>>3
	for j in count+1:
		var p := a+Vector2i((Vector2(delta)*(float(j)/maxi(1,count))).round())
		if p.x<0 or p.y<0 or p.x>=320 or p.y>=240:
			continue
		var i := 320*p.y+p.x
		var old := pixels[i]
		pixels[i] = mini(31,(old&31)+add)|mini(992,(old&992)+(add<<5))|mini(31744,(old&31744)+(add<<10))
