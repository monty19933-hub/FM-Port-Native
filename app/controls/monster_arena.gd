class_name FMMonsterArena
extends FMDuelRaster

## Model space is Y-down. These two projections are fits to the USA duel
## camera from corresponding model vertices and projected triangle corners.
const SUMMON := Projection(Vector4(304.68,9.56,0.70,0),Vector4(66.65,306.79,0.44,0),Vector4(-105.57,-7.54,0.57,0),Vector4(170048.75,191422.70,463.45,1))
const ATTACK := Projection(Vector4(255.29,-27.54,-0.32,0),Vector4(10.18,330.82,0.06,0),Vector4(256.63,95.11,0.94,0),Vector4(3716.15,160210.28,252.19,1))
const SU_SHA := "c34d1eef2445e15ed40d20ad325c9907c55123d03f35b8693e7031966ef52e51"
var stages := {}
const Motion := preload("res://controls/arena_motion.gd")
const Stage := preload("res://controls/arena_stage.gd")
var stage_mesh := Stage.new()
var _shadow_history := [[],[]]
var _drawing_beside := false
# The optional third track covers the original phases 10 and 11.
const RETURN_PATHS := preload("res://controls/arena_return.gd").TABLE
var focus := []
const StrikeFX := preload("res://controls/strike_fx.gd")
var particles := StrikeFX.new()
const Finish := preload("res://controls/arena_finish.gd")
var finale: Finish
var torch := 0
# First summon tick mod 12, in MODEL archive order.
const PHASE := [
	9,11,9,6,6,8,6,7,10,8,8,6,6,8,7,6,7,7,8,8,7,6,7,8,5,6,8,8,6,9,8,8,7,6,5,6,
	8,9,8,5,6,6,6,6,5,9,8,5,6,7,7,7,6,4,4,7,8,11,10,7,7,7,8,8,7,6,8,9,8,8,7,2,
	8,8,7,8,8,8,8,8,7,7,8,7,7,8,5,8,8,7,7,8,5,7,8,5,7,8,8,5,7,6,7,6,8,9,5,6,
	8,6,10,7,8,8,5,7,8,5,2,6,7,7,4,9,8,6,10,10,4,8,6,8,7,9,7,9,9,8,8,10,6,5,7,5,
	8,8,5,6,7,7,4,8,4,9,9,8,4,8,9,5,10,8,4,8,7,6,5,9,6,4,7,8,7,0,6,7,7,7,8,8,
	4,9,5,7,7,6,6,5,7,9,8,4,8,8,5,4,7,9,5,1,9,9,7,6,7,5,8,5,5,6,7,6,4,9,6,5,
	7,8,7,7,10,8,8,9,6,8,7,8,8,11,5,7,8,9,6,8,10,6,7,9,4,2,9,7,7,7,7,8,7,6,7,6,
	8,9,7,8,7,8,8,7,7,8,7,6,6,7,4,9,9,7,8,8,4,8,6,8,8,7,8,6,5,9,8,6,8,7,6,8,
	7,8,7,7,6,5,6,7,7,8,6,8,11,6,5,10,7,8,7,8,9,7,8,1,6,10,6,11,7,7,0,6,7,7,7,7,
	7,7,8,7,8,8,7,7,8,7,7,7,10,8,8,8,7,6,7,8,5,8,9,8,9,9,6,4,7,6,7,3,9,7,8,6,
	7,9,7,6,9,8,8,6,6,7,8,9,7,8,8,8,8,7,4,6,6,5,3,8,8,8,7,5,7,8,6,8,8,7,7,7,
	8,8,7,5,7,7,9,7,8,10,5,9,8,7,8,8,7,8,6,8,5,7,3,6,7,6,8,9,9,5,6,5,9,6,6,8,
	7,8,8,5,8,9,6,6,7,8,7,7,9,6,7,7,5,8,9,7,5,7,8,7,6,8,8,6,11,9,7,9,3,7,8,8,
	9,7,6,8,6,7,7,6,7,7,7,5,8,7,6,6,7,6,6,8,8,9,8,9,9,9,8,8,6,8,7,8,11,6,7,6,
	6,8,8,5,5,7,7,7,1,7,7,8,7,8,8,8,7,7,8,8,8,7,8,7,4,9,8,10,8,9,6,8,9,4,8,9,
	5,4,7,8,6,6,5,7,8,4,9,5,1,9,7,5,8,5,5,7,6,5,8,10,7,9,11,9,10,6,9,9,7,7,7,7,
	6,7,7,8,7,7,6,6,7,8,4,8,6,7,6,9,8,8,7,7,7,7,6,8,7,1,7,6,8,9,0,3,8,7,9,8,
	7,7,9,8,7,8,7,8,9,
]


func _torch(tick: int) -> void:
	var phase: int = PHASE[FMMonsterRig._indices[rigs[0].model_id]]
	torch = (1+posmod(tick+phase,12)/4)%3
var _idle_lights: Array = []
var su := PackedByteArray()
# The place of the battle and its part of the archive.
var field := 0
var land := PackedByteArray()
var land_at := 0
var rigs: Array[FMMonsterRig] = []
var angle := 0.0
var centers := {}
var scales := {}
const ENTRANCE := preload("res://controls/arena_entrance.gd")
const FINISH := preload("res://controls/arena_victory.gd")
const POT_FX := preload("res://controls/arena_pot_fx.gd")
const SHOTS := preload("res://controls/arena_shots.gd")
const SHADOWS := preload("res://controls/arena_shadows.gd")
const DRAGON := preload("res://controls/dragon_shots.gd")
var dragon_pair := false
var _ordered := []
var shot_start := 220
var shot_end := FINISH.END
const WARP := preload("res://controls/arena_refraction.gd")
var measured_pair := false
var camera_space := Transform3D.IDENTITY
## The middle of the picture, and the lights of the LIBRARY: the level in
## the dark, then one level for each of the three directions.
var aim := Vector2i(160,120)
var lamps := PackedInt32Array()
const INTRO := 267
const REVEAL := 220
var sweep_cache := {}
const Summon := preload("res://controls/arena_summon.gd")
const Flight := preload("res://controls/arena_flight.gd")
const Glow := preload("res://controls/monster_glow.gd")
var opening: Summon
var opening_shift := 0
var first_flame := 133
var _summon_sort := false
const DISSOLVE := 121
# Screen center and reference projected height, attacker then defender.
const PAN := [
	[Vector3(139,105,79),Vector3(0,0,0)],
	[Vector3(133,99,74),Vector3(0,0,0)],
	[Vector3(135,92,70),Vector3(0,0,0)],
	[Vector3(143,85,65),Vector3(0,0,0)],
	[Vector3(156,79,63),Vector3(0,0,0)],
	[Vector3(174,74,61),Vector3(0,0,0)],
	[Vector3(196,71,59),Vector3(0,0,0)],
	[Vector3(220,70,58),Vector3(0,0,0)],
	[Vector3(247,69,58),Vector3(-392,355,148)],
	[Vector3(277,69,59),Vector3(-246,235,82)],
	[Vector3(311,72,60),Vector3(-156,181,63)],
	[Vector3(352,76,64),Vector3(-94,149,52)],
	[Vector3(400,83,69),Vector3(-44,128,46)],
	[Vector3(465,94,79),Vector3(-2,116,44)],
	[Vector3(549,112,92),Vector3(33,109,41)],
	[Vector3(682,142,118),Vector3(65,104,41)],
	[Vector3(843,208,170),Vector3(93,104,41)],
	[Vector3(953,245,40),Vector3(119,105,41)],
	[Vector3(0,0,0),Vector3(142,110,44)],
	[Vector3(0,0,0),Vector3(162,117,47)],
]


func source_id(bytes: PackedByteArray) -> int:
	if is_same(bytes,su):
		return 1
	if is_same(bytes,land):
		return 1000+field
	for rig in rigs:
		if is_same(bytes,rig.data):
			return 10+rig.model_id
	return super(bytes)


func prepare(cache: String, ids: Array, ground := 0) -> bool:
	flat_art = false
	measured_pair = false
	dragon_pair = false
	rigs.clear()
	opening = null
	opening_shift = 0
	first_flame = 133
	centers.clear()
	focus.clear()
	_shadow_history = [[],[]]
	finale = null
	particles = StrikeFX.new()
	_idle_lights.clear()
	scales.clear()
	angle = 0.0
	if not open(cache) or not FMMonsterRig.open_archive(cache):
		return false
	if not _open_land(cache,clampi(ground,0,Stage.BLOCKS.size()-1)):
		return false
	if ENTRANCE.data().size()!=ENTRANCE.SIZE:
		return false
	for id in ids:
		var rig := FMMonsterRig.new()
		if not rig.load_card(id):
			rigs.clear()
			return false
		rigs.append(rig)
		rig.sample(FMMonsterRig.IDLE,0)
		var bounds := AABB(rig.bones[0].origin,Vector3.ZERO)
		for i in rig.vertices.size():
			bounds = bounds.expand(rig.bones[rig.owners[i]]*rig.vertices[i])
		centers[rig] = bounds.get_center()
		scales[rig] = clampf(365.0/maxf(1,bounds.get_longest_axis_size()),0.05,2.0)
	ignite(FIRST_FIRE)
	dragon_pair = field==0 and ids==[1,9] and DRAGON.prepare() and SHADOWS.prepare()
	measured_pair = dragon_pair or (field==0 and ids==[558,9] and SHOTS.prepare() and WARP.prepare() and POT_FX.prepare() and FINISH.prepare())
	if not rigs.is_empty():
		for slot in rigs.size():
			rigs[slot].sample(FMMonsterRig.IDLE,0,-1,FMMonsterRig.IDLE,slot==1)
			# Three bodies that are shrunk to nothing at rest, and only grow
			# to attack, are lit as they move. All others keep the light that
			# falls on them as they stand there at first.
			var moving: Array[Basis] = []
			_idle_lights.append(moving if rigs[slot].lit_anew() else _lighting(rigs[slot].bones))
	if not rigs.is_empty() and Summon.Tracks.CARDS.has(rigs[0].model_id):
		var row: Array = Summon.Tracks.CARDS[rigs[0].model_id]
		opening_shift = row[0]
		first_flame = 79+row[1]+9
	shot_start = 36 if dragon_pair else REVEAL
	shot_end = DRAGON.STARTS[-1] if dragon_pair else FINISH.END
	return not rigs.is_empty()


# The effects that all places share, and what belongs to this one.
func _open_land(cache: String, ground: int) -> bool:
	if not land.is_empty() and field==ground:
		return true
	var path := cache.path_join("files/DATA/SU.MRG")
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=SU_SHA:
		return false
	var archive := FileAccess.open(path,FileAccess.READ)
	if su.is_empty():
		su = archive.get_buffer(0xa7200)
	land = su
	land_at = Stage.MODEL
	if ground!=0:
		archive.seek(Stage.BLOCKS[ground])
		land = archive.get_buffer(Stage.BLOCK)
		land_at = 0
	field = ground
	stage_mesh = Stage.new()
	return su.size()==0xa7200 and land.size()-land_at>=Stage.BLOCK


func _polygon(t: Array) -> void:
	_triangle(t,1,6,11)
	if t.size()==21:
		_triangle(t,6,11,16)


# The piece of a texture that repeats, as the hardware is told.
func _repeat(mask: int) -> void:
	window_mask = Vector2i(mask&31,(mask>>5)&31)*8
	window_offset = Vector2i(((mask>>10)&31)*8 & window_mask.x,((mask>>15)&31)*8 & window_mask.y)


func _floor_plane(page: int, mask: int, t: Array) -> void:
	_repeat(mask)
	surface_8bit = page>=128
	additive = page==59
	match page:
		0:
			surface_base = -1
			t[0] = 31 | (20<<5) | (20<<10)
		24:
			surface_base = 0x87000
			t[0] = 0x8b000 + ((int(t[0])-0x6020)>>6)*128
		59:
			surface_base = 0x9f000+32*torch
			t[0] = 0x8d120
		_:
			surface_base = 0x8f000+(page-153)*32768
			t[0] = 0xa7000
	_polygon(t)


func _clear_plane() -> void:
	window_mask = Vector2i.ZERO
	window_offset = Vector2i.ZERO
	additive = false
	colored = false


func _stage(attack: bool) -> void:
	if not stages.has(attack) or lost(stages[attack]):
		clear()
		surface = su
		for plane in (FMArenaProjection.ATTACK if attack else FMArenaProjection.SUMMON):
			_floor_plane(plane[0],plane[1],plane.slice(2))
		_clear_plane()
		stages[attack] = keep()
	bring(stages[attack])


# The camera pass ends on the summoner's side of the arena. Only the
# first entrance has the three seals. Tick zero of the bone track is later.
func _sweep(age: int) -> void:
	var stream := ENTRANCE.data()
	var index := stream[4+age]
	if sweep_cache.has(index) and not lost(sweep_cache[index]):
		bring(sweep_cache[index])
		return
	var data_start := 296+4*(1+stream.decode_u32(292))
	var cursor := data_start+stream.decode_u32(296+index*4)
	var end := data_start+stream.decode_u32(300+index*4)
	_render_planes(stream,cursor,end)
	if age>=79 and age<220:
		sweep_cache[index] = keep()


func _render_planes(stream: PackedByteArray, cursor: int, end: int) -> void:
	clear()
	surface = su
	while cursor<end:
		var page := stream[cursor]
		var count := stream[cursor+1]
		var t := [stream.decode_u16(cursor+2)]
		var mask := stream.decode_u32(cursor+4)
		cursor += 8
		for j in count:
			t.append_array([stream.decode_s16(cursor),stream.decode_s16(cursor+2),stream[cursor+4],stream[cursor+5],stream[cursor+6]])
			cursor += 7
		if page==0:
			surface_base = -1
			for i in range(1,t.size(),5):
				t[i+4] |= t[i+2]*0x010100
			_triangle(t,1,6,11,-1,128,-1,-3)
			_triangle(t,6,11,16,-1,128,-1,-3)
		else:
			_floor_plane(page,mask,t)
	_clear_plane()


func _entrance_fx(age: int, behind := true) -> void:
	var stream := ENTRANCE.data()
	var table := 4+stream.decode_u32(0)
	var key := table+4*(age-79)
	var cursor := table+190*4+stream.decode_u32(key)
	var end := table+190*4+stream.decode_u32(key+4)
	surface = su
	additive = true
	while cursor<end:
		var seal := stream[cursor]==174
		var tint := stream.decode_u32(cursor+1)
		if bool(tint>>24)!=behind:
			cursor += 29
			continue
		tint &= 0xffffff
		colored = tint!=(tint&255)*0x010101
		if not colored:
			tint &= 255
		surface_base = 0x6e000 if seal else 0x76000
		surface_8bit = seal
		var t := [0x6d800 if seal else 0x6da00]
		cursor += 5
		for j in 4:
			t.append_array([stream.decode_s16(cursor),stream.decode_s16(cursor+2),stream[cursor+4],stream[cursor+5],tint])
			cursor += 6
		_polygon(t)
	_clear_plane()


# Shared half-tick hit loops sampled at the two impacts. Separate
# from the measured camera so a seek cannot depend on the prior frame.
const POT_HITS := [
	[
		2,4,6,8,10,12,14,16,18,20,19,21,20,19,21,20,22,21,20,19,21,20,19,21,
		20,19,21,20,19,21,20,19,21,20,20,19,21,21,23,22,22,21,23,22,21,20,22,21,
		23,22,24,23,22,21,23,22,24,23,25,24,23,22,21,23,22,21,23,22,21,20,22,21,
		20,19,21,20,19,21,20,19,21,20,19,21,20,19,21,20,19,21,20,19,21,20,19,21,
		23,25,27,26,25,24,26,25,24,23,22,21,20,22,21,20,19,21,20,19,21,23,22,24,
		23,25,24,23,25,24,23,22,21,20,19,21,20,19,21,20,19,21,20,22,21,20,22,21,
		23,22,24,23,22,24,26,28,27,29,28,30,
		32
	],
	[
		2,4,6,8,10,12,14,16,18,20,22,21,20,19,21,20,22,24,26,25,24,26,25,27,
		26,25,27,29,28,27,26,25,24,23,25,24,23,22,21,23,22,21,20,22,24,23,25,24,
		23,22,21,20,19,21,20,19,21,20,19,21,23,25,24,23,25,24,23,25,24,26,25,24,
		26,25,24,23,22,21,20,19,21,20,19,21,23,22,24,23,22,24,26,25,27,26,25,24,
		26,25,27,26,25,27,29,
		28
	],
]


func _sample_pot(slot: int, time: int) -> void:
	var rig := rigs[slot]
	var clip := FMMonsterRig.IDLE
	var entry := -1.0
	var previous := FMMonsterRig.IDLE
	var age := 0.0
	var offsets := {}
	if slot==0:
		if time<=267:
			age = posmod(time-218,30)
		elif time<=326:
			clip = FMMonsterRig.SUMMON
			age = time-267
			entry = 18
		elif time<=631:
			age = (time-327)%30
		elif time<=750:
			clip = FMMonsterRig.ATTACK
			age = time-631
			entry = 3
		elif time<=1037:
			age = 14.5 if time==1037 else float((time-751)%30)
		elif time<=1194:
			clip = FMMonsterRig.HIT
			age = POT_HITS[0][time-1038]*0.5
			if time<1193:
				entry = 15
		else:
			clip = FMMonsterRig.DEFEAT
			age = mini(89,time-1194)
			entry = 15
			previous = FMMonsterRig.HIT
	elif time<=378:
		if time>=266:
			age = (time-228)%129
	elif time<=517:
		clip = FMMonsterRig.SUMMON
		age = time-378
		entry = 20
	elif time<=696:
		age = (time-518)%129
	elif time<=914:
		clip = FMMonsterRig.HIT
		age = POT_HITS[1][time-697]*0.5 if time<=800 else float(time-786)
		entry = 48
	elif time<=956:
		age = time-915
	elif time<=1115:
		clip = FMMonsterRig.ATTACK
		age = time-956 if time<=1071 else 115+((time-1072)*2+2)/3 if time<=1078 else time-959
		entry = 40
	elif time<1327:
		age = (time-1116)%129
	elif time<1336:
		age = 82+(time-1327)*2/3
	elif time<=1340:
		age = 87+(time-1335)/2
	elif time<1365:
		age = 90+((time-1341)*2+1)/3
	elif time<1372:
		age = 106+((time-1365)*2)/3
	elif time<1376:
		age = 110+time-1372
	elif time<=1484:
		age = posmod(time-1392,129)
	elif time<=1617:
		clip = FMMonsterRig.VICTORY
		age = time-1484
		entry = 91
	else:
		age = mini(93,time-1618)
	if slot==1 and time in [357,647,1245,1392]:
		offsets[1] = 1.0
	# In the slow exit, the jaw's world transform (not just its
	# local track) is held while the parent has already advanced.
	if slot==1 and time in [1357,1360,1363]:
		rig.sample(clip,age-1,entry,previous,true)
		var jaw := rig.bones[2]
		rig.sample(clip,age,entry,previous,true)
		rig.bones[2] = jaw
	else:
		rig.sample(clip,age,entry,previous,slot==1,offsets)


# The normal attack camera gives way to the winner's orbit. These
# commands share the arena, depth buckets and live pose pipeline.
func _camera(camera: PackedByteArray, camera_pos: int) -> void:
	for col in 4:
		var unit := 1.0 if col==3 else 4096.0
		var offset := camera_pos+2*(col if col<3 else 9)
		var stride := 6 if col<3 else 2
		var z := camera.decode_s16(offset+stride*2)/unit
		var axis := Vector3(camera.decode_s16(offset)/unit,camera.decode_s16(offset+stride)/unit,z)
		if col==3:
			camera_space.origin = axis
		else:
			camera_space.basis[col] = axis


func _victory_shot(time: int) -> Image:
	var stream: PackedByteArray = FINISH.data
	var key := 4*(time-FINISH.START)
	var pos := FINISH.BASE+stream.decode_u32(key)
	var end := FINISH.BASE+stream.decode_u32(key+4)
	_camera(stream,pos)
	var fx := pos+28+stream.decode_u16(pos+24)
	var stage := fx+stream.decode_u16(pos+26)
	_render_planes(stream,stage,end)
	for offset in range(pos+28,fx,14):
		var tri := [0]
		for corner in 3:
			var p := offset+4*corner
			tri.append_array([stream.decode_s16(p),stream.decode_s16(p+2),0,0,stream[offset+(12 if corner==0 else 13)]])
		_triangle(tri,1,6,11,-1,128,-1,-2)
	framebuffer_texture = true
	if time<1377:
		_pose_for_shot(0,time-1,[12,10,8,8,6,4,4][time-1370])
	elif time>=1398 and time<1713:
		_sample_pot(1,time-1)
		var opacity := -1 if time<1650 else (1713-time)*2
		_draw_model(1,FMMonsterRig.IDLE,0,true,-2,_idle_lights[1],opacity)
	for p in range(fx,stage,15):
		var bucket := stream.decode_u16(p)
		_ordered.append([(((bucket&8191)+302)<<20)+0xfffff-(p-fx),bucket>>13,p])
	_ordered.sort_custom(func(a,b):return a[0]>b[0])
	for item in _ordered:
		var kind: int = item[1]
		if kind==4:
			surface = rigs[item[3]].data
			surface_base = item[4]
			surface_8bit = item[5]
			_lit_face(item[2],item[6],item[7],item[8])
			continue
		var p: int = item[2]
		var x := stream.decode_s16(p+2)
		var y := stream.decode_s16(p+4)
		var right := stream.decode_s16(p+6)
		var bottom := stream.decode_s16(p+8)
		var u := stream[p+10]
		var v := stream[p+11]
		var tint := stream[p+12]|(stream[p+13]<<8)|(stream[p+14]<<16)
		if kind==2:
			if absi(bottom-y)>511 or absi(right-x)>1023:
				continue
			var beam := [0,x,y,0,0,0,right,y,0,0,0,x,bottom,0,0,tint,right,bottom,0,0,tint]
			colored = true
			_triangle(beam,1,6,11,-1,128,-1,-5)
			_triangle(beam,6,11,16,-1,128,-1,-5)
			_clear_plane()
		elif kind==1:
			_draw_aura_tile(stream,p+2,stream[p+12])
		else:
			surface = su
			surface_base = 0x6e000
			surface_8bit = true
			additive = true
			colored = true
			var size := 31 if u<64 else 63
			_polygon([0x6d800,x,y,u,v,tint,right,y,u+size,v,tint,
				x,bottom,u,v+size,tint,right,bottom,u+size,v+size,tint])
			_clear_plane()
	_ordered.clear()
	framebuffer_texture = false
	if time>=1716:
		_fade_stage(time-1716,true)
	return image()


func _pose_for_shot(slot: int, time: int, level: int) -> void:
	_sample_pot(slot,time)
	var light: Array[Basis] = []
	if slot==1 or (level<0 and (time<266 or time>=378)):
		light = _idle_lights[slot]
	_draw_model(slot,FMMonsterRig.IDLE,0,true,-2,light,level if slot==0 else -1)


# Reproject the current disc model at the camera
# sampled for each pose. Nothing here supplies a game-state transition.
func shot(time: int) -> Image:
	if not dragon_pair and time>=FINISH.START:
		return _victory_shot(time)
	if not dragon_pair and _shot_lens(time)==0 and _shot_needs_previous(time):
		_keep_beside(shot,time-1)
	var starts: Array = DRAGON.STARTS if dragon_pair else SHOTS.STARTS
	var group := starts.bsearch(time,false)-1
	var stream: PackedByteArray = DRAGON.data[group] if dragon_pair else SHOTS.data[group]
	var key: int = time-starts[group]
	var first: int = 4*(1+starts[group+1]-starts[group])
	var pos := first+stream.decode_u32(4*key)
	var end := first+stream.decode_u32(4*key+4)
	# The arena and effect list is from the preceding draw buffer.
	# Project both rigs with its camera instead of the next buffer's.
	var pose_time := time
	var camera := stream
	var camera_pos := pos
	if time>starts[0]:
		pose_time -= 1
		var camera_group := starts.bsearch(pose_time,false)-1
		camera = DRAGON.data[camera_group] if dragon_pair else SHOTS.data[camera_group]
		camera_pos = 4*(1+starts[camera_group+1]-starts[camera_group])+camera.decode_u32(4*(pose_time-starts[camera_group]))
	_camera(camera,camera_pos)
	var aura := pos+28+int(dragon_pair)
	var fx := aura+stream.decode_u16(pos+24)
	var stage := fx+stream.decode_u16(pos+26)
	framebuffer_texture = not dragon_pair
	_render_planes(stream,stage,end)
	var pot := Vector3i.ZERO
	if dragon_pair:
		SHADOWS.draw(self,time)
		_arena_effects(stream,fx,stage,true)
	else:
		pot = POT_FX.shadows(self,time)
	var far_slot := 0 if camera_space.basis.z.z>0 else 1
	for slot in [far_slot,1-far_slot]:
		if slot==1:
			if aura==fx:
				continue
			if dragon_pair:
				for i in range(aura,fx,10):
					_draw_aura_tile(stream,i)
		if dragon_pair:
			_dragon_pose(slot,pose_time)
		else:
			_pose_for_shot(slot,pose_time,pot.z)
	if dragon_pair:
		_arena_effects(stream,fx,stage,false)
		if time>=1555:
			_fade_stage(time-1555)
		return image()
	_draw_ordered(time,stream,aura,fx,pot)
	return image()


# The defender's reaction alternates forward and backward half-ticks
# during sustained impact, as measured in the live command counters.
const IMPACT_HALF := [
	20,19,21,20,19,21,23,22,24,23,25,24,23,22,21,23,25,24,23,22,24,23,
	22,21,20,19,21,20,19,21,20,22,21,20,19,21,23,22,21,20,19,21,23,22,
	21,20,19,21,20,22,21,20,22,21,23,25,27,26,25,24,26,25,24,23,22,21,
	20,22,21,20,19,21,23,22,24,23,25,24,23,22,24,23,22,21,23,22,21,23
]


# Half-vblank command changes observed at RAM 0x10c8ac and 0x143a38.
# The impact advances the target's reaction before the blast clears.
func _sample_dragon(slot: int, time: int) -> int:
	var track := FMMonsterRig.IDLE
	var start := 60
	var opacity := -1
	if slot==0:
		if time<254:
			opacity = clampi((time-222)*4,0,128)
		if time>1456:
			start = 1457
			if time>=1487:
				opacity = (1551-time)*2
		elif time>1337:
			track = FMMonsterRig.VICTORY
			start = 1337
		elif time>=997:
			start = 997
		elif time>727:
			track = FMMonsterRig.ATTACK
			start = 727
		elif time>406:
			start = 407
		else:
			track = FMMonsterRig.SUMMON
			start = 271
			if time==271:
				track = FMMonsterRig.IDLE
				start = 235
	elif time>1006:
		track = FMMonsterRig.DEFEAT
		start = 1006
		if time>=1176:
			var pulse := maxi(0,(time-1210)/6)
			opacity = mini(128,128-(time-1177)*2+pulse*4)
			if time>=1251:
				opacity = 4 if time%2 else 6
	elif time>892:
		track = FMMonsterRig.HIT
		start = 892
	elif time>607:
		start = 608
	elif time>468:
		track = FMMonsterRig.SUMMON
		start = 468
	else:
		start = 453
	var age: float = time-start
	if track==FMMonsterRig.IDLE:
		age = posmod(time-start,maxi(1,rigs[slot].lengths[track]))
	var offsets := {}
	if slot==1:
		# The head and jaw have 128- and 129-tick loops. On the
		# first tick of a wrap, only the shorter track has advanced.
		if time in [453,737,866]:
			offsets[1] = 1.0
		elif time==892:
			offsets[2] = -1.5
		elif time>=902 and time<990:
			age = IMPACT_HALF[time-902]*0.5
		elif time>=990 and time<=1006:
			age = time-977.5
		elif time>=1165:
			age = 159
	if slot==0 and time>=1214 and time<=1337:
		age = (time-1252)%60 if time>=1259 else (37+((time-1214)*2+1)/3)%60
	if slot==0 and time==1551:
		age -= 1
	var clip := track
	var rig := rigs[slot]
	var reveal := clip==FMMonsterRig.SUMMON and age<0
	var phase := float((INTRO+int(age)+9)%60) if reveal else age
	var entry := -1.0
	var previous := FMMonsterRig.IDLE
	if slot==1:
		match clip:
			FMMonsterRig.SUMMON: entry = 14
			FMMonsterRig.HIT: entry = 25
			FMMonsterRig.DEFEAT:
				previous = FMMonsterRig.HIT
				entry = 27.5
	elif not reveal:
		match clip:
			FMMonsterRig.SUMMON: entry = 35
			FMMonsterRig.ATTACK: entry = 19
			FMMonsterRig.VICTORY: entry = 24
	rig.sample(FMMonsterRig.IDLE if reveal else clip,maxf(phase,0),entry,previous,slot==1,offsets)
	return opacity


func _dragon_pose(slot: int, time: int) -> void:
	if time<224 or (slot==0 and time>=1551) or (slot==1 and time>=1254):
		return
	# The normal pass keeps the initial lighting except during the
	# summoner's close-up. Both fade passes light the moving mesh.
	var light: Array[Basis] = []
	if (slot==0 and ((time>=254 and time<270) or (time>=464 and time<1487))) or (slot==1 and time<1176):
		light = _idle_lights[slot]
	var level := _sample_dragon(slot,time)
	_draw_model(slot,FMMonsterRig.IDLE,0,true,-2,light,level)


func _arena_effects(stream: PackedByteArray, start: int, end: int, behind: bool) -> void:
	additive = true
	colored = true
	for i in range(start,end,37):
		var bank := stream[i]
		if bool(bank&8)!=behind:
			continue
		bank &= 7
		surface = rigs[0].data if bank in [3,4] else su
		surface_base = [-1,0x76000,0x6e000,0x49800,0x49800,-1][bank]
		surface_8bit = bank==2
		var t := [[0,0x6da00,0x6d800,0x491e0,0x517c0,65535][bank]]
		for corner in 4:
			var p := i+1+corner*9
			t.append_array([stream.decode_s16(p+3),stream.decode_s16(p+5),stream[p+7],stream[p+8],stream.decode_u32(p)&0xffffff])
		if bank==5:
			if absi(t[2]-t[12])<=511 and absi(t[1]-t[6])<=1023:
				_triangle(t,1,6,11,-1,128,-1,-5)
				_triangle(t,6,11,16,-1,128,-1,-5)
		else:
			_polygon(t)
	_clear_plane()


func _fade_stage(age: int, symmetric := false) -> void:
	for y in HEIGHT:
		var strip := y/8
		var attenuation := 1+mini(strip,29-strip) if symmetric else mini(strip,30-strip)
		var v := clampi(age*2-attenuation,0,31)
		if hd and v and y%8==0:
			hd.fill(Rect2(0,y,320,8),rgb(v*1057),FMHdList.Blend.SUBTRACT)
		for i in range(y*WIDTH,(y+1)*WIDTH):
			var c := pixels[i]
			pixels[i] = maxi(0,(c&31)-v) | (maxi(0,((c>>5)&31)-v)<<5) | (maxi(0,((c>>10)&31)-v)<<10)


func _draw_aura_tile(stream: PackedByteArray, i: int, level := -1) -> void:
	surface = rigs[1].data
	surface_base = 0x49800
	surface_8bit = false
	additive = true
	var x := stream.decode_s16(i)
	var y := stream.decode_s16(i+2)
	var r := stream.decode_s16(i+4)
	var b := stream.decode_s16(i+6)
	var u := stream[i+8]
	var l := stream[i+9] if level<0 else level
	_polygon([0x49040,x,y,u,224,l,r,y,u+31,224,l,x,b,u,255,l,r,b,u+31,255,l])
	additive = false


# The hardware samples the same buffer being drawn. Interleave both
# monsters with the light and lens planes, far to near. A frozen copy
# loses both the recursive distortion and the beam's bright edge.
# Which of the two 320-wide framebuffers a refraction frame is drawn in,
# or -1. Three held frames change the parity.
func _shot_lens(time: int) -> int:
	if time<1030 or time>=1200:
		return -1
	var flip := (time>=1072 and time<1075) or time>=1078
	return 0 if bool(time&1)==flip else 320


func _shot_needs_previous(time: int) -> bool:
	var i := 684+WARP.data.decode_u32(4*(time-1030))
	var end := 684+WARP.data.decode_u32(4*(time-1029))
	while i<end:
		for corner in 4:
			if WARP.data[i]+WARP.data[i+8+9*corner]>318:
				return true
		i += 37
	return false


func _draw_ordered(time: int, stream: PackedByteArray, aura: int, fx: int, pot: Vector3i) -> void:
	var key := 4*(time-POT_FX.START)
	var start := POT_FX.BASE+POT_FX.order.decode_u32(key)
	var end := POT_FX.BASE+POT_FX.order.decode_u32(key+4)
	var buffer := _shot_lens(time)
	var lens := 684+WARP.data.decode_u32(4*(time-1030)) if buffer>=0 else 0
	if lens:
		# The framebuffers abut a font texture and the monster palettes.
		lens_x = buffer
		lens_palettes = [rigs[0].data,rigs[1].data]
	var offsets := [pot.x,fx,lens,aura]
	var sources := [POT_FX.data,stream,WARP.data]
	for pos in range(start,end,2):
		var entry := POT_FX.order.decode_u16(pos)
		var kind := entry>>13
		_ordered.append([((entry&8191)<<20)+0xfffff-(pos-start),kind,offsets[kind]])
		offsets[kind] += 10 if kind==3 else 37
	_ordered.sort_custom(func(a,b): return a[0]>b[0])
	for item in _ordered:
		var kind: int = item[1]
		if kind==3:
			_draw_aura_tile(stream,item[2])
			continue
		if kind==4:
			surface = rigs[item[3]].data
			surface_base = item[4]
			surface_8bit = item[5]
			_lit_face(item[2],item[6],item[7],item[8])
			continue
		var i: int = item[2]
		var source: PackedByteArray = sources[kind]
		if kind==0:
			_arena_effects(source,i,i+37,bool(source[i]&8))
			continue
		var ribbon := source[i]==51
		surface = rigs[0].data if ribbon else su
		surface_base = 0x49800 if ribbon else 0x6e000
		surface_8bit = not ribbon
		additive = true
		colored = true
		var t := [source[i] if kind==2 else (0x49000 if ribbon else 0x6d800)]
		for corner in 4:
			var p := i+1+corner*9
			t.append_array([source.decode_s16(p+3),source.decode_s16(p+5),source[p+7],source[p+8],source.decode_u32(p)&0xffffff])
		if kind==2:
			_triangle(t,1,6,11,-1,128,-1,-4)
			_triangle(t,6,11,16,-1,128,-1,-4)
		else:
			_polygon(t)
		_clear_plane()
	_ordered.clear()
	framebuffer_texture = false


func _lit_face(t: Array, fade: int, clear := -1, repeats := 0) -> void:
	if t.size()==3:
		_dot(t[0],t[1],t[2])
		return
	if repeats:
		_repeat(repeats)
		_lit_face(t,fade,clear)
		_repeat(0)
		return
	# What only adds its light needs no mask to fade. The other faces that
	# let the arena show through fade like solid ones.
	if clear==1 or (clear>=0 and (fade<0 or fade>=128)):
		average_texture = clear==0
		additive = clear==1
		subtract_texture = clear==2
		quarter_texture = clear==3
		_polygon(t)
		average_texture = false
		additive = false
		subtract_texture = false
		quarter_texture = false
		return
	# Subtract the white mask before adding this primitive.
	if fade>=0:
		shadow_level = fade
		_polygon(t)
		shadow_level = -1
		additive = true
	_polygon(t)
	if fade>=0:
		additive = false


# One pixel that adds its light.
func _dot(color: int, x: int, y: int) -> void:
	if hd:
		hd.fill(Rect2(x,y,1,1),rgb(color),FMHdList.Blend.ADD)
	if x<0 or x>319 or y<0 or y>239:
		return
	var dst := pixels[y*320+x]
	pixels[y*320+x] = mini(31,(dst&31)+(color&31))|mini(992,(dst&992)+(color&992))|mini(31744,(dst&31744)+(color&31744))


# Use the measured motion of each side. For a new pairing switch
# references at the middle of the pan, away from either close-up.
func _director() -> bool:
	if not focus.is_empty():
		return true
	for rig in rigs:
		var path := Motion.new()
		if not path.load_card(rig.model_id):
			focus.clear()
			return false
		focus.append(path)
	if rigs.size()==2 and rigs[0].model_id==558 and rigs[1].model_id!=9:
		var back: Array = RETURN_PATHS[rigs[1].model_id]
		var motion := Motion.new()
		if not motion.decode(back[1],back[0]):
			focus.clear()
			return false
		focus.append(motion)
	if not rigs.is_empty():
		particles.prepare(rigs[0].model_id)
	return not focus.is_empty()


func directions() -> Vector3i:
	if rigs.is_empty() or not _director():
		return Vector3i.ZERO
	if finale and not finale.opening.is_empty():
		var path := finale.opening
		return Vector3i(path[0],path[1],path[2])
	var a: Array = focus[0].info
	if rigs.size()==1:
		return Vector3i(a[3],0,0)
	var b: Array = focus[1].info
	if focus.size()==3:
		return Vector3i(a[3],b[6],b[7]+focus[2].frames)
	var pan: int = a[4]
	var closeup: int = a[5]
	if rigs[1].model_id!=9:
		pan = (a[4]+b[6]+1)/2
		closeup = b[7]
	return Vector3i(a[3],pan,closeup+a[0]-48-a[3]-a[4]-a[5])


func _idle(index: int, age: int) -> void:
	var rig := rigs[index]
	rig.sample(FMMonsterRig.IDLE,posmod(age,maxi(1,rig.lengths[FMMonsterRig.IDLE])),-1,FMMonsterRig.IDLE,index==1)


# Entries whose first channel has no moving idle key. These ages use
# the moving tracks at phase 6 and 9 respectively (versus 009 / 558).
const IDLE_ENTRY := {
	11:[82,94],73:[134,9],76:[20,28],77:[29,37],105:[16,27],128:[31,41],
	157:[26,43],167:[57,2],171:[69,84],172:[70,82],177:[37,2],180:[30,46],
	189:[29,43],193:[29,51],233:[32,51],235:[47,65],249:[27,44],258:[28,52],
	261:[27,49],287:[40,13],393:[120,2],566:[123,29],568:[9,39],569:[18,48],
	573:[5,36],582:[21,50],588:[17,51],591:[48,10],593:[28,10],594:[20,54],
	598:[19,54],625:[14,49],
}
# Repeated ordering buffer before phase 6. Measure from -48, not the
# previous render, so seeking and parallel workers yield the same pose.
const REVEAL_HOLDS := {
	30:[8,11,14,17],42:[10,13,16],58:[12,15,18,21],
	59:[2,5,8,11,14,17,20,23,26,29],72:[10,13,16,19,22,25],128:[14,17],
	182:[18],183:[2,5,8,11,14,17,20,23],229:[0,3,6,9,12,15,18,21,24],
	237:[2,5,8,11,14,17,20,23,26,29],253:[12,15,18],362:[2,5,8,11,14,17,20,23,26,29],
	364:[13,16,19],366:[2,5,8,11,14,17,20,23,26,29],563:[7,10,13,16,19,22],
	564:[0,3,6,9,12,15,18,21,24,27],582:[14,17],616:[1,4,7,10,13,16,19,22,25],
	619:[2,5,8,11,14,17,20,23,26,29],628:[15,18],701:[13,16,19],
	707:[6,9,12,15,18,21,24],708:[7,10,13,16,19],711:[15,18],
	722:[15,18],
}


func summon_entry(slot: int) -> int:
	var id := rigs[slot].model_id
	var entry: int = focus[0].info[8]
	if slot==1:
		entry = focus[0].info[10] if id==9 else focus[1].info[9]
	if finale and not finale.opening.is_empty():
		entry = finale.opening[3+slot]
	if entry<0 and IDLE_ENTRY.has(id):
		entry = IDLE_ENTRY[id][slot]
	return entry


# Before the summon some rigs repeat a reveal field. Use the same
# position for motion and sound, even on a seek or skipped frame.
func reveal_age(slot: int, tick: int, entry: int) -> int:
	var age := entry+tick+1
	if slot==0 and tick<0 and REVEAL_HOLDS.has(rigs[slot].model_id):
		for hold in REVEAL_HOLDS[rigs[slot].model_id]:
			if tick+48<=hold:
				age += 1
	return age


func _summoning(slot: int, tick: int, entry: int) -> void:
	var rig := rigs[slot]
	if entry<0 and IDLE_ENTRY.has(rig.model_id):
		entry = IDLE_ENTRY[rig.model_id][slot]
	var end := rig.lengths[FMMonsterRig.SUMMON]
	if tick>0 and tick<end:
		rig.sample(FMMonsterRig.SUMMON,tick,entry,FMMonsterRig.IDLE,slot==1)
		return
	var age := reveal_age(slot,tick,entry) if tick<=0 else tick-end
	# Preserve the wrap tick for shorter bones. The main channel
	# returns to zero while a shorter one may still be mid-stride.
	var period := maxi(1,rig.lengths[FMMonsterRig.IDLE])
	var local := posmod(age,period)
	if local==0 and (tick<=0 or age>0):
		local = period
	rig.sample(FMMonsterRig.IDLE,local,-1,FMMonsterRig.IDLE,slot==1,{},-1,Transform3D.IDENTITY,false,tick<=0)


func _directed_pose(slot: int, level := -1, moving_light := false) -> void:
	var light: Array[Basis] = []
	if not moving_light and level<0:
		light = _idle_lights[slot]
	_draw_model(slot,FMMonsterRig.IDLE,0,true,-2,light,level)


func _direct_camera(age: int, lengths: Vector3i) -> void:
	if finale and not finale.opening.is_empty():
		finale.entrance.stage(self,stage_mesh,age+48)
		return
	var lead: Array = focus[0].info
	var pan := age-lengths.x
	var change := pan-lengths.y
	if pan<0 or rigs.size()==1 or rigs[1].model_id==9:
		focus[0].stage(self,stage_mesh,age+48)
		return
	var reverse: Array = focus[1].info
	if change>=reverse[7] and focus.size()==3:
		focus[2].stage(self,stage_mesh,change-reverse[7])
	elif change>=reverse[7]:
		focus[0].stage(self,stage_mesh,lead[0]+change-lengths.z)
	elif pan*2<lengths.y and rigs[0].model_id!=558:
		focus[0].stage(self,stage_mesh,48+lengths.x+pan*lead[4]/lengths.y)
	else:
		var index: int = pan*reverse[6]/lengths.y if change<0 else reverse[6]+change
		focus[1].stage(self,stage_mesh,reverse[0]+index)


# One monster as a picture shows it, counted from the first of the reveal.
func _pose(slot: int, f: int, lengths: Vector3i) -> void:
	var rig := rigs[slot]
	var t := f-INTRO-lengths.x-lengths.y-lengths.z
	if t<0 or rigs.size()==1:
		var age := f-INTRO-1
		if slot==1:
			age -= lengths.x+lengths.y
		var entry := summon_entry(slot)
		if _summon_sort and slot==0 and REVEAL_HOLDS.has(rig.model_id) and f<=INTRO:
			var pose := opening.reveal_tick(f+opening_shift)
			entry += pose-47-reveal_age(0,age,0)
		_summoning(slot,age,entry)
	elif finale:
		finale.sample(rig,slot,t)
	elif slot==1:
		_idle(1,t+lengths.z-rig.lengths[FMMonsterRig.SUMMON])
	elif t<rig.lengths[FMMonsterRig.ATTACK]:
		rig.sample(FMMonsterRig.ATTACK,t,focus[0].info[11])
	else:
		_idle(0,t-rig.lengths[FMMonsterRig.ATTACK])


# Workers can receive any subsequence of the timeline. Fill only the
# missing span samples, then restore the requested pose even on a rewind.
# No framebuffer, effect, or game state is advanced while filling a gap.
func _pose_shadow(slot: int, index: int, lengths: Vector3i, opacity := -1) -> void:
	var start := REVEAL if slot==0 else INTRO+1+lengths.x
	var contact_start := INTRO+lengths.x+lengths.y+lengths.z
	var history: Array = _shadow_history[slot]
	var rig := rigs[slot]
	var first := start+history.size()
	for f in range(mini(index,first),index+1):
		_pose(slot,f,lengths)
		if f>=first:
			var previous: Vector2i = Vector2i.ZERO if history.is_empty() else history[-1]
			history.append(Stage.shadow_span(rig,previous))
			if glows[slot]:
				glows[slot].follow(rig.bones,_moves(f-contact_start))
	if rig.model_id==FLAMING:
		var t := index-contact_start
		_flame_base[slot] = rig.bones[1].origin
		_flame_step = finale.step(t) if finale and t>=0 else t
	if glows[slot]:
		_show_glow(slot,index-contact_start,contact_start,index-start)
	stage_mesh.shadow(self,rig,slot==1,history[index-start],128 if opacity<0 else opacity)


# Age zero is the first command of the attacker's summon. The GPU
# consumes the preceding pose. All samples are stateless for seeking.
func directed(index: int) -> Image:
	if not _director():
		return frame(0,FMMonsterRig.SUMMON,index-INTRO)
	var time := index
	if time<=INTRO+opening_shift and not opening:
		opening = Summon.new()
		if not opening.prepare(rigs[0].model_id):
			opening = null
			return frame(0,FMMonsterRig.SUMMON,index-INTRO)
	if time<REVEAL+opening_shift:
		opening.stage(self,time)
		if time<79:
			return image()
		var level := opening.opacity(time)
		_summon_sort = level>0
		opening.draw(self,time)
		if _summon_sort:
			# Slow reveals can begin before the 48-tick bone survey.
			# Follow the effect clock back to the first visible idle.
			var elapsed := level/4-opening.opacity(opening.approach)/4
			var rig := rigs[0]
			var first := reveal_age(0,-48,summon_entry(0))
			_summoning(0,0,first+elapsed-1)
			stage_mesh.shadow(self,rig,false,Stage.shadow_span(rig,Vector2i.ZERO),level)
			_directed_pose(0,level)
			opening.flush(self)
			_summon_sort = false
		return image()
	index -= opening_shift
	var age := index-INTRO-1
	var lengths := directions()
	_torch(age)
	if index<=INTRO:
		torch = opening.params[opening.params.size()-48+index-REVEAL]
	_direct_camera(age,lengths)
	torch = 0
	var reveal := index<=INTRO
	_summon_sort = reveal
	var opacity := -1
	if reveal:
		opening.draw(self,time)
		opacity = opening.opacity(time)
	var defender := age-lengths.x-lengths.y
	var both := rigs.size()==2 and age>=lengths.x
	_pose_shadow(0,index,lengths,opacity)
	if both:
		_pose_shadow(1,index,lengths)
	var far := 0 if camera_space.basis.z.z>0 else 1
	for slot in [far,1-far]:
		if slot==0:
			_directed_pose(0,opacity,age>=-1 and defender<0)
		elif both:
			_directed_pose(1)
	if reveal:
		opening.flush(self)
		_summon_sort = false
	return image()


func prepare_finish(winner: int) -> bool:
	_shadow_history = [[],[]]
	for glow in glows:
		if glow:
			glow.restart()
	finale = null
	if rigs.size()!=2 or not _director():
		return false
	var path := Finish.new()
	if not path.prepare(rigs[0].model_id,rigs[1].model_id,winner):
		return false
	finale = path
	return true


# A monster begins to move as soon as it has been read from the disc, the
# attacker first. Its age when the entrance begins depends only on itself:
# a little under 274 steps, less the further back on the disc it lies. The
# recordings have the same age, but without the full turns of the motion.
const OLDEST := 273.4
const YOUNGER := 0.02513


# Pictures of the empty arena before the first with number zero.
func lead() -> int:
	return Flight.lead(field)


# Steps from the first of the arena to the first of the attacker's entrance.
# Some models hold a picture back, which does not count.
func arrival() -> int:
	var held: int = REVEAL_HOLDS.get(rigs[0].model_id,[]).size()
	return INTRO+opening_shift+1-held+Flight.lead(field)


func _arrived(slot: int) -> int:
	var id := rigs[slot].model_id
	# In the dark arena both have longer to wait.
	var late := lead()-Flight.LEAD
	var entry := summon_entry(slot)
	if finale and not finale.opening.is_empty():
		entry -= late
	var period := maxi(1,rigs[slot].lengths[FMMonsterRig.IDLE])
	return late+entry+period*roundi((OLDEST-YOUNGER*FMMonsterRig.place(id)-entry)/period)


# Steps from the attacker's arrival to the defender's: the time to read one
# model, and to move from the end of the first to the start of the second.
# Within half a minute of the disc the drive needs no long move. This gives
# 65 of 100 measured battles exactly and 93 of 100 to within a step.
const READING := 155.4
const MOVING := 0.0508
const NEAR := 8
const NEARBY := 17.0


func _reading() -> int:
	var way := absi(FMMonsterRig.place(rigs[1].model_id)-FMMonsterRig.place(rigs[0].model_id)-1)
	return ceili((READING+MOVING*way-(NEARBY if way<=NEAR else 0.0))/2.0)


# Every battle is worked out from both cards. The recordings remain as
# the reference that the tests hold it against.
func prepare_live(winner: int, seed := 0) -> bool:
	_shadow_history = [[],[]]
	finale = null
	if rigs.size()!=2 or not _director():
		return false
	ignite(seed if seed else FIRST_FIRE)
	var path := Finish.new()
	# How far both are into their idle motion when the entrance begins.
	var first := _arrived(0)
	var ages := Vector2i(summon_entry(0)+lead()-Flight.LEAD,first-_reading())
	path.flames = flames
	path.terrain = field
	path.arrival = arrival()+Flight.MOVED
	path.holds = REVEAL_HOLDS.get(rigs[0].model_id,[])
	if not path.prepare_live(rigs,winner,focus[0],ages,seed):
		return prepare_finish(winner)
	finale = path
	return true


# Draw the preceding picture and keep it as the neighboring framebuffer.
# That one sits in the second buffer, beside a font page, so one step back
# is always enough.
func _keep_beside(draw: Callable, tick: int) -> void:
	beside = PackedInt32Array()
	if _drawing_beside:
		return
	_drawing_beside = true
	draw.call(tick)
	_drawing_beside = false
	beside = pixels.duplicate()


func resolution(t: int) -> Image:
	var meta: Array = finale.meta
	var winner: int = meta[Finish.WINNER]
	var end := finale.length()
	var shown := finale.shown(t)
	t = shown.x
	var effect_tick := shown.y
	var replying := shown.z==1
	var projected := finale.counter if replying else finale.strike
	if projected.needs_previous(effect_tick):
		_keep_beside(resolution,t-1)
	var flash: int = t-meta[Finish.VANISH] if meta[Finish.VANISH]>=0 else -1
	var closing: int = t-meta[Finish.FADE]
	var lengths := directions()
	var index := INTRO+lengths.x+lengths.y+lengths.z+t
	_torch(lengths.x+lengths.y+lengths.z+t)
	if projected.hides_stage(effect_tick):
		_camera(finale.camera.keys,clampi(t,0,finale.camera.frames-1)*32)
		clear()
	else:
		finale.camera.stage(self,stage_mesh,t)
	torch = 0
	var measured := projected.ticks>0
	var layered: bool = measured and projected.enqueue(self,effect_tick,finale.aim(effect_tick,replying,camera_space,t))
	if layered:
		# A spell's own backdrop fills the last bucket of the ordering
		# table: over the arena, but under both shadows.
		framebuffer_texture = true
		_ordered.sort_custom(func(a,b):return a[0]>b[0])
		var painted := 0
		while painted<_ordered.size() and projected.behind_shadows(_ordered[painted][2]):
			projected.paint(self,_ordered[painted][2])
			painted += 1
		_ordered = _ordered.slice(painted)
		framebuffer_texture = false
	# After a tie the defender dissolves in the time in which a victor
	# would fade. A shield is given up before its bearer and the attacker.
	var lights := finale.flare
	if winner==2 and closing>=0:
		lights = finale.second
		flash = closing
	var opacity := [-1,-1]
	for slot in 2:
		if winner==Finish.GUARDED:
			var since: int = t-meta[Finish.LIGHT if slot==1 else Finish.FADE]
			if since>=0:
				opacity[slot] = maxi(0,126-2*since)
		elif winner==2 and slot==1 and closing<0:
			pass
		elif winner==2 and slot==0 and closing>=0:
			opacity[slot] = 0
		elif slot!=winner:
			if flash>=0:
				opacity[slot] = lights.opacity(flash)
		elif closing>=0:
			opacity[slot] = maxi(0,128-2*closing)
		if flash<0 and closing<0 and opacity[slot]<0:
			opacity[slot] = finale.veil(slot,t)
		if opacity[slot]!=0:
			_pose_shadow(slot,index,lengths,opacity[slot])
	var far := 0 if camera_space.basis.z.z>0 else 1
	var fx := finale.effects if finale.extended else particles
	# Extended packets came from the other ordering table one arena
	# tick later than the corresponding camera keys.
	var particle_tick := t+1 if finale.extended else t
	if not measured:
		fx.draw(self,particle_tick,false)
	var dissolve: bool = flash>=0 and lights!=null and flash<maxi(lights.clock.size(),lights.halo_count)
	var shielded := false
	if finale.shield and winner==Finish.GUARDED:
		var ward := finale.ward(t)
		shielded = finale.shield.enqueue(self,Vector3i(ward[2],ward[3],ward[4]),ward[0],ward[1])
	framebuffer_texture = dissolve or layered or shielded
	for slot in [far,1-far]:
		if opacity[slot]!=0:
			_directed_pose(slot,opacity[slot])
	if dissolve:
		lights.enqueue(self,flash)
		lights.queue_halo(self,flash)
	if dissolve or layered or shielded:
		_ordered.sort_custom(func(a,b):return a[0]>b[0])
		for item in _ordered:
			if item[1]==4:
				surface = rigs[item[3]].data
				surface_base = item[4]
				surface_8bit = item[5]
				_lit_face(item[2],item[6],item[7],item[8])
			elif item[1]==7:
				projected.paint(self,item[2],item[3] if item.size()>3 else PackedInt32Array())
			elif item[1]==8:
				Finish.Shield.paint(self,item)
			else:
				lights.paint(self,item)
		_ordered.clear()
		framebuffer_texture = false
		if layered and not _drawing_beside:
			# Lens sampling needs the high bit only during this draw.
			for i in pixels.size():
				pixels[i] &= 0x7fff
	if not measured:
		fx.draw(self,particle_tick,true)
	if not measured and not finale.extended and rigs[0].model_id==558 and t<rigs[0].lengths[FMMonsterRig.ATTACK]:
		_ribbons(t/float(rigs[0].lengths[FMMonsterRig.ATTACK]),rigs[0])
	elif not measured and not finale.extended and rigs[0].model_id==9 and particles.ticks==0 and t<201:
		_beam(t)
	if replying and not measured and not finale.extended and rigs[1].model_id==9:
		_beam(t-meta[Finish.RETURN])
	if t>=end-26:
		_fade_stage(t-end+26,true)
	return image()


func contact(tick: int) -> Image:
	if finale:
		return resolution(tick)
	var info: Array = focus[0].info
	var start: int = info[0]+info[1]
	var lengths := directions()
	_torch(lengths.x+lengths.y+lengths.z+tick)
	focus[0].stage(self,stage_mesh,start+mini(tick,info[2]-1))
	torch = 0
	var attacker := rigs[0]
	for slot in 2:
		_pose_shadow(slot,INTRO+lengths.x+lengths.y+lengths.z+tick,lengths)
	var far := 0 if camera_space.basis.z.z>0 else 1
	particles.draw(self,tick,false)
	for slot in [far,1-far]:
		_directed_pose(slot)
	particles.draw(self,tick,true)
	if attacker.model_id==9 and particles.ticks==0:
		_beam(tick)
	elif attacker.model_id==558:
		_ribbons(tick/float(attacker.lengths[FMMonsterRig.ATTACK]),attacker)
	return image()


func cross_arena(tick: int) -> Image:
	var index := clampi(tick,0,PAN.size()-1)
	_sweep(268+index)
	for slot in 2:
		if (index<=12 and slot==0) or (index>=11 and slot==1):
			_draw_model(slot,FMMonsterRig.IDLE,index,false,index)
	return image()


func strike(slot: int, tick: int, cut: int, impact: int) -> Image:
	var attacker := rigs[slot]
	if tick<cut:
		var after := tick-attacker.lengths[FMMonsterRig.ATTACK]
		if after>=0:
			_draw_model(slot,FMMonsterRig.IDLE,after%maxi(1,attacker.lengths[FMMonsterRig.IDLE]))
		else:
			_draw_model(slot,FMMonsterRig.ATTACK,tick)
	else:
		_draw_model(1-slot,FMMonsterRig.HIT,maxi(tick-impact,0))
	if attacker.model_id==558:
		_ribbons(tick/float(attacker.lengths[FMMonsterRig.ATTACK]),attacker)
	elif attacker.model_id==9:
		_beam(tick)
	return image()


func frame(slot: int, clip: int, tick: float, calibrated := false) -> Image:
	var rig := rigs[slot]
	var death := clip==FMMonsterRig.DEFEAT
	var age := int(tick)-rig.lengths[clip]
	if death and age>=90:
		_stage(false)
	else:
		_draw_model(slot,clip,tick,calibrated)
	if death and age>=0:
		_dissolve(age)
	if clip==FMMonsterRig.ATTACK and rig.model_id==558:
		_ribbons(tick/rig.lengths[clip],rig)
	if clip==FMMonsterRig.ATTACK and rig.model_id==9:
		_beam(int(tick))
	return image()


# Integer reciprocal for a projection distance of 300. Clamp overflow
# before the normalized lookup and two refinement steps.
static func _perspective(z: int) -> int:
	if z<=150:
		return 131071
	var n := 300
	while z<32768:
		z <<= 1
		n <<= 1
	var index := (z-32704)>>7
	var u := clampi(((262144/(index+256)+1)>>1)-257,0,255)+257
	var d := (33554560-z*u)>>8
	d = (128+d*u)>>8
	return mini(131071,(n*d+32768)>>16)


# 0x1ff648 and 0x1ff668. The game divides each world basis by
# its largest absolute component (not its column lengths). Truncate
# toward zero before multiplying by the three Q12 light directions.
# A bone that is shrunk to nothing is lit as if it had never turned.
static func _lighting(bones: Array[Transform3D], turn := Basis.IDENTITY) -> Array[Basis]:
	var out: Array[Basis] = []
	for bone in bones:
		var m := turn*bone.basis
		var peak := 0
		for c in 3:
			var v := Vector3i((m[c]*4096.0).round())
			peak = maxi(peak,maxi(absi(v.x),maxi(absi(v.y),absi(v.z))))
		if peak==0:
			m = Basis.IDENTITY
			peak = 4096
		for c in 3:
			var v := Vector3i((m[c]*4096.0).round())*4096/peak
			m[c] = Vector3(
				(-2000*v.x-3333*v.y-1333*v.z)>>12,
				(2000*v.x-3333*v.y+1333*v.z)>>12,
				(4104*v.y)>>12)
		out.append(m)
	return out


static func _model_light(matrix: Basis, normal: Vector3, level := 128) -> int:
	return mini(255,(_intensity(matrix,normal)*level)>>12)


# The GTE's light sum, 32 times finer than a displayed level.
static func _intensity(matrix: Basis, normal: Vector3) -> int:
	var e := (matrix*normal).floor().max(Vector3.ZERO)
	return 2048+((int(e.x+e.y)*2056+int(e.z)*1028)>>12)


func _draw_model(slot: int, clip: int, tick: float, calibrated := false, pan := -1, light: Array[Basis] = [], fade := -1) -> void:
	var rig := rigs[slot]
	var attack := clip==FMMonsterRig.ATTACK
	var reveal := clip==FMMonsterRig.SUMMON and tick<0
	var age := clampi(INTRO+int(tick),0,INTRO)
	if reveal and age<REVEAL:
		_sweep(age)
		if age>=79:
			_entrance_fx(age)
		return
	if reveal and pan!=-2:
		_sweep(age)
	elif pan==-1:
		_stage(attack)
	if reveal and pan!=-2:
		_entrance_fx(age)
	var background := pixels.duplicate() if reveal and age<251 and pan!=-2 else PackedInt32Array()
	if pan!=-2:
		var phase := float((age-7)%maxi(1,rig.lengths[FMMonsterRig.IDLE])) if reveal else tick
		rig.sample(FMMonsterRig.IDLE if reveal else clip,maxf(phase,0),-1,FMMonsterRig.IDLE,pan==-2 and slot==1)
	var camera := ATTACK if attack else SUMMON
	if rig.model_id==558 and clip in [FMMonsterRig.IDLE,FMMonsterRig.ATTACK,FMMonsterRig.SUMMON] and is_zero_approx(angle):
		calibrated = true
	var center: Vector3 = centers[rig]
	var factor: float = scales[rig]
	if rig.model_id==9:
		factor = 1.0
	var turn := Basis(Vector3.UP,angle)
	# Track moving bounds so lunges remain visible for large and small rigs.
	var bounds := AABB(rig.bones[0].origin,Vector3.ZERO)
	var positions := PackedVector3Array()
	if pan!=-2:
		positions.resize(rig.vertices.size())
		for i in rig.vertices.size():
			var pos := rig.bones[rig.owners[i]]*rig.vertices[i]
			positions[i] = pos
			bounds = bounds.expand(pos)
		var follow := bounds.get_center()
		center = follow+(center-follow).limit_length(60.0/factor)
		factor = minf(factor,485.0/maxf(1,bounds.get_longest_axis_size()))
	if rig.model_id==9 and pan!=-2:
		_aura(rig,int(tick),PAN[pan][slot] if pan>=0 else Vector3(162,117,47))
	if light.is_empty():
		light = _lighting(rig.bones,turn)
	var coords := PackedVector3Array()
	var shades := PackedInt32Array()
	coords.resize(rig.vertices.size())
	shades.resize(rig.vertices.size())
	# The measured projection uses a 300-unit screen distance. Compose
	# the camera with each joint before transforming any vertices.
	var view: Array[Transform3D] = []
	if pan==-2:
		for bone in rig.bones:
			view.append(FMMonsterRig._compose(camera_space,bone))
	for i in rig.vertices.size():
		if pan==-2:
			var p := (view[rig.owners[i]]*rig.vertices[i]).floor()
			var scale := _perspective(int(p.z))
			coords[i] = Vector3(aim.x+(int(p.x)*scale >> 16),aim.y+(int(p.y)*scale >> 16),p.z)
		else:
			var pos := positions[i]
			if not calibrated:
				pos = turn*((pos-center)*factor)+(Vector3(-55,-350,550) if attack else Vector3(0,-365,550))
			var projected := camera*Vector4(pos.x,pos.y,pos.z,1)
			var distance := maxf(1,projected.z)
			coords[i] = Vector3(roundf(projected.x/distance),roundf(projected.y/distance),projected.z)
		if not lamps.is_empty():
			var e := (light[rig.owners[i]]*rig.normals[i]).floor().max(Vector3.ZERO)
			shades[i] = mini(255,lamps[0]+((int(e.x)*lamps[1]+int(e.y)*lamps[2]+int(e.z)*lamps[3])>>12))
			continue
		shades[i] = _model_light(light[rig.owners[i]],rig.normals[i],128 if fade<0 else fade)
	if (reveal and pan!=-2) or pan>=0:
		var target := Vector2(148,108)
		var zoom := 1.0
		if pan>=0:
			var key: Vector3 = PAN[pan][slot]
			target = Vector2(key.x,key.y)
			zoom = key.z/(85.0 if slot==0 else 47.0)
		else:
			target.y += 6*cos((age-247)*TAU/30.0)
		var rect := Rect2(Vector2(coords[0].x,coords[0].y),Vector2.ZERO)
		for v in coords:
			rect = rect.expand(Vector2(v.x,v.y))
		var from := rect.get_center()
		for j in coords.size():
			coords[j].x = roundf(target.x+(coords[j].x-from.x)*zoom)
			coords[j].y = roundf(target.y+(coords[j].y-from.y)*zoom)
	var visible := []
	for index in rig.faces.size():
		var face: Array = rig.faces[index]
		var vs: PackedInt32Array = face[0]
		var a := coords[vs[0]]
		var b := coords[vs[1]]
		var c := coords[vs[2]]
		var hidden := (b.x-a.x)*(c.y-a.y)<=(b.y-a.y)*(c.x-a.x)
		if hidden and face[6]:
			var d := coords[vs[3]]
			hidden = (c.x-b.x)*(d.y-b.y)>=(c.y-b.y)*(d.x-b.x)
		# The victory overlay submits both sides of 009 even during
		# the blended exit. Hiding the back faces brightens its skull.
		var double_sided := pan==-2 and fade>=0 and slot==1 and framebuffer_texture
		if hidden and not double_sided and not face[5]:
			continue
		# At the 300-unit camera distance the perspective divider
		# saturates at z <= 150. The arena rejects the whole face.
		var near_z := minf(a.z,minf(b.z,c.z))
		if pan==-2:
			if near_z<=150 or (vs.size()==4 and coords[vs[3]].z<=150):
				continue
		elif near_z<24:
			continue
		# Quantized ordering table; later inserts win ties and draw first.
		var total := int(a.z+b.z+c.z)
		var depth := (total*341)>>12
		if vs.size()==4:
			depth = (total+int(coords[vs[3]].z))>>4
		visible.append([(depth<<20)+index,face])
	if pan==-2 and _flame_base[slot]!=null:
		_flames(visible,slot,128 if fade<0 else fade)
		_flame_base[slot] = null
	if pan==-2 and slot<glows.size() and glows[slot] and glows[slot].shown:
		glows[slot].enqueue(self,visible,rig.bones,_glow_picture[slot],128 if fade<0 else fade)
	if not framebuffer_texture and not _summon_sort:
		visible.sort_custom(func(a,b): return a[0]>b[0])
	surface = rig.data
	for part in visible:
		var face: Array = part[1]
		var page: int = face[3]
		var clut: int = face[2]
		var t := []
		if part.size()>2:
			surface_base = 0x49800
			surface_8bit = false
			t = part[2]
		elif clut>=0:
			surface_base = 0x30000+((page&15)-10)*32768
			surface_8bit = bool(page&128)
			t.append(0x48000+(clut>>6)*512+((clut&63)-40)*32)
		else:
			surface_base = -1
			var flat: int = face[4]
			t.append(((flat>>3)&31)|((flat>>6)&992)|((flat>>9)&31744)|32768)
		var vs: PackedInt32Array = face[0]
		for j in vs.size():
			var p := coords[vs[j]]
			var uv: Vector2 = face[1][j]
			t.append_array([int(p.x),int(p.y),int(uv.x),int(uv.y),shades[vs[j]]])
		if _summon_sort:
			_ordered.append([part[0],4,t,slot,surface_base,surface_8bit,fade,face[7],face[8]])
		elif framebuffer_texture:
			# The model's projected Z bucket starts at OT index 366.
			_ordered.append([part[0]+(366<<20)+(slot<<16),4,t,slot,surface_base,surface_8bit,fade,face[7],face[8]])
		else:
			_lit_face(t,fade,face[7],face[8])
	if reveal:
		if not background.is_empty():
			var amount := age-REVEAL+1
			for index in pixels.size():
				var before := background[index]
				var after := pixels[index]
				if before==after:
					continue
				var blend := 0
				for shift in [0,5,10]:
					var a: int = (before>>shift)&31
					var b: int = (after>>shift)&31
					blend |= ((a*(32-amount)+b*amount)>>5)<<shift
				pixels[index] = blend
			if hd:
				hd.collapse(self)
		if pan!=-2:
			_entrance_fx(age,false)


# 009 burns. Sixteen squares of 192 units face the camera around its skull.
# Each shows one of eight pictures of a flame, the next on every step, and
# rises 25 units with it. Where they burn is drawn anew for every battle:
# two angles, how far out, and a first picture.
const FLAMING := 9
const FLAMES := 16
const FIRST_FIRE := 0x547d8954
const FLAME_FACE := [[],[],0,0,0,true,false,1,0]
var flames := [PackedInt32Array(),PackedInt32Array()]
var flame_clock := 2
# Set for each picture that has no recorded flames.
var _flame_base := [null,null]
var _flame_step := 0
# The lights that 417 and 142 carry around, or null.
var glows := [null,null]
var _glow_picture := [0,0]


func ignite(seed: int, clock := 2) -> void:
	flame_clock = clock
	flames = []
	var noise := seed&0xffffffff
	for slot in rigs.size():
		var spots := PackedInt32Array()
		if rigs[slot].model_id==FLAMING:
			for i in FLAMES:
				var drawn := []
				for j in 4:
					noise = (noise*0x41c64e6d+12345)&0xffffffff
					drawn.append((noise>>16)&0x7fff)
				var out: int = drawn[2]%200
				var height := _turned(drawn[0]&4095)
				var around := _turned(drawn[1]&4095)
				var wide := out*height.x/4096
				spots.append_array([wide*around.x/4096,wide*around.y/4096,out if slot==0 else -out,(drawn[3]>>8)&7])
		flames.append(spots)
	glows = [null,null]
	_shadow_history = [[],[]]
	for slot in rigs.size():
		if Glow.carries(rigs[slot].model_id):
			glows[slot] = Glow.new(rigs[slot].model_id,slot,noise)
			noise = glows[slot].noise


## Another picture of the same battle burns alike.
func burn_like(source: FMMonsterArena) -> void:
	flames = source.flames
	flame_clock = source.flame_clock
	glows = source.glows.map(func(glow): return glow.twin() if glow else null)


# Whether a step of the original begins with this picture of the battle.
func _moves(t: int) -> bool:
	return t<=0 or not finale or finale.step(t)!=finale.step(t-1)


func _show_glow(slot: int, t: int, contact_start: int, picture: int) -> void:
	var clock := (finale.step(t) if finale and t>=0 else t)+contact_start-(REVEAL if slot==0 else INTRO)
	var since := [-1000,-1000]
	if finale and t>=0:
		var meta: Array = finale.meta
		var blow: int = meta[Finish.IMPACT if slot==0 else Finish.RIPOSTE]
		if blow>=0:
			since[0] = finale.step(t)-finale.step(blow)
		if meta[Finish.WINNER] in [1-slot,2] and meta[Finish.FALL]>=0:
			since[1] = finale.step(t)-finale.step(meta[Finish.FALL])
	_glow_picture[slot] = picture
	glows[slot].show(clock,since[0],since[1])


# Cosine and sine of 1/4096 turns as the original finds them, by six
# halving turns and one straight step. They are off by up to 2 percent.
static func _turned(angle: int) -> Vector2i:
	var quarter := angle>>10
	var rest: int = [angle,2047-angle,angle-2048,4095-angle][quarter]
	var x := 0x9b7
	var y := 0
	for i in 6:
		var step := x>>i
		if rest>=0:
			x -= y>>i
			y += step
			rest -= [511,302,159,81,41,20][i]
		else:
			x += y>>i
			y -= step
			rest += [511,302,159,81,41,20][i]
	var cosine := x-(rest*y>>12)
	var sine := y+(rest*x>>12)
	return Vector2i(-cosine if quarter==1 or quarter==2 else cosine,-sine if quarter>1 else sine)


func _flames(visible: Array, slot: int, level: int) -> void:
	var spots: PackedInt32Array = flames[slot]
	for i in range(0,spots.size(),4):
		var picture := posmod(_flame_step+flame_clock+spots[i+3]+5*slot,8)
		var spot: Vector3 = _flame_base[slot]+Vector3(spots[i],spots[i+1]-25*picture,spots[i+2])
		var p := (camera_space.basis*spot).floor()+camera_space.origin
		var scale := _perspective(int(p.z))
		var left := clampi(aim.x+((int(p.x)-96)*scale>>16),-1024,1023)
		var right := clampi(aim.x+((int(p.x)+96)*scale>>16),-1024,1023)
		var top := clampi(aim.y+((int(p.y)-96)*scale>>16),-1024,1023)
		var bottom := clampi(aim.y+((int(p.y)+96)*scale>>16),-1024,1023)
		var u := 32*picture
		visible.append([((maxi(0,int(p.z))>>2)<<20)+0xeffff,FLAME_FACE,[0x49040,left,top,u,224,level,right,top,u+31,224,level,
			left,bottom,u,255,level,right,bottom,u+31,255,level]])


func _aura(rig: FMMonsterRig, tick: int, anchor: Vector3) -> void:
	surface = rig.data
	surface_base = 0x49800
	surface_8bit = false
	additive = true
	for i in FMArenaEffects.AURA.size():
		var p: Array = FMArenaEffects.AURA[i]
		var x := int(p[0])+roundi(14*sin((tick+i*7)*0.075))
		var y := int(p[1])+25+roundi(10*cos((tick+i*2)*0.065))
		var w: int = p[2]
		x = roundi(anchor.x+(x-162)*anchor.z/47)
		y = roundi(anchor.y+(y-117)*anchor.z/47)
		w = roundi(w*anchor.z/47)
		var u: int = (p[3]+32*(tick/3))%256
		_polygon([0x49040,x,y,u,224,128,x+w,y,u+31,224,128,x,y+w,u,255,128,x+w,y+w,u+31,255,128])
	additive = false


func _ribbons(progress: float, rig: FMMonsterRig) -> void:
	if progress<0.25 or progress>0.94:
		return
	surface = rig.data
	surface_base = 0x49800
	surface_8bit = false
	additive = true
	colored = true
	var planes := FMArenaEffects.CAST if progress<0.45 else (FMArenaEffects.BURST if progress<0.75 else FMArenaEffects.FADE)
	var span := clampf((progress-0.25)/0.2,0,1)*clampf((0.95-progress)/0.2,0,1)
	for i in ceili(planes.size()*span):
		var t := [0x49000]
		for j in 4:
			var p: Array = planes[i]
			var x := roundi(160+(p[5*j]-160)*span+sin(progress*24+j)*8)
			var y := roundi(120+(p[5*j+1]-120)*span+cos(progress*13+i)*9)
			t.append_array([x,y,p[5*j+2],p[5*j+3],p[5*j+4]])
		_polygon(t)
	colored = false
	additive = false


## The two 64x64 cells on the right of the shared effect page are
## quadrant textures. Mirror them about each emitter.
func _light_page(enabled: bool) -> void:
	surface = su
	surface_base = 0x6e000
	surface_8bit = enabled
	additive = enabled
	colored = enabled


func _flare(x: int, y: int, extent: int, tint: int, v := 0) -> void:
	for dx in [-extent,extent]:
		for dy in [-extent,extent]:
			_polygon([0x6d800,x+dx,y+dy,64,v,tint,x,y+dy,127,v,tint,
					x+dx,y,64,v+63,tint,x,y,127,v+63,tint])


func _beam(tick: int) -> void:
	if tick<34 or tick>=201:
		return
	var x := 160
	var y := 112
	_light_page(true)
	if tick<85:
		var span := clampi((tick-34)*5,1,180)
		for i in 16:
			var dir := Vector2.from_angle(tick*0.035+i*2.4)
			var tip := Vector2i(dir*span*(1.0+0.4*sin(i*8+tick*0.08)))
			var across := Vector2i(dir.orthogonal()*10)
			_polygon([0x6d800,x,y,126,0,0xff00ff,x+tip.x,y+tip.y,127,0,0,
				x+across.x/4,y+across.y/4,126,63,0xffffff,x+tip.x+across.x,y+tip.y+across.y,127,63,0])
	if tick>=75 and tick<146:
		var dir := Vector2.from_angle(PI if tick<85 else (tick-85)*0.07)
		var tip := Vector2i(dir*256)
		for width in [-20,20]:
			var w := Vector2i(dir.orthogonal()*width)
			_polygon([0x6d800,x+w.x,y+w.y,126,0,0xff00ff,x+tip.x+w.x,y+tip.y+w.y,127,0,0xff00ff,
					x,y,126,63,0xffffff,x+tip.x,y+tip.y,127,63,0xffffff])
	var extent := clampi(mini((tick-34)*2,(201-tick)*2),1,102)
	_flare(x,y,extent,0xff44ff)
	_flare(x,y,extent/2,0xffffff)
	_light_page(false)


func _dissolve(age: int) -> void:
	_light_page(true)
	for i in mini(24,age/2):
		var x := 15+(i*87)%290
		var y := 200+roundi(28*sin(i*2.4))
		var level := clampi(mini((age-i*2)*5,(DISSOLVE-age)*4),0,115)
		_flare(x,y,42+(i*31)%21,level*0x010101,64)
		var h := mini(240,6*(age-i*2))
		surface_base = -1
		var tint := (level/4)*0x010101
		_polygon([0xffff,x-5,y,0,0,tint,x+5,y,0,0,tint,x-5,y-h,0,0,0,x+5,y-h,0,0,0])
		surface_base = 0x6e000
	_light_page(false)
