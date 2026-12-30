extends RefCounted

## The camera's flight around the empty arena while the light comes up, and
## on to the attacker: one full turn, then the approach. The dark arena is
## shown from below and takes thirteen steps longer. Everything after the
## first 83 steps was also recorded for each card, see arena_summon.gd.
const Fighter := preload("res://controls/battle_fighter.gd")
const View := preload("res://controls/battle_camera.gd")
const Stage := preload("res://controls/arena_stage.gd")
const CENTER := Vector3i(0,-350,0)
const TURN := 120
const APPROACH := 42
const TURN_DARK := 150
const APPROACH_DARK := 25
## Steps before the first recorded picture.
const LEAD := 83
const LEAD_DARK := 96
## Every part of the arena has already moved this much as it appears.
const MOVED := 3
var rows := PackedByteArray()
var sky := PackedInt32Array()
var steps := 0


static func lead(terrain: int) -> int:
	return LEAD_DARK if terrain==Stage.DARKNESS else LEAD


# `age` is that of the attacker's idle motion as its entrance begins, after
# `arrival` steps. Without it the camera goes where it would for any card.
func prepare(rig: FMMonsterRig, terrain: int, age := 0, arrival := -1) -> void:
	var dark := terrain==Stage.DARKNESS
	var turn := TURN_DARK if dark else TURN
	steps = turn+(APPROACH_DARK if dark else APPROACH)
	var camera := View.new()
	var fighter := Fighter.new()
	fighter.setup(rig,0)
	camera.fighters = [fighter,Fighter.new()] as Array[Fighter]
	camera.target = CENTER
	camera.distance = 100 if dark else 1800
	camera.yaw = 3328 if dark else 1280
	camera.pitch = 3072 if dark else 3840
	camera.eye = CENTER+View._polar(camera.distance,camera.yaw,camera.pitch)
	camera.queue(true,Vector4i(1800,-4096 if dark else 4096,768 if dark else 0,View.ORBIT),Vector4i(0,0,0,View.FREE),turn)
	rows.resize(24*steps)
	sky.resize(3*steps)
	var scroll := 0
	var period := maxi(1,fighter.length()/16)
	for step in steps:
		var old := age-(arrival-step)
		if arrival>=0 and old>=0:
			fighter.loaded = true
			fighter.time = (posmod(old-1,period)+1)*16
			fighter.measure()
		if step==turn:
			camera.glide(0,0,steps-turn)
		var yaw := camera.yaw
		camera.step()
		scroll = Stage.turned(scroll,camera.yaw-yaw,terrain)
		var view := camera.view()
		for i in 12:
			rows.encode_s16(24*step+2*i,view[i])
		sky[3*step] = scroll
		sky[3*step+1] = Stage.row_of(camera.pitch)
		sky[3*step+2] = step+MOVED
	# The panorama has come to the same place for every attacker.
	var off: int = (Stage.TURNED_DARK if dark else Stage.TURNED)-scroll
	for step in steps:
		sky[3*step] = posmod(sky[3*step]+off,Stage.around(terrain))


func clock(step: int) -> Vector3i:
	var i := 3*clampi(step,0,steps-1)
	return Vector3i(sky[i],sky[i+1],step+MOVED)
