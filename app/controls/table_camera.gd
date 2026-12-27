class_name FMTableCamera
extends RefCounted

## The camera that looks at the whole table and flies around it: at a distance
## of 600 and down at an angle of 256 (4096 is a full turn). The game
## calculates with whole numbers; with the same steps every corner of every
## card is right in all 2048 positions.
const TURN := 4096
const DISTANCE := 600
const DOWN := 256
const FOCUS := 300
const FOG := [650,800]
## Corners of a card seen by its owner, in the order they are drawn: back and
## front in attack, back and front in defense.
const CORNERS := [[25,29,-26,29,25,-30,-26,-30],[-25,29,26,29,-25,-30,26,-30],
	[29,-25,29,26,-30,-25,-30,26],[-29,-25,-29,26,30,-25,30,26]]
const COLUMN := 70
const ROWS := [-95,-161]
const HEIGHT := -24


static func _sine(angle: int) -> int:
	return roundi(4096*sin(TAU*(angle&(TURN-1))/TURN))


static func _bits(value: int) -> int:
	var n := 0
	while value>0:
		value >>= 1
		n += 1
	return n


# The square root of the original takes only the first bits into account.
static func _root(value: int) -> int:
	var zeros := (32-_bits(value))&~1
	var first := value>>(24-zeros) if zeros<=24 else value<<(zeros-24)
	return (int(4096*sqrt(first/64.0))<<((31-zeros)>>1))>>12


# FOCUS/z as the console's own division gives it, with 16 fractional bits.
static func _scale(z: int) -> int:
	var up := 16-_bits(z)
	var d := z<<up
	var u := maxi(0,(0x40000/(((d-0x7fc0)>>7)+0x100)+1)/2-0x101)+0x101
	d = (0x2000080-d*u)>>8
	d = (0x80+d*u)>>8
	return mini(0x1ffff,((FOCUS<<up)*d+0x8000)>>16)


## Rows of the rotation, each followed by its shift. Pose 713 sees the table
## from player 1's side, 1737 from player 2's.
static func at(pose: int) -> Array:
	var yaw := 2*(pose-201)
	var flat := -DISTANCE*_sine(DOWN+TURN/4)/4096
	var eye := [flat*_sine(yaw+TURN/4)/4096,-DISTANCE*_sine(DOWN)/4096,flat*_sine(yaw)/4096]
	return looking(eye,[0,0,0])


## The same for a camera that stands at `eye` and looks at `goal`.
static func looking(eye: Array, goal: Array) -> Array:
	var d := [goal[0]-eye[0],goal[1]-eye[1],goal[2]-eye[2]]
	var away := _root(d[0]*d[0]+d[1]*d[1]+d[2]*d[2])
	var ground := _root(d[0]*d[0]+d[2]*d[2])
	var sx: int = d[1]*4096/away
	var cx := ground*4096/away
	var sy: int = -d[0]*4096/ground
	var cy: int = d[2]*4096/ground
	var rows := [[cy,0,sy],[sx*sy>>12,cx,-sx*cy>>12],[-cx*sy>>12,sx,cx*cy>>12]]
	for row in rows:
		row.append(-(row[0]*eye[0]+row[1]*eye[1]+row[2]*eye[2])>>12)
	return rows


static func seen(rows: Array, x: int, y: int, z: int) -> Vector3i:
	var p := []
	for row in rows:
		p.append((row[3]*4096+row[0]*x+row[1]*y+row[2]*z)>>12)
	var scale := _scale(p[2])
	return Vector3i((160*65536+p[0]*scale)>>16,(108*65536+p[1]*scale)>>16,p[2])


## Corners of one card or of its shadow (height 0) in the order they are
## drawn, with the distance as z. `owner` is 0 or 1, `row` 0 for monsters.
## `angle` tips the card about the line that runs away from its owner; the
## shadow stays on the ground and only becomes narrower.
static func card(rows: Array, owner: int, row: int, slot: int, back: bool, defending: bool, height := HEIGHT, angle := 0) -> Array:
	var turned := -1 if owner==1 else 1
	var from: Array = CORNERS[int(not back)+2*int(defending)]
	var wide := _sine(angle+TURN/4)
	var steep := _sine(angle) if height else 0
	var list := []
	for i in 4:
		var x: int = turned*from[2*i]
		list.append(seen(rows,turned*COLUMN*(slot-2)+(x*wide>>12),height+(x*steep>>12),turned*(ROWS[row]+from[2*i+1])))
	return list


## Far things fade into the dark.
static func dimmed(light: int, z: int) -> int:
	return light*clampi(4096*(FOG[1]-z)*FOG[0]/(z*(FOG[1]-FOG[0])),0,4096)>>12
