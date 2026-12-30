extends RefCounted

## The glitter around 417 and the torches of 142. They belong to the monster
## and not to an attack, and so do the flames of 009 in monster_arena.gd.
##
## 417 throws off 48 dots of one pixel, 16 from each of three bones. A dot
## keeps the direction that it was given at the start of the battle, goes 15
## steps along it and begins anew. During its own attack two bones are dark
## for a while, and all of them soon after it was defeated.
##
## 142 carries a flame in both hands. Its foot is the hand. The tip hangs 150
## units over a point that follows the hand by a sixth of the way each step,
## with some sway.
const GLITTER := 417
const TORCHES := 142
const GEMS := [16,17,18]
const REACH := [4,4,6]
const DOTS := 16
const HANDS := [10,15]
const SLOW := 6
const SWAY := 100
const TALL := 150
const HALF := 40
# How long the bones stay dark, from the blow of the own attack on, and when
# the light goes out after a defeat, in steps.
const DARK := [Vector2i(67,101),Vector2i(-1,101),Vector2i(0,0)]
const OUT := 13

var id: int
var slot: int
var noise: int
var _first: int
var directions: Array[Vector3] = []
# The two points that follow the hands, for every picture from the first on.
var trail: Array[PackedVector3Array] = []
var step := 0
var lit := [true,true,true]
# Set for every picture of a battle.
var shown := false


static func carries(model: int) -> bool:
	return model==GLITTER or model==TORCHES


func _init(model: int, side: int, seed: int) -> void:
	id = model
	slot = side
	noise = seed&0xffffffff
	if id==GLITTER:
		for i in GEMS.size()*DOTS:
			var height := FMMonsterArena._turned(_draw()&4095)
			var around := FMMonsterArena._turned(_draw()&4095)
			var reach: int = REACH[i/DOTS]
			var wide := reach*height.x/4096
			directions.append(Vector3(wide*around.x/4096,wide*around.y/4096,reach*height.y/4096))
	_first = noise


func _draw() -> int:
	noise = (noise*0x41c64e6d+12345)&0xffffffff
	return (noise>>16)&0x7fff


## The same light for another picture at the same time.
func twin() -> RefCounted:
	var other: RefCounted = get_script().new(0,slot,_first)
	other.id = id
	other.directions = directions
	return other


func restart() -> void:
	trail.clear()
	noise = _first


## Called once for every picture in turn. Nothing moves while a step lasts.
func follow(bones: Array[Transform3D], moves: bool) -> void:
	if id!=TORCHES:
		return
	var points := PackedVector3Array()
	for i in HANDS.size():
		var hand: Vector3 = bones[HANDS[i]].origin
		if trail.is_empty():
			points.append(hand)
			continue
		var point := trail[-1][i]
		if moves:
			var away := point-hand
			for axis in 3:
				away[axis] -= _draw()%SWAY
			for axis in 3:
				away[axis] += _draw()%SWAY
			for axis in 3:
				point[axis] -= int(away[axis])/SLOW
		points.append(point)
	trail.append(points)


## What the picture shows: how many steps have passed since the entrance began,
## and how many since the blow of the own attack and since the defeat.
func show(clock: int, blow: int, defeat: int) -> void:
	shown = true
	step = clock
	for i in GEMS.size():
		lit[i] = defeat<OUT and (blow<DARK[i].x or blow>=DARK[i].y)


## Puts the lights among the faces of their monster.
func enqueue(arena: FMMonsterArena, visible: Array, bones: Array[Transform3D], picture: int, level: int) -> void:
	shown = false
	if id==TORCHES:
		if picture<trail.size():
			_torches(arena,visible,bones,trail[picture],level)
		return
	for i in directions.size():
		if not lit[i/DOTS]:
			continue
		var age := posmod(2+2*step+i,16)
		var bright := posmod(13-age,16)+1
		var gem: Vector3 = bones[GEMS[i/DOTS]].origin
		var view := arena.camera_space
		var p := (view.basis*gem).floor()+(view.basis*(directions[i]*age)).floor()+view.origin
		var scale := FMMonsterArena._perspective(int(p.z))
		visible.append([((maxi(0,int(p.z))>>2)<<20)+0xeffff,FMMonsterArena.FLAME_FACE,[
			((16*bright-1)*level/128>>3) | ((13*bright*level/128>>3)<<5),
			clampi(arena.aim.x+(int(p.x)*scale>>16),-1024,1023),clampi(arena.aim.y+(int(p.y)*scale>>16),-1024,1023)]])


func _torches(arena: FMMonsterArena, visible: Array, bones: Array[Transform3D], points: PackedVector3Array, level: int) -> void:
	var u := 32*posmod(5+step,8)
	for i in HANDS.size():
		var view := arena.camera_space
		var foot := (view.basis*bones[HANDS[i]].origin).floor()+view.origin
		var tip := (view.basis*points[i]).floor()+view.origin-Vector3(0,TALL,0)
		var t := [0x49000]
		for lower in 2:
			var end := foot if lower else tip
			var scale := FMMonsterArena._perspective(int(end.z))
			for side in [-HALF,HALF]:
				t.append_array([clampi(arena.aim.x+((int(end.x)+side)*scale>>16),-1024,1023),
					clampi(arena.aim.y+(int(end.y)*scale>>16),-1024,1023),u if side<0 else u+31,63*lower,level])
		visible.append([((maxi(0,int(tip.z))>>2)<<20)+0xeffff,FMMonsterArena.FLAME_FACE,t])
