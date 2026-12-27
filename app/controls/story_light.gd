extends RefCounted

# Decode the two 8-bit layers once at neutral brightness. Compress
# the 320x154 visible pixels into a palette of (base, light) pairs.
# The wider wall scrolls behind a stationary light map.
var plate := -1
var colors := PackedInt32Array()
var indices := PackedInt32Array()
var wall_base := PackedInt32Array()
var wall_map := PackedInt32Array()
var lit := {}


func _decode(st: FMOpeningStory, base: int) -> void:
	var r := st.raster
	plate = base
	lit.clear()
	r.pixels.fill(0)
	if base==0x1ac8800:
		wall_base.resize(512*240)
		for y in 240:
			for x in 512:
				var address := base+(x>>7)*32768+y*128+(x&127)
				wall_base[512*y+x] = r.wa[address]
		for p in st.SCENERY:
			for y in p[5]:
				for x in p[4]:
					var u: int = p[2]+x
					var bits := r.wa[base+0x30000+(p[3]+y)*128+(u>>1)]
					r.pixels[320*(p[1]+y)+p[0]+x] = ((bits>>((u&1)*4))&15)<<8
		wall_map = r.pixels.duplicate()
		colors.resize(4096)
		for i in 4096:
			var bg := r.wa.decode_u16(base+0x38000+2*(i&255))
			var fg := r.wa.decode_u16(base+0x38400+2*(i>>8))
			colors[i] = (bg&32767)|((fg&32767)<<15)
		return
	st._layer(base,base+0x28000,st.SCENERY)
	if base!=0x1818000: # Map (WA 25) has no second base layer.
		st._layer(base+0x10000,base+0x28200,st.SCENERY)
	var pixels := r.pixels.slice(0,320*154)
	r.pixels.fill(0)
	st._layer(base+0x20000,base+0x28400,st.SCENERY,false)
	colors.clear()
	indices.resize(320*154)
	var lookup := {}
	for i in indices.size():
		var value := pixels[i]|(r.pixels[i]<<15)
		if not lookup.has(value):
			lookup[value] = colors.size()
			colors.append(value)
		indices[i] = lookup[value]


# The same layers at full resolution: picture, detail, additive light.
func _record(st: FMOpeningStory, base: int, left: int, level: int) -> void:
	var r := st.raster
	var light := 64+(level>>1)
	var wall := base==0x1ac8800
	if wall:
		for strip in 8:
			r.hd.sprite(r.wa,base+0x10000*(strip/4),base+0x38000,64*strip-left,0,64*(strip%4),0,64,240,true,light,false,false,128,false,false)
		r.hd.fill(Rect2(0,154,320,84),Color.BLACK)
	else:
		for part in ([0,1] if base!=0x1818000 else [0]):
			for p in st.SCENERY:
				r.hd.sprite(r.wa,base+0x10000*part,base+0x28000+0x200*part,p[0],p[1],p[2],p[3],p[4],p[5],true,light,false,false,128,false,false)
	for p in st.SCENERY:
		r.hd.sprite(r.wa,base+(0x30000 if wall else 0x20000),base+(0x38400 if wall else 0x28400),p[0],p[1],p[2],p[3],p[4],p[5],false,level,false,false,128,true,true)


func paint(st: FMOpeningStory, base: int, left: int, level: int) -> void:
	var r := st.raster
	if plate!=base:
		_decode(st,base)
	r.clear()
	var out := r.pixels
	if r.hd:
		_record(st,base,left,level)
	if not lit.has(level):
		var light := 64+(level>>1)
		var shades := PackedInt32Array()
		shades.resize(colors.size())
		for i in colors.size():
			var c := colors[i]
			var rgb := 0
			for shift in [0,5,10]:
				var a: int = (((c>>shift)&31)*light)>>7
				var b: int = (((c>>(shift+15))&31)*level)>>7
				rgb |= mini(31,a+b)<<shift
			shades[i] = rgb
		lit[level] = shades
	var palette: PackedInt32Array = lit[level]
	if base==0x1ac8800:
		for i in range(320*238,320*240):
			out[i] = palette[wall_base[i+(i/320)*192+left]]
		for i in 320*154:
			out[i] = palette[wall_map[i]+wall_base[i+(i/320)*192+left]]
	else:
		for i in indices.size():
			out[i] = palette[indices[i]]
