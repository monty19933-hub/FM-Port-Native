extends SceneTree

# Random faces of every kind, on synthetic textures. The digest was
# taken from the per-pixel rasterizer just before the row loops replaced
# it, so both must agree on every pixel. 0.12.55 gives the same digest
# once its shadows (-2) ignore the marker bit, as they do since 0.12.56.
const EXPECTED := "57c584534f24458c21b43610eef5865565598741bd3c022bbf087c83476dd319"
const BLENDS := ["additive","average_texture","subtract_texture","quarter_texture"]
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 4242
	var texture := PackedByteArray()
	texture.resize(0x90000)
	for i in range(0,texture.size(),4):
		texture.encode_u32(i,rng.randi())
	var r := FMDuelRaster.new()
	r.pixels.resize(76800)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	for n in 3000:
		if n%50==0:
			for i in 76800:
				r.pixels[i] = rng.randi()&65535
		_face(r,texture)
		if n%50==49:
			hash.update(r.pixels.to_byte_array())
	var digest := hash.finish().hex_encode()
	if digest!=EXPECTED:
		printerr("Changed faces: ",digest)
		quit(1)
		return
	print("FM_RASTER_ROWS_OK · 3000 faces")
	quit()


func _face(r: FMDuelRaster, texture: PackedByteArray) -> void:
	var kind := rng.randi_range(0,9)
	r.surface = PackedByteArray()
	r.surface_base = -1
	r.map_vram = PackedByteArray()
	for flag in BLENDS+["colored","surface_8bit"]:
		r.set(flag,false)
	r.shadow_level = -1
	r.window_mask = Vector2i.ZERO
	r.window_offset = Vector2i.ZERO
	r.framebuffer_texture = rng.randf()<0.5
	var blend := rng.randi_range(0,5)
	if blend<4:
		r.set(BLENDS[blend],true)
	var map := -1
	var page8 := -1
	var stride := 128
	var clut := 2*rng.randi_range(0,20000)
	match kind:
		0,1,2: # Models and arena, the last one with a texture window.
			r.surface = texture
			r.surface_base = 0x10000+128*rng.randi_range(0,300)
			r.surface_8bit = kind==1
			r.colored = rng.randf()<0.5
			if kind==2:
				r.window_mask = Vector2i(rng.randi_range(0,31),rng.randi_range(0,31))*8
				r.window_offset = Vector2i(rng.randi_range(0,31)*8&r.window_mask.x,rng.randi_range(0,31)*8&r.window_mask.y)
			if rng.randf()<0.2:
				r.shadow_level = rng.randi_range(0,128)
		3: # One flat color.
			r.surface = texture
			r.surface_base = -1
			clut = rng.randi_range(0,65535)
			r.colored = rng.randf()<0.5
		4: # Card screens.
			r.wa = texture
			page8 = 0x8000+rng.randi_range(0,999)
			stride = [128,256][rng.randi_range(0,1)]
			r.colored = rng.randf()<0.3
		5,6: # Story maps, 4 and 8 bits.
			map = rng.randi_range(0,15)+128*(kind-5)
			r.map_vram = texture
			r.map_vram.resize(0x100000+4096)
			clut = rng.randi_range(0,8000)
			r.colored = rng.randf()<0.3
		7:
			map = -2
		8:
			map = -3
		9:
			map = -5-rng.randi_range(0,1)
			r.colored = true
	var t := [clut]
	var size: int = [12,60,400][rng.randi_range(0,2)]
	var cx := rng.randi_range(-40,360)
	var cy := rng.randi_range(-40,280)
	for i in 3:
		t.append_array([cx+rng.randi_range(-size,size),cy+rng.randi_range(-size,size),rng.randi_range(0,255),rng.randi_range(0,255),
			rng.randi()&0xffffff if r.colored or map==-3 else rng.randi_range(0,255)])
	r._triangle(t,1,6,11,page8,stride,[-1,1,6,11][rng.randi_range(0,3)],map)
