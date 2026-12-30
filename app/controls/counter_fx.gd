extends "res://controls/strike_fx.gd"

## Projected packets relative to the first strike or turn in the camera.
## The two-byte depth follows the texture and blend bytes. The original
## ordering table puts effects before the models on depth ties.
const RETURN_FILE := "res://controls/counter_keys.fmfx"
const STRIKE_FILE := "res://controls/impact_keys.fmfx"
const RIBBON_FILE := "res://controls/ribbon_keys.fmfx"
## Where those packets stood in the arena, for battles that look at them
## through another camera: how far away each corner was, which the depth of
## a packet tells only roughly, and the packets beside the recorded picture.
const RETURN_PLACES := "res://controls/counter_places.fmfx"
const STRIKE_PLACES := "res://controls/impact_places.fmfx"
## What is known of a packet: nothing, that it turns to the camera, that it
## stands in the arena, that it stays on the screen.
enum {UNKNOWN,FACING,STANDING,GLASS}
## What a replay with other random numbers shows in place of the recording.
const REPLACED := 4
## From this depth on a packet lies behind all else, wherever it stands.
const BEHIND := 4000
## Some effects spread their lights over the opponent: how far each corner
## goes with its width, height and depth, in hundredths.
const WIDENED := 1<<31
var places := PackedByteArray()
## The size of the opponent in the recording, if anything depends on it.
var box := Vector3.ZERO
var _wide := 0
var _slot := 1
var _clock := 0


func load_defender(id: int) -> bool:
	return _load_track(id,1,RETURN_FILE,"FMC2")


func load_striker(id: int) -> bool:
	return _load_track(id,0,STRIKE_FILE,"FMH1")


func load_ribbons(defender: int) -> bool:
	return _load_track(defender,0,RIBBON_FILE,"FMR1")


func _load_track(id: int, slot: int, path: String, tag: String) -> bool:
	_slot = slot
	ticks = 0
	data.clear()
	places.clear()
	box = Vector3.ZERO
	_wide = 0
	if id<1 or id>722:
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!=tag:
		return false
	file.seek(4+16*id)
	var count := file.get_32()
	var size := file.get_32()
	var start := file.get_32()
	var length := file.get_32()
	var delay_size := count
	if count==0 or size<4*(count+1)+delay_size or size>32*1024*1024 or start+length>file.get_length():
		return false
	file.seek(start)
	data = file.get_buffer(length).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	if data.size()!=size or data.decode_u32(4*count)+4*(count+1)+delay_size!=size:
		data.clear()
		return false
	ticks = count
	_clock = size-count
	return true


# The places of the packets of the loaded track. The packets beside the
# picture are put behind the others.
func load_places(id: int) -> bool:
	places.clear()
	box = Vector3.ZERO
	_wide = 0
	if ticks==0 or id<1 or id>722:
		return false
	var file := FileAccess.open(RETURN_PLACES if _slot==1 else STRIKE_PLACES,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="FMP5":
		return false
	file.seek(4+16*id)
	var count := file.get_32()
	var size := file.get_32()
	var start := file.get_32()
	var length := file.get_32()
	if count!=ticks or size<8+12*(count+1)+2*count or size>32*1024*1024 or start+length>file.get_length():
		return false
	file.seek(start)
	var read := file.get_buffer(length).decompress(size,FileAccess.COMPRESSION_ZSTD)
	if read.size()!=size:
		return false
	var beside := read.decode_u32(4)
	var end := beside+read.decode_u32(8+8*count+4)
	if beside>size or end>size or read.decode_u32(0)&WIDENED==0 and end!=size:
		return false
	if read.decode_u32(0)&WIDENED:
		if end+8+4*(count+1)>size or end+8+4*(count+1)+read.decode_u32(end+8+4*count)!=size:
			return false
		_wide = end+8
		box = Vector3(read.decode_s16(end),read.decode_s16(end+2),read.decode_s16(end+4))
		read.encode_u32(0,read.decode_u32(0)&~WIDENED)
	_cuts.clear()
	for at in range(8+12*(count+1)+2*count+6*read.decode_u32(0),read.decode_u32(8),2):
		_cuts[read.decode_u16(at)] = true
	places = read
	_beside = data.size()
	data.append_array(read.slice(beside,end))
	return true


var _beside := 0
# Textures, kinds and a mark for what is not shaded, of lights that the
# original draws only beyond half its lens.
var _cuts := {}


## Whether anything is known of where the lights of a tick are.
func placed(tick: int) -> bool:
	if places.is_empty() or tick<0 or tick>=ticks:
		return false
	var row := 8+4*(ticks+1)+4*tick
	return places.decode_u32(12+4*tick)>places.decode_u32(8+4*tick) or places.decode_u32(row+4)>places.decode_u32(row)


## The step of the recording that a tick shows, counted from the launch on.
func step_of(tick: int) -> int:
	return places.decode_s16(8+12*(ticks+1)+2*clampi(tick,0,ticks-1))


# The middle of the opponent in the recording after a step.
func middle(step: int) -> Vector3:
	var at := 8+12*(ticks+1)+2*ticks+6*clampi(step,0,places.decode_u32(0)-1)
	return Vector3(places.decode_s16(at),places.decode_s16(at+2),places.decode_s16(at+4))


# Resolve a field directly so seeks and skipped frames never need a
# renderer history. Delays are relative to each side's own camera cut.
func display_tick(tick: int) -> int:
	if tick>=0 and tick<ticks:
		return maxi(0,tick-(data[_clock+tick]&127))
	return tick


func hides_stage(tick: int) -> bool:
	return tick>=0 and tick<ticks and bool(data[_clock+tick]&128)


## Refraction drawn in the first of the two framebuffers. Its right edge
## reads the second one, which still holds the previous picture.
func needs_previous(tick: int) -> bool:
	if tick<0 or tick>=ticks:
		return false
	var base := (ticks+1)*4
	var i := base+data.decode_u32(tick*4)
	var end := base+data.decode_u32(tick*4+4)
	while i<end:
		# Texture columns 192 and up of the second page lie past the edge.
		if data[i]&127==94:
			for corner in 4:
				if data[i+11+9*corner]>190:
					return true
		i += 18 if data[i]==0 else 40
	return false


# With an aim the packets are moved for a camera of their own.
func enqueue(arena, tick: int, aim = null) -> bool:
	if tick<0 or tick>=ticks:
		return false
	var base := (ticks+1)*4
	var i := base+data.decode_u32(tick*4)
	var end := base+data.decode_u32(tick*4+4)
	var first := i
	var queued := false
	var known := false
	var number := -1
	var met := {}
	if aim and placed(tick):
		aim.at = places.decode_u32(8+4*tick)
		known = true
		_open_wide(aim,tick)
	while i<end:
		number += 1
		var kind := UNKNOWN
		var spots := PackedVector3Array()
		var pull := UNPULLED
		var hub := Vector3.INF
		var limit: float = 0
		if known:
			var code := places.decode_s16(aim.at)
			kind = code&3
			aim.at += 2
			if code==REPLACED:
				i += 18 if data[i]==0 else 40
				continue
			if kind==FACING or kind==STANDING:
				spots = _spots(aim,i,_base(i)+2*(code>>4),kind==STANDING)
				if code&8:
					hub = _hub(aim,spots[0].z)
				if _cuts:
					limit = aim.HALF if _is_cut(i,kind) else 0.0
				pull = _pulls(aim,spots,kind) if code&4 else UNPULLED
				if aim.wide_at<aim.wide_end:
					pull = _spread(aim,number,pull,1 if kind==FACING else spots.size())
		var depth := _depth(i)
		var item := [((depth+366)<<20)+0xfffff-(i-first),7,i]
		var points := PackedInt32Array()
		if not spots.is_empty():
			points = aim.place(spots,depth,kind==FACING,pull,hub,limit)
			if points.is_empty():
				i += 18 if data[i]==0 else 40
				continue
		# At a depth of 0 or 1 a piece lies on the glass, like a flash of light
		# over the whole screen, and does not belong to the arena.
		elif aim and kind==UNKNOWN and depth>1 and depth<BEHIND and (data[i]&127<91 or data[i]&127>94):
			points = aim.corners(_corners(i),depth,aim.facing)
		if not points.is_empty():
			if data[i]!=0 and data[i]!=100:
				_join(met,i,points)
			item[0] += (points[-1]-depth)<<20
			item.append(points)
		queued = true
		arena._ordered.append(item)
		i += 18 if data[i]==0 else 40
	return (_enqueue_beside(arena,tick,aim,end-first,number+1) if known else false) or queued


# Faces that met in the recording go on meeting. Each is placed on its own,
# and a pixel more or less between them would show as a crack. Large faces may
# lie further apart.
func _join(met: Dictionary, i: int, points: PackedInt32Array) -> void:
	var count := _count(i)
	var room := Rect2i(data.decode_s16(i+7),data.decode_s16(i+9),0,0)
	for corner in range(1,count):
		room = room.expand(Vector2i(data.decode_s16(i+7+9*corner),data.decode_s16(i+9+9*corner)))
	var near := clampi(maxi(room.size.x,room.size.y)>>2,2,8)
	for corner in count:
		var key := data.decode_u32(i+7+9*corner)
		var here := Vector2i(points[2*corner],points[2*corner+1])
		var there: Vector2i = met.get_or_add(key,here)
		if there!=here and absi(there.x-here.x)<=near and absi(there.y-here.y)<=near:
			points[2*corner] = there.x
			points[2*corner+1] = there.y


# Whether the original leaves such a light out as soon as it is too close.
func _is_cut(i: int, kind: int) -> bool:
	var key := int(data[i])&127|kind<<8
	return _cuts.has(key|1024 if data.decode_u32(i+4)&0xffffff==0x808080 else key)


# What the recorded camera did not show and this one may.
func _enqueue_beside(arena, tick: int, aim, before: int, number: int) -> bool:
	var row := 8+4*(ticks+1)+4*tick
	var i := _beside+places.decode_u32(row)
	var end := _beside+places.decode_u32(row+4)
	aim.at = places.decode_u32(row+4*(ticks+1))
	var first := i-before
	var queued := false
	while i<end:
		var code := places.decode_s16(aim.at)
		var kind := code&3
		aim.at += 2
		var spots := PackedVector3Array()
		for corner in _count(i):
			spots.append(Vector3(places.decode_s16(aim.at),places.decode_s16(aim.at+2),places.decode_s16(aim.at+4)))
			aim.at += 6
		var hub := _hub(aim,spots[0].z) if code&8 else Vector3.INF
		var limit: float = aim.HALF if _cuts and _is_cut(i,kind) else 0.0
		var pull := _pulls(aim,spots,kind) if code&4 else UNPULLED
		if aim.wide_at<aim.wide_end:
			pull = _spread(aim,number,pull,1 if kind==FACING else spots.size())
		number += 1
		var depth := _depth(i)
		var points := PackedInt32Array()
		if kind==GLASS:
			for spot in spots:
				points.append(int(spot.x))
				points.append(int(spot.y))
			points.append(depth)
		else:
			points = aim.place(spots,depth,kind==FACING,pull,hub,limit)
		if not points.is_empty():
			arena._ordered.append([((points[-1]+366)<<20)+0xfffff-(i-first),7,i,points])
			queued = true
		i += 18 if data[i]==0 else 40
	return queued


# A line has two corners and a dot one. Shaded triangles have a kind of their
# own.
func _count(i: int) -> int:
	if data[i]==0 or data[i]==100:
		return 2 if data[i]==0 else 1
	return 3 if data[i]&128 or data[i]==97 else 4


func _depth(i: int) -> int:
	var depth := data.decode_s16(i+2)
	if depth>=0x4000:
		depth -= 0x4000
		if depth>=0x2000:
			depth -= 0x4000
	return depth


# What the distances are listed from.
func _base(i: int) -> int:
	var depth := _depth(i)
	return 0 if depth>=BEHIND else 4*depth


# The corners of a packet as the recorded camera had them before it. The
# first is `away`; how far the others are is listed, or else the same.
func _spots(aim, i: int, away: int, listed: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	var step := 7 if data[i]==0 else 9
	var z := float(away)
	for corner in _count(i):
		if listed and corner>0:
			z = away+places.decode_s16(aim.at)
			aim.at += 2
		var wide := maxf(z,150.0)/300.0
		result.append(Vector3((data.decode_s16(i+7+step*corner)-160)*wide,(data.decode_s16(i+9+step*corner)-120)*wide,z))
	return result


# A glow of several packets turns to the camera around one middle.
func _hub(aim, away: float) -> Vector3:
	aim.at += 4
	return Vector3(places.decode_s16(aim.at-4),places.decode_s16(aim.at-2),away)


# How far the opponent takes a packet along: what share of its way each
# corner goes, in sixteenths, how much of that in height, in quarters, and
# since how many steps it is on its own. A beam whose share is not known goes
# along the more the closer it is.
func _pulls(aim, spots: PackedVector3Array, kind: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	for corner in (1 if kind==FACING else spots.size()):
		var code := places[aim.at]
		var way := Vector3.ZERO
		if code:
			way = aim.drift(places[aim.at+1])
			if code==BY_PLACE:
				way *= aim.nearness(spots[corner],_slot==1)
			else:
				way *= (code&31)/16.0
				way.y *= (code>>5)/4.0
		result.append(way)
		aim.at += 2
	return result


func _open_wide(aim, tick: int) -> void:
	aim.wide_at = 0
	aim.wide_end = 0
	if _wide:
		var first := _wide+4*(ticks+1)
		aim.wide_at = first+places.decode_u32(_wide+4*tick)
		aim.wide_end = first+places.decode_u32(_wide+4*tick+4)


# Where the packet with this number goes because the opponent is larger or
# smaller than the recorded one.
func _spread(aim, number: int, pull: PackedVector3Array, count: int) -> PackedVector3Array:
	if places.decode_u16(aim.wide_at)!=number:
		return pull
	aim.wide_at += 2
	var result := PackedVector3Array()
	for corner in count:
		var share := Vector3(places.decode_s8(aim.wide_at),places.decode_s8(aim.wide_at+1),places.decode_s8(aim.wide_at+2))/100
		result.append(share*aim.room+(pull[corner] if pull else Vector3.ZERO))
		aim.wide_at += 3
	return result


const BY_PLACE := 255
const UNPULLED: PackedVector3Array = []


func behind_shadows(i: int) -> bool:
	return data.decode_s16(i+2)&0x3fff==4095


# Where the ends of a line or the corners of a face are on the screen.
func _corners(i: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var step := 7 if data[i]==0 else 9
	for corner in _count(i):
		result.append(data.decode_s16(i+7+step*corner))
		result.append(data.decode_s16(i+9+step*corner))
	return result


func paint(arena, i: int, moved := PackedInt32Array()) -> void:
	var bank := data[i]&127
	var triangle := _count(i)==3
	if bank==0:
		_line(arena,i+4,moved)
		return
	var mode := data[i+1]&3
	if bank==100:
		var level := (data[i+4]>>3)|((data[i+5]>>3)<<5)|((data[i+6]>>3)<<10)
		var x := data.decode_s16(i+7) if moved.is_empty() else moved[0]
		var y := data.decode_s16(i+9) if moved.is_empty() else moved[1]
		var solid: bool = data[i+1]&4
		if arena.hd:
			arena.hd.fill(Rect2(x,y,data.decode_u16(i+11),data.decode_u16(i+13)),FMDuelRaster.rgb(level),FMHdList.Blend.OPAQUE if solid else
				[FMHdList.Blend.AVERAGE,FMHdList.Blend.ADD,FMHdList.Blend.SUBTRACT,FMHdList.Blend.QUARTER][mode])
		for row in range(maxi(y,0),mini(240,y+data.decode_u16(i+13))):
			for col in range(maxi(x,0),mini(320,x+data.decode_u16(i+11))):
				var at: int = row*320+col
				var dst: int = arena.pixels[at]
				if solid:
					arena.pixels[at] = level
				elif mode==0:
					arena.pixels[at] = ((dst&0x7bde)>>1)+((level&0x7bde)>>1)+(dst&level&1057)
				elif mode==2:
					arena.pixels[at] = arena._subtract(dst,level)
				else:
					var rgb := ((level&0x739c)>>2) if mode==3 else level
					arena.pixels[at] = mini(31,(dst&31)+(rgb&31)) | mini(992,(dst&992)+(rgb&992)) | mini(31744,(dst&31744)+(rgb&31744))
		return
	if ((bank<101 or bank==117) and data[i+1]&4) or data.decode_s16(i+2)>=0x4000:
		mode = -1
	arena.average_texture = mode==0
	arena.additive = mode==1
	arena.subtract_texture = mode==2
	arena.quarter_texture = mode==3
	arena.colored = true
	var palette := 0
	var lens := bank>=91 and bank<=94
	arena.surface = arena.su if bank<3 else arena.rigs[_slot].data
	if bank<3:
		arena.surface_base = 0x6e000 if bank==1 else 0x76000
		arena.surface_8bit = bank==1
		palette = 0x6d800 if bank==1 else 0x6da00
	elif bank==117:
		# The moving return backdrop wraps a 64x64 texture window.
		arena.surface_base = 0x49800
		arena.surface_8bit = true
		arena.window_mask = Vector2i(192,192)
		palette = 0x49040
	elif bank<67 or bank>=101:
		arena.surface_base = 0x49800
		arena.surface_8bit = bank>=35 and bank<67
		palette = 0x49000+32*((bank-3)%32) if bank<67 else 0x49800+32*((bank-101)*64+(data[i+1]>>2))
	elif lens:
		arena.lens_x = 0 if bank>=93 else 320
		arena.lens_palettes.assign([arena.rigs[0].data,arena.rigs[1].data])
		palette = 128*((bank-91)%2)
	else:
		arena.surface_base = 0x30000+32768*((bank-67)%3)
		arena.surface_8bit = true
		palette = 0x48000+512*((bank-67)/3)
	var t := [palette]
	for corner in (3 if triangle else 4):
		var p := i+4+9*corner
		var x := data.decode_s16(p+3) if moved.is_empty() else moved[2*corner]
		var y := data.decode_s16(p+5) if moved.is_empty() else moved[2*corner+1]
		t.append_array([x,y,data[p+7],data[p+8],data.decode_u32(p)&0xffffff])
	if bank in [97,98,99]:
		# One color for all of it is not dithered.
		var plain := bank==99 or data[i+1]&8
		var plane := (-9 if plain else -8) if mode<0 else (-6 if plain else -5)
		arena._triangle(t,1,6,11,-1,128,-1,plane)
		if bank!=97:
			arena._triangle(t,6,11,16,-1,128,-1,plane)
	elif lens:
		arena._triangle(t,1,6,11,-1,128,-1,-4)
		if not triangle:
			arena._triangle(t,6,11,16,-1,128,-1,-4)
	else:
		arena._polygon(t)
	arena._clear_plane()
	arena.average_texture = false
	arena.quarter_texture = false
	arena.subtract_texture = false
