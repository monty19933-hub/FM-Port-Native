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
## Whether the pieces always turn to the camera, as smoke and light do.
var facing := false
var _back: Transform3D
var _view: Transform3D
var _moved: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]


# The camera of the recording and the present one; how far the middle of
# the attacker and of the defender is from where it was in the recording.
# False if nothing has to move.
func prepare(from: Transform3D, to: Transform3D, attacker: Vector3, defender: Vector3) -> bool:
	if from.is_equal_approx(to) and attacker==Vector3.ZERO and defender==Vector3.ZERO:
		return false
	_back = from.affine_inverse()
	_view = to
	_moved = [attacker,defender]
	return true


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
