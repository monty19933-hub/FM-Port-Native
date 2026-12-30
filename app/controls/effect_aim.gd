extends RefCounted

## The packets of an attack effect were kept as they lay on the screen of
## the battle that they were measured in. In another battle the camera
## stands elsewhere, and an opponent's middle is higher or lower. Take
## each corner back into the arena at its own depth, move it as far as the
## monster beside it has moved, and look at it through the new camera.
const LENS := 300.0
const NEAR := 151.0
const ATTACKER_Z := 505.0
const REACH := 1011.0
## Closer than half its lens the original enlarges nothing any further, and
## draws up to the very glass. A polygon wider or higher than this is lost.
const LARGEST := 2.0
const HALF := LENS/LARGEST
const CLOSE := 8.0
const BEHIND := 4000
const WIDEST := Vector2i(1023,511)
## Whether the pieces always turn to the camera, as smoke and light do.
var facing := false
var _back: Transform3D
var _view: Transform3D
var _moved: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]


# The camera of the recording and the present one; how far the middle of
# the attacker and of the defender is from where it was in the recording.
# False if nothing has to move.
func prepare(from: Transform3D, to: Transform3D, attacker: Vector3, defender: Vector3) -> bool:
	_back = from.affine_inverse()
	_view = to
	_moved = [attacker,defender]
	return attacker!=Vector3.ZERO or defender!=Vector3.ZERO or not from.is_equal_approx(to)


func _seen(x: float, y: float, depth: int) -> Vector3:
	var z := maxf(NEAR,4.0*depth)
	var world := _back*Vector3((x-160)*z/LENS,(y-120)*z/LENS,z)
	world += _moved[0].lerp(_moved[1],clampf((ATTACKER_Z-world.z)/REACH,0,1))
	return _view*world


# The corners of one packet on the new screen, two numbers each, and its
# depth last. Nothing for one that would come too close. A piece that is
# `facing` is carried by its middle and keeps its shape towards the camera.
func corners(points: PackedInt32Array, depth: int, facing := false) -> PackedInt32Array:
	var result := PackedInt32Array()
	if facing:
		var middle := Vector2.ZERO
		var count := points.size()/2
		for i in range(0,points.size(),2):
			middle += Vector2(points[i],points[i+1])/count
		var p := _seen(middle.x,middle.y,depth)
		if p.z<NEAR:
			return PackedInt32Array()
		var size := maxf(NEAR,4.0*depth)/p.z
		var there := Vector2(160+p.x*LENS/p.z,120+p.y*LENS/p.z)
		for i in range(0,points.size(),2):
			var q := there+(Vector2(points[i],points[i+1])-middle)*size
			result.append(clampi(roundi(q.x),-1024,1023))
			result.append(clampi(roundi(q.y),-1024,1023))
		result.append(int(p.z/4))
		return result
	var far := 0.0
	for i in range(0,points.size(),2):
		var p := _seen(points[i],points[i+1],depth)
		if p.z<NEAR:
			return PackedInt32Array()
		far += p.z
		result.append(clampi(roundi(160+p.x*LENS/p.z),-1024,1023))
		result.append(clampi(roundi(120+p.y*LENS/p.z),-1024,1023))
	result.append(int(far/(2*points.size())))
	return result


# The same for a packet whose corners are known in the space before the
# recorded camera. `pull` moves it, or each corner, in the arena. `hub` is
# what it turns around if that is not its own middle. With a `limit` it is
# left out if any corner is closer, or further away than the original can
# draw.
func place(spots: PackedVector3Array, depth: int, facing := false, pull := PackedVector3Array(), hub := Vector3.INF, limit := 0.0) -> PackedInt32Array:
	var before := 0.0
	var after := 0.0
	var seen := PackedVector3Array()
	if facing:
		var middle := hub
		if hub==Vector3.INF:
			middle = Vector3.ZERO
			for spot in spots:
				middle += spot/spots.size()
		var there := _view*(_back*middle+(pull[0] if pull else Vector3.ZERO))
		if there.z<limit-0.5:
			return PackedInt32Array()
		for spot in spots:
			seen.append(Vector3(there.x+spot.x-middle.x,there.y+spot.y-middle.y,there.z))
		before = middle.z
		after = there.z
	else:
		for i in spots.size():
			var there := _view*(_back*spots[i]+(pull[i] if pull else Vector3.ZERO))
			if there.z<limit-0.5:
				return PackedInt32Array()
			seen.append(there)
			before += spots[i].z/spots.size()
			after += there.z/spots.size()
	var result := PackedInt32Array()
	if after<CLOSE:
		return result
	var low := Vector2i(1024,1024)
	var high := Vector2i(-1024,-1024)
	for p in seen:
		var large := minf(LARGEST,LENS/maxf(p.z,1))
		if limit>0 and (absf(160.5+p.x*large)>1024 or absf(120.5+p.y*large)>1024):
			return PackedInt32Array()
		var x := clampi(roundi(160+p.x*large),-1024,1023)
		var y := clampi(roundi(120+p.y*large),-1024,1023)
		low = Vector2i(mini(low.x,x),mini(low.y,y))
		high = Vector2i(maxi(high.x,x),maxi(high.y,y))
		result.append(x)
		result.append(y)
	if high.x-low.x>WIDEST.x or high.y-low.y>WIDEST.y:
		return PackedInt32Array()
	# What is behind all else stays there. Many a glow is listed nearer than it
	# is, by a part of its distance.
	if depth>=BEHIND:
		result.append(depth)
	elif facing and before>CLOSE:
		result.append(maxi(1,roundi(depth*after/before)))
	else:
		result.append(maxi(1,depth+int((after-before)/4)))
	return result


## How much further the middle of the opponent was here than in the recording,
## some steps ago.
var drifts := PackedVector3Array()
## How much wider, higher and deeper it is.
var room := Vector3.ZERO
## Where the reader of the places is. Several lanes draw a battle at once and
## share those, so each keeps its position here.
var at := 0
var wide_at := 0
var wide_end := 0


func drift(ago: int) -> Vector3:
	return drifts[mini(ago,drifts.size()-1)] if drifts else Vector3.ZERO


# How near a spot is to the opponent, from 0 at the other monster to 1.
func nearness(spot: Vector3, reply: bool) -> float:
	var there := clampf((ATTACKER_Z-(_back*spot).z)/REACH,0,1)
	return 1-there if reply else there
