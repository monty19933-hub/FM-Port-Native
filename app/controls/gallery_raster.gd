extends FMDuelRaster

## The original LIBRARY: 722 cells in sections of a hundred, the magnifier
## and the card that flies out of its cell. Positions, colours and motion are
## traced from the original, field by field.
const PANEL8 := 0xf08800
const PANEL8B := 0xf18800
const INK8 := 0xf20800
const SHEET := 0xbbe000
const STONE_INK := 0xb83e40
const LENS_INK := 0xb83e80
const ARROW_INK := POINTER
## Markers by kind of card: monster, magic, trap, ritual, equip.
const MARKS := [0xb83e60,0xb83ec0,0xb83f00,0xb83f40,0xb83ec0]
const BLOCK := 178
const TOP := 50
const LAST := 721
## The two big numbers of each section: [x, y, u, v, w, h, second page].
const NUMBERS := [
	[[16,24,88,128,40,48,0],[16,96,128,128,40,48,0]],
	[[16,24,88,176,40,48,0],[16,96,168,128,40,48,0]],
	[[16,24,88,224,40,32,0],[16,56,0,112,40,16,0],[16,96,208,128,40,48,0]],
	[[16,24,128,0,40,48,0],[16,96,128,176,40,48,0]],
	[[16,24,168,0,40,48,0],[16,96,168,176,40,48,0]],
	[[16,24,208,0,40,48,0],[16,96,208,176,40,48,0]],
	[[16,24,128,48,40,48,0],[16,96,128,224,40,32,0],[16,128,40,112,40,16,0]],
]
const SECTION := [[0,0,0,128,16,128,0],[144,0,32,128,16,128,0],[0,128,16,128,16,48,0],[144,128,16,176,16,48,0],
	[16,72,0,32,128,24,0],[16,144,0,0,128,32,0],[16,0,0,56,128,24,0],
	[56,24,168,48,88,48,0],[56,96,168,224,88,32,0],[56,128,0,96,88,16,1]]
const TAIL := [[0,0,48,128,16,128,0],[0,128,64,128,16,48,0],[144,0,80,128,8,128,0],[152,0,40,128,8,128,0],
	[144,128,64,176,16,48,0],[16,0,0,56,128,24,0],[16,144,0,80,128,32,0],[16,72,128,104,128,24,0],
	[16,24,0,0,128,48,1],[16,96,0,48,128,48,1]]
const DULL := 0xb61080
## A letter needs so many fields to its place.
const RISEN := 15
const STRIP := [[0,198,192,128,64,40],[64,198,192,168,64,40],[128,198,128,216,128,40],
	[256,198,0,232,64,24],[288,222,80,224,32,16],[256,222,64,240,32,16]]
## The card stands twenty lines higher than on the deck's page.
const PLACE := Vector2i(2,4)
const CENTER := Vector2i(72,102)
const DISTANCE := 300
const FRONT := [[0,0,0,0,128,128],[128,0,128,0,16,128],[0,128,0,128,128,64],[128,128,160,0,16,72],
	[0,192,192,16,64,8],[64,192,192,24,64,8]]
const RAISED := 20
const Lines := preload("res://controls/gallery_lines.gd")
var shift := Vector2i.ZERO


func _sprite(page: int, clut: int, x: int, y: int, u: int, v: int, w: int, h: int, p8 := false, shade := 128, subtract := false, mirror := false, stride := 128, add := false, force_add := false) -> void:
	super(page,clut,x+shift.x,y+shift.y,u,v,w,h,p8,shade,subtract,mirror,stride,add,force_add)


## Where a cell stands: column, row of ten and block, counted from zero.
static func cell(index: int) -> Vector2i:
	var section := index/100
	return Vector2i(8+14*(index%10)+160*(section&1),TOP+8+16*(index%100/10)+BLOCK*(section/2))


func grid(shown: Dictionary, scroll: int, away := -1) -> void:
	for section in 8:
		var x := 160*(section&1)
		var y := TOP+BLOCK*(section/2)-scroll
		if y>=240 or y+176<=0:
			continue
		for p in (TAIL if section==7 else SECTION+NUMBERS[section]):
			_sprite(PANEL8B if p[6] else PANEL8,INK8,x+p[0],y+p[1],p[2],p[3],p[4],p[5],true)
	if scroll<42:
		_header(shown.size(),26-scroll)
	for index in shown:
		var at := cell(index)
		at.y -= scroll
		if at.y>-12 and at.y<240 and index!=away:
			_sprite(SHEET,MARKS[shown[index]&7],at.x,at.y,96,240,12,14,false,128 if shown[index]&8 else 64)


func _header(count: int, y: int) -> void:
	var x := 136
	while true:
		_glyph(count%10,x,y)
		count /= 10
		x -= 16
		if count==0:
			break
	_sprite(FONT,TEXT,88,y,176,88,16,16)
	_sprite(FONT,TEXT,152,y,224,72,16,16)
	for i in 3:
		_glyph([7,2,2][i],168+16*i,y)
	_sprite(FONT,TEXT,216,y,208,88,16,16)


func _glyph(digit: int, x: int, y: int) -> void:
	_sprite(FONT,TEXT,x,y,16*(digit-1) if digit else 240,88 if digit else 72,16,16)


func strip() -> void:
	for p in STRIP:
		_sprite(SHEET,STONE_INK,p[0],p[1],p[2],p[3],p[4],p[5])


## Number and name of the marked cell. Only cards once owned have a name, in
## grey when the last copy is gone.
func label(index: int, title: String, owned := true) -> void:
	if index>LAST or index<0:
		return
	var value := index+1
	for i in 3:
		_sprite(ICON,WHITE,32-8*i,202,128+8*(value%10),112,8,8)
		value /= 10
	text(title,16,218,40,TEXT if owned else DULL)


static func glow(phase: int) -> int:
	var p := posmod(phase,128)
	return clampi(256-8*p if p<65 else 8*(p-65),0,255)


## Four green lines meet under the glass. A wave runs outward along them.
func cross(at: Vector2i, phase: int) -> void:
	var c := at+Vector2i(8,8)
	var near := glow(phase)<<8
	var far := glow(phase-32)<<8
	for end in [Vector2i(c.x,240),Vector2i(c.x,0),Vector2i(320,c.y),Vector2i(0,c.y)]:
		Lines.line(self,c,end,near,far)
	_sprite(SHEET,LENS_INK,at.x,at.y,112,224,16,16)


## `turn` and `roll` in 4096ths of a circle: at 0 the front shows, at 2048 the
## back. `scale` in 4096ths. The console works with whole numbers.
static func corner(at: Vector2i, turn: int, roll: int, scale: int, center: Vector2i, whole := true) -> Vector2:
	var a := turn*TAU/4096
	var b := roll*TAU/4096
	if not whole:
		var s := scale/4096.0
		var p := Vector2(at)*s
		var q := Vector2(cos(b)*cos(a)*p.x-sin(b)*p.y,sin(b)*cos(a)*p.x+cos(b)*p.y)
		return Vector2(center)+q*DISTANCE/(DISTANCE-sin(a)*p.x)
	var ca := roundi(cos(a)*4096)
	var sa := roundi(sin(a)*4096)
	var cb := roundi(cos(b)*4096)
	var sb := roundi(sin(b)*4096)
	var m := [(((cb*ca)>>12)*scale)>>12,(-sb*scale)>>12,(((sb*ca)>>12)*scale)>>12,(cb*scale)>>12,(-sa*scale)>>12]
	var zoom := FMCardTurn._quotient(DISTANCE,((DISTANCE<<12)+m[4]*at.x)>>12)
	return Vector2(center+Vector2i((((m[0]*at.x+m[1]*at.y)>>12)*zoom)>>16,(((m[2]*at.x+m[3]*at.y)>>12)*zoom)>>16))


## The card at any angle. In flight its front is an empty frame.
func card(info: Dictionary, turn: int, roll := 0, scale := 4096, center := CENTER, empty := false) -> void:
	var front := posmod(turn+1024,4096)<2048
	var angle := turn if front else turn-2048
	var list := hd
	hd = null
	if list:
		_capture_card(list,info,angle,roll,scale,center,front,empty)
	if front and not empty:
		var before := shift
		shift = Vector2i(0,-RAISED)
		folded = func(page: int, clut: int, area: Rect2i, uv: Vector2i, p8: bool, dark: bool, stride: int):
			_facet(page,clut,Rect2i(area.position-PLACE,area.size),uv,p8,dark,stride,angle,roll,scale,center)
		_full(info)
		folded = Callable()
		shift = before
	else:
		for b in (FRONT if front else FMCardTurn.BLOCKS):
			_facet(SMALL if not front and b[1]==128 and b[0]==0 else LARGE,0xb84000,Rect2i(b[0],b[1],b[4],b[5]),Vector2i(b[2],b[3]),true,false,128,angle,roll,scale,center)
	hd = list


func _capture_card(list: FMHdList, info: Dictionary, angle: int, roll: int, scale: int, center: Vector2i, front: bool, empty: bool) -> void:
	var flat := FMDuelRaster.new()
	flat.wa = wa
	flat.pixels.resize(WIDTH*HEIGHT)
	flat.clear()
	if front and empty:
		for b in FRONT:
			flat._sprite(LARGE,0xb84000,2+b[0],24+b[1],b[2],b[3],b[4],b[5],true)
	elif front:
		flat._full(info)
	else:
		FMCardTurn.back(flat)
	var corners := []
	for at in [Vector2i(-70,-98),Vector2i(74,-98),Vector2i(-70,102),Vector2i(74,102)]:
		corners.append(corner(at,angle,roll,scale,center,false))
	list.warp(FMHdList.capture(flat.hd,Rect2(2,24,144,200)),Rect2(0,0,1,1),corners)


func _facet(page: int, clut: int, place: Rect2i, uv: Vector2i, p8: bool, dark: bool, stride: int, angle: int, roll: int, scale: int, center: Vector2i) -> void:
	var parts := 8 if maxi(place.size.x,place.size.y)>=64 else 1
	var left := place.position-Vector2i(70,98)
	var xs := FMCardTurn._split(left.x,left.x+place.size.x,parts)
	var ys := FMCardTurn._split(left.y,left.y+place.size.y,parts)
	var us := FMCardTurn._split(uv.x,uv.x+place.size.x-1,parts)
	var vs := FMCardTurn._split(uv.y,uv.y+place.size.y-1,parts)
	surface = wa
	surface_base = page
	surface_8bit = p8
	if stride!=128:
		# The name and the picture are packed more tightly than a page.
		var bytes := place.size.x if p8 else (place.size.x+1)/2
		surface = PackedByteArray()
		for y in place.size.y:
			var row := wa.slice(page+(uv.y+y)*stride,page+(uv.y+y)*stride+bytes)
			row.resize(128)
			surface.append_array(row)
		surface.append_array(wa.slice(clut,clut+(512 if p8 else 32)))
		surface_base = 0
		clut = place.size.y*128
		vs = FMCardTurn._split(0,place.size.y-1,parts)
	subtract_texture = dark
	for j in parts:
		for i in parts:
			# Both triangles share the diagonal that misses the center.
			var near := Vector2i(i|1,j|1) if parts>1 else Vector2i(1,1)
			var far := Vector2i(2*i+1,2*j+1)-near
			var t := [clut]
			for k in [far,Vector2i(near.x,far.y),Vector2i(far.x,near.y),near]:
				var p := corner(Vector2i(xs[k.x],ys[k.y]),angle,roll,scale,center)
				t.append_array([int(p.x),int(p.y),us[k.x],vs[k.y],128])
			_triangle(t,1,6,11)
			_triangle(t,6,11,16)
	subtract_texture = false
	surface = PackedByteArray()
	surface_base = -1
	surface_8bit = false


## The flying card leaves its outline behind, in blue.
func outline(points: Array, level: int) -> void:
	for i in 4:
		Lines.line(self,points[i],points[(i+1)&3],level<<16,level<<16)


## One character on its way in: a bright streak that shrinks to its place.
func rise(page: int, clut: int, u: int, v: int, w: int, h: int, x: int, y: int, age: int) -> void:
	if age>=RISEN:
		_sprite(page,clut,x,y,u,v,w,h)
		return
	x += shift.x
	y += shift.y
	var right := x+38-2*age+w-8
	var a := mini(128,16+age*16)
	var b := maxi(0,age*16-112)
	var last := mini(255,u+w)
	var t := [0xb60a00,x,y+7-age/2,u,v,a,right,y,last,v,b,x,y+h,u,v+h,a,right,y+h,last,v+h,b]
	surface = wa
	surface_base = page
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


## The characters of the text panel in the order in which they appear:
## [page, palette, u, v, w, h, x, y], or an empty entry for a pause.
func script_of(info: Dictionary) -> Array:
	var out := []
	var kind := type_index(info)
	out.append([ICON,0xb60200+32*kind,128+16*(kind%8),16*(kind/8),16,16,148,34])
	_spell(out,TYPES[kind].capitalize() if info.has("type") else str(info.get("retail_type","")).capitalize(),172,36,17)
	if kind<20:
		_spell(out,"GUARDIAN STAR",148,60)
		out.append([])
		for i in 2:
			var star := str(stars(info)[i])
			var n := STARS.find(star.to_lower())-1
			out.append([])
			out.append([ICON,0xb60500,128+16*(n%8),48+16*(n/8),16,16,156,74+16*i] if n>=0 else [])
			_spell(out,star.capitalize().rpad(7),180,76+16*i)
	var y := 116
	for row in str(info.get("description","")).split("\n"):
		_spell(out,row,148,y,21)
		out.append([])
		y += 12
		if y>=210:
			break
	return out


func _spell(out: Array, value: String, x: int, y: int, most := 40) -> void:
	for ch in value.left(most):
		var src := FMRetailBitmapFont.glyph_source(ch)
		out.append([FONT,TEXT,int(src.position.x),int(src.position.y),8,12,x,y] if src.size.x else [])
		x += 8


func panel() -> void:
	for part in PANEL_PARTS:
		_sprite(PANEL,part[0],part[1],part[2],part[3],part[4],part[5],part[6])


## The pointer to the model, a turning arrowhead. It points right over the
## card's text and left beside the model.
func arrow(age: int, left: bool) -> void:
	var n := age/4%8
	var h := 8 if n==4 else 16
	if left:
		_sprite(ICON,ARROW_INK,296,197,16*n,144,16,h)
		return
	var from := 16*n+15
	var w := 15 if n==0 else 16
	var t := [ARROW_INK,296,197,from,144,128,296+w,197,from-w,144,128,296,197+h,from,144+h,128,296+w,197+h,from-w,144+h,128]
	surface = wa
	surface_base = ICON
	_triangle(t,1,6,11)
	_triangle(t,6,11,16)
	surface = PackedByteArray()
	surface_base = -1
