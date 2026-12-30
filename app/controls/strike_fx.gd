extends RefCounted

## Keyed first-contact particles. Positions, per-corner light levels
## and timing only. Sample the attacker's own MODEL and SU textures.
var data := PackedByteArray()
var ticks := 0


func prepare(id: int, extended := false) -> bool:
	var table: Dictionary = preload("res://controls/finish_particles.gd").TABLE if extended else BANKS[id%8]
	if not table.has(id):
		return false
	var item: Array = table[id]
	ticks = item[0]
	data = Marshalls.base64_to_raw(item[2]).decompress(item[1],FileAccess.COMPRESSION_DEFLATE)
	return data.size()==item[1]


func _line(arena, at: int, moved := PackedInt32Array()) -> void:
	var pixels: PackedInt32Array = arena.pixels
	var a := Vector2i(data.decode_s16(at+3),data.decode_s16(at+5))
	var b := Vector2i(data.decode_s16(at+10),data.decode_s16(at+12))
	if not moved.is_empty():
		a = Vector2i(moved[0],moved[1])
		b = Vector2i(moved[2],moved[3])
	var delta := b-a
	var count := maxi(absi(delta.x),absi(delta.y))
	if arena.hd:
		arena.hd.line(a,b,Color8(data[at],data[at+1],data[at+2]),Color8(data[at+7],data[at+8],data[at+9]))
	for j in count+1:
		var p := a+Vector2i((Vector2(delta)*(float(j)/maxi(1,count))).round())
		if p.x<0 or p.y<0 or p.x>=320 or p.y>=240:
			continue
		var i := 320*p.y+p.x
		var value := 0
		var dither := int(FMRetailTitleScreen.DITHER_MATRIX[(p.y&3)*4+(p.x&3)])
		for k in 3:
			# A line without length is a single dot, a spark.
			var c := (data[at+k]*(count-j)+data[at+7+k]*j)/count if count else data[at+k]
			# Shaded lines pass through the dither matrix like shaded faces.
			value |= mini(31,((pixels[i]>>(5*k))&31)+(clampi(c+dither,0,255)>>3))<<(5*k)
		pixels[i] = value


func draw(arena, tick: int, front: bool) -> void:
	if tick<0 or tick>=ticks or data.is_empty():
		return
	var base := (ticks+1)*4
	var i := base+data.decode_u32(tick*4)
	var end := base+data.decode_u32(tick*4+4)
	arena.colored = true
	while i<end:
		var bank := data[i]&127
		var length := 16 if bank==0 else 38
		# Opponent 009's CLUT 0x3ce2 is the translucent halo. It
		# sits behind the solid skull even when no attacker faces remain.
		var in_front := bool(data[i+1]) and bank!=79
		if in_front!=front:
			i += length
			continue
		if bank==0:
			_line(arena,i+2)
			i += length
			continue
		arena.additive = not (data[i]&128)
		arena.subtract_texture = not arena.additive
		var palette := 0
		arena.surface = arena.su if bank<3 else arena.rigs[int(bank>=77)].data
		if bank<3:
			arena.surface_base = 0x6e000 if bank==1 else 0x76000
			arena.surface_8bit = bank==1
			palette = 0x6d800 if bank==1 else 0x6da00
		elif bank>=77:
			arena.surface_base = 0x49800
			arena.surface_8bit = false
			palette = 0x49000+32*(bank-77)
		elif bank<67:
			arena.surface_base = 0x49800
			arena.surface_8bit = bank>=35
			palette = 0x49000+32*((bank-3)%32)
		else:
			arena.surface_base = 0x30000+32768*((bank-67)%3)
			arena.surface_8bit = true
			palette = [0x48000,0x49000,0x6dc00][(bank-67)/3]
		var t := [palette]
		for k in 4:
			var p := i+2+9*k
			t.append_array([data.decode_s16(p+3),data.decode_s16(p+5),data[p+7],data[p+8],data.decode_u32(p)&0xffffff])
		arena._polygon(t)
		i += length
	arena.subtract_texture = false
	arena._clear_plane()


const BANKS := [
	preload("res://controls/strike_keys0.gd").TABLE,
	preload("res://controls/strike_keys1.gd").TABLE,
	preload("res://controls/strike_keys2.gd").TABLE,
	preload("res://controls/strike_keys3.gd").TABLE,
	preload("res://controls/strike_keys4.gd").TABLE,
	preload("res://controls/strike_keys5.gd").TABLE,
	preload("res://controls/strike_keys6.gd").TABLE,
	preload("res://controls/strike_keys7.gd").TABLE
]
