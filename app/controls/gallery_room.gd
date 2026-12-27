extends FMMonsterArena

## The LIBRARY's room of light: a round floor of lines, a wall of tiles and
## the monster in the middle, while the camera walks around it. Camera,
## lights and sizes follow the original's own rules.
const GROWTH := 49
const PITCH := 196
## The floor, and how much further out the wall stands.
const RADIUS := 1024
const WALL := 128
const WHITE_LINE := 0xffffff
const Lines := preload("res://controls/gallery_lines.gd")
const LIGHTS := [32,128,32,96]
var target := Vector3i.ZERO
var home := 0
var distance := 820


func enter(cache: String, id: int) -> bool:
	if not prepare(cache,[id]):
		return false
	aim = Vector2i(208,96)
	lamps = PackedInt32Array(LIGHTS)
	var rig := rigs[0]
	rig.sample(FMMonsterRig.IDLE,0)
	target = middle(rig)
	home = target.y
	distance = 820
	# Large monsters move the camera back, small ones bring it closer.
	var size := maxi(50,_extent(rig))-300
	distance += size*(distance/2 if size>0 else distance)/750
	return true


static func middle(rig: FMMonsterRig) -> Vector3i:
	var sum := Vector3i.ZERO
	for j in rig.casters:
		sum += Vector3i(rig.bones[j].origin)
	return sum/maxi(1,rig.casters.size())


# The joints with some room around them. A few models bring their own size.
static func _extent(rig: FMMonsterRig) -> int:
	var lo := Vector3i(32767,32767,32767)
	var hi := -lo
	for j in rig.casters:
		var point := Vector3i(rig.bones[j].origin)
		lo = lo.min(point)
		hi = hi.max(point)
	var size := hi-lo+Vector3i(50,50,50)
	for i in 3:
		if rig.data[0x89907+i]:
			size[i] = rig.data[0x89907+i]*16
	return maxi(size.x,maxi(size.y,size.z))


## While a monster moves the camera follows its height, and returns after.
func follow(moving: bool) -> void:
	var to := middle(rigs[0]).y if moving else home
	var step := absi(to-home)/24+1 if moving else 8
	target.y += clampi(to-target.y,-step,step)


func _look(yaw: int) -> void:
	var a := yaw*TAU/4096
	var b := PITCH*TAU/4096
	var ahead := Vector3(sin(a)*cos(b),sin(b),-cos(a)*cos(b))
	var right := Vector3(-cos(a),0,-sin(a))
	var down := ahead.cross(right)
	var view := Basis(right,down,ahead).transposed()
	view = Basis((view.x*4096).round()/4096,(view.y*4096).round()/4096,(view.z*4096).round()/4096)
	camera_space = Transform3D(view,(Vector3(0,0,distance)-view*Vector3(target)).floor())


## One picture. `grown` counts the fields since the room opened.
func view(yaw: int, grown: int, clip: int, tick: int) -> void:
	var rig := rigs[0]
	clear()
	_look(yaw)
	var scale := mini(grown,GROWTH)
	_floor(scale)
	_wall(scale)
	rig.sample(clip,tick)
	var facing := Vector3(-camera_space.basis.x.z,camera_space.basis.y.z,-camera_space.basis.z.z)
	_draw_model(0,clip,tick,false,-2,_lit(rig.bones,facing))


# From above, from below and from the camera.
static func _lit(bones: Array[Transform3D], facing: Vector3) -> Array[Basis]:
	var out: Array[Basis] = []
	for bone in bones:
		var m := bone.basis
		var peak := 0
		for c in 3:
			var v := Vector3i((m[c]*4096.0).round())
			peak = maxi(peak,maxi(absi(v.x),maxi(absi(v.y),absi(v.z))))
		for c in 3:
			var v := Vector3i((m[c]*4096.0).round())*4096/maxi(1,peak)
			m[c] = Vector3(v.y,-v.y,int(facing.dot(Vector3(v))))
		out.append(m)
	return out


# Points beside or behind the camera stay at the edge of the console's range.
func _spot(point: Vector3) -> Vector2i:
	var p := (camera_space*point).floor()
	var zoom := _perspective(int(p.z))
	return Vector2i(clampi(aim.x+(int(p.x)*zoom>>16),-1024,1023),clampi(aim.y+(int(p.y)*zoom>>16),-1024,1023))


func _floor(scale: int) -> void:
	if not scale:
		return
	var r := float(RADIUS*scale/GROWTH)
	for k in range(1,16):
		# The outermost lines are the darkest.
		var ink := (32*mini(k,16-k)-1)*0x10101
		var a := cos(k*PI/16)*r
		var b := sin(k*PI/16)*r
		for way in 2:
			var ends := []
			for side in [-1.0,1.0]:
				var end := Vector3(a,0,b*side) if way==0 else Vector3(b*side,0,a)
				var middle_point := Vector3(a,0,0) if way==0 else Vector3(0,0,a)
				ends.append([end,end.lerp(middle_point,0.25),middle_point])
			for half in ends:
				var spots := []
				for p in half:
					spots.append(_spot(p+Vector3(target.x,0,target.z)))
				_trace(spots,ink,ink)


func _wall(scale: int) -> void:
	var r := float(RADIUS*scale/GROWTH+WALL)
	var height := mini(28,3+scale/2+int(scale>31))
	var ring := []
	for k in 32:
		ring.append(_spot(Vector3(target.x+cos(k*PI/16)*r,0,target.z+sin(k*PI/16)*r)))
	for k in 32:
		var at: Vector2i = ring[k]
		var last: Vector2i = ring[(k+1)%32]
		for row in 7:
			var y := at.y-height*row
			_trace([at-Vector2i(0,height*row),Vector2i(at.x,y-height),Vector2i(last.x,y-height)])


# Two lines that begin in the dark.
func _trace(spots: Array, bright := WHITE_LINE, end := 0) -> void:
	Lines.line(self,spots[0],spots[1],0,bright)
	Lines.line(self,spots[1],spots[2],bright,end)
