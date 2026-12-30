extends "res://controls/battle_raster.gd"

const MOTION := preload("res://controls/ritual_keys.gd")
const PAL := [0xb98000,0xb98200,0xb98220,0xb98240,0xb983e0,0xb98620]
var block := -1
var stream := PackedByteArray()


func _ray(t: Array) -> void:
	var a := Vector2i(t[1],t[2])
	var delta := Vector2i(t[6],t[7])-a
	var count := maxi(absi(delta.x),absi(delta.y))
	if hd:
		hd.line(a,a+delta,Color8(t[5]&255,(t[5]>>8)&255,(t[5]>>16)&255),Color8(t[10]&255,(t[10]>>8)&255,(t[10]>>16)&255))
	for j in count+1:
		var p := a+Vector2i((Vector2(delta)*(float(j)/maxi(1,count))).round())
		if p.x<0 or p.y<0 or p.x>=320 or p.y>=240:
			continue
		var dst := 320*p.y+p.x
		var value := 0
		for k in 3:
			# A ray without length is a single dot.
			var c: int = (((t[5]>>(k*8))&255)*(count-j)+((t[10]>>(k*8))&255)*j)/count if count else (t[5]>>(k*8))&255
			value |= mini(31,((pixels[dst]>>(5*k))&31)+(c>>3))<<(5*k)
		pixels[dst] = value


func _burst(frame: int) -> void:
	if frame/MOTION.BLOCK!=block:
		block = frame/MOTION.BLOCK
		var key: Array = MOTION.KEYS[block]
		stream = Marshalls.base64_to_raw(key[1]).decompress(key[0],FileAccess.COMPRESSION_DEFLATE)
	var pos := frame%MOTION.BLOCK*4
	var base := (MOTION.BLOCK+1)*4
	var i := base+stream.decode_u32(pos)
	var end := base+stream.decode_u32(pos+4)
	var light := stream[i]
	i += 1
	if light==0:
		clear()
	elif light<64:
		if hd:
			hd.dim(light*2/128.0)
		for p in pixels.size():
			pixels[p] = _shade(pixels[p],light*131586)
	surface = wa
	colored = true
	while i<end:
		var code := stream[i]
		i += 1
		if code==9:
			var glow := (stream[i]>>3)|((stream[i+1]>>3)<<5)|((stream[i+2]>>3)<<10)
			i += 3
			if hd:
				hd.fill(FMHdList.SCREEN,rgb(glow),FMHdList.Blend.ADD)
			for dst in pixels.size():
				pixels[dst] = _plus(pixels[dst],glow)
			continue
		var bank := code&15
		var n := 2 if bank==8 else 3 if bank==6 else 4
		var t := [PAL[bank] if bank<6 else 0]
		for j in n:
			t.append_array([stream.decode_s16(i),stream.decode_s16(i+2),stream[i+4],stream[i+5],
				stream[i+6]|(stream[i+7]<<8)|(stream[i+8]<<16)])
			i += 9
		if bank==8:
			_ray(t)
			continue
		surface_base = 0xba1000 if bank in [4,5] else 0xb99000
		surface_8bit = bank==0
		additive = code<16 and bank!=4
		quarter_texture = bank==4
		var mode := -5 if bank>=6 else -1
		_triangle(t,1,6,11,-1,128,-1,mode)
		if n==4:
			_triangle(t,6,11,16,-1,128,-1,mode)
	quarter_texture = false
	colored = false
	additive = false
	surface_8bit = false
	surface_base = -1
	surface = PackedByteArray()


func _zoom(card: Dictionary, center: int, w: int, shade: int) -> void:
	var src := _capture_face(card,false)
	var h := w*196/140
	var x0 := 160-w/2
	var y0 := center-h/2
	if hd:
		var level := mini(128,shade)/128.0
		hd.stamp(_captured,Rect2(x0,y0,w,h),Color(level,level,level),FMHdList.Blend.OPAQUE if shade>=128 else FMHdList.Blend.ADD)
	for j in range(maxi(0,y0),mini(240,y0+h)):
		var row := (24+196*(j-y0)/h)*320+2
		for x in range(maxi(0,x0),mini(320,x0+w)):
			var c := src[row+140*(x-x0)/w]
			if c:
				var dst := j*320+x
				pixels[dst] = c if shade>=128 else _plus(pixels[dst],_shade(c,shade*65793))


func render_ritual(view: Dictionary, source: Dictionary, monster: Dictionary, frame: int) -> Image:
	frame = clampi(frame,0,MOTION.FRAMES-1)
	terrain = clampi(int(view.get("terrain",0)),0,6)
	if frame<106 or frame>=360:
		_board(false)
	if frame<37:
		_zoom(source,120,140,128)
	_burst(frame)
	if frame>=37 and frame<69:
		_zoom(source,120,140+(frame-37)*35/8,128-(frame-37)*4)
	elif frame>=361 and frame<389:
		_zoom(monster,58+(frame-361)*62/28,maxi(1,(frame-361)*5),128)
	elif frame>=389 and frame<419:
		_zoom(monster,120,140,128)
	elif frame>=419:
		_zoom(monster,120,140+(frame-419)*35/8,128-(frame-419)*4)
	_hud(view.players,int(view.get("active_player",0)),0)
	return image()
