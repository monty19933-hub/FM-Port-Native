extends "res://controls/deck_raster.gd"

## Main menu, 2P DUEL: REGULATION OF 2P-DUEL RULES. Traced from the USA disc.
const SU_SHA := "c34d1eef2445e15ed40d20ad325c9907c55123d03f35b8693e7031966ef52e51"
const PAGE := 0x20000
const STONE_INK := 0x30a00
const LETTER_INK := 0x30a20
const FRAME_INK := 0x30a40
const BLUE := 0xb61040
const RED := 0xb610c0
const STAR := 0xb60820
# x, y, width, height, u, v. A negative width is a mirrored quad.
const POSTS := [[177,51,8,96,16,32],[177,147,8,16,40,32]]
const FRAME := [[0,10,16,96,48,32],[0,106,16,64,24,64],[16,10,64,16,64,32],[80,10,64,16,64,48],
	[16,42,64,16,64,64],[80,42,64,16,64,80],[16,154,64,16,64,96],[80,154,64,16,64,112],
	[144,10,32,16,128,112],[144,42,32,16,160,112],[144,154,32,16,192,112],
	[176,10,-64,16,64,48],[240,10,-64,16,64,32],[240,42,-64,16,64,64],[176,42,-64,16,64,80],
	[176,154,-64,16,64,112],[240,154,-64,16,64,96],[304,10,-16,96,48,32],[304,106,-16,64,24,64]]
const PANEL_BACK := [[12,18,72,32,0,0],[84,18,-71,32,1,0],[236,18,-71,32,1,0],[164,18,72,32,0,0],
	[139,18,40,32,88,0],[8,51,128,112,128,0],[184,51,-128,112,128,0],[136,51,24,96,0,32],
	[160,51,-23,96,1,32],[136,147,24,16,24,32],[160,147,-24,16,24,32]]
const LETTERS := [[38,18,128,24,0,128],[176,18,104,24,0,152],[24,66,72,16,0,176],[120,58,88,24,0,192],
	[224,58,80,24,0,216],[110,102,64,16,0,240],[112,130,16,16,64,240],[126,130,48,16,16,240],
	[174,130,56,16,72,176],[230,130,40,16,88,192],[270,130,40,16,88,208],
	[174,102,56,16,72,176],[230,102,40,16,88,192],[270,102,40,16,88,208]]
const OPTIONS := [Vector2i(108,66),Vector2i(212,66)]
const LINES := [106,134]
# Glints on a star: x, y, u, v for each eighth of the cycle.
const GLINTS := [[[8,2,0,136]],[[8,2,8,136]],[[8,2,16,232],[0,-1,0,136]],[[0,-1,8,136]],
	[[0,-1,16,232],[5,8,0,136]],[[5,8,8,136]],[[5,8,16,232]],[]]
static var _pages := PackedByteArray()
static var _plate := PackedInt32Array()


func open(cache: String) -> bool:
	if not super(cache):
		return false
	if _pages.is_empty():
		var path := cache.path_join("files/DATA/SU.MRG")
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=SU_SHA:
			return false
		var archive := FileAccess.open(path,FileAccess.READ)
		_pages = archive.get_buffer(0x31000)
		if _pages.size()!=0x31000:
			_pages = PackedByteArray()
			return false
	return true


func source_id(bytes: PackedByteArray) -> int:
	return 1 if is_same(bytes,_pages) else super(bytes)


func _part(clut: int, p: Array) -> void:
	if p[2]<0:
		# The mirrored half is a quad. It loses its first column of ink.
		var w: int = -p[2]
		surface = _pages
		surface_base = PAGE
		var t := [clut,p[0],p[1],p[4]+w-1,p[5],128,p[0]+w,p[1],p[4]-1,p[5],128,
			p[0],p[1]+p[3],p[4]+w-1,p[5]+p[3],128,p[0]+w,p[1]+p[3],p[4]-1,p[5]+p[3],128]
		_triangle(t,1,6,11)
		_triangle(t,6,11,16)
		surface = PackedByteArray()
		surface_base = -1
		return
	if hd:
		hd.sprite(_pages,PAGE,clut,p[0],p[1],p[4],p[5],p[2],p[3],false,128,false,false,128,false,false,1)
	for j in p[3]:
		for i in p[2]:
			var u: int = p[4]+i
			var index := (_pages[PAGE+128*(p[5]+j)+(u>>1)]>>(4*(u&1)))&15
			var ink := _pages.decode_u16(clut+2*index)
			if ink:
				pixels[(p[1]+j)*WIDTH+p[0]+i] = ink&32767


func _parts_of(clut: int, parts: Array) -> void:
	for p in parts:
		_part(clut,p)


func plate() -> void:
	if _plate.is_empty() or lost(_plate):
		clear()
		for j in range(0,224,32):
			for i in range(0,320,32):
				_tile(i,j,0,224,32,32,BASE+128)
		_parts_of(STONE_INK,POSTS)
		_parts_of(FRAME_INK,FRAME)
		_parts_of(STONE_INK,PANEL_BACK)
		_parts_of(LETTER_INK,LETTERS)
		_plate = keep()
	bring(_plate)


func points(player: int, value: int) -> void:
	var y: int = LINES[player]
	var rest := value
	for i in 4:
		var u := 128+8*(rest%10) if rest or i==0 else 192
		if rest or i==0:
			_shaded_digit(158-8*i,y,u)
		rest /= 10
	var width := value*128/8000
	if width==0:
		return
	if hd:
		hd.fill(Rect2(176,y+1,width,8),Color.BLACK)
	for j in range(y+1,y+9):
		for i in width:
			pixels[j*WIDTH+176+i] = 0
	var low := 0x402020 if player else 0x202040
	var high := 0xff2020 if player else 0x2020ff
	colored = true
	additive = true
	var t := [0,176,y+1,0,0,low,176+width,y+1,0,0,high,176,y+9,0,0,low,176+width,y+9,0,0,high]
	_triangle(t,1,6,11,-1,128,-1,-5)
	_triangle(t,6,11,16,-1,128,-1,-5)
	additive = false
	colored = false


func _shaded_digit(x: int, y: int, u: int) -> void:
	surface = wa
	surface_base = ICON
	var t := [WHITE,x,y,u,112,255,x+8,y,u+8,112,255,x,y+8,u,120,255,x+8,y+8,u+8,120,255]
	_triangle(t,1,6,11)
	_triangle(t,6,11,16)
	surface = PackedByteArray()
	surface_base = -1


func star(at: Vector2i, clock: int) -> void:
	_sprite(ICON,STAR,at.x,at.y,80,128,16,16)
	for g in GLINTS[(clock/6)%8]:
		_sprite(ICON,STAR,at.x+g[0],at.y+g[1],g[2],g[3],8,8)


func footer(names: Array) -> void:
	for y in [220,172]:
		var t := [0,52,y,0,0,160,268,y,0,0,160,44,196,0,0,128,276,196,0,0,128]
		subtract_texture = true
		_triangle(t,1,6,11,-1,128,-1,-2)
		_triangle(t,6,11,16,-1,128,-1,-2)
		subtract_texture = false
	text("Button",84,198)
	text("RETURN TO TITLE",148,198)
	_sprite(ICON,0xb60800,60,196,64,128,16,16)
	text("Button",84,182)
	text("START DUEL",148,182)
	_sprite(ICON,0xb60800,68,180,112,128,16,16)
	_sprite(ICON,0xb60800,52,180,96,128,16,16)
	text(names[1],14,130,37,BLUE)
	text(names[0],14,104,37,RED)
