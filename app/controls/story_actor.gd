class_name FMStoryActor
extends RefCounted

## WA actors contain three layers per pose (body, eyes, mouth). Each
## layer points to timed frame records, then to six-byte sprite commands.
## `weight` below 128 draws a fading copy: first its shape darkens what is
## behind (`mask`), then the picture itself is added.
static func draw(r: FMDuelRaster, id: int, pose := 0, blink := -1, speech := -1, dx := 0, weight := -1, mask := false) -> void:
	if id<0 or id>=64:
		return
	var src := 0x1dc0000+id*0x19000
	var base := src+0x18800
	var wa := r.wa
	if not wa.decode_u16(base+pose*2):
		pose = 0
	var index := base+wa.decode_u16(base+pose*2)
	for part in 3:
		var sequence := wa.decode_u16(index+part*2)
		if sequence==0 or sequence>=2046:
			continue
		var elapsed := int([-1,blink,speech][part])
		var key := base+sequence
		# Body is a single static record. The second eye pointer and
		# fourth mouth pointer select runs of (duration, sprite offset).
		if elapsed>=0:
			var animated := key+(2 if part==1 else 6)
			if animated+2<=base+2048:
				var cursor := base+wa.decode_u16(animated)
				for i in 16:
					if cursor+3>base+2048 or wa[cursor] in [0,255]:
						break
					if elapsed<wa[cursor]:
						key = -1
						var cell := wa.decode_u16(cursor+1)
						_draw_layer(r,src,base,cell,dx,weight,mask)
						break
					elapsed -= wa[cursor]
					cursor += 3
		if key<0:
			continue
		# The middle two mouth pointers are held shapes, not the
		# opening and closing phases of the fourth pointer's run.
		if part==2 and elapsed in [-2,-3] and key+6<=base+2048:
			key += (-1-elapsed)*2
		var frame := wa.decode_u16(key)
		if frame>=2045:
			continue
		_draw_layer(r,src,base,wa.decode_u16(base+frame+1),dx,weight,mask)


static func _draw_layer(r: FMDuelRaster, src: int, base: int, record: int, dx: int, weight := -1, mask := false) -> void:
	var wa := r.wa
	if record>=2044:
		return
	var count := wa[base+record]
	# Record 37's body contains 49 commands. The 2 KiB record
	# boundary, not a fixed sprite count, is the decoder limit.
	if record+4+count*6>2048:
		return
	for j in count:
		var p := base+record+4+6*(count-j-1)
		var uv := wa.decode_u16(p+2)
		var wh := wa.decode_u16(p+4)
		var x := 120+dx+wa[p]+(((uv>>14)^2)-2)*256
		var y := 178+wa[p+1]+(((wh>>14)^2)-2)*256
		var u := (uv&31)*8
		var v := ((uv>>5)&31)*8
		var w := 8+((wh>>5)&15)*8
		var h := 8+((wh>>9)&15)*8
		# The layer header can move every cell to the third atlas
		# strip (e.g. 49's eyes and mouth, 61's mouth). Mixed layers
		# can also address that strip with bit 10 of a single cell.
		var column := (wa.decode_u16(base+record+2)+((uv>>10)&1))*2
		if column*128+u+w<=384 and v+h<=256:
			# UV bit 13 selects a horizontally reversed textured quad.
			if weight>=0:
				r.ghost(src+column*32768,src+0x18000,x,y,u,v,w,h,weight,mask,(uv&0x2000)!=0)
			else:
				r._sprite(src+column*32768,src+0x18000,x,y,u,v,w,h,true,128,false,(uv&0x2000)!=0,128,true)
