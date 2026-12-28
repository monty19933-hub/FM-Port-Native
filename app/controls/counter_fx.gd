extends "res://controls/strike_fx.gd"

## Projected packets relative to the first strike or turn in the camera.
## The two-byte depth follows the texture and blend bytes. The original
## ordering table puts effects before the models on depth ties.
const RETURN_FILE := "res://controls/counter_keys.fmfx"
const STRIKE_FILE := "res://controls/impact_keys.fmfx"
const RIBBON_FILE := "res://controls/ribbon_keys.fmfx"
var _slot := 1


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
	return true


# Resolve a field directly so seeks and skipped frames never need a
# renderer history. Delays are relative to each side's own camera cut.
func display_tick(tick: int) -> int:
	if tick>=0 and tick<ticks:
		return maxi(0,tick-(data[data.size()-ticks+tick]&127))
	return tick


func hides_stage(tick: int) -> bool:
	return tick>=0 and tick<ticks and bool(data[data.size()-ticks+tick]&128)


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
	while i<end:
		# Ambient lights belong to the measured defender, not the spell.
		if (data[i]==95 and arena.rigs[1].model_id!=9) or ((data[i]&127)==96 and arena.rigs[0].model_id!=72):
			i += 40
			continue
		if (data[i]&127)==96:
			# Mutable state belongs to this raster worker, not the shared track.
			arena._projected_shell = true
		queued = true
		var depth := data.decode_s16(i+2)
		if depth>=0x4000:
			depth -= 0x4000
			if depth>=0x2000:
				depth -= 0x4000
		var item := [((depth+366)<<20)+0xfffff-(i-first),7,i]
		# At a depth of 0 or 1 a piece lies on the glass, like a flash of light
		# over the whole screen, and does not belong to the arena.
		if aim and depth>1 and depth!=4095 and data[i]&127!=100 and (data[i]&127<91 or data[i]&127>94):
			var points: PackedInt32Array = aim.corners(_corners(i),depth,aim.facing)
			if not points.is_empty():
				item[0] += (points[-1]-depth)<<20
				item.append(points)
		arena._ordered.append(item)
		i += 18 if data[i]==0 else 40
	return queued


func behind_shadows(i: int) -> bool:
	return data.decode_s16(i+2)&0x3fff==4095


# Where the ends of a line or the corners of a face are on the screen.
func _corners(i: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var step := 7 if data[i]==0 else 9
	for corner in (2 if data[i]==0 else (3 if data[i]&128 else 4)):
		result.append(data.decode_s16(i+7+step*corner))
		result.append(data.decode_s16(i+9+step*corner))
	return result


func paint(arena, i: int, moved := PackedInt32Array()) -> void:
	var bank := data[i]&127
	var triangle := bool(data[i]&128)
	if bank==0:
		_line(arena,i+4,moved)
		return
	var mode := data[i+1]&3
	if bank==100:
		var level := (data[i+4]>>3)|((data[i+5]>>3)<<5)|((data[i+6]>>3)<<10)
		var x := data.decode_s16(i+7)
		var y := data.decode_s16(i+9)
		if arena.hd:
			arena.hd.fill(Rect2(x,y,data.decode_u16(i+11),data.decode_u16(i+13)),FMDuelRaster.rgb(level),
				[FMHdList.Blend.AVERAGE,FMHdList.Blend.ADD,FMHdList.Blend.SUBTRACT,FMHdList.Blend.QUARTER][mode])
		for row in range(maxi(y,0),mini(240,y+data.decode_u16(i+13))):
			for col in range(maxi(x,0),mini(320,x+data.decode_u16(i+11))):
				var at: int = row*320+col
				var dst: int = arena.pixels[at]
				if mode==0:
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
	arena.surface = arena.su if bank<3 else arena.rigs[1 if bank==95 else _slot].data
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
	elif bank==96:
		arena.surface = arena.rigs[0].data
		arena.surface_base = 0x40000
		arena.surface_8bit = true
		palette = 0x48000
	elif bank==95:
		arena.surface_base = 0x49800
		arena.surface_8bit = false
		palette = 0x49040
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
		var plane := -6 if bank==99 else -5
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
