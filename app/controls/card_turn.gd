class_name FMCardTurn
extends RefCounted

## The USA card page of TRADE: the back slides in from the left and turns
## over, while the page behind it fades and the text panel arrives from the
## right. One step is two fields. Positions are traced from the original.
const CARD := [142,142,142,142,124,106,88,72,56,42,30,20,12,6,2,0]
const PANEL := [180,180,180,180,157,134,112,91,71,54,38,25,15,7,2,0]
const PANEL_OUT := [0,2,7,14,24,37,53,70,90,111,133,156]
const CARD_OUT := [0,2,5,11,19,30,42,56,71,88,105,123]
const TURN := 15
const SETTLED := 26
const CLOSED := 11
const PLACE := Vector2i(2,24)
## The card turns 16.875 degrees per step around a line two pixels left of
## its middle. Every piece is an 8x8 grid with whole-pixel corners.
const CENTER := Vector2i(72,122)
const DISTANCE := 300
const ANGLE := 192
const BLOCKS := [[0,0,128,128,128,128],[128,0,144,0,16,128],[128,128,176,0,16,72],
	[0,128,0,0,128,64],[0,192,192,0,64,8],[64,192,192,8,64,8]]


## The full-size card back, at the same 140x200 size as the front.
static func back(r: FMDuelRaster, at := PLACE) -> void:
	r.surface = r.wa
	r.surface_8bit = true
	for block in BLOCKS:
		r.surface_base = r.SMALL if block[1]==128 and block[0]==0 else r.LARGE
		for y in 8:
			for x in 8:
				var t := [0xb84000]
				for corner in 4:
					var u: int = (x+(corner&1))*block[4]/8
					var v: int = (y+(corner>>1))*block[5]/8
					t.append_array([at.x+block[0]+u,at.y+block[1]+v,block[2]+maxi(0,u-1),block[3]+maxi(0,v-1),128])
				r._triangle(t,1,6,11)
				r._triangle(t,6,11,16)
	r.surface = PackedByteArray()
	r.surface_base = -1
	r.surface_8bit = false


## Darken everything drawn so far. `level` is the 8-bit shade.
static func dim(r: FMDuelRaster, level: int, x := 0, width := 320) -> void:
	var ink := (level>>3)*1057
	if ink==0:
		return
	if r.hd:
		r.hd.fill(Rect2(x,0,width,240),FMDuelRaster.rgb(ink),FMHdList.Blend.SUBTRACT)
	if width==320:
		r.darken(ink)
		return
	for y in 240:
		r.darken(ink,y*320+x,y*320+x+width)


## `dark` is the shade below the card. TRADE and BUILD DECK differ a little.
static func opening(r: FMDuelRaster, card: Dictionary, step: int, dark := -1) -> void:
	_prepare(r,card)
	if step<=0:
		return
	dim(r,dark if dark>=0 else mini(191,16*maxi(1,step-1)))
	reveal(r,card,step)


## The card and its text alone, over whatever is on the screen.
static func reveal(r: FMDuelRaster, card: Dictionary, step: int) -> void:
	_prepare(r,card)
	if step<=0:
		return
	if step<=TURN:
		_lay(r,card,"back",CARD[step])
	elif step>=SETTLED:
		_lay(r,card,"front")
	else:
		_lay(r,card,step-TURN)
	_panel(r,card,PANEL[mini(step,TURN)])


static func closing(r: FMDuelRaster, card: Dictionary, step: int, steps := CLOSED) -> void:
	if step>=steps:
		return
	dim(r,maxi(0,159-16*step))
	_lay(r,card,"front",CARD_OUT[maxi(0,step)])
	_panel(r,card,PANEL_OUT[maxi(0,step)])


static func _panel(r: FMDuelRaster, card: Dictionary, dx: int) -> void:
	_lay(r,card,"panel",-dx)


## The pieces of this page do not change while they move, so each is drawn
## once and then laid over the picture. A thread draws them while the back is
## still on its way in.
class Layer:
	var pixels := PackedInt32Array()
	var list: FMHdList
	var area := Rect2i()


static var _layers := {}
static var _owner := []
static var _drawer: FMDuelRaster
static var _card := {}
static var _task := -1
static var _halt := false
static var _guard := Mutex.new()


static func _prepare(r: FMDuelRaster, card: Dictionary) -> void:
	var owner := [card.hash(),FMDuelRaster.remaster,r.wa.size(),r.get_script()]
	if owner==_owner:
		return
	finish()
	_owner = owner
	_layers = {}
	_drawer = r.get_script().new()
	_drawer.wa = r.wa
	_drawer.pixels.resize(320*240)
	_card = card
	# The task must not hold objects: Godot crashes when it quits with one.
	_task = WorkerThreadPool.add_task(_draw_ahead)


static func _draw_ahead() -> void:
	var r := _drawer
	var card := _card
	var layers := _layers
	for piece in ["back","panel",1,2,3,4,5,6,7,8,9,10,"front"]:
		if _halt:
			return
		_guard.lock()
		var there := layers.has(piece)
		_guard.unlock()
		if there:
			continue
		var layer := _drawn(r,card,piece)
		_guard.lock()
		layers[piece] = layer
		_guard.unlock()


## Stop drawing ahead before a page closes.
static func finish() -> void:
	if _task>=0:
		_halt = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_halt = false
	_task = -1
	_drawer = null
	_card = {}
	_owner = []
	_layers = {}


# Lay a piece over the picture, moved left by dx: "back", "front", "panel"
# or a step of the turn.
static func _lay(r: FMDuelRaster, card: Dictionary, piece: Variant, dx := 0) -> void:
	lay(r,_layer(r,card,piece),dx)


static func lay(r: FMDuelRaster, layer: Layer, dx := 0) -> void:
	var area := layer.area
	for y in range(area.position.y,area.end.y):
		for i in range(y*320+maxi(area.position.x,dx),y*320+mini(area.end.x,320+dx)):
			var c := layer.pixels[i]
			if c>=0:
				r.pixels[i-dx] = c
	if r.hd and layer.list:
		var list := layer.list
		if dx:
			list = list.copy()
			list.shift(Vector2(-dx,0))
		for op in list.ops:
			r.hd.append(op)


static func _layer(r: FMDuelRaster, card: Dictionary, piece: Variant) -> Layer:
	_prepare(r,card)
	_guard.lock()
	var layer: Layer = _layers.get(piece)
	_guard.unlock()
	if layer==null:
		layer = _drawn(r,card,piece)
		_guard.lock()
		_layers[piece] = layer
		_guard.unlock()
	return layer


static func _drawn(r: FMDuelRaster, card: Dictionary, piece: Variant) -> Layer:
	return record(r,_paint.bind(r,card,piece))


static func _paint(r: FMDuelRaster, card: Dictionary, piece: Variant) -> void:
	match piece:
		"back": back(r)
		"front": r._full(card)
		"panel": r._description(card)
		_: _turn(r,card,piece)


## Draw something once, to lay it over many pictures.
static func record(r: FMDuelRaster, draw: Callable) -> Layer:
	var layer := Layer.new()
	var under := r.pixels
	var list := r.hd
	r.pixels = PackedInt32Array()
	r.pixels.resize(320*240)
	r.pixels.fill(-1)
	r.hd = FMHdList.new() if FMDuelRaster.remaster else null
	draw.call()
	layer.pixels = r.pixels
	layer.list = r.hd
	layer.area = _covered(layer.pixels)
	r.pixels = under
	r.hd = list
	return layer


static func _covered(pixels: PackedInt32Array) -> Rect2i:
	var left := 320
	var right := 0
	var top := 240
	var bottom := 0
	for y in 240:
		for x in 320:
			if pixels[y*320+x]>=0:
				left = mini(left,x)
				right = maxi(right,x+1)
				top = mini(top,y)
				bottom = y+1
	return Rect2i(left,top,maxi(0,right-left),maxi(0,bottom-top))


static func _turn(r: FMDuelRaster, card: Dictionary, step: int) -> void:
	var front := step*ANGLE>1024
	var list := r.hd
	r.hd = null
	if list:
		var flat := FMDuelRaster.new()
		flat.wa = r.wa
		flat.pixels.resize(320*240)
		flat.clear()
		if front:
			flat._full(card)
		else:
			back(flat)
		var corners := []
		for at in [Vector2i(-70,-98),Vector2i(74,-98),Vector2i(-70,102),Vector2i(74,102)]:
			corners.append(_project(at,step,front,false))
		list.warp(FMHdList.capture(flat.hd,Rect2(2,24,144,200)),Rect2(0,0,1,1),corners)
	if front:
		r.folded = _piece.bind(r,step,true)
		r._full(card)
		r.folded = Callable()
	else:
		for block in BLOCKS:
			_piece(r.SMALL if block[1]==128 and block[0]==0 else r.LARGE,0xb84000,
				Rect2i(PLACE.x+block[0],PLACE.y+block[1],block[4],block[5]),Vector2i(block[2],block[3]),true,false,128,r,step,false)
	r.hd = list


# The console works with whole numbers: twelve bits for the angle, sixteen for
# the depth. Remastered graphics keep the fractions.
static func _project(at: Vector2i, step: int, front: bool, whole := true) -> Vector2:
	var angle := (step*ANGLE-(2048 if front else 0))*TAU/4096
	if not whole:
		return Vector2(CENTER)+Vector2(at.x*cos(angle),at.y)*DISTANCE/(DISTANCE-at.x*sin(angle))
	var x := (roundi(cos(angle)*4096)*at.x)>>12
	var depth := ((DISTANCE<<12)-roundi(sin(angle)*4096)*at.x)>>12
	var zoom := _quotient(DISTANCE,depth)
	return Vector2(CENTER+Vector2i((x*zoom)>>16,(at.y*zoom)>>16))


# The documented division of the console's geometry unit: a coarse
# reciprocal and two steps of Newton's method.
static func _quotient(near: int, depth: int) -> int:
	var shift := 0
	while depth<<shift<0x8000:
		shift += 1
	var d := depth<<shift
	var guess := maxi(0,((0x40000/(((d-0x7fc0)>>7)+0x100)+1)/2)-0x101)+0x101
	var fine := (0x2000080-d*guess)>>8
	fine = (0x80+fine*guess)>>8
	return mini(0x1ffff,((near<<shift)*fine+0x8000)>>16)


# The console halves each edge three times, rounding down.
static func _split(from: int, to: int, parts: int) -> PackedInt32Array:
	var points := PackedInt32Array([from,to])
	while points.size()<=parts:
		var finer := PackedInt32Array([from])
		for i in range(1,points.size()):
			finer.append((points[i-1]+points[i])>>1)
			finer.append(points[i])
		points = finer
	return points


static func _piece(page: int, clut: int, place: Rect2i, uv: Vector2i, p8: bool, subtract: bool, stride: int, r: FMDuelRaster, step: int, front: bool) -> void:
	var parts := 8 if maxi(place.size.x,place.size.y)>=64 else 1
	var left := place.position-CENTER
	var xs := _split(left.x,left.x+place.size.x,parts)
	var ys := _split(left.y,left.y+place.size.y,parts)
	var us := _split(uv.x,uv.x+place.size.x-1,parts)
	var vs := _split(uv.y,uv.y+place.size.y-1,parts)
	r.surface = r.wa
	r.surface_base = page
	r.surface_8bit = p8
	if stride!=128:
		# The name and the picture are packed more tightly than a page.
		var bytes := place.size.x if p8 else (place.size.x+1)/2
		r.surface = PackedByteArray()
		for y in place.size.y:
			var row := r.wa.slice(page+(uv.y+y)*stride,page+(uv.y+y)*stride+bytes)
			row.resize(128)
			r.surface.append_array(row)
		r.surface.append_array(r.wa.slice(clut,clut+(512 if p8 else 32)))
		r.surface_base = 0
		clut = place.size.y*128
		vs = _split(0,place.size.y-1,parts)
	r.subtract_texture = subtract
	for j in parts:
		for i in parts:
			# Both triangles share the diagonal that misses the center.
			var near := Vector2i(i|1,j|1) if parts>1 else Vector2i(1,1)
			var far := Vector2i(2*i+1,2*j+1)-near
			var t := [clut]
			for k in [far,Vector2i(near.x,far.y),Vector2i(far.x,near.y),near]:
				var p := _project(Vector2i(xs[k.x],ys[k.y]),step,front)
				t.append_array([int(p.x),int(p.y),us[k.x],vs[k.y],128])
			r._triangle(t,1,6,11)
			r._triangle(t,6,11,16)
	r.subtract_texture = false
	r.surface = PackedByteArray()
	r.surface_base = -1
	r.surface_8bit = false
