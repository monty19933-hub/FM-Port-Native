class_name FMDuelRaster
extends RefCounted

## USA disc backed, 320x240, RGB555. The UI samples the private projection
## in memory, never the oracle, a packaged screenshot, or a modified BIN.
const WA_SHA := "2026d85d3f224e04afc74e6fde70938195048883192fe845ffcadb8b286cc3f4"
const WIDTH := 320
const HEIGHT := 240
const FONT := 0xb48000
const ICON := 0xb50000
const STONE := 0xb7b000
const SMALL := 0xb73000
const LARGE := 0xb63000
const PANEL := 0xbc2000
const TEXT := 0xb60700
const GOLD := 0xb83200
const WHITE := 0xb60520
const POINTER := 0xb60840
const TYPES := ["dragon","spellcaster","zombie","warrior","beast-warrior","beast","winged beast","fiend","fairy","insect","dinosaur","reptile","fish","sea serpent","machine","thunder","aqua","pyro","rock","plant","magic","trap","ritual","equip"]
const STARS := ["none","mars","jupiter","saturn","uranus","pluto","neptune","mercury","sun","moon","venus"]
const ATTRIBUTES := ["light","dark","earth","water","fire","wind"]
const SLIDE := [279,238,198,161,126,95,67,44,25,12,3,0]
const LIFT := [[14,146],[14,146],[17,145],[22,142],[32,137],[44,132],[59,125],[74,118],[89,111],[103,105],[116,99],[125,94],[131,92],[134,90]]
# Left/right edge X, top-left, top-right, bottom-left, bottom-right.
const FLIP := [[135,184,90,88,149,151],[142,179,91,87,148,152],[150,169,92,87,147,152],[],[149,168,87,92,152,147],[139,176,87,91,152,148],[134,183,88,90,151,149],[134,186,90,90,150,150]]

static var _verified := PackedByteArray()
static var _boards := {}
# F4 lets several lanes draw the same board again at once.
static var _boards_guard := Mutex.new()


static func _saved(from: Dictionary, key: int) -> PackedInt32Array:
	_boards_guard.lock()
	var pixels_of: PackedInt32Array = from.get(key,PackedInt32Array())
	_boards_guard.unlock()
	return pixels_of


static func _save(to: Dictionary, key: int, drawn: PackedInt32Array) -> void:
	_boards_guard.lock()
	to[key] = drawn
	_boards_guard.unlock()


static var _display := PackedInt32Array()
var pixels := PackedInt32Array()
var wa := PackedByteArray()
var ready := false
var terrain := 0
var map_vram := PackedByteArray()
## Optional column-major 128-byte texture pages for the monster renderer.
var surface := PackedByteArray()
var surface_base := -1
var surface_8bit := false
var window_mask := Vector2i.ZERO
var window_offset := Vector2i.ZERO
var additive := false
var shadow_level := -1
var card_light := 128
var subtract_texture := false
var average_texture := false
var quarter_texture := false
var colored := false
# The arena's refraction pass reads back the live RGB555 buffer,
# including the texture's semi-transparency bit.
var framebuffer_texture := false
var lens_x := 0
# The GPU reads textures through a 32x32 cache, four texels at a time.
# Drawing over the source does not refresh it, so neighboring lens faces
# can still see the older pixels. Another texture page empties it.
var lens_page := -1
var _lens_tags := PackedInt32Array()
var _lens_line := PackedInt32Array()
# The picture in the other buffer, to the right of the first one.
var beside := PackedInt32Array()
## Set by the Remastered option. Records each frame for FMHdView; the
## pixels below are produced in exactly the same way either way.
static var remaster := false
var hd: FMHdList
var map_id := 2
# Interface art sits flat on the screen; monster skins do not.
var flat_art := true
var lens_palettes: Array[PackedByteArray] = []
## Fields until a typed character has reached its place.
const RISEN := 15
## Receives the pieces of a card instead, to draw them turned in space.
var folded := Callable()


func open(cache: String) -> bool:
	var path := cache.path_join("files/DATA/WA_MRG.MRG")
	if cache.is_empty() or not FileAccess.file_exists(path):
		return false
	if _verified.is_empty():
		var bytes := FileAccess.get_file_as_bytes(path)
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(bytes)
		if hash.finish().hex_encode() != WA_SHA:
			return false
		_verified = bytes
		_display.resize(32768)
		for i in 32768:
			var color := (i & 31) << 3 | (i & 992) << 6 | (i & 31744) << 9
			_display[i] = color | ((color >> 5) & 0x070707)
	wa = _verified
	pixels.resize(WIDTH * HEIGHT)
	ready = true
	return true


# Which file a texture page belongs to, for the remastered pack.
func source_id(bytes: PackedByteArray) -> int:
	return 0 if is_same(bytes,wa) else 9


## Start an empty frame.
func clear(color := 0) -> void:
	pixels.fill(color)
	hd = null
	if remaster:
		hd = FMHdList.new()
		if color:
			hd.fill(FMHdList.SCREEN,rgb(color))


## Copy the framebuffer for later, and restore such a copy.
func keep() -> PackedInt32Array:
	var copy := pixels.duplicate()
	if hd:
		FMHdList.remember(copy,hd)
	return copy


func bring(saved: PackedInt32Array) -> void:
	pixels = saved.duplicate()
	hd = FMHdList.recall(self,saved) if remaster else null


## A frame cached before Remastered was switched on has to be drawn again.
static func lost(saved: PackedInt32Array) -> bool:
	return remaster and not saved.is_empty() and not FMHdList.known(saved)


static func rgb(c: int) -> Color:
	return Color((c&31)/31.0,((c>>5)&31)/31.0,((c>>10)&31)/31.0)


func image() -> Image:
	var out := framebuffer()
	if hd:
		out.set_meta("hd",hd.copy())
	return out


func framebuffer() -> Image:
	var colors := PackedInt32Array()
	colors.resize(pixels.size())
	for i in pixels.size():
		colors[i] = _display[pixels[i] & 32767] | -16777216
	return Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, colors.to_byte_array())


func _sprite(page: int, clut: int, x: int, y: int, u: int, v: int, w: int, h: int, p8 := false, shade := 128, subtract := false, mirror := false, stride := 128, add := false, force_add := false) -> void:
	if folded.is_valid():
		folded.call(page,clut,Rect2i(x,y,w,h),Vector2i(u,v),p8,subtract,stride)
		return
	if card_light!=128:
		shade = card_light
	if hd:
		hd.sprite(wa,page,clut,x,y,u,v,w,h,p8,shade,subtract,mirror,stride,add,force_add)
	var back_quad := page==SMALL and u==56 and v==128
	if shade<=128 and w*h>=(1024 if p8 else 64) and not (back_quad or add or force_add):
		_plain_sprite(page,clut,x,y,u,v,w,h,p8,shade,subtract,mirror,stride)
		return
	for j in range(maxi(0, -y), mini(h, HEIGHT - y)):
		var offset := page + (v + j - int(back_quad and j>30)) * stride
		var dst := WIDTH * (y + j) + x
		for i in range(maxi(0, -x), mini(w, WIDTH - x)):
			var s := u + (w - i - 1 if mirror else i)
			if back_quad and i>=26:
				s -= 1
			# The second half of the quad is interpolated from the lower left.
			var src := offset - stride if back_quad and j==30 and i<26 else offset
			var index := wa[src + (s & 127) + (s >> 7) * 32768] if p8 else ((wa[src + (s >> 1)] >> ((s & 1) * 4)) & 15)
			var color := wa.decode_u16(clut + index * 2)
			if not color:
				continue
			# Light maps stay additive at neutral modulation too; ordinary
			# semitransparent portraits and arrows use the average blend.
			if shade>128 or force_add:
				var tint := 0
				for shift in [0,5,10]:
					var ch: int = (((color>>shift)&31)*shade)>>7
					if (add or force_add) and color&32768:
						ch += (pixels[dst+i]>>shift)&31
					tint |= mini(31,ch)<<shift
				color = tint
			elif add and color&32768:
				# A mirrored actor cell is a textured quad (2E), not a
				# sprite (66). Dither the source before averaging.
				if mirror and ((x+i+y+j)&1)==0:
					color = _subtract(color,1057)
				var bg := pixels[dst+i]
				color = ((bg&0x7bde)>>1)+((color&0x7bde)>>1)+(bg&color&1057)
			elif shade<128:
				var tint := color&32768
				var grain: int = FMRetailTitleScreen.DITHER_MATRIX[((y+j)&3)*4+((x+i)&3)] if back_quad else 0
				for shift in [0,5,10]:
					tint |= (maxi(0,((((color>>shift)&31)*shade)>>4)+grain)>>3)<<shift
				color = tint
			elif (back_quad or mirror) and ((x+i+y+j)&1)==0:
				color = _subtract(color,1057)
			if subtract and (color & 32768):
				color = _subtract(pixels[dst + i], color)
			pixels[dst + i] = color & 32767


# Most sprites: every color of the palette is worked out once.
func _plain_sprite(page: int, clut: int, x: int, y: int, u: int, v: int, w: int, h: int, p8: bool, shade: int, subtract: bool, mirror: bool, stride: int) -> void:
	var bytes := wa
	var inks := PackedInt32Array()
	var count := 256 if p8 else 16
	var quick := not (p8 or mirror or subtract)
	inks.resize(count*2)
	for index in count:
		var color := bytes.decode_u16(clut+index*2)
		var ink := color
		if shade<128:
			ink = color&32768 | ((color&31)*shade)>>7 | (((color>>5&31)*shade)>>7)<<5 | (((color>>10&31)*shade)>>7)<<10
		if quick:
			ink &= 32767
		inks[index] = ink if color else -1
		# A mirrored sprite is a textured quad and dithered.
		inks[count+index] = inks[index] if not color or not mirror or shade<128 else _subtract(ink,1057)
	var first := maxi(0,-x)
	var last := mini(w,WIDTH-x)
	for j in range(maxi(0,-y),mini(h,HEIGHT-y)):
		var src := page+(v+j)*stride
		var dst := WIDTH*(y+j)+x
		if quick:
			for s in range(u+first,u+last):
				var color := inks[(bytes[src+(s>>1)]>>((s&1)<<2))&15]
				if color>=0:
					pixels[dst+s-u] = color
			continue
		for i in range(first,last):
			var s := u+w-i-1 if mirror else u+i
			var index := bytes[src+(s&127)+(s>>7)*32768] if p8 else ((bytes[src+(s>>1)]>>((s&1)*4))&15)
			var color := inks[index+(count if ((dst+i+y+j)&1)==0 else 0)]
			if color<0:
				continue
			if subtract and color&32768:
				color = _subtract(pixels[dst+i],color)
			pixels[dst+i] = color&32767


## A piece of an 8-bit texture that fades. `mask` only darkens what is behind
## its shape; the second pass adds the texture at the same strength.
func ghost(page: int, clut: int, x: int, y: int, u: int, v: int, w: int, h: int, shade: int, mask: bool, mirror := false) -> void:
	if hd:
		hd.ghost(wa,page,clut,x,y,u,v,w,h,shade,mask,mirror)
	var inks := PackedInt32Array()
	inks.resize(256)
	for index in 256:
		var color := wa.decode_u16(clut+index*2)
		inks[index] = -1 if not color else (((31*shade)>>7)*1057 if mask else
			((color&31)*shade)>>7 | (((color>>5&31)*shade)>>7)<<5 | (((color>>10&31)*shade)>>7)<<10)
	for j in range(maxi(0,-y),mini(h,HEIGHT-y)):
		var src := page+(v+j)*128
		var dst := WIDTH*(y+j)+x
		for i in range(maxi(0,-x),mini(w,WIDTH-x)):
			var s := u+w-i-1 if mirror else u+i
			var ink := inks[wa[src+(s&127)+(s>>7)*32768]]
			if ink<0:
				continue
			var bg := pixels[dst+i]
			if mask:
				pixels[dst+i] = _subtract(bg,ink)
			else:
				pixels[dst+i] = mini(31,(bg&31)+(ink&31)) | mini(31,(bg>>5&31)+(ink>>5&31))<<5 | mini(31,(bg>>10&31)+(ink>>10&31))<<10


## A 16 x 16 piece of a texture drawn into a smaller box, as one flat quad.
func squeezed(page: int, clut: int, to: Rect2i, from: Vector2i) -> void:
	if not to.has_area():
		return
	if hd:
		hd.squeezed(wa,page,clut,to,Rect2i(from,Vector2i(16,16)))
	var across := (15<<12)/to.size.x
	var down := (15<<12)/to.size.y
	for j in range(maxi(0,-to.position.y),mini(to.size.y,HEIGHT-to.position.y)):
		var row := page+(from.y+((j*down+2048)>>12))*128
		for i in range(maxi(0,-to.position.x),mini(to.size.x,WIDTH-to.position.x)):
			var u := from.x+((i*across+2048)>>12)
			var color := wa.decode_u16(clut+2*((wa[row+(u>>1)]>>((u&1)*4))&15))
			if color:
				# Quads are dithered, sprites are not.
				if ((to.position.x+i+to.position.y+j)&1)==0:
					color = _subtract(color,1057)
				pixels[WIDTH*(to.position.y+j)+to.position.x+i] = color&32767


## Take one 15-bit color away from a stretch of the picture.
func darken(ink: int, from := 0, to := WIDTH*HEIGHT) -> void:
	var red := ink&31
	var green := ink&992
	var blue := ink&31744
	for i in range(from,to):
		var c := pixels[i]
		pixels[i] = maxi(0,(c&31)-red)|maxi(0,(c&992)-green)|maxi(0,(c&31744)-blue)


static func _subtract(bg: int, fg: int) -> int:
	return maxi(0, (bg & 31) - (fg & 31)) | maxi(0, (bg & 992) - (fg & 992)) | maxi(0, (bg & 31744) - (fg & 31744))


const ROW_VIEW := preload("res://controls/back_row_projection.gd")

func _board(near: bool, field := false, row := 0) -> void:
	var key := 3*terrain+(2 if field else int(near))+row*32
	var saved := _saved(_boards,key)
	if saved.is_empty() or lost(saved):
		clear()
		var faces := FMDuelProjection.PLACEMENT if near else FMDuelProjection.HAND
		if row:
			faces = ROW_VIEW.SET if row==1 else ROW_VIEW.BROWSE
		for i in faces.size():
			var face: Array = faces[i]
			if field:
				face = face.duplicate()
				var changes: Array = FMDuelProjection.PLACED[i]
				for k in range(0,changes.size(),2):
					face[changes[k]] = changes[k+1]
			if row:
				_row_face(face,1,6,11)
				if face.size()>16:
					_row_face(face,6,11,16)
			else:
				_triangle(face, 1, 6, 11)
				if face.size() > 16:
					_triangle(face, 6, 11, 16)
		saved = keep()
		_save(_boards,key,saved)
	bring(saved)


func _row_face(t: Array,a: int,b: int,c: int) -> void:
	var origin := b if t[b]<=t[a] and t[b]<=t[c] else (a if t[a]<=t[c] else c)
	if t[b]==t[c] and t[b]<=t[a]:
		origin = c
	_triangle(t,a,b,c,-1,128,origin)


# Interpolate the traced screen-space UVs and brightness with 12 fractional
# bits. Top/left edges belong to the triangle, bottom/right to its neighbor.
func _triangle(t: Array, a: int, b: int, c: int, page8 := -1, stride := 128, origin := -1, map_page := -1) -> void:
	var clut_id: int = t[0]
	var page := (0xbc8800 if clut_id >= 0x7fa8 else 0xbd0800)+0x75800*terrain
	var palette := page + ((clut_id >> 6) - 256) * 128 + (clut_id & 3) * 32
	var ax: int = t[a]
	var ay: int = t[a+1]
	var bx: int = t[b]
	var by: int = t[b+1]
	var cx: int = t[c]
	var cy: int = t[c+1]
	var area := (bx-ax)*(cy-ay) - (by-ay)*(cx-ax)
	if area == 0:
		return
	if origin<0:
		origin = b if bx<=ax and bx<=cx else (a if ax<=cx else c)
		# When the last two vertices tie on the left, the final one counts.
		if cx==bx and cx<=ax:
			origin = c
	if area < 0:
		_triangle(t, a, c, b, page8, stride, origin, map_page)
		return
	if hd:
		hd.triangle(self,t,a,b,c,palette,page,page8,stride,map_page)
	var xmin := maxi(0, mini(ax, mini(bx, cx)))
	var xmax := mini(320, maxi(ax, maxi(bx, cx)))
	var ymin := maxi(0, mini(ay, mini(by, cy)))
	var ymax := mini(240, maxi(ay, maxi(by, cy)))
	var dx := Vector3i.ZERO
	var dy := Vector3i.ZERO
	var base := Vector3i.ZERO
	var tint_dx := Vector3i.ZERO
	var tint_dy := Vector3i.ZERO
	var tint_base := Vector3i.ZERO
	if colored or map_page==-3:
		for channel in 3:
			var shift := channel*8
			var ch: int = (t[a+4]>>shift)&255
			var ab: int = ((t[b+4]>>shift)&255)-ch
			var ac: int = ((t[c+4]>>shift)&255)-ch
			tint_dx[channel] = ((ab*(cy-ay)-ac*(by-ay))<<12)/area
			tint_dy[channel] = ((ac*(bx-ax)-ab*(cx-ax))<<12)/area
			# UV and Gouraud RGB start at the same hardware vertex.
			# Re-anchoring rounded slopes at the first submitted point
			# can shift entire bands of the dither pattern.
			var anchor := origin if colored else a
			ch = (t[anchor+4]>>shift)&255
			tint_base[channel] = (ch<<12)+2048-t[anchor]*tint_dx[channel]-t[anchor+1]*tint_dy[channel]
	for j in 3:
		var i := 2 + j
		if colored and j==2:
			break
		var ab: int = t[b+i] - t[a+i]
		var ac: int = t[c+i] - t[a+i]
		dx[j] = ((ab*(cy-ay) - ac*(by-ay)) << 12) / area
		dy[j] = ((ac*(bx-ax) - ab*(cx-ax)) << 12) / area
		base[j] = (int(t[origin+i]) << 12) + 2048 - int(t[origin]) * dx[j] - int(t[origin+1]) * dy[j]
	if map_page==-4:
		if lens_page!=lens_x+clut_id:
			lens_page = lens_x+clut_id
			_lens_tags.resize(256)
			_lens_tags.fill(-1)
			_lens_line.resize(1024)
		_lens_rows([ax,ay,bx,by,cx,cy],xmin,xmax,ymin,ymax,clampi(t[origin+1],ymin,ymax),clut_id,base,dx,dy,tint_base,tint_dx,tint_dy)
		return
	if map_page>=-1 or map_page==-7:
		lens_page = -1
	if map_page==-7:
		_impact_rows(ax,ay,bx,by,cx,cy,xmin,xmax,ymin,ymax,clut_id,base,dx,dy,tint_base,tint_dx,tint_dy)
		return
	if xmin>=xmax:
		return
	var edges := PackedInt32Array([ax,ay,bx-ax,by-ay,bx,by,cx-bx,cy-by,cx,cy,ax-cx,ay-cy])
	if map_page==-2:
		# A shadow whose strength follows the vertices.
		_shaded_rows(edges,xmin,xmax,ymin,ymax,-2,Vector3i.ONE*base.z,Vector3i.ONE*dx.z,Vector3i.ONE*dy.z)
	elif map_page in [-3,-5,-6,-8,-9]:
		_shaded_rows(edges,xmin,xmax,ymin,ymax,map_page,tint_base,tint_dx,tint_dy)
	else:
		var source := surface
		var layout := [surface_base,128,Texels.HALVES if surface_8bit else Texels.NIBBLES,clut_id]
		if not surface.is_empty():
			if surface_base<0:
				layout[2] = Texels.NONE
		elif map_page>=0:
			source = map_vram
			layout = [256*2048+(map_page&15)*128,2048,Texels.BYTES if map_page&128 else Texels.NIBBLES,clut_id*32,true]
		elif page8>=0:
			source = wa
			layout = [page8,stride,Texels.BYTES,clut_id]
		else:
			source = wa
			layout = [page,128,Texels.NIBBLES,palette]
		_textured_rows(source,layout,edges,xmin,xmax,ymin,ymax,base,dx,dy,tint_base,tint_dx,tint_dy)


enum Texels { NONE, NIBBLES, BYTES, HALVES }


# The loops below run on several threads at once. Arrays are held in
# locals and the matrix belongs to the raster, because reading a shared
# array for every pixel makes the threads wait for each other.
var _dither := PackedInt32Array(FMRetailTitleScreen.DITHER_MATRIX)


func _textured_rows(texture: PackedByteArray, layout: Array, e: PackedInt32Array, xmin: int, xmax: int, ymin: int, ymax: int,
		base: Vector3i, dx: Vector3i, dy: Vector3i, tint: Vector3i, tx: Vector3i, ty: Vector3i) -> void:
	var matrix := _dither
	var start: int = layout[0]
	var stride: int = layout[1]
	var kind: int = layout[2]
	var clut: int = layout[3]
	var windowed := not surface.is_empty()
	var keep_u := ~window_mask.x if windowed else -1
	var keep_v := ~window_mask.y if windowed else -1
	var add_u := window_offset.x if windowed else 0
	var add_v := window_offset.y if windowed else 0
	# On the maps every texel but index 0 is marked for blending.
	var marked := layout.size()>4
	var shadow := (31*shadow_level)>>4 if shadow_level>=0 else -1
	var mode := 1 if average_texture else (2 if subtract_texture else (4 if quarter_texture else (3 if additive else 0)))
	var mark := 32768 if framebuffer_texture else 0
	var tinted := colored
	var ds := dx.x
	var dt := dx.y
	var red_step := tx.x if tinted else dx.z
	var green_step := tx.y
	var blue_step := tx.z
	for y in range(ymin,ymax):
		var left := xmin
		var right := xmax
		for i in 3:
			var h := e[4*i+3]
			if h>0:
				right = mini(right,e[4*i]+ceili(float(e[4*i+2]*(y-e[4*i+1]))/h))
			elif h<0:
				left = maxi(left,e[4*i]+ceili(float(e[4*i+2]*(y-e[4*i+1]))/h))
		if right<=left:
			continue
		var first := base+dy*y+dx*left
		var s := first.x-ds
		var t := first.y-dt
		var red := first.z
		var green := 0
		var blue := 0
		if tinted:
			red = tint.x+ty.x*y+red_step*left
			green = tint.y+ty.y*y+green_step*left-green_step
			blue = tint.z+ty.z*y+blue_step*left-blue_step
		red -= red_step
		var bias := (y&3)*4
		var at := y*WIDTH
		for x in range(left,right):
			s += ds
			t += dt
			red += red_step
			if tinted:
				green += green_step
				blue += blue_step
			var color := clut
			if kind:
				var u := ((s>>12)&255&keep_u)|add_u
				var v := ((t>>12)&255&keep_v)|add_v
				var index: int
				if kind==Texels.NIBBLES:
					index = (texture[start+stride*v+(u>>1)]>>(4*(u&1)))&15
				elif kind==Texels.HALVES:
					index = texture[start+128*v+(u&127)+(u>>7)*32768]
				else:
					index = texture[start+stride*v+u]
				color = texture.decode_u16(clut+2*index)
				if marked and index:
					color |= 32768
			if not color:
				continue
			var d := matrix[bias+(x&3)]
			if shadow>=0:
				var under := pixels[at+x]
				var amount := clampi((shadow+d)>>3,0,31)
				pixels[at+x] = maxi(0,(under&31)-amount) | maxi(0,(under&992)-(amount<<5)) | maxi(0,(under&31744)-(amount<<10))
				continue
			var rgb: int
			if tinted:
				rgb = clampi((((color&31)*(red>>12)>>4)+d)>>3,0,31) | clampi((((color>>5&31)*(green>>12)>>4)+d)>>3,0,31)<<5 | clampi((((color>>10&31)*(blue>>12)>>4)+d)>>3,0,31)<<10
			else:
				var light := red>>12
				rgb = clampi((((color&31)*light>>4)+d)>>3,0,31) | clampi((((color>>5&31)*light>>4)+d)>>3,0,31)<<5 | clampi((((color>>10&31)*light>>4)+d)>>3,0,31)<<10
			if mode and color&32768:
				var bg := pixels[at+x]
				if mode==1:
					rgb = ((bg&0x7bde)>>1)+((rgb&0x7bde)>>1)+(bg&rgb&1057)
				elif mode==2:
					rgb = maxi(0,(bg&31)-(rgb&31)) | maxi(0,(bg&992)-(rgb&992)) | maxi(0,(bg&31744)-(rgb&31744))
				else:
					if mode==4:
						rgb = (rgb&0x739c)>>2
					rgb = mini(31,(bg&31)+(rgb&31)) | mini(992,(bg&992)+(rgb&992)) | mini(31744,(bg&31744)+(rgb&31744))
			pixels[at+x] = rgb|(color&mark)


# Shaded faces without a texture. The arena's (-3) are blue-green, solid
# ones are dithered (-8) or flat (-9), light layers are dithered (-5) or
# flat (-6) and blended, shadows (-2) are always subtracted.
func _shaded_rows(e: PackedInt32Array, xmin: int, xmax: int, ymin: int, ymax: int, kind: int,
		tint: Vector3i, tx: Vector3i, ty: Vector3i) -> void:
	var matrix := _dither
	var opaque := kind==-3
	var solid := kind<=-8
	var dithered := kind!=-6 and kind!=-9
	var mode := 2 if kind==-2 or subtract_texture else (1 if average_texture else (4 if quarter_texture else 3))
	for y in range(ymin,ymax):
		var left := xmin
		var right := xmax
		for i in 3:
			var h := e[4*i+3]
			if h>0:
				right = mini(right,e[4*i]+ceili(float(e[4*i+2]*(y-e[4*i+1]))/h))
			elif h<0:
				left = maxi(left,e[4*i]+ceili(float(e[4*i+2]*(y-e[4*i+1]))/h))
		if right<=left:
			continue
		var level := tint+left*tx+y*ty
		var red := level.x-tx.x
		var green := level.y-tx.y
		var blue := level.z-tx.z
		var bias := (y&3)*4
		var at := y*WIDTH
		for x in range(left,right):
			red += tx.x
			green += tx.y
			blue += tx.z
			var d := matrix[bias+(x&3)] if dithered else 0
			var r := clampi((red/4096+d)>>3,0,31)
			var g := clampi((green/4096+d)>>3,0,31)
			if opaque:
				pixels[at+x] = r | g*1056
				continue
			var b := clampi((blue/4096+d)>>3,0,31)
			if solid:
				pixels[at+x] = r | g<<5 | b<<10
				continue
			var bg := pixels[at+x]
			if mode==3:
				r = mini(31,(bg&31)+r)
				g = mini(31,(bg>>5&31)+g)
				b = mini(31,(bg>>10&31)+b)
			elif mode==4:
				r = mini(31,(bg&31)+(r>>2))
				g = mini(31,(bg>>5&31)+(g>>2))
				b = mini(31,(bg>>10&31)+(b>>2))
			elif mode==2:
				r = maxi(0,(bg&31)-r)
				g = maxi(0,(bg>>5&31)-g)
				b = maxi(0,(bg>>10&31)-b)
			else:
				r = ((bg&31)+r)>>1
				g = ((bg>>5&31)+g)>>1
				b = ((bg>>10&31)+b)>>1
			pixels[at+x] = r | g<<5 | b<<10


# Refraction faces, read through the texture cache. Rows run from the
# interpolation origin down, then from there up, because the texture is
# also the target.
func _lens_rows(p: Array, xmin: int, xmax: int, ymin: int, ymax: int, split: int, column: int,
		base: Vector3i, dx: Vector3i, dy: Vector3i, tint: Vector3i, tx: Vector3i, ty: Vector3i) -> void:
	var edges := [Vector4i(p[0],p[1],p[2]-p[0],p[3]-p[1]),Vector4i(p[2],p[3],p[4]-p[2],p[5]-p[3]),Vector4i(p[4],p[5],p[0]-p[4],p[1]-p[5])]
	for step in range(ymin,ymax):
		var y := step+split-ymin
		if y>=ymax:
			y = ymax-1-step+ymin
		var left := xmin
		var right := xmax
		for edge: Vector4i in edges:
			if edge.w>0:
				right = mini(right,edge.x+ceili(float(edge.z*(y-edge.y))/edge.w))
			elif edge.w<0:
				left = maxi(left,edge.x+ceili(float(edge.z*(y-edge.y))/edge.w))
		if right<=left:
			continue
		var s: int = base.x+dy.x*y+dx.x*(left-1)
		var t: int = base.y+dy.y*y+dx.y*(left-1)
		var red: int = tint.x+ty.x*y+tx.x*(left-1)
		var green: int = tint.y+ty.y*y+tx.y*(left-1)
		var blue: int = tint.z+ty.z*y+tx.z*(left-1)
		var step_s := dx.x
		var step_t := dx.y
		var step_red := tx.x
		var step_green := tx.y
		var step_blue := tx.z
		var dither := (y&3)*4
		for x in range(left,right):
			s += step_s
			t += step_t
			red += step_red
			green += step_green
			blue += step_blue
			var u := (s>>12)&255
			var v := (t>>12)&255
			var at := (v<<10)+lens_page+u
			var line := ((at>>2)&7)|((at>>7)&248)
			if _lens_tags[line]!=at>>2:
				_lens_tags[line] = at>>2
				for i in 4:
					_lens_line[line*4+i] = _lens_texel(column+(u&~3)+i,v)
			var color := _lens_line[line*4+(at&3)]
			if color<=0:
				continue
			var d: int = FMRetailTitleScreen.DITHER_MATRIX[dither+(x&3)]
			var rgb := clampi((((color&31)*(red>>12)>>4)+d)>>3,0,31) | clampi((((color>>5&31)*(green>>12)>>4)+d)>>3,0,31)<<5 | clampi((((color>>10&31)*(blue>>12)>>4)+d)>>3,0,31)<<10
			var pos := y*WIDTH+x
			if color&32768:
				var bg := pixels[pos]
				if average_texture:
					rgb = ((bg&0x7bde)>>1)+((rgb&0x7bde)>>1)+(bg&rgb&1057)
				elif subtract_texture:
					rgb = _subtract(bg,rgb)
				elif additive or quarter_texture:
					if quarter_texture:
						rgb = (rgb&0x739c)>>2
					rgb = mini(31,(bg&31)+(rgb&31)) | mini(992,(bg&992)+(rgb&992)) | mini(31744,(bg&31744)+(rgb&31744))
			pixels[pos] = rgb|(color&32768)


func _lens_texel(column: int, v: int) -> int:
	if column<WIDTH and v<HEIGHT:
		return pixels[v*WIDTH+column]
	if v>=HEIGHT and lens_x+column<512:
		var pos := lens_x+column
		return lens_palettes[pos>>8].decode_u16(0x48000+(v&7)*512+(pos&255)*2)
	if v<HEIGHT and lens_x==320:
		return wa.decode_u16(FONT+v*128+(column-WIDTH)*2)
	if v<HEIGHT and not beside.is_empty():
		return beside[v*WIDTH+column-WIDTH]
	return -1


# Card-view additive quads. Solve the same top-left edge tests for x
# to avoid testing a screen-sized bounding box around every thin ray.
func _impact_rows(ax:int,ay:int,bx:int,by:int,cx:int,cy:int,xmin:int,xmax:int,ymin:int,ymax:int,
		clut:int,base:Vector3i,dx:Vector3i,dy:Vector3i,tint:Vector3i,tx:Vector3i,ty:Vector3i) -> void:
	var edges := [Vector4i(ax,ay,bx-ax,by-ay),Vector4i(bx,by,cx-bx,cy-by),Vector4i(cx,cy,ax-cx,ay-cy)]
	for y in range(ymin,ymax):
		var left := xmin
		var right := xmax
		for edge: Vector4i in edges:
			if edge.w>0:
				right = mini(right,edge.x+ceili(float(edge.z*(y-edge.y))/edge.w))
			elif edge.w<0:
				left = maxi(left,edge.x+ceili(float(edge.z*(y-edge.y))/edge.w))
		if right<=left:
			continue
		var row := base+dy*y
		var level := tint+ty*y
		for x in range(left,right):
			var u := ((row.x+x*dx.x)>>12)&255
			var v := ((row.y+x*dx.y)>>12)&255
			var offset := surface_base+128*v
			var index := surface[offset+(u&127)+(u>>7)*32768] if surface_8bit else (surface[offset+(u>>1)] >> (4*(u&1)))&15
			var color := surface.decode_u16(clut+index*2)
			if not color:
				continue
			var d := int(FMRetailTitleScreen.DITHER_MATRIX[(y&3)*4+(x&3)])
			var red := clampi((((color&31)*((level.x+x*tx.x)>>12)>>4)+d)>>3,0,31)
			var green := clampi(((((color>>5)&31)*((level.y+x*tx.y)>>12)>>4)+d)>>3,0,31)
			var blue := clampi(((((color>>10)&31)*((level.z+x*tx.z)>>12)>>4)+d)>>3,0,31)
			var pos := y*WIDTH+x
			var bg := pixels[pos] if color&32768 else 0
			pixels[pos] = mini(31,(bg&31)+red) | mini(992,(bg&992)+(green<<5)) | mini(31744,(bg&31744)+(blue<<10))


# A 2C textured quad for each disappearing menu glyph. Each step
# starts another pair, staggered by row. Coordinates are relative to
# the original glyph; the stretched corners sample adjacent font ink.
const TURN := [
	[0,-1,16,-1,-1,14,15,16],[1,-2,16,0,-1,13,14,17],
	[2,-2,16,1,-1,12,13,17],[2,-3,16,2,-1,11,13,18],
	[3,-3,15,3,0,10,12,18],[4,-3,15,3,0,10,11,18],
	[4,-3,14,4,1,9,11,18],[5,-3,13,4,2,9,10,18],
	[5,-3,12,4,3,9,10,18],[6,-3,11,3,4,10,9,18],
	[6,-3,10,3,5,10,9,18],[7,-3,9,2,6,11,8,18],
	[7,-2,8,1,7,12,8,17],[7,-2,8,0,7,13,8,17],
	[7,-1,8,-1,7,14,8,16],
]


func turn_menu(lines: PackedStringArray, tick: int) -> void:
	surface = wa
	surface_base = FONT
	for row in range(lines.size()-1,-1,-1):
		for i in range(lines[row].length()-1,-1,-1):
			var age := tick+1-i/2-maxi(0,row*2-1)
			var src := FMRetailBitmapFont.glyph_source(lines[row][i])
			if age>=TURN.size() or not src.size.x:
				continue
			var x := 16+8*i
			var y := 174+12*row
			var u := int(src.position.x)
			var v := int(src.position.y)
			if age<0:
				_sprite(FONT,TEXT,x,y,u,v,8,12)
				continue
			var p: Array = TURN[age]
			var t := [TEXT,x+p[0],y+p[1],u,v,128,x+p[2],y+p[3],u+15,v,128,
				x+p[4],y+p[5],u,v+15,128,x+p[6],y+p[7],u+15,v+15,128]
			_triangle(t,1,6,11)
			_triangle(t,6,11,16)
	surface = PackedByteArray()
	surface_base = -1


# F6 speaker change: a pair of textured quads pinched toward the
# center, stretching down behind the dialogue frame. The PS1 uses
# different rounding at the two edges, including at steps 8 and 16.
func speaker_fold(src: int, step: int) -> void:
	var x := step*9/8
	var l := 240+x
	var r := 287-x+int(step%8==0)
	var bottom: int = 144+[0,2,4,7,9,11,14,16,19,21,23,26,28,31,33,35,38,40,43,45][step]
	var light := 128-step*6
	var t := [0xb60a00,l,96,0,0,light,r,96,47,0,light,
		l,bottom,0,47,light,r,bottom,47,47,light]
	for pass_id in 2:
		subtract_texture = pass_id==0
		additive = pass_id==1
		_triangle(t,1,6,11,src,48)
		_triangle(t,6,11,16,src,48)
		t[0] = src+0x900
	subtract_texture = false
	additive = false


func text(value: String, x: int, y: int, max_chars := 40, ink := TEXT) -> void:
	for ch in value.left(max_chars):
		var src := FMRetailBitmapFont.glyph_source(ch)
		if src.size.x:
			_sprite(FONT, ink, x, y, int(src.position.x), int(src.position.y), 8, 12)
		x += 8


# Incoming text flashes in as two textured 3E quads. The trailing
# edge sweeps from +38 to +10 while the leading edge rises 7 pixels.
# Older glyphs are in front of their right-hand neighbours.
func rising_line(value: String, x: int, y: int, tick: int) -> void:
	if tick<0:
		return
	surface = wa
	surface_base = FONT
	for i in range(mini(35,mini(value.length()-1,tick/2)),-1,-1):
		var age := tick-i*2
		var src := FMRetailBitmapFont.glyph_source(value[i])
		if age<0 or not src.size.x:
			continue
		var u := int(src.position.x)
		var v := int(src.position.y)
		var left := x+8*i
		if age>=15:
			_sprite(FONT,TEXT,left,y,u,v,8,12)
			continue
		var right := left+38-age*2
		var a := mini(128,16+age*16)
		var b := maxi(0,age*16-112)
		var t := [0xb60a00,left,y+7-age/2,u,v,a,right,y,u+8,v,b,
			left,y+12,u,v+12,a,right,y+12,u+8,v+12,b]
		for pass_id in 2:
			subtract_texture = pass_id==0
			additive = pass_id==1
			_triangle(t,1,6,11)
			_triangle(t,6,11,16)
			t[0] = TEXT
	surface = PackedByteArray()
	surface_base = -1
	subtract_texture = false
	additive = false


## One character on its way in: a bright streak that shrinks to its place.
## `empty` rows at its top belong to another picture of the page.
func rise(page: int, clut: int, u: int, v: int, w: int, h: int, x: int, y: int, age: int, empty := 0) -> void:
	if age>=RISEN:
		_sprite(page,clut,x,y+empty,u,v+empty,w,h-empty)
		return
	var right := x+38-2*age+w-8
	var a := mini(128,16+age*16)
	var b := maxi(0,age*16-112)
	var last := mini(255,u+w)
	var t := [0xb60a00,x,y+7-age/2,u,v,a,right,y,last,v,b,x,y+h,u,v+h,a,right,y+h,last,v+h,b]
	if not empty:
		_risen(wa,page,t,clut)
		return
	var bare := wa.slice(page,0xb60a20)
	for row in range(v,v+empty):
		for i in w/2:
			bare[row*128+u/2+i] = 0
	var list := hd
	if list:
		# Remastered knows this picture by its place in the file.
		var before := pixels.duplicate()
		_risen(wa,page,t,clut)
		pixels = before
	hd = null
	t[0] = 0xb60a00-page
	_risen(bare,0,t,clut-page)
	hd = list


func _risen(source: PackedByteArray, base: int, t: Array, clut: int) -> void:
	surface = source
	surface_base = base
	for pass_id in 2:
		subtract_texture = pass_id==0
		additive = pass_id==1
		_triangle(t,1,6,11)
		_triangle(t,6,11,16)
		t[0] = clut
	surface = PackedByteArray()
	surface_base = -1
	subtract_texture = false
	additive = false


# Two 3E quads per glyph. The first subtracts the white mask;
# the second adds the antialiased ink. Both are Gouraud shaded.
func fading_line(value: String, x: int, y: int, tick: int, clut := TEXT) -> void:
	var top := clampi(80-tick*16,0,128)
	var bottom := clampi(208-tick*16,0,128)
	for ch in value.left(36):
		var src := FMRetailBitmapFont.glyph_source(ch)
		if src.size.x:
			if hd:
				hd.fading_glyph(self,x,y,src.position,top,bottom,clut)
			for row in 12:
				var intensity := top+((bottom-top)*row+6)/12
				var addr := FONT+(int(src.position.y)+row)*128
				for i in 8:
					var u := int(src.position.x)+i
					var idx := (wa[addr+(u>>1)]>>((u&1)*4))&15
					if idx==0:
						continue
					var d := int(FMRetailTitleScreen.DITHER_MATRIX[((y+row)&3)*4+((x+i)&3)])
					var ink := wa.decode_u16(clut+idx*2)
					var mask := maxi(0,(((31*intensity)>>4)+d)>>3)
					var light := 0
					for shift in [0,5,10]:
						light |= maxi(0,((((ink>>shift&31)*intensity)>>4)+d)>>3)<<shift
					var pos := (y+row)*WIDTH+x+i
					pixels[pos] = _subtract(pixels[pos],mask*1057)+light
		x += 8


func _digits(value: int, x: int, y: int, count: int, shade: int, strip := false) -> void:
	for i in count:
		var digit := value % 10 if value > 0 or i == 0 else 10
		if strip and digit==10:
			break
		if strip:
			_sprite(ICON, WHITE, x - i*8, y, 128 + digit*8, 112, 8, 8)
		else:
			_sprite(SMALL, GOLD, x - i*8, y, digit*8, 88, 8, 8, true, shade)
		value /= 10


# WA HUD glyphs grouped in the same split strips as the original.
const FIELD_LABELS := [
	[[32,112,64,16]], [[24,64,112,32]],
	[[16,96,80,32],[48,112,32,16]], [[17,64,96,32],[49,112,96,16]],
	[[16,64,80,32],[48,112,48,16]], [[28,96,112,24]],
	[[28,96,96,16],[44,120,112,8]]
]


func _field_name(offset := 0) -> void:
	for part in [[12,24,24,96,8,24],[20,24,40,96,24,24],[60,24,32,96,8,24],[44,24,48,96,16,24],[20,24,24,88,40,8]]:
		_sprite(ICON, 0xb609a0, part[0]-offset,part[1],part[2],part[3],part[4],part[5])
	for part in FIELD_LABELS[terrain]:
		_sprite(ICON,0xb609a0,part[0]-offset,32,part[1],part[2],part[3],14)


func _hud(players: Array, active: int, remaining: int, offset := 0, lag := 0) -> void:
	_field_name(offset)
	_sprite(ICON, 0xb609c0+32*active, 248+offset,16,128,128,64,40)
	for p in 2:
		var light := 128 if p == active else 64
		var rest := int(players[p].get("deck_remaining", 35)) + (remaining if p == 0 else 0)
		_digits(rest,302+lag,37 if p == 0 else 27,2,light)
		_digits(int(players[p].life_points),301+lag,45 if p == 0 else 19,4,light)


static func type_index(card: Dictionary) -> int:
	if card.get("type") is Dictionary:
		return int(card.type.id)
	var n := TYPES.find(str(card.get("retail_type",card.get("monster_type",""))).to_lower())
	return maxi(0,n)


static func stars(card: Dictionary) -> Array:
	if card.has("guardian_stars"):
		return card.guardian_stars
	if card.has("guardian_star_1"):
		return [card.guardian_star_1.name, card.guardian_star_2.name]
	return [card.get("guardian_primary","none"), card.get("guardian_secondary","none")]


func _star(value: String, x: int, y: int) -> void:
	var n := STARS.find(value.to_lower()) - 1
	if n >= 0:
		_sprite(ICON,0xb60500,x,y,128+16*(n%8),48+16*(n/8),16,16)


func _type_icon(id: int, x: int, y: int) -> void:
	_sprite(ICON,0xb60200+32*id,x,y,128+16*(id%8),16*(id/8),16,16)


# "Magic", "Trap", "Ritual" or "Equip".
func _kind_word(kind: int, x: int, y: int, shade := 128) -> void:
	_sprite(SMALL,GOLD,x,y,[0,64,96,32][kind-20],96,32,16,true,shade)


func _strip(card: Dictionary, slide: int, field := false) -> void:
	var y := 174 + slide
	_sprite(STONE,0xb83000,0,y,0,0,128,64)
	_sprite(STONE,0xb83000,128,y,0,64,64,64)
	_sprite(STONE,0xb83000,192,y,1,0,127,64,false,128,false,true)
	_sprite(STONE,0xb83000,0,y+64,128,56,128,8)
	_sprite(STONE,0xb83000,128,y+64,176,0,64,8)
	_sprite(STONE,0xb83000,192,y+64,128,56,128,8,false,128,false,true)
	if not card.is_empty():
		_facts(card,210,field)


func _facts(card: Dictionary, y: int, field := false) -> void:
	text(card.name,16,y+2,24)
	var id := type_index(card)
	_type_icon(id,253,y)
	if id >= 20:
		_kind_word(id,271,y)
		return
	for i in 2:
		_sprite(ICON,WHITE,211,y+i*8,208+i*8,88,8,8)
		_digits(int(card.attack if i==0 else card.defense),243,y+i*8,4,128,true)
	if field:
		_star(str(card.get("guardian", stars(card)[0])),279,y)
	else:
		for i in 2:
			_star(str(stars(card)[i]),271+18*i,y)


static func _fit(art: Texture2D, at: Vector2, large: bool) -> Rect2i:
	return Rect2i(FMRetailCardView.fitted_artwork_rect(Rect2(at,Vector2(102,96) if large else Vector2(40,32)),art.get_size()))


## The picture of a Studio card at both sizes. Has to be there before threads
## draw ahead: a thread that asks the graphics card for a picture waits for
## the main thread, which may be waiting for that thread to end.
static func print_art(art: Texture2D) -> void:
	if art.has_meta("prints"):
		return
	var prints := {}
	for large in [true,false]:
		var fit := _fit(art,Vector2.ZERO,large)
		var image: Image = art.get_image().duplicate()
		image.resize(maxi(1,fit.size.x),maxi(1,fit.size.y),Image.INTERPOLATE_BILINEAR)
		prints[large] = image
	art.set_meta("prints",prints)


func _art(card: Dictionary, x: int, y: int, large: bool, shade := 128) -> void:
	var num := int(card.get("retail_id", 0)) - 1
	if num >= 0 and num < 722:
		var page := 0x169000 + num*0x3800 if large else num*0x800
		var w := 102 if large else 40
		_sprite(page,page + (0x2640 if large else 0x500),x,y,0,0,w,96 if large else 32,true,shade,false,false,w)
	elif card.get("_workshop_art") is Texture2D:
		if not card._workshop_art.has_meta("prints"):
			print_art(card._workshop_art)
		var src: Image = card._workshop_art.get_meta("prints")[large]
		var fit := _fit(card._workshop_art,Vector2(x,y),large)
		if hd:
			hd.picture(card._workshop_art,Rect2(fit),shade/128.0)
		for j in fit.size.y:
			for i in fit.size.x:
				var pt := fit.position + Vector2i(i,j)
				if pt.x<0 or pt.x>=320 or pt.y<0 or pt.y>=240:
					continue
				var col := src.get_pixel(i,j)
				var color := (col.r8>>3) | ((col.g8>>3)<<5) | ((col.b8>>3)<<10)
				pixels[pt.y*WIDTH+pt.x] = color if shade==128 else (color>>1)&0x3def


func _small(card: Dictionary, x: int, y: int, shade := 128, back := false) -> void:
	if back:
		_sprite(SMALL,GOLD,x,y,56,128,52,60,true,shade)
		return
	var kind := type_index(card)
	var palette := GOLD + (512*(kind-19) if kind in [20,21,22] else 512 if kind==23 else 0)
	_sprite(SMALL,palette,x,y,0,128,52,60,true,shade)
	_art(card,x+6,y+6,false,shade)
	if kind < 20:
		_sprite(SMALL,GOLD,x+5,y+40,120,112,8,16,true,shade)
		_digits(int(card.attack),x+38,y+40,4,shade)
		_digits(int(card.defense),x+38,y+48,4,shade)
	else:
		_kind_word(kind,x+10,y+40,shade)


func _full(card: Dictionary, battle := false, defense_focus := false, current := false) -> void:
	var kind := type_index(card)
	var clut: int = 0xb84000 if kind<20 else [0xb84200,0xb84400,0xb84600,0xb84200][kind-20]
	# On a turned card the pieces overlap at their seams, so the order counts.
	if kind<20:
		_sprite(LARGE,clut,2,152,0,128,128,64,true)
	else:
		_sprite(LARGE,clut,2,24,0,0,128,128,true)
	_sprite(LARGE,clut,130,24,128,0,16,128,true)
	_sprite(LARGE,clut,130,152,160,0,16,72,true)
	if kind<20:
		_sprite(LARGE,clut,2,24,0,0,128,128,true)
	_sprite(LARGE,clut,2,216,192,16,64,8,true)
	_sprite(LARGE,clut,66,216,192,24,64,8,true)
	if kind>=20:
		_sprite(LARGE,clut,2,152,0,192,128,64,true)
	var attr: Variant = card.get("attribute","")
	var id := int(attr.id) if attr is Dictionary else ATTRIBUTES.find(str(attr).to_lower())
	if kind >= 20:
		id = 7 if kind == 21 else 6
	if id in range(8):
		_sprite(STONE,0xb84e00+id*32,112,37,id*16,128,16,16,false,128,true)
	if kind < 20:
		for i in clampi(int(card.get("level",0)),0,12):
			_sprite(STONE,0xb84180,121-i*9,56,0,144,9,9,false,128,true)
		for i in 2:
			var ink := 0xb843e0 if battle and i!=int(defense_focus) else 0xb841e0
			_sprite(STONE,ink,74,182+i*11,0,206+i*12,24,12,false,128,true)
			var stat := int(card.get("printed_attack",card.attack) if i==0 else card.get("printed_defense",card.defense))
			if current:
				stat = int(card.attack if i==0 else card.defense)
			for j in 4:
				var digit := stat%10 if j==0 or stat>0 else 10
				_sprite(STONE,ink,117-6*j,181+i*14,16+digit*6,144,6,13,false,128,true)
				stat /= 10
	else:
		_sprite(STONE,0xb841e0,74,55,0,[158,174,158,190][kind-20],56,16,false,128,true)
	if not _card_name(card,14,38):
		text(str(card.name),14,38,12)
	_art(card,21,74,true)


# The name on a large card is a picture of its own. Made cards have none.
func _card_name(card: Dictionary, x: int, y: int, width := 96) -> bool:
	var num := int(card.get("retail_id",0))
	if num<=0 or num>722:
		return false
	_sprite(0x169000+(num-1)*0x3800+0x2840,0xb841c0,x,y,0,0,width,14,false,128,true,false,48)
	return true


func face(card: Dictionary) -> Image:
	clear()
	_full(card)
	var whole := image()
	var out := whole.get_region(Rect2i(2,24,140,196))
	if whole.has_meta("hd"):
		out.set_meta("hd",whole.get_meta("hd"))
	return out


func _description(card: Dictionary) -> void:
	for part in PANEL_PARTS:
		_sprite(PANEL,part[0],part[1],part[2],part[3],part[4],part[5],part[6])
	var id := type_index(card)
	_type_icon(id,148,34)
	var title := str(card.get("retail_type",card.get("monster_type",TYPES[id])))
	text(title.capitalize() if not card.has("type") else TYPES[id].capitalize(),172,36,17)
	if id<20:
		text("GUARDIAN STAR",148,60)
		for i in 2:
			var star := str(stars(card)[i])
			_star(star,156,74+16*i)
			text(star.capitalize(),180,76+16*i)
	var y := 116
	for line in str(card.get("description","")).split("\n"):
		text(line,148,y,21)
		y += 12
		if y>=210:
			break


func _guardian(card: Dictionary, choice: int, tick: int) -> void:
	_small(card,134,42)
	if hd:
		var edge := Color.WHITE*(160/255.0)
		var middle := Color.WHITE*(128/255.0)
		hd.polygon([Vector2(72,102),Vector2(248,102),Vector2(256,134),Vector2(64,134)],[edge,edge,middle,middle],FMHdList.Blend.SUBTRACT)
		hd.polygon([Vector2(64,134),Vector2(256,134),Vector2(248,166),Vector2(72,166)],[middle,middle,edge,edge],FMHdList.Blend.SUBTRACT)
	for y in range(102,166):
		var dy := absi(y-134)
		var x0 := 64 + (dy+3)/4
		for x in range(x0,256-dy/4):
			var dst := y*320+x
			var d := int(FMRetailTitleScreen.DITHER_MATRIX[(y & 3) * 4 + (x & 3)])
			var dim := (128+dy+d)>>3
			var shade := _subtract(pixels[dst],dim*1057)
			pixels[dst] = shade
	text("SELECT A GUARDIAN STAR",72,112)
	for i in 2:
		var star := str(stars(card)[i])
		_star(star,120,126+16*i)
		text(star.capitalize(),144,128+16*i)
	if hd:
		var strength := 188+roundi(sin(tick*TAU/48)*60)
		var low := Color(strength/1020.0,strength/1020.0,0)
		var high := Color(strength/255.0,strength/255.0,0)
		var y := 126+16*choice
		hd.polygon([Vector2(72,y),Vector2(248,y),Vector2(248,y+16),Vector2(72,y+16)],[low,low,high,high],FMHdList.Blend.ADD)
	for line in 16:
		var strength := 188+roundi(sin(tick*TAU/48)*60)
		var y := 126+16*choice+line
		for x in range(72,248):
			var d := int(FMRetailTitleScreen.DITHER_MATRIX[(y & 3) * 4 + (x & 3)])
			var glow := (strength/4+roundi(line*strength*3/64.0)+d)>>3
			var shade := pixels[y*320+x]
			pixels[y*320+x] = (shade&31744) | mini(31,(shade&31)+glow) | (mini(31,((shade>>5)&31)+glow)<<5)


const TURN_PARTS := [
	[[141,178,96,95,127,128],[171,178,138,138,146,146],[171,178,130,130,138,138],[163,171,138,138,146,146],[163,171,130,130,138,138],[156,163,137,138,145,146],[156,163,129,130,137,138],[148,156,137,137,145,145],[148,156,129,129,137,137],[140,147,129,129,145,145]],
	[[145,174,97,94,127,128],[168,174,138,138,146,147],[168,174,130,130,138,138],[162,168,138,138,146,146],[162,168,130,130,138,138],[157,162,137,138,145,146],[157,162,129,130,137,138],[151,157,137,137,145,145],[151,157,129,129,137,137],[145,150,129,129,144,145]],
	[[152,167,97,94,127,128],[164,167,138,139,147,147],[164,167,130,130,138,139],[161,164,138,138,146,147],[161,164,130,130,138,138],[158,161,137,138,145,146],[158,161,129,130,137,138],[155,158,137,137,145,145],[155,158,129,129,137,137],[151,155,129,129,144,144]],
	[],
	[[151,166,94,97,128,127],[163,166,137,136,145,144],[163,166,129,129,137,136],[160,163,137,137,145,145],[160,163,129,129,137,137],[157,160,138,137,146,145],[157,160,130,129,138,137],[154,157,138,138,147,146],[154,157,130,130,138,138],[150,154,130,130,147,147]],
	[[144,173,94,97,128,127],[167,173,137,137,145,144],[167,173,129,129,137,137],[161,167,137,137,145,145],[161,167,129,129,137,137],[156,161,138,137,146,145],[156,161,130,129,138,137],[150,156,138,138,146,146],[150,156,130,130,138,138],[144,149,130,130,147,146]],
	[[140,177,95,96,128,127],[170,177,137,137,145,145],[170,177,129,129,137,137],[162,170,137,137,145,145],[162,170,129,129,137,137],[155,162,138,137,146,145],[155,162,130,129,138,137],[147,155,138,138,146,146],[147,155,130,130,138,138],[139,146,130,130,146,146]],
]


func _quad(edge: Array, page: int, clut: int, u: int, v: int, w: int, h: int, stride := 128) -> void:
	var vertices := [clut,edge[0],edge[2],u,v,128,edge[1],edge[3],u+w-1,v,128,
		edge[0],edge[4],u,v+h-1,128,edge[1],edge[5],u+w-1,v+h-1,128]
	_triangle(vertices,1,6,11,page,stride)
	_triangle(vertices,6,11,16,page,stride)


# Draw a small card off screen, at the top left of its own buffer.
var _captured: FMHdList.Capture


func _small_capture(card: Dictionary, shade := 128, back := false) -> PackedInt32Array:
	var saved := pixels
	var record := hd
	pixels = PackedInt32Array()
	pixels.resize(WIDTH*HEIGHT)
	if hd:
		hd = FMHdList.new()
	_small(card,0,0,shade,back)
	var out := pixels
	if hd:
		_captured = FMHdList.capture(hd,Rect2(0,0,52,60))
	hd = record
	pixels = saved
	return out


func _turn_card(card: Dictionary, frame: int, face_up: bool, backwards := face_up) -> void:
	if frame==3:
		return
	var back := face_up if frame<3 else not face_up
	if frame>=7:
		_small(card,134,90,128,back)
		return
	var index := 6-frame if backwards else frame
	var edge: Array = FLIP[index]
	if back:
		_quad(edge,SMALL,GOLD,56,128,52,60)
		return
	var num := int(card.get("retail_id",0))
	if num>0 and num<=722 and type_index(card)<20:
		_quad(edge,SMALL,GOLD,0,128,52,60)
		var parts: Array = TURN_PARTS[index]
		var page := 0x800*(num-1)
		_quad(parts[0],page,page+0x500,0,0,40,32,40)
		for stat in 2:
			var value := int(card.defense if stat==0 else card.attack)
			for digit in 4:
				var n := value%10 if digit==0 or value>0 else 10
				_quad(parts[1+digit*2+stat],SMALL,GOLD,n*8,88,8,8)
				value /= 10
		_quad(parts[9],SMALL,GOLD,120,112,8,16)
		return
	var width := int(edge[1])-int(edge[0])
	var tmp := _small_capture(card,128,false)
	if hd:
		hd.warp(_captured,Rect2(0,0,1,1),[Vector2(edge[0],edge[2]),Vector2(edge[1],edge[3]),Vector2(edge[0],edge[4]),Vector2(edge[1],edge[5])])
	for i in width:
		var frac := float(i)/width
		var x := int(edge[0])+i
		var top := lerpf(edge[2],edge[3],frac)
		var bottom := lerpf(edge[4],edge[5],frac)
		for y in range(ceili(top),ceili(bottom)):
			var src := roundi((y-top)*59.0/(bottom-top))*320+roundi(frac*51)
			var color := tmp[src]
			if color:
				pixels[y*320+x] = _subtract(color,1057) if ((x+y)&1)==0 else color


func _cursor(x: int, frame: int) -> void:
	var phase := frame%16
	if phase>8:
		phase = 16-phase
	_sprite(ICON,POINTER,x,186,16*mini(7,phase),144,16,16,false,128,false,true)


func render(state: Dictionary, selected: int, phase: String, tick: int, choice := 0, face_up := false, marked: Variant = -1, result: Dictionary = {}) -> Image:
	terrain = clampi(int(state.get("terrain",0)),0,6)
	var players: Array = state.players
	var hand: Array = players[0].hand
	var chosen: Dictionary = hand[selected] if selected>=0 and selected<hand.size() else {}
	var near := phase in ["zone","field","target","place_magic","back_row","equip"]
	var row := 1 if phase=="place_magic" else (2 if phase=="back_row" else 0)
	var focus_side := int(phase=="target")
	_board(near,phase in ["field","target","equip"],row)
	var during := phase == "deal"
	var slide := 0
	if during:
		const PANEL_Y := [240,234,228,221,215,209,204,199,194,189,186,182,180,177,176,174]
		slide = PANEL_Y[mini(tick,15)]-174
	var visible_hand := hand.size() if not during else clampi(1+(tick-20)/8,0,hand.size())
	if during and tick<20:
		visible_hand = 0
	_hud(players,int(state.get("active_player",0)),hand.size()-visible_hand)
	for side in 2:
		for item in players[side].get("field",[]):
			if row==1:
				continue
			var slot := int(item.slot)
			if near:
				if side==focus_side:
					if item.get("defending",false):
						var tmp := _small_capture(item.card,128,item.get("face_down",false))
						if hd:
							var at := Vector2(4+63*slot,58)
							hd.warp(_captured,Rect2(0,0,1,1),[at+Vector2(0,52),at,at+Vector2(60,52),at+Vector2(60,0)])
						for y in 52:
							for x in 60:
								pixels[(58+y)*320+4+63*slot+x] = tmp[x*320+51-y]
					else:
						_small(item.card,8+63*slot,54,128,item.get("face_down",false))
			else:
				_field_card(item.card,slot,side,item.get("face_down",false),item.get("defending",false))
		var back: Array = players[side].get("back_row",[])
		for slot in back.size():
			if back[slot]==null:
				continue
			if row and side==0:
				_small({},8+63*slot,113 if row==2 else 55,128,true)
			elif not near:
				_field_card({},slot,side,true,false,true)
	if phase=="back_row":
		var placed: Variant = players[0].back_row[choice]
		_strip(placed if placed!=null else {},0,true)
		_zone_cursor(choice,tick,true,59)
		_hud(players,int(state.get("active_player",0)),0)
		return image()
	if phase=="guardian":
		_guardian(result if not result.is_empty() else chosen,choice,tick)
		return image()
	if phase in ["field","target","equip"]:
		var field: Array = players[focus_side].field
		if field.size():
			var entry: Dictionary = field[mini(choice,field.size()-1)]
			var card: Dictionary = {}
			if not focus_side or not entry.get("face_down",false):
				card = entry.card.duplicate()
				card.guardian = entry.guardian
			_strip(card,0,true)
			_zone_cursor(choice,tick,true)
			for side in 2:
				_sprite(ICON,0xb831e0,60-67*side+63*choice,42,176+64*side,168,16,16)
			_hud(players,int(state.get("active_player",0)),0)
			if focus_side:
				text("TARGET",136,22)
		return image()
	if phase in ["zone","place_magic"]:
		_zone_cursor(choice,tick)
		_sprite(STONE,0xb83000,0,116,128,64,128,64,false,128,false,true)
		_sprite(STONE,0xb83000,128,116,64,64,64,64)
		_sprite(STONE,0xb83000,192,116,128,64,128,64)
	_strip({} if during else chosen,slide)
	var focus := phase in ["lift","turn","flip","zone","place_magic"]
	var marks: Array = marked if marked is Array else [marked]
	var combining := marks.size()>=2
	for i in visible_hand:
		if focus and selected==i and not combining:
			continue
		var shift := 0
		if during:
			var t := tick-20-8*i
			shift = SLIDE[clampi(t,0,11)]
		var x := 14+60*i+shift
		var order := marks.find(i)
		_small(hand[i],x,146-(4 if order>=0 else 0),64 if focus and order<0 else 128)
		if order>=0:
			_sprite(ICON,0xb608a0,x,142,order*16,184,16,16)
	if not chosen.is_empty() and not during:
		if phase=="lift":
			var point: Array = LIFT[clampi(tick,0,LIFT.size()-1)]
			var t := (float(point[0])-14.0)/120.0
			_small(chosen,roundi(lerpf(14+60*selected,134,t)),point[1])
		elif phase in ["turn","flip"]:
			if phase=="flip":
				_turn_card(chosen,tick,face_up)
			else:
				_small(chosen,134,90,128,not face_up)
			var v := 160+16*((tick/5)%4)
			if phase=="flip":
				v = 192 if tick<4 else 160
			_sprite(ICON,POINTER,110,120,96,v,16,16,false,128,false,true)
			_sprite(ICON,POINTER,194,120,96,v,16,16)
		else:
			if phase in ["zone","place_magic"] and not combining:
				_small(chosen,14+selected*60,146,128,not face_up)
			_cursor(6+selected*60,(tick+(4 if phase=="place_magic" else 0))/4)
	if phase=="inspect":
		if hd:
			hd.fill(FMHdList.SCREEN,rgb(23*1057),FMHdList.Blend.SUBTRACT)
		for i in pixels.size():
			pixels[i] = _subtract(pixels[i],23*1057)
		_full(chosen)
		_description(chosen)
	return image()


func _zone_cursor(slot: int, tick: int, placed := false, offset := 0) -> void:
	var x := 2 + 63*slot
	var clut := 0xb83080+32*(tick/5%4)
	for p in [[0,8,176],[8,32,184],[24,16,176],[40,32,192],[56,8,208]]:
		var v := int(p[1])
		var h := 8 if p[0] in [0,56] else 16
		var u := int(p[2])
		var w := 8 if v==32 else 32
		var y := 53+int(p[0])-int(placed)+offset
		if w==8:
			_sprite(STONE,clut,x+31,y,176,v,w,h)
		if p[0]!=56:
			_sprite(STONE,clut,x,y,u,v,w,h,false,128,false,true)
		_sprite(STONE,clut,x+63-w,y,u,v,w,h)
		if p[0]==56:
			_sprite(STONE,clut,x,y,u,v,w,h,false,128,false,true)


func _field_card(card: Dictionary, slot: int, side: int, back := false, defending := false, rear := false) -> void:
	var far := side==1
	var x := (94+slot*27) if far else (48+slot*46)
	var y := 80 if far else 123
	var w := 23 if far else 38
	var h := 13 if far else 28
	if rear:
		y += -10 if far else 28
	if defending:
		x -= 2 if far else 3
		y += 1 if far else 2
		w += 4 if far else 6
		h -= 2 if far else 4
	var tmp := _small_capture(card,128,back)
	if hd:
		var top := -float(h/2)*(slot-2)/8
		var low := float(h-h/2)*(slot-2)/8
		var corners: PackedVector2Array = [Vector2(x+top,y),Vector2(x+w+top,y),Vector2(x+low,y+h),Vector2(x+w+low,y+h)]
		if defending:
			corners = [corners[2],corners[0],corners[3],corners[1]]
		hd.warp(_captured,Rect2(0,0,1,1),corners)
	for j in h:
		var offset := (j-h/2)*(slot-2)/8
		for i in w:
			var src := (j*59/h)*320+i*51/w
			if defending:
				src = (i*60/w)*320+51-j*52/h
			if tmp[src]:
				pixels[(y+j)*320+x+i+offset] = tmp[src]


const PANEL_PARTS := [
	[0xb83e20, 257, 33, 56, 24, 8, 24],
	[0xb83e20, 257, 57, 56, 24, 8, 24],
	[0xb83e20, 257, 81, 56, 64, 8, 32],
	[0xb83e20, 257, 109, 56, 24, 8, 16],
	[0xb83e20, 257, 125, 56, 40, 8, 32],
	[0xb83e20, 257, 157, 56, 40, 8, 32],
	[0xb83e20, 257, 189, 56, 64, 8, 32],
	[0xb83e20, 147, 109, 16, 24, 112, 16],
	[0xb83e20, 147, 125, 16, 40, 112, 32],
	[0xb83e20, 147, 157, 16, 40, 112, 32],
	[0xb83e20, 147, 189, 16, 64, 112, 32],
	[0xb83e20, 263, 109, 128, 0, 56, 16],
	[0xb83e20, 263, 125, 128, 16, 56, 32],
	[0xb83e20, 263, 157, 128, 16, 56, 32],
	[0xb83e20, 263, 189, 128, 40, 56, 32],
	[0xb83e00, 140, 112, 0, 24, 8, 64],
	[0xb83e00, 312, 112, 8, 24, 8, 64],
	[0xb83e00, 140, 176, 0, 48, 8, 40],
	[0xb83e00, 312, 176, 8, 48, 8, 40],
	[0xb83e00, 140, 210, 0, 8, 128, 8],
	[0xb83e00, 272, 210, 48, 16, 48, 8],
	[0xb83e00, 312, 82, 8, 64, 8, 24],
	[0xb83e00, 140, 82, 0, 64, 8, 24],
	[0xb83e00, 140, 106, 0, 8, 128, 8],
	[0xb83e00, 272, 106, 48, 16, 48, 8],
	[0xb83e00, 140, 58, 0, 24, 8, 24],
	[0xb83e00, 312, 58, 8, 24, 8, 24],
	[0xb83e20, 147, 57, 16, 24, 112, 24],
	[0xb83e20, 147, 81, 16, 64, 112, 32],
	[0xb83e20, 263, 57, 128, 0, 56, 24],
	[0xb83e20, 263, 81, 128, 40, 56, 32],
	[0xb83e00, 140, 26, 0, 0, 128, 8],
	[0xb83e00, 272, 26, 0, 16, 48, 8],
	[0xb83e20, 147, 33, 16, 24, 112, 24],
	[0xb83e20, 263, 33, 128, 0, 56, 24],
	[0xb83e00, 140, 50, 0, 8, 128, 8],
	[0xb83e00, 272, 50, 48, 16, 48, 8],
	[0xb83e00, 140, 34, 0, 72, 8, 16],
	[0xb83e00, 312, 34, 8, 72, 8, 16],
	[0xb83e00, 266, 26, 56, 0, 8, 8],
	[0xb83e00, 266, 50, 56, 8, 8, 8],
	[0xb83e00, 266, 106, 56, 8, 8, 8],
	[0xb83e00, 266, 210, 48, 8, 8, 8],
]
