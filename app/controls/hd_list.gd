class_name FMHdList
extends RefCounted

## Resolution-independent record of one 320x240 frame. The rasterizer adds
## the same primitives here while it draws, and FMHdView replays them with
## remastered textures. Only used by the Remastered graphics option: the
## Original renderer never creates a list.
enum Blend { OPAQUE, AVERAGE, ADD, QUARTER, SUBTRACT, MASK }
enum Kind { RECT, TRIANGLES, SNAPSHOT, LENS }
const SCREEN := Rect2(0,0,320,240)
const REMEMBERED := 1024


class Op extends RefCounted:
	var kind := Kind.RECT
	var blend := Blend.OPAQUE
	## FMHdPack.Slot, Texture2D or Capture. Null means a plain color.
	var source: Variant
	## Which texels of a partly transparent texture: 0 all, 1 solid, 2 glass.
	var layer := 0
	var to := Rect2()
	var from := Rect2()
	var tint := Color.WHITE
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var picture: Image


## A card drawn off screen and then turned, scaled or projected.
class Capture extends RefCounted:
	var list: FMHdList
	var region := Rect2()
	var id := 0
	var clear := false


static var _memory := {}
static var _order: Array[int] = []
static var _lock := Mutex.new()
var ops: Array[Op] = []
var _open: Op
var _glass: Op
var _slot: FMHdPack.Slot
var _key := Vector4i.ZERO
var _source: Variant
var _source_id := 0


func copy() -> FMHdList:
	var list := FMHdList.new()
	_open = null
	_glass = null
	list.ops = ops.duplicate()
	return list


## Cached framebuffers are plain pixel arrays. Pair each one with the list
## that produced it, so restoring the pixels restores the record as well.
static func remember(pixels: PackedInt32Array, list: FMHdList) -> void:
	var id := hash(pixels)
	var saved := list.copy()
	_lock.lock()
	if not _memory.has(id):
		_order.append(id)
		if _order.size()>REMEMBERED:
			_memory.erase(_order.pop_front())
	_memory[id] = saved
	_lock.unlock()


static func known(pixels: PackedInt32Array) -> bool:
	var id := hash(pixels)
	_lock.lock()
	var found := _memory.has(id)
	_lock.unlock()
	return found


static func recall(raster: FMDuelRaster, pixels: PackedInt32Array) -> FMHdList:
	_lock.lock()
	var saved: FMHdList = _memory.get(hash(pixels))
	_lock.unlock()
	if saved:
		return saved.copy()
	var list := FMHdList.new()
	list.collapse(raster)
	return list


## Replace the record with the finished pixels. The view smooths these like
## the Modern option, for effects that read back their own framebuffer.
func collapse(raster: FMDuelRaster) -> void:
	ops.clear()
	_open = null
	_glass = null
	var op := Op.new()
	op.kind = Kind.SNAPSHOT
	op.picture = raster.framebuffer()
	ops.append(op)


static func _weight(color: Color, blend: Blend) -> Color:
	# The shader doubles RGB, so a tint of 128/128 is stored as one half.
	# Alpha is how much of the destination an opaque texel hides.
	match blend:
		Blend.AVERAGE: return Color(color.r*0.25,color.g*0.25,color.b*0.25,0.5)
		Blend.ADD: return Color(color.r*0.5,color.g*0.5,color.b*0.5,0.0)
		Blend.QUARTER: return Color(color.r*0.125,color.g*0.125,color.b*0.125,0.0)
	return Color(color.r*0.5,color.g*0.5,color.b*0.5,1.0)


func _find(source: PackedByteArray, id: int, base: int, clut: int, eight: bool, stride: int, window := 0) -> FMHdPack.Slot:
	var key := Vector4i(id*2+int(eight),base,clut,stride|(window<<12))
	if key!=_key or not _slot:
		_key = key
		_slot = FMHdPack.slot(key,source)
	return _slot


func _parts(slot: FMHdPack.Slot, blend: Blend) -> Array:
	if blend==Blend.OPAQUE or blend==Blend.MASK or slot.stp==1:
		return [[0,blend]]
	if slot.stp==0:
		return [[0,Blend.OPAQUE]]
	return [[1,Blend.OPAQUE],[2,blend]]


func sprite(wa: PackedByteArray, page: int, clut: int, x: int, y: int, u: int, v: int, w: int, h: int,
		eight: bool, shade: int, subtract: bool, mirror: bool, stride: int, add: bool, force_add: bool, id := 0, hue := Color.WHITE) -> void:
	if x>=320 or y>=240 or x+w<=0 or y+h<=0 or w<=0 or h<=0:
		return
	var slot := _find(wa,id,page,clut,eight,stride)
	var blend := Blend.OPAQUE
	var level := shade/128.0
	if shade>128 or force_add:
		if add or force_add:
			blend = Blend.ADD
	elif add:
		# Texels without the blend flag keep the shade, but no caller
		# combines a darkened sprite with the average blend.
		blend = Blend.AVERAGE
	if subtract:
		blend = Blend.SUBTRACT
	if not slot.covers(u,v,u+w,v+h):
		slot = slot.whole()
	for part in _parts(slot,blend):
		var op := Op.new()
		op.source = slot
		op.layer = part[0]
		op.blend = part[1]
		op.to = Rect2(x,y,w,h)
		op.from = Rect2(u,v,-w,h) if mirror else Rect2(u,v,w,h)
		op.tint = _weight(Color(level*hue.r,level*hue.g,level*hue.b),part[1])
		ops.append(op)
	_open = null
	_glass = null


## A fading copy: its shape darkens the picture, or its colors are added.
func ghost(wa: PackedByteArray, page: int, clut: int, x: int, y: int, u: int, v: int, w: int, h: int,
		shade: int, mask: bool, mirror: bool) -> void:
	if x>=320 or y>=240 or x+w<=0 or y+h<=0:
		return
	var slot := _find(wa,0,page,clut,true,128)
	if not slot.covers(u,v,u+w,v+h):
		slot = slot.whole()
	var op := Op.new()
	op.source = slot
	op.blend = Blend.MASK if mask else Blend.ADD
	op.to = Rect2(x,y,w,h)
	op.from = Rect2(u,v,-w,h) if mirror else Rect2(u,v,w,h)
	op.tint = _weight(Color(shade/128.0,shade/128.0,shade/128.0),op.blend)
	append(op)


## A piece of a texture in a box of another size.
func squeezed(wa: PackedByteArray, page: int, clut: int, to: Rect2i, from: Rect2i) -> void:
	var slot := _find(wa,0,page,clut,false,128)
	if not slot.covers(from.position.x,from.position.y,from.end.x,from.end.y):
		slot = slot.whole()
	var op := Op.new()
	op.source = slot
	op.to = to
	op.from = from
	op.tint = _weight(Color.WHITE,Blend.OPAQUE)
	append(op)


## Add a finished primitive. Later triangles must not join earlier ones.
func append(op: Op) -> void:
	ops.append(op)
	_open = null
	_glass = null


func fill(rect: Rect2, color: Color, blend := Blend.OPAQUE) -> void:
	var op := Op.new()
	op.to = rect
	op.tint = _weight(color,blend)
	op.blend = blend
	ops.append(op)
	_open = null
	_glass = null


## Multiply everything drawn so far.
func dim(level: float, rect := SCREEN) -> void:
	var op := Op.new()
	op.to = rect
	op.tint = Color(0,0,0,1.0-level)
	ops.append(op)
	_open = null
	_glass = null


func _batch(source: Variant, layer: int, blend: Blend, glass := false) -> Op:
	var op := _glass if glass else _open
	if op and op.source==source and op.layer==layer and op.blend==blend:
		return op
	op = Op.new()
	op.kind = Kind.TRIANGLES
	op.source = source
	op.layer = layer
	op.blend = blend
	ops.append(op)
	if glass:
		_glass = op
	else:
		_open = op
		_glass = null
	return op


## Untextured polygon as a fan.
func polygon(points: PackedVector2Array, colors: PackedColorArray, blend := Blend.OPAQUE) -> void:
	var op := _batch(null,0,blend)
	for i in range(1,points.size()-1):
		for j in [0,i,i+1]:
			op.points.append(points[j])
			op.uvs.append(Vector2(0.5,0.5))
			op.colors.append(_weight(colors[j],blend))


func line(a: Vector2, b: Vector2, from: Color, to: Color) -> void:
	var side := (b-a).normalized().orthogonal()*0.5
	var half := Vector2(0.5,0.5)
	if side==Vector2.ZERO:
		# Without length it is a dot.
		side = Vector2(0,0.5)
		a.x -= 0.5
		b.x += 0.5
	polygon([a+half-side,b+half-side,b+half+side,a+half+side],[from,to,to,from],Blend.ADD)


## Any texture over four corners: top left, top right, bottom left, bottom
## right. Strips keep edges straight and the picture evenly spaced.
func warp(source: Variant, from: Rect2, corners: PackedVector2Array, tint := Color.WHITE, blend := Blend.OPAQUE) -> void:
	var op := _batch(source,0,blend)
	var ink := _weight(tint,blend)
	const STEPS := 8
	for i in STEPS:
		var a := float(i)/STEPS
		var b := float(i+1)/STEPS
		var p := [corners[0].lerp(corners[2],a),corners[1].lerp(corners[3],a),corners[0].lerp(corners[2],b),corners[1].lerp(corners[3],b)]
		for j in [0,1,2,1,3,2]:
			op.points.append(p[j])
			op.uvs.append(from.position+from.size*Vector2(j&1,b if j>1 else a))
			op.colors.append(ink)


## `clear` keeps what nothing was drawn on transparent instead of black.
static func capture(list: FMHdList, region: Rect2, clear := false) -> Capture:
	var out := Capture.new()
	out.list = list
	out.region = region
	out.clear = clear
	var signature := [region,clear]
	for op in list.ops:
		var source: Variant = op.source
		signature.append_array([op.kind,op.blend,op.layer,op.to,op.from,op.tint,op.points,op.uvs,op.colors,
			source.key if source is FMHdPack.Slot else (source.get_instance_id() if source else 0)])
		if op.picture:
			signature.append(op.picture.get_data())
	out.id = hash(signature)
	return out


func _identify(raster: FMDuelRaster, bytes: PackedByteArray) -> int:
	if _source!=null and is_same(bytes,_source):
		return _source_id
	_source = bytes
	_source_id = raster.source_id(bytes)
	return _source_id


## Called with the vertices already in the rasterizer's winding order.
func triangle(raster: FMDuelRaster, t: Array, a: int, b: int, c: int, palette: int, page: int, page8: int, stride: int, map_page: int) -> void:
	var blend := Blend.OPAQUE
	if raster.average_texture:
		blend = Blend.AVERAGE
	elif raster.subtract_texture:
		blend = Blend.SUBTRACT
	elif raster.quarter_texture:
		blend = Blend.QUARTER
	elif raster.additive or map_page==-7:
		blend = Blend.ADD
	var corners := [a,b,c]
	if map_page==-4:
		_lens(t,corners,blend,raster.colored)
		return
	if map_page in [-2,-3,-5,-6,-8,-9]:
		if map_page==-2:
			blend = Blend.SUBTRACT
		elif map_page==-3 or map_page<=-8:
			blend = Blend.OPAQUE
		elif blend==Blend.OPAQUE:
			blend = Blend.ADD
		var plain := _batch(null,0,blend)
		for i in corners:
			var v: int = t[i+4]
			var color := Color(v/255.0,v/255.0,v/255.0)
			if map_page!=-2:
				color = Color((v&255)/255.0,((v>>8)&255)/255.0,((v>>16)&255)/255.0)
				if map_page==-3:
					color.b = color.g
			plain.points.append(Vector2(t[i],t[i+1]))
			plain.uvs.append(Vector2(0.5,0.5))
			plain.colors.append(_weight(color,blend))
		return
	var slot: FMHdPack.Slot
	var flat := Color.WHITE
	if not raster.surface.is_empty():
		if raster.surface_base<0:
			var ink: int = t[0]
			if not ink:
				return
			flat = Color((ink&31)/31.0,((ink>>5)&31)/31.0,((ink>>10)&31)/31.0)
			if not ink&32768:
				blend = Blend.OPAQUE
		else:
			var window := 0
			if raster.window_mask!=Vector2i.ZERO:
				window = (raster.window_mask.x>>3)|((raster.window_mask.y>>3)<<5)|((raster.window_offset.x>>3)<<10)|((raster.window_offset.y>>3)<<15)
			slot = _find(raster.surface,_identify(raster,raster.surface),raster.surface_base,t[0],raster.surface_8bit,128,window)
	elif map_page>=0:
		slot = _find(raster.map_vram,raster.map_id,(256*2048)+(map_page&15)*128,int(t[0])*32,bool(map_page&128),2048)
	elif page8>=0:
		slot = _find(raster.wa,0,page8,t[0],true,stride)
	else:
		slot = _find(raster.wa,0,page,palette,false,128)
	var parts := [[0,blend]]
	var uv: Array[Vector2] = [Vector2(0.5,0.5),Vector2(0.5,0.5),Vector2(0.5,0.5)]
	if raster.shadow_level>=0:
		parts = [[0,Blend.MASK]]
		flat = Color.WHITE
	elif slot:
		parts = _parts(slot,blend)
	if slot:
		var low := Vector2(minf(t[a+2],minf(t[b+2],t[c+2])),minf(t[a+3],minf(t[b+3],t[c+3])))
		var high := Vector2(maxf(t[a+2],maxf(t[b+2],t[c+2])),maxf(t[a+3],maxf(t[b+3],t[c+3])))
		# A corner lies on the far side of the last texel that is drawn.
		if not slot.window and not slot.covers(low.x,low.y,high.x,high.y):
			slot = slot.whole()
		# The hardware picks the texel under each pixel's corner. Shift
		# flat art by half a pixel of its own slope to line up exactly.
		var bend := Vector2.ZERO
		if raster.flat_art:
			var ab := Vector2(t[b]-t[a],t[b+1]-t[a+1])
			var ac := Vector2(t[c]-t[a],t[c+1]-t[a+1])
			var area := ab.cross(ac)
			var du := Vector2(t[b+2]-t[a+2],t[c+2]-t[a+2])
			var dv := Vector2(t[b+3]-t[a+3],t[c+3]-t[a+3])
			bend.x = 0.5*(du.x*(ac.y-ac.x)+du.y*(ab.x-ab.y))/area
			bend.y = 0.5*(dv.x*(ac.y-ac.x)+dv.y*(ab.x-ab.y))/area
		for k in 3:
			var i: int = corners[k]
			uv[k] = slot.unit(Vector2(t[i+2]+0.5,t[i+3]+0.5)-bend)
	for part in parts:
		var op := _batch(slot,part[0],part[1],part[0]==2)
		for k in 3:
			var i: int = corners[k]
			var color := flat
			var v: int = t[i+4]
			if raster.shadow_level>=0:
				color = flat*(raster.shadow_level/128.0)
			elif raster.colored:
				color = Color(flat.r*(v&255)/128.0,flat.g*((v>>8)&255)/128.0,flat.b*((v>>16)&255)/128.0)
			else:
				color = Color(flat.r*v/128.0,flat.g*v/128.0,flat.b*v/128.0)
			op.points.append(Vector2(t[i],t[i+1]))
			op.uvs.append(uv[k])
			op.colors.append(_weight(color,part[1]))


## Refraction samples the picture drawn so far. The original also reads back
## pixels of the face it is drawing, which deepens the color; this doesn't.
func _lens(t: Array, corners: Array, blend: Blend, colored: bool) -> void:
	var op := _open
	var to := PackedVector2Array()
	var from := PackedVector2Array()
	for i in corners:
		to.append(Vector2(t[i],t[i+1]))
		from.append(Vector2(clampf(t[0]+t[i+2]+0.5,0,319.5),clampf(t[i+3]+0.5,0,239.5)))
	if not op or op.kind!=Kind.LENS or op.blend!=blend:
		op = Op.new()
		op.kind = Kind.LENS
		op.blend = blend
		ops.append(op)
		_open = op
		_glass = null
	op.points.append_array(to)
	op.uvs.append_array(from)
	for i in corners:
		var v: int = t[i+4]
		var color := Color((v&255)/128.0,((v>>8)&255)/128.0,((v>>16)&255)/128.0) if colored else Color(v/128.0,v/128.0,v/128.0)
		op.colors.append(_weight(color,blend))


func picture(texture: Texture2D, to: Rect2, level := 1.0) -> void:
	var op := Op.new()
	op.source = texture
	op.to = to
	op.tint = _weight(Color(level,level,level),Blend.OPAQUE)
	ops.append(op)
	_open = null
	_glass = null


func fading_glyph(raster: FMDuelRaster, x: int, y: int, cell: Vector2, top: int, bottom: int, clut := FMDuelRaster.TEXT) -> void:
	var slot := _find(raster.wa,0,FMDuelRaster.FONT,clut,false,128)
	for blend in [Blend.MASK,Blend.ADD]:
		var op := _batch(slot,0,blend)
		for corner in [0,1,2,1,3,2]:
			var at := Vector2(8*(corner&1),12*(corner>>1))
			var level := (bottom if corner>1 else top)/128.0
			op.points.append(Vector2(x,y)+at)
			op.uvs.append(slot.unit(cell+at))
			op.colors.append(_weight(Color(level,level,level),blend))


func stamp(source: Capture, to: Rect2, tint := Color.WHITE, blend := Blend.OPAQUE) -> void:
	if not source:
		return
	var op := Op.new()
	op.source = source
	op.to = to
	op.blend = blend
	op.tint = _weight(tint,blend)
	ops.append(op)
	_open = null
	_glass = null


## One square of a burning card, lit from top to bottom.
func tile(source: Capture, from: Rect2, to: Rect2, top: float, bottom: float, glowing: bool) -> void:
	if not source:
		return
	var blend := Blend.ADD if glowing else Blend.OPAQUE
	var op := _batch(source,0,blend)
	for corner in [0,1,2,1,3,2]:
		var at := Vector2(corner&1,corner>>1)
		var level := bottom if corner>1 else top
		op.points.append(to.position+to.size*at)
		op.uvs.append((from.position+from.size*at)/source.region.size)
		op.colors.append(_weight(Color(level,level,level),blend))


## Move everything drawn so far.
func shift(by: Vector2) -> void:
	for i in ops.size():
		var op := Op.new()
		for name in ["kind","blend","source","layer","from","tint","uvs","colors","picture"]:
			op.set(name,ops[i].get(name))
		op.to = Rect2(ops[i].to.position+by,ops[i].to.size)
		op.points = Transform2D(0,by)*ops[i].points
		ops[i] = op
	_open = null
	_glass = null


func glow(center: Vector2, radius: float) -> void:
	var peak := Color(1,1,1)*minf(1.0,radius/31.0)
	peak.a = 1.0
	var inner := maxf(0.0,radius-31.0)
	const SIDES := 48
	for i in SIDES:
		var a := Vector2.from_angle(TAU*i/SIDES)
		var b := Vector2.from_angle(TAU*(i+1)/SIDES)
		polygon([center,center+a*inner,center+b*inner],[peak,peak,peak],Blend.ADD)
		polygon([center+a*inner,center+a*radius,center+b*radius,center+b*inner],[peak,Color.BLACK,Color.BLACK,peak],Blend.ADD)


## The pulsing highlight behind a menu row brightens to its eighth line.
func glow_row(rect: Rect2, low: float, high: float, green := true) -> void:
	var a := Color(low,low if green else 0.0,0)
	var b := Color(high,high if green else 0.0,0)
	var middle := rect.position.y+8
	polygon([rect.position,Vector2(rect.end.x,rect.position.y),Vector2(rect.end.x,middle),Vector2(rect.position.x,middle)],[a,a,b,b],Blend.ADD)
	polygon([Vector2(rect.position.x,middle),Vector2(rect.end.x,middle),rect.end,Vector2(rect.position.x,rect.end.y)],[b,b,a,a],Blend.ADD)


func card_shadow(raster: FMDuelRaster, shadow: Array, offset: int) -> void:
	var slot := _find(raster.wa,0,FMDuelRaster.STONE,0xb83020,false,128)
	var level: float = shadow[0]/128.0
	var op := _batch(slot,0,Blend.SUBTRACT)
	for corner in [0,1,2,1,3,2]:
		var i: int = 1+2*corner
		op.points.append(Vector2(shadow[i]+offset,shadow[i+1]))
		op.uvs.append(slot.unit(Vector2(128+47*(corner&1),55*(corner>>1))+Vector2(0.5,0.5)))
		op.colors.append(_weight(Color(level,level,level),Blend.SUBTRACT))


## Flipped billboards run right to left or bottom to top.
func billboard(arena: FMDuelRaster, to: Rect2, from: Rect2, light: int) -> void:
	var slot := _find(arena.su,1,0x6e000,0x6d800,true,128)
	var op := _batch(slot,0,Blend.ADD)
	var ink := _weight(Color8(light&255,light&255,light>>16)*Color(2,2,2),Blend.ADD)
	for corner in [0,1,2,1,3,2]:
		var at := Vector2(corner&1,corner>>1)
		op.points.append(to.position+to.size*at)
		op.uvs.append(slot.unit(from.position+from.size*at+Vector2(0.5,0.5)))
		op.colors.append(ink)
