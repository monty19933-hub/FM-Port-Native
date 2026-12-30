extends RefCounted

## One monster in the battle: its clip and clock, and the box in which
## the camera sees it. Times are sixteenths of a tick.
const IDLE := 1
const SUMMON := 2
const STRIKE := 3
const HIT := 5
const DEFEAT := 6
const CHEER := 7
const GUARD := 8
const STEP := 16
const RECORD := 0x89900
var rig: FMMonsterRig
var slot := 0
var loaded := false
var clip := IDLE
var next := 0
var pending := false
var latched := IDLE
var time := 0
var stopped := false
# The pose that the first key of this clip gives way to.
var entry_clip := IDLE
var entry_time := -STEP
var _shown := Vector2i(IDLE,0)
var _captured := Vector2i(IDLE,-STEP)
# Effect of the current attack: 2 at rest, 8 from the launch.
var state := 2
var clock := 0
var events: Array = []
var moves: Array = []
# Passes in which an effect stops this clip, or puts out the opponent.
var hold: Array = []
var bind: Array = []
var dim: Array = []
var held := false
# The time to which a repeated strike returns, and the passes.
var rewinds: Array = []
var fade := 0
var level := 128
var center := Vector3i.ZERO
var size := Vector3i.ZERO
var span := 0
var offset := Vector3i.ZERO
var fixed := Vector3i.ZERO
var preset := 0
var speed := 0
# The two joints that place the model carry no size of their own.
var anchors := Vector2i.ZERO


func setup(model: FMMonsterRig, index: int) -> void:
	rig = model
	slot = index
	var data := rig.data
	offset = Vector3i(data.decode_s8(RECORD+4),data.decode_s8(RECORD+5),data.decode_s8(RECORD+6))*16
	if slot==1:
		offset.x = -offset.x
		offset.z = -offset.z
	fixed = Vector3i(data[RECORD+7],data[RECORD+8],data[RECORD+9])*16
	preset = data[RECORD+10]
	speed = data.decode_u16(RECORD+12)
	_find_anchors()


# First joint below a parent that has joints of its own.
func _limb(parent: int) -> int:
	for joint in rig.node_count:
		if rig.parents[joint]==parent and rig.parents.has(joint):
			return joint
	return -1


func _find_anchors() -> void:
	var root := rig.parents.find(-1)
	var body := _limb(root)
	if body<0:
		body = root
	anchors = Vector2i(root,body)
	var joint := body
	while true:
		var bare := true
		for bone in rig.casters:
			if rig.parents[bone]==joint:
				bare = false
				break
		var deeper := _limb(joint) if bare else -1
		if deeper<0:
			break
		joint = deeper
	var above := rig.parents[joint]
	if above>=0 and above!=root:
		anchors.y = above


func length(which := -1) -> int:
	return rig.lengths[(clip if which<0 else which)-1]*16


func box() -> int:
	var result := 50
	for axis in 3:
		result = maxi(result,fixed[axis] if fixed[axis] else size[axis])
	return result


# The size on each axis, at least what the card itself asks for.
func bulk() -> Vector3i:
	return size.max(fixed)


func start(which: int) -> void:
	if next:
		latched = IDLE
	if which!=STRIKE:
		state = 2
	next = which
	pending = true
	# Its pose is now taken for the next clip, and it no longer gives way
	# to an earlier one itself.
	entry_time = -STEP


# Struck again: the reaction starts over, from the pose of the first blow.
func flinch() -> void:
	_switch(IDLE,Vector2i(IDLE,-STEP))
	stopped = false


# The middle of the joints and how far apart they are, for a pose. A clip
# that repeats takes them from here.
var _known := {}


func _outline() -> Array:
	_shown = Vector2i(clip,time)
	var key := Vector4i(clip,time,entry_clip if entry_time>=0 or clip!=IDLE else 0,entry_time if entry_time>=0 or clip!=IDLE else -1)
	if _known.has(key):
		return _known[key]
	rig.sample(clip-1,time/16.0,entry_time/16.0,entry_clip-1,slot==1,{},-1,Transform3D.IDENTITY,true)
	var sum := Vector3i.ZERO
	var lo := Vector3i(32767,32767,32767)
	var hi := Vector3i(-32768,-32768,-32768)
	for bone in rig.casters:
		var at := Vector3i(rig.bones[bone].origin)
		sum += at
		if bone==anchors.x or bone==anchors.y:
			continue
		lo = lo.min(at)
		hi = hi.max(at)
	if rig.casters.is_empty():
		sum = Vector3i(rig.bones[anchors.y].origin)
	else:
		sum /= rig.casters.size()
	_known[key] = [sum,hi-lo]
	return _known[key]


# Where the original looks at this model, and how large it is.
func measure() -> void:
	var outline := _outline()
	center = outline[0]
	center += offset
	var extent: Vector3i = outline[1]
	span = maxi(span,maxi(extent.x,extent.z))
	extent += Vector3i(50,50,50)
	for axis in 3:
		size[axis] = extent[axis] if size[axis]==0 else size[axis]+clampi(extent[axis]-size[axis],-20,20)


func _switch(which: int, entry: Vector2i) -> void:
	entry_clip = entry.x
	entry_time = entry.y
	clip = which
	time = 0
	span = 0


func update() -> void:
	if not loaded or level==0:
		return
	measure()
	if pending:
		pending = false
		_captured = _shown
	elif next:
		if next!=clip:
			_switch(next,_captured)
		elif not stopped:
			latched = 0
	if fade==254:
		fade = 0
		stopped = true
	elif fade>0 and fade<255:
		fade -= 1
		if fade==0:
			fade = 254


func advance() -> void:
	if not loaded:
		return
	var end := length()
	var step := STEP
	if clip==DEFEAT and not stopped and time>=end-step:
		stopped = true
	if stopped or held:
		return
	if time>=end:
		time = 0
		entry_time = -STEP
	time = mini(time+step,end)
	if pending or time<end or latched==IDLE:
		return
	_switch(IDLE,Vector2i(IDLE,-STEP))
	latched = IDLE
	next = 0
