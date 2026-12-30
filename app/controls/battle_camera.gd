extends RefCounted

## The battle camera: queued moves, and the slow circle around the
## monsters. All values are integers; divisions truncate toward zero.
const Maths := preload("res://controls/battle_math.gd")
const Fighter := preload("res://controls/battle_fighter.gd")
const ELAPSED := 2
const FOREVER := 16384
const ENDLESS := 65535
# Distance, bearing and pitch of the named camera places.
const PLACES := [
	[700,-512,-256],[700,512,-256],[700,1536,-256],[700,2560,-256],[700,0,0],
	[1200,-128,-85],[1200,128,-85],[1200,1920,-85],[1200,2176,-85],
	[1800,-256,-256],[1800,256,-256],[1800,1792,-256],
]
# What an end of the camera is tied to during a queued move.
enum {FREE,PATH,TRAIL,CLOSE,ORBIT,SHAKE}
const ON_MODEL := 128
const MIDDLE := 2


class Move:
	# Four numbers for each end of the camera: offset and tie.
	var ends := [Vector4i.ZERO,Vector4i.ZERO]
	var anchor := [Vector3i.ZERO,Vector3i.ZERO]
	var speed := 0
	var duration := 0
	var elapsed := 0
	var ready := false


var eye := Vector3i(0,-350,-1200)
var target := Vector3i(0,-350,0)
var distance := 0
var yaw := 0
var pitch := 0
var fighters: Array[Fighter] = []
var noise := 1
# Queued moves.
var moves: Array[Move] = []
var at := -1
var fresh := false
var chain := -1
var _from := [Vector3i.ZERO,Vector3i.ZERO,Vector3i.ZERO]
# The swing between the monsters, and the slow orbit after it.
var orbiting := false
var swinging := false
var limit := 0
var pace := 8
var elapsed := 0
var duration := 0
var points := [Vector3i.ZERO,Vector3i.ZERO]
# The monsters that the eye, the start and the end of a swing follow.
var ties := PackedInt32Array([-1,-1,-1])


func measure() -> void:
	var d := eye-target
	var flat := Maths.root(d.x*d.x+d.z*d.z)
	yaw = Maths.circle(Maths.bearing(d.z,d.x))
	pitch = Maths.circle(Maths.bearing(d.y,flat))
	distance = Maths.root(d.x*d.x+d.y*d.y+d.z*d.z)


# The view of this place as the original builds it: whole numbers of
# 1/4096, tilt before bearing, every product rounded down.
func view() -> PackedInt32Array:
	var d := target-eye
	var far := Maths.root(d.x*d.x+d.y*d.y+d.z*d.z)
	if far==0:
		return PackedInt32Array()
	var flat := Maths.root(d.x*d.x+d.z*d.z)
	var s := -((eye.y-target.y)*4096/far)
	var c := flat*4096/far
	var across := 0
	var ahead := 4096
	if flat>0:
		across = -(d.x*4096/flat)
		ahead = d.z*4096/flat
	var m := PackedInt32Array([ahead,0,across,(s*across)>>12,c,(-s*ahead)>>12,(-c*across)>>12,s,(c*ahead)>>12])
	for row in 3:
		m.append((-m[row*3]*eye.x-m[row*3+1]*eye.y-m[row*3+2]*eye.z)>>12)
	return m


func turn(by: int, tilt: int, away: int) -> void:
	if distance+away>=11:
		distance += away
	if by&4095:
		yaw = Maths.circle(yaw+by)
	if tilt&4095:
		pitch = Maths.circle(pitch+tilt)
	if by or tilt or away:
		eye = target+_polar(distance,yaw,pitch)


static func _polar(far: int, turned: int, tilted: int) -> Vector3i:
	var flat := far*Maths.cosine(tilted)/4096
	return Vector3i(flat*Maths.cosine(turned)/4096,far*Maths.sine(tilted)/4096,flat*Maths.sine(turned)/4096)


# Larger monsters are seen from further away. A negative distance is
# meant as it stands.
func reach(slot: int, base: int) -> int:
	if base<0:
		return -base
	if slot<0 or slot>1:
		return base
	var over := fighters[slot].box()-300
	if over>0:
		return base+over*(base/2)/750
	return base+over*base/750


static func _sided(slot: int, offset: Vector3i) -> Vector3i:
	return Vector3i(-offset.x,offset.y,-offset.z) if slot>0 else offset


func place(slot: int, index: int) -> void:
	cut(slot,slot,PLACES[index])


# Stand at once at a place given as for a move, seen from one side of the
# arena. The distance is kept as asked for, not measured again: so it is
# for the strikes that are repeated, while the other cuts are moves.
func cut(side: int, slot: int, spot: Array, shift := Vector3i.ZERO) -> void:
	target = fighters[slot].center+_sided(side,shift)
	distance = reach(slot,spot[0])
	yaw = (spot[1]+(5120 if side>0 else 7168))%4096
	pitch = (spot[2]+4096)%4096
	turn(4096,0,0)
	_mark()
	if at>=0:
		_pin(moves[at])
	_loosen()


func _mark() -> void:
	_from = [eye,target,Vector3i(distance,yaw,pitch)]


func _pin(move: Move) -> void:
	for i in 2:
		if move.ends[i].w in [TRAIL,CLOSE]:
			move.anchor[i] = fighters[move.ends[i].x].center


func cancel() -> void:
	_loosen()
	moves.clear()
	at = -1


func queue(first: bool, from: Vector4i, to: Vector4i, speed: int) -> void:
	if first:
		_loosen()
		moves.clear()
		at = 0
		_mark()
		fresh = true
	if moves.size()>=10:
		return
	var move := Move.new()
	move.ends = [from,to]
	move.speed = speed
	moves.append(move)


func _chained() -> bool:
	if chain<0:
		return true
	chain += 1
	return chain<=1


func glide(slot: int, index: int, speed: int) -> void:
	aim(slot,slot,PLACES[index],speed)


# Move to a place given by distance, bearing and pitch, seen from one
# side of the arena and turned to a monster, or with 2 to the middle.
func aim(side: int, slot: int, spot: Array, speed: int, shift := Vector3i.ZERO) -> void:
	var offset := _sided(side,shift)
	var goal := Vector4i(offset.x,offset.y,offset.z,ON_MODEL+slot)
	if slot==MIDDLE:
		goal = Vector4i(offset.x,offset.y-350,offset.z,PATH)
	queue(_chained(),Vector4i(reach(slot,spot[0]),
			_near((spot[1]+4096-(yaw-(1024 if side>0 else 3072)))%4096),
			_near((spot[2]+4096)%4096-pitch),ORBIT),goal,speed)


func shake(size: int, speed: int) -> void:
	queue(_chained(),Vector4i(size,0,0,SHAKE),Vector4i(size,0,0,SHAKE),speed)


static func _near(angle: int) -> int:
	if angle>2048:
		angle -= 4096
	return angle+4096 if angle<-2048 else angle


func follow(from: int, to: int) -> void:
	queue(_chained(),Vector4i.ZERO if from<0 else Vector4i(from,0,0,TRAIL),
		Vector4i.ZERO if to<0 else Vector4i(to,0,0,TRAIL),FOREVER)


func _begin() -> void:
	for move in moves:
		_plan(move)
	fresh = false
	chain = -1


func _plan(move: Move) -> void:
	var pace_of := maxi(1,absi(move.speed))
	_pin(move)
	move.elapsed = 0
	if moves[at].ready:
		return
	move.ready = true
	move.duration = FOREVER if pace_of>=FOREVER else pace_of*2
	if move.speed>=0:
		return
	for i in 2:
		var spec: Vector4i = move.ends[i]
		var needed := 0
		if spec.w>=ON_MODEL:
			var goal := fighters[spec.w-ON_MODEL]
			if goal.loaded:
				var d: Vector3i = goal.center+Vector3i(spec.x,spec.y,spec.z)-_from[i]
				needed = pace_of*2*Maths.root(d.x*d.x+d.y*d.y+d.z*d.z)/1000
		elif spec.w==ORBIT:
			needed = pace_of*2*(maxi(_from[2].x,spec.x)*6284/1000)*absi(spec.y)/4096000
		move.duration = maxi(move.duration,needed)


func step() -> void:
	if moves.is_empty() or at<0:
		return
	if fresh:
		_begin()
	var move := moves[at]
	if move.duration!=FOREVER:
		move.elapsed = mini(move.elapsed+ELAPSED,move.duration)
	var ends := [eye,target]
	var moved := 0
	var trailing := 0
	var e := move.elapsed
	var n := move.duration
	for i in 2:
		var spec: Vector4i = move.ends[i]
		var from: Vector3i = _from[i]
		match spec.w:
			FREE:
				continue
			ORBIT:
				pass
			TRAIL,CLOSE:
				trailing += 1
				var model := fighters[spec.x]
				if model.loaded:
					var d: Vector3i = model.center-move.anchor[i]
					if spec.w==TRAIL:
						var slack := spec.y if spec.y else 10
						for axis in 3:
							var v := d[axis]
							d[axis] = clampi(maxi(v-slack,0) if v>0 else mini(v+slack,0),-60,60)
						ends[i] += d
						move.anchor[i] += d
					else:
						var most := spec.y if spec.y else 2000
						ends[i] = from+d.clampi(-most,most)
			SHAKE:
				# With both ends shaken the eye keeps its place about the target.
				trailing += 1
				if e<n:
					ends[i] = Vector3i(_jolt(from.x,spec.x),ends[i].y,_jolt(from.z,spec.x))
				else:
					ends[i] = Vector3i(from.x,ends[i].y,from.z)
			PATH:
				for axis in 3:
					ends[i][axis] = _curve(from[axis],spec[axis],e,n)
			_:
				var model := fighters[spec.w-ON_MODEL]
				if model.loaded:
					var goal := model.center+Vector3i(spec.x,spec.y,spec.z)
					ends[i] = from*(n-e)/n+goal*e/n
		moved += 1
	for i in 2:
		var spec: Vector4i = move.ends[i]
		if spec.w!=ORBIT:
			continue
		var start: Vector3i = _from[2]
		var far: int = (start.x*(n-e)+spec.x*e)/n if spec.x else start.x
		ends[i] = ends[1-i]+_polar(far,spec.y*e/n+start.y,spec.z*e/n+start.z)
	eye = ends[0]
	target = ends[1]
	if moved==0 and n==FOREVER:
		moves.clear()
		at = -1
		return
	if e>=n:
		_mark()
		at += 1
		if at>=moves.size():
			if moves.size()>=2:
				at = 0
				moves[0].ready = false
			else:
				moves.clear()
				at = -1
		if at>=0:
			_plan(moves[at])
			if moves[at].speed==0:
				step()
	if trailing==2:
		turn(4096,0,0)
	else:
		measure()


# A cubic from one point to another that starts at twice the mean pace.
static func _curve(from: int, to: int, e: int, n: int) -> int:
	var d := to-from
	return (((d*e/n)-2*d)*e/n+2*d)*e/n+from


func _random() -> int:
	noise = (noise*0x41c64e6d+12345)&0xffffffff
	return (noise>>16)&0x7fff


func _jolt(value: int, size: int) -> int:
	var ahead := (_random()>>8)%size
	return value+ahead-((_random()>>8)%size)/2


# Turn to a monster while circling. A negative speed is a plain move;
# a positive one follows the blow from its striker.
func swing(to: int, speed: int) -> void:
	_still()
	orbiting = true
	points = [target,fighters[to].center]
	ties[1] = 1-to if speed>=0 else -1
	ties[2] = to
	swinging = true
	duration = mini(absi(speed)*2,ENDLESS)


func _still() -> void:
	swinging = false
	limit = 300
	pace = 8
	elapsed = 0


func _loosen() -> void:
	ties.fill(-1)
	_still()


func rest() -> void:
	orbiting = false
	_loosen()


func done() -> bool:
	return not swinging


func idle() -> bool:
	return moves.is_empty()


# Step around a monster that stands between the eye and its target.
func _clear(least: int, depth := 0) -> bool:
	var front := Vector3i(Maths.cosine(yaw+2048)*least/4096,0,Maths.sine(yaw+2048)*least/4096)
	var found := false
	var again := false
	var walls := []
	for model in fighters:
		var half := Vector4i(model.span,model.size.x,model.size.y,model.size.z)/2
		half = Vector4i(maxi(half.x,least),maxi(half.y,least),maxi(half.z,least),maxi(half.w,least))
		var d := eye+front-model.center
		walls.append([half,d,Maths.root(d.x*d.x+d.z*d.z) if model.loaded and model.level>0 else -1])
	for wall in walls:
		var half: Vector4i = wall[0]
		var d: Vector3i = wall[1]
		var far: int = wall[2]
		var radius := maxi(half.x,maxi(half.y,half.w))
		if half.z<absi(d.y) or far<0 or far>=radius:
			continue
		if found:
			again = true
			continue
		var k := ((radius-far)<<12)/radius
		var push := Vector3i(half.y*k/4096*(1 if d.x>0 else -1),0,half.w*k/4096*(1 if d.z>0 else -1))
		eye += push
		found = true
	if found:
		measure()
	if again and depth<2:
		_clear(least,depth+1)
	return found


func _level() -> void:
	if pitch<=2048:
		turn(0,-4,0)
		return
	var k := 0
	if target.y>=-199 and eye.y<target.y:
		k = -(((-200-target.y)<<12)/100) if target.y<-100 else 4096
	var goal := (3755*k+3968*(4096-k))/4096
	if goal+16<pitch:
		turn(0,maxi(goal+16-pitch,-1),0)
	elif pitch<3755:
		turn(0,3755-pitch,0)
	elif pitch<goal-16:
		turn(0,mini(goal-16-pitch,4),0)


func _settle() -> void:
	var near := 700
	var far := 1000
	if ties[2]>=0:
		near = reach(ties[2],700)
		if near>=1000:
			far = reach(ties[2],1000)
	if _clear(150):
		if pace<16:
			pace += 1
	elif pace>8:
		pace -= 1
	_level()
	if distance<150:
		turn(0,0,150-distance)
	elif distance<300:
		turn(0,0,mini(300-distance,10))
	elif distance<near:
		turn(0,0,mini(near-distance,5))
	if distance<=far and near<distance:
		turn(0,0,maxi(near-distance,-10))
	if far<distance:
		turn(0,0,maxi(far-distance,-20))
	_level()


func _ease(point: Vector3i, i: int, full: bool) -> Vector3i:
	if ties[i]>=0:
		var d := (fighters[ties[i]].center-point).clampi(-30,30)
		if not full:
			d.z = 0
		point += d
	return point


func drift() -> void:
	if moves.is_empty() and swinging:
		if duration<ENDLESS:
			elapsed = mini(elapsed+ELAPSED,duration)
		points[0] = _ease(points[0],1,false)
		points[1] = _ease(points[1],2,true)
		turn(pace*ELAPSED,0,0)
		target = points[0]+(points[1]-points[0])*elapsed/duration
		target.y = mini(target.y,-100)
		measure()
		_settle()
		if elapsed>=duration:
			_still()
		return
	if not orbiting:
		return
	if ties[0]>=0:
		eye = _ease(eye,0,true)
		eye.y = mini(eye.y,-100)
	if ties[2]>=0:
		target = _ease(target,2,true)
		target.y = mini(target.y,-100)
	if moves.is_empty() or not (moves[at].ends[0].w==ORBIT or moves[at].ends[1].w==ORBIT):
		turn(pace*ELAPSED,0,0)
		_settle()
	limit = maxi(limit-ELAPSED,0)
