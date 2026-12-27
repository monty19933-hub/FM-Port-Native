class_name FMCardBox
extends Control

## The yellow CAUTION box for memory card messages. It falls in from the top
## of the screen and leaves through the bottom. Layout and motion are traced.
const ACCESS := [["ACCESSING MEMORY CARD...",12],["",8],["DO NOT PLUG/UNPLUG MEMORY CARD",12],["IN MEMORY CARD slot 1 & 2",12]]
const TRADING := [["NOW TRADING CARD(S)",12],["",8],["DO NOT PLUG/UNPLUG MEMORY CARD",12],["IN MEMORY CARD slot 1 & 2",12]]
const BEGIN := [["1P MEMORY CARD slot 1",12],["2P MEMORY CARD slot 2",20],["@",12]]
const FRAME := [[32,70,16,32,96,8],[192,130,16,40,96,8],[128,70,0,120,64,8],
	[128,130,0,120,64,8],[32,130,16,32,96,8],[192,70,16,40,96,8],
	[24,70,0,32,8,72],[288,70,8,32,8,72],[32,76,128,184,112,56],
	[144,76,128,184,112,56],[256,76,128,184,32,56]]
const ARROW := [[16,64],[16,48],[32,48],[16,48]]
const AREA := Rect2i(24,70,272,72)
const TRAVEL := 16
## Steps for which each picture of the arrow stays.
const BLINK := 9
enum Move { GONE, FALLING, STILL, LEAVING }

var raster := FMDuelRaster.new()
var display := TextureRect.new()
var move := Move.GONE
## Fields since this movement began.
var age := 0
var lines: Array = []
var prompt := false
## Steps since this text came.
var shown := 0
var blink := BLINK
var outside: Array[Vector2i] = []


static func message(value: String) -> Array:
	return [["",12],[value,12]]


static func loading(slot: int) -> Array:
	return [["LOADING...",12],["",8],["DO NOT PLUG/UNPLUG MEMORY CARD",12],["IN MEMORY CARD slot %d"%slot,12]]


static func fall(field: int) -> int:
	return floori(144*cos(clampi(TRAVEL-field,0,TRAVEL)*PI/32))-144


static func leave(field: int) -> int:
	return 176-floori(176*cos(clampi(field,0,TRAVEL)*PI/32))


func _init() -> void:
	name = "MemoryCardBox"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.name = "MemoryCardFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(display)
	resized.connect(_place)
	hide()


func open(cache: String) -> bool:
	return raster.open(cache)


## Replace the text. An empty list keeps an empty box.
func say(text: Array, waits := false) -> void:
	lines = text
	prompt = waits
	shown = 0
	_draw_box()


## The box starts to move after this many fields.
func enter(text: Array, waits := false, pause := 0) -> void:
	move = Move.FALLING
	age = -pause
	show()
	say(text,waits)
	_place()


func exit(pause := 0) -> void:
	move = Move.LEAVING
	age = -pause
	if prompt:
		prompt = false
		_draw_box()
	_place()


func moving() -> bool:
	return move in [Move.FALLING,Move.LEAVING]


## Advance by one field.
func tick() -> void:
	age += 1
	shown += 1
	if moving() and age>=TRAVEL:
		move = Move.STILL if move==Move.FALLING else Move.GONE
		age = 0
		visible = move!=Move.GONE
	if move==Move.STILL and prompt and shown%blink==0:
		_draw_box()
	_place()


func offset() -> int:
	match move:
		Move.FALLING: return fall(age)
		Move.LEAVING: return leave(age)
	return 0


func _place() -> void:
	var zoom := size/Vector2(320,240)
	display.position = Vector2(AREA.position+Vector2i(0,offset()))*zoom
	display.size = Vector2(AREA.size)*zoom


static func paint(r: FMDuelRaster, text: Array, arrow := -1) -> void:
	for p in FRAME:
		r._sprite(r.ICON,0xb60980,p[0],p[1],p[2],p[3],p[4],p[5])
	var y := 82
	for line in text:
		if line[0]=="@":
			r._sprite(r.ICON,0xb60800,72,y-2,16,128,16,16)
			r.text("BEGIN LOAD",88,y)
			r._sprite(r.ICON,0xb60800,184,y-2,64,128,16,16)
			r.text("CANCEL",200,y)
		else:
			r.text(line[0],160-4*str(line[0]).length(),y)
		y += line[1]
	if arrow>=0:
		var cell: Array = ARROW[arrow%4]
		r._sprite(r.ICON,0xb60880,272,112,cell[0],cell[1],16,16)


func _write(r: FMDuelRaster) -> void:
	paint(r,lines,shown/blink if prompt else -1)


func _draw_box() -> void:
	raster.clear()
	if outside.is_empty():
		raster.pixels.fill(-1)
	_write(raster)
	if outside.is_empty():
		# Everything around the box stays transparent.
		for y in AREA.size.y:
			for x in AREA.size.x:
				if raster.pixels[(y+AREA.position.y)*320+x+AREA.position.x]<0:
					outside.append(Vector2i(x,y))
		for i in raster.pixels.size():
			if raster.pixels[i]<0:
				raster.pixels[i] = 0
	var whole := raster.image()
	var part := whole.get_region(AREA)
	for at in outside:
		part.set_pixelv(at,Color.TRANSPARENT)
	FMHdView.put(display,part)
	var record: FMHdList = whole.get_meta("hd") if whole.has_meta("hd") else null
	var view := FMHdView.attach(display,record)
	if view and record:
		view.region = Rect2(AREA)
		view.present(record)
	display.self_modulate.a = 0.0 if record and FMDuelRaster.remaster else 1.0


func refresh_graphics() -> void:
	if visible:
		_draw_box()
