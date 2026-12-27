extends RefCounted

## The defeat effect uses a private visual RNG. Construct its 96 states once;
## render workers may seek freely, including across dropped or held frames.
const DURATION := 96
var frames := []
var anchor := Vector3.ZERO
var clock := PackedByteArray()
var halo := PackedByteArray()
var halo_count := 0
var _rng: int


func load_halo(id: int) -> void:
	var data: Array = preload("res://controls/flare_halo.gd").TABLE.get(id,[])
	if not data.is_empty():
		halo = Marshalls.base64_to_raw(data[3]).decompress(data[2],FileAccess.COMPRESSION_DEFLATE)
		halo_count = data[1]


func queue_halo(arena, age: int) -> void:
	if age<0 or age>=halo_count:
		return
	var base := (halo_count+1)*4
	for i in range(base+halo.decode_u32(4*age),base+halo.decode_u32(4*age+4),10):
		var size := halo.decode_s16(i+4)-halo.decode_s16(i)
		if size>0 and size<=1023:
			var depth := 300*192/size
			arena._ordered.append([(((depth>>2)+366)<<20)+0x10000-i,6,i])


func _next() -> int:
	_rng = (_rng * 0x41c64e6d + 12345) & 0xffffffff
	return (_rng >> 16) & 32767


func _axis(limit: int) -> int:
	var left := _next()
	return ((left - _next()) % 4096) * limit / 4096


func _shaft() -> Vector3i:
	return Vector3i(_axis(320),0,_axis(320))


func _glow() -> Vector3i:
	return Vector3i(_axis(320),-(_next()%4096)/32,_axis(320))


func prepare(seed_value: int, center: Vector3, timing: PackedByteArray) -> void:
	_rng = seed_value
	anchor = center
	clock = timing
	frames.clear()
	var shafts := []
	var glows := []
	var burst := []
	for i in 32:
		shafts.append([_shaft(),8,256,96,127])
		glows.append([_glow(),64,85])
	for i in 64:
		var pos := Vector3i(_axis(160),0,_axis(160))
		var vel := Vector3i(_axis(24),-(_next()%4096)*24/4096,_axis(24))
		burst.append([pos,vel,_next()%4])
	for t in DURATION:
		var n := mini(32,(t+1)/2)
		var spark := t-63
		frames.append([shafts.slice(0,n,1,true),glows.slice(0,n,1,true) if t<64 else [],
			burst.duplicate(true) if spark>=0 else []])
		for i in n:
			var p: Array = shafts[i]
			if t<64:
				p[1] = mini(32,p[1]+2)
				p[2] = mini(1536,p[2]+128)
			for j in [3,4]:
				if t==63:
					p[j] = p[j]-4 if p[j]>=7 else 0
				else:
					p[j] = maxi(0,p[j]-15)
			if p[4]==0 and t<64:
				shafts[i] = [_shaft(),8,256,192,255]
		if t<64:
			for i in n:
				var g: Array = glows[i]
				g[1] = maxi(0,g[1]-31)
				g[2] = maxi(0,g[2]-31)
				if g[2]==0:
					glows[i] = [_glow(),64,85]
		if spark>=0:
			for b in burst:
				b[0] += b[1]
				b[2] = (b[2]+1)%4


func index(age: int) -> int:
	return int(clock[age])-1 if age>=0 and age<clock.size() else DURATION


func opacity(age: int) -> int:
	var step := index(age)
	return 128-2*step if step<63 else 0


static func _point(arena, p: Vector3i) -> Vector2i:
	var scale: int = arena._perspective(p.z)
	return Vector2i(clampi(160+((p.x*scale)>>16),-1024,1023),clampi(120+((p.y*scale)>>16),-1024,1023))


# All four rectangles share one greyscale SU tile. The atlas is 8-bit
# indexed and only transparent black lacks the blend flag. Preserve the
# two triangles' different UV origins at the diagonal, including on flips.
static func _tile(arena, x0: int, y0: int,
		x1: int, y1: int, u: int, v: int, size: int, light: int) -> void:
	var left := maxi(0,mini(x0,x1))
	var right := mini(320,maxi(x0,x1))
	var top := maxi(0,mini(y0,y1))
	var bottom := mini(240,maxi(y0,y1))
	if left>=right or top>=bottom:
		return
	var pixels: PackedInt32Array = arena.pixels
	var su: PackedByteArray = arena.su
	if arena.hd:
		arena.hd.billboard(arena,Rect2(x0,y0,x1-x0,y1-y0),Rect2(u,v,size,size),light)
	var dx := x1-x0
	var dy := y1-y0
	var du := (size<<12)/dx
	var dv := (size<<12)/dy
	var u_start := (u<<12)+2048-du*x0 if dx>0 else ((u+size)<<12)+2048-du*x1
	var v_start := (v<<12)+2048-dv*y0
	var v_end := ((v+size)<<12)+2048-dv*y1 if dx>0 else v_start
	var l := light&255
	var b := light>>16
	var dither := FMRetailTitleScreen.DITHER_MATRIX
	for y in range(top,bottom):
		var row := 0x6e000+(((v_start+dv*y)>>12)<<7)
		var row2 := 0x6e000+(((v_end+dv*y)>>12)<<7)
		var dst := y*320
		var bias := (y&3)*4
		var edge := (x1-left)*dy-(y-y0)*dx
		var step := dy
		if dy<0:
			edge = -edge
			step = -step
		for x in range(left,right):
			var texture := row if edge>0 else row2
			edge -= step
			var j := dst+x
			var old := pixels[j]
			if (old&32767)==32767:
				continue
			var index := su[texture+((u_start+x*du)>>12)]
			if not index:
				continue
			var shade := su[0x6d800+2*index]&31
			var d: int = dither[bias+(x&3)]
			var rg := maxi(0,((shade*l>>4)+d)>>3)
			var blue := maxi(0,((shade*b>>4)+d)>>3)
			pixels[j] = mini(31,(old&31)+rg) | mini(992,(old&992)+(rg<<5)) | mini(31744,(old&31744)+(blue<<10)) | 32768


static func _rect(arena, p: Vector3i, size: int, u: int, v: int, light: int, split: bool) -> void:
	if p.z<=150 or light==0:
		return
	var a := _point(arena,p-Vector3i(size,size,0))
	var b := _point(arena,p+Vector3i(size,size,0))
	if a.x>=320 or a.y>=240 or b.x<=0 or b.y<=0:
		return
	if not split:
		_tile(arena,a.x,a.y,b.x,b.y,u,v,31,light)
		return
	var mid := _point(arena,p)
	for x in [a.x,b.x]:
		for y in [a.y,b.y]:
			_tile(arena,x,y,mid.x,mid.y,u,v,63,light)


static func _beam(arena, p: Vector3i, width: int, height: int, tint: int) -> void:
	if p.z<=150 or tint==0:
		return
	var a := _point(arena,p-Vector3i(width,height,0))
	var b := _point(arena,p+Vector3i(width,0,0))
	if b.y-a.y>511 or b.x-a.x>1023 or a.x>=320 or a.y>=240 or b.x<=0 or b.y<=0:
		return
	var height_px := b.y-a.y
	if height_px<=0 or b.x<=a.x:
		return
	if arena.hd:
		var end := Color8(tint&255,tint&255,tint>>16)
		arena.hd.polygon([Vector2(a.x,a.y),Vector2(b.x,a.y),Vector2(b.x,b.y),Vector2(a.x,b.y)],[Color.BLACK,Color.BLACK,end,end],FMHdList.Blend.ADD)
	var dr := ((tint&255)<<12)/height_px
	var db := ((tint>>16)<<12)/height_px
	var pixels: PackedInt32Array = arena.pixels
	var dither := FMRetailTitleScreen.DITHER_MATRIX
	for y in range(maxi(a.y,0),mini(240,b.y)):
		var bias := (y&3)*4
		var row := y*320
		var rg := (dr*(y-a.y)+2048)>>12
		var blue := (db*(y-a.y)+2048)>>12
		for x in range(maxi(a.x,0),mini(320,b.x)):
			var old := pixels[row+x]
			var d: int = dither[bias+(x&3)]
			var bright := maxi(0,(rg+d)>>3)
			var high := maxi(0,(blue+d)>>3)
			pixels[row+x] = mini(31,(old&31)+bright) | mini(992,(old&992)+(bright<<5)) | mini(31744,(old&31744)+(high<<10))


func enqueue(arena, age: int) -> void:
	var t := index(age)
	if t>=frames.size():
		return
	var origin := Vector3i((arena.camera_space*anchor).floor())
	var group: Array = frames[t]
	# The GPU sorts the additive billboards with the model faces. Each
	# quartet is at constant camera Z, and newer inserts win depth ties.
	for p in group[0]:
		if p[4]:
			var pos: Vector3i = origin+p[0]
			var tint: int = p[3]*257+(p[4]<<16)
			_queue(arena,pos,128,64,0,tint,p[1],p[2],tint if t>=63 else (tint>>1)&0x7f7f7f)
	for g in group[1]:
		_queue(arena,origin+g[0],80,64,64,g[1]*257+(g[2]<<16))
	var spark := t-63
	var ember := maxi(0,192-8*spark)*257+(maxi(0,255-8*spark)<<16)
	for b in group[2]:
		_queue(arena,origin+b[0],16,(b[2]&1)*32,64+(b[2]>>1)*32,ember)


static func _queue(arena, pos: Vector3i, size: int, u: int, v: int, tint: int,
		width := 0, height := 0, shaft := 0) -> void:
	if pos.z>150:
		arena._ordered.append([(((pos.z>>2)+366)<<20)+0x20000+arena._ordered.size(),5,pos,size,u,v,tint,width,height,shaft])


func paint(arena, item: Array) -> void:
	if item[1]==6:
		arena._draw_aura_tile(halo,item[2])
		return
	arena.colored = true
	arena.surface = arena.su
	arena.surface_base = 0x6e000
	arena.surface_8bit = true
	arena.additive = true
	if item[7]:
		_beam(arena,item[2],item[7],item[8],item[9])
	_rect(arena,item[2],item[3],item[4],item[5],item[6],item[3]!=16)
	arena._clear_plane()
