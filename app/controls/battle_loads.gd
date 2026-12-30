extends RefCounted

## How long the original takes over each step of an attack.
##
## It shows a new step once the processor has worked it out and the graphics
## chip has drawn the one before, and never sooner than after two fields. For
## both the table has how long they took in a battle that was measured, step
## by step from the launch or from the counterattack on. In another battle the
## processor needs a little more or less for the opponent, always the same.
## The chip depends on what is to be seen: the table also has how long the
## picture of the measured battle takes by the rule below, and what the rule
## gives for the battle at hand is as much longer or shorter as that battle.
##
## Times are in lines of the screen. See research/battle_loads.py.
const PATH := "res://controls/battle_loads.fmfx"
const CARDS := 723
const FIELD := 263.0
const SPARE := 11.5
const UNIT := 6.0
# The chip draws a step while the processor works on the one after the next.
const DRAWN := 2
# How far a battle may be from the measured one, and how far with cards that
# take another way each time.
const APART := 200.0
const ASTRAY := 330.0
const EVERY := 3
const SCREEN := Rect2i(0,0,320,240)
# The table was measured in the coliseum. The other places take less, by
# the middle of six battles on each.
const GROUND := [0,-9,-13,-22,-12,-9,-18]
# What the chip takes for a piece, a pixel and a monster's triangle.
const PIECE := 0.12
const SHADED := 0.00044
const PLAIN := 0.0006
const LINE := 0.2
const TRIANGLE := 0.12
const SOLID := 0.00055

static var _table := _read()
var _ordered := []


static func _read() -> PackedByteArray:
	var file := FileAccess.open(PATH,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="FML1":
		return PackedByteArray()
	var size := file.get_32()
	return file.get_buffer(file.get_length()-8).decompress(size,FileAccess.COMPRESSION_DEFLATE)


static func fields(load: float) -> int:
	return maxi(2,ceili((load+SPARE)/FIELD))


static func _row(id: int, reply: bool) -> int:
	return 8*(2*id+int(reply)) if id>0 and id<CARDS and not _table.is_empty() else -1


# What a monster costs the processor as the opponent of an attack.
static func cost(id: int, reply: bool) -> int:
	var row := _row(id,reply)
	return _table.decode_s16(row+6) if row>=0 else 0


## The fields beyond two that each step of an attack takes. `seen` tells
## what the rule gives for the picture of a step in this battle.
static func extra(id: int, opponent: int, reply: bool, steps: int, seen: Callable, terrain := 0) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(steps)
	var row := _row(id,reply)
	if row<0:
		return result
	var start := _table.decode_u32(row)
	var length := _table.decode_u16(row+4)
	var apart := ASTRAY if length&0x8000 else APART
	var count := mini(length&0x7fff,steps)
	var other := cost(opponent,reply)
	var asked := -EVERY
	var before := 0.0
	var waiting := PackedInt32Array()
	var work := PackedFloat32Array()
	var chip := PackedFloat32Array()
	for i in count:
		work.append(_table[start+3*i]*UNIT+other+GROUND[terrain])
		chip.append(_table[start+3*i+1]*UNIT+GROUND[terrain])
	for i in count:
		var least := fields(maxf(work[i],chip[i]-apart))
		result[i] = least-2
		if i<DRAWN or fields(maxf(work[i],chip[i]+apart))==least:
			continue
		# Look at every third picture, and at the last of a crowded stretch.
		waiting.append(i)
		var last := i+1>=count or fields(maxf(work[i+1],chip[i+1]+apart))==fields(maxf(work[i+1],chip[i+1]-apart))
		if i-asked<EVERY and not last:
			continue
		var now: float = seen.call(i-DRAWN)-_table[start+3*i+2]*UNIT
		var from := i-asked
		if from>EVERY:
			before = now
		for j in waiting:
			var change := lerpf(before,now,float(j-asked)/from)
			result[j] = fields(maxf(work[j],chip[j]+change))-2
		waiting.clear()
		asked = i
		before = now
	return result


## How long the chip takes over the lights of an attack and over a monster,
## less what is the same for every picture.
func lights(track: Object, cue: int, aim: Object) -> float:
	_ordered.clear()
	track.enqueue(self,cue,aim)
	var time := 0.0
	for item in _ordered:
		if item[1]!=7:
			continue
		var i: int = item[2]
		var bank: int = track.data[i]&127
		time += PIECE
		if bank==0:
			time += LINE
			continue
		var plain := bank>=97 and bank<=99
		var solid: bool = track.data[i+1]&4 and (bank<101 or bank==117)
		if bank==100 or (solid and not plain):
			continue
		var p: PackedInt32Array = item[3] if item.size()>3 else track._corners(i)
		var area := _covered(p[0],p[1],p[2],p[3],p[4],p[5])
		if track._count(i)==4:
			area += _covered(p[2],p[3],p[4],p[5],p[6],p[7])
		time += area*(SOLID if solid else (PLAIN if plain else SHADED))
	_ordered.clear()
	return time


# The part of a triangle that is on the screen.
static func _covered(ax: int, ay: int, bx: int, by: int, cx: int, cy: int) -> float:
	var left := mini(ax,mini(bx,cx))
	var right := maxi(ax,maxi(bx,cx))
	var top := mini(ay,mini(by,cy))
	var bottom := maxi(ay,maxi(by,cy))
	if right<=0 or left>=320 or bottom<=0 or top>=240 or right-left>1023 or bottom-top>511:
		return 0.0
	if left>=0 and right<=320 and top>=0 and bottom<=240:
		return absf((bx-ax)*(cy-ay)-(cx-ax)*(by-ay))/2.0
	var shape := PackedVector2Array([Vector2(ax,ay),Vector2(bx,by),Vector2(cx,cy)])
	for side in 4:
		var kept := PackedVector2Array()
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i+1)%shape.size()]
			var axis := side>>1
			var edge: float = SCREEN.size[axis] if side&1 else 0
			var in_a := edge-a[axis] if side&1 else a[axis]
			var in_b := edge-b[axis] if side&1 else b[axis]
			if in_a>=0:
				kept.append(a)
			if (in_a>0 and in_b<0) or (in_a<0 and in_b>0):
				kept.append(a.lerp(b,in_a/(in_a-in_b)))
		shape = kept
		if shape.size()<3:
			return 0.0
	var area := 0.0
	for i in shape.size():
		area += shape[i].cross(shape[(i+1)%shape.size()])
	return absf(area)/2


## The flames around 009: sixteen squares of 192 units, see monster_arena.gd.
static func flames(spots: PackedInt32Array, skull: Vector3, step: int, camera: Transform3D) -> float:
	var time := 0.0
	for i in range(0,spots.size(),4):
		var spot := camera*(skull+Vector3(spots[i],spots[i+1]-25*posmod(step+spots[i+3],8),spots[i+2]))
		var scale := 300/maxf(150,spot.z)
		var square := Rect2(160+(spot.x-96)*scale,120+(spot.y-96)*scale,192*scale,192*scale)
		time += PIECE+square.intersection(Rect2(SCREEN)).get_area()*SHADED
	return time


static func monster(rig: FMMonsterRig, camera: Transform3D) -> float:
	var view: Array[Transform3D] = []
	for bone in rig.bones:
		view.append(camera*bone)
	var corners := PackedVector3Array()
	corners.resize(rig.vertices.size())
	for i in corners.size():
		var p: Vector3 = view[rig.owners[i]]*rig.vertices[i]
		if p.z>=151:
			corners[i] = Vector3(160+p.x*300/p.z,120+p.y*300/p.z,p.z)
	var time := 0.0
	for face in rig.faces:
		var at: PackedInt32Array = face[0]
		var a := corners[at[0]]
		var b := corners[at[1]]
		var c := corners[at[2]]
		if a.z==0 or b.z==0 or c.z==0:
			continue
		var twice := (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)
		var hidden := twice<=0
		var middle := a+b+c
		var count := 1
		if at.size()==4:
			var d := corners[at[3]]
			if d.z==0:
				continue
			var second := (c.x-b.x)*(d.y-b.y)-(c.y-b.y)*(d.x-b.x)
			if hidden and face[6]:
				hidden = second>=0
			twice = absf(twice)+absf(second)
			middle = (middle+d)*0.75
			count = 2
		if hidden and not face[5]:
			continue
		# The chip leaves out what reaches too far beyond the screen.
		var out := false
		for corner in at:
			out = out or absf(corners[corner].x)>1023 or absf(corners[corner].y)>1023
		if out:
			continue
		time += count*TRIANGLE
		if middle.x>0 and middle.x<960 and middle.y>0 and middle.y<720:
			time += absf(twice)/2*SOLID
	return time
