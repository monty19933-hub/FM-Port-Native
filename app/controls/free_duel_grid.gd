extends TextureRect

signal closed
signal deck_requested
signal selected(opponent: String)

const TILES := [
	[16,36,24,216,104,8],
	[120,36,24,224,104,8],
	[224,36,24,232,72,8],
	[16,188,24,240,104,8],
	[120,188,24,248,104,8],
	[224,188,64,128,64,8],
	[288,188,120,232,8,8],
	[16,164,0,136,128,24],
	[144,164,0,176,128,24],
	[272,164,0,216,24,24],
	[16,44,0,136,128,40],
	[144,44,0,176,128,40],
	[272,44,0,216,24,40],
	[272,84,0,216,24,40],
	[144,84,0,176,128,40],
	[16,84,0,136,128,40],
	[272,124,0,216,24,40],
	[144,124,0,176,128,40],
	[16,124,0,136,128,40],
	[0,0,0,0,128,32],
	[128,0,0,32,128,32],
	[256,0,0,64,64,32],
	[0,32,64,64,16,32],
	[16,32,80,64,48,8],
	[64,32,80,72,48,8],
	[112,32,80,80,48,8],
	[160,32,80,88,48,8],
	[208,32,0,96,88,8],
	[296,32,88,96,24,32],
	[0,64,112,96,16,32],
	[304,64,128,0,16,32],
	[296,88,88,104,8,24],
	[296,136,88,104,8,24],
	[296,64,88,104,8,24],
	[304,96,160,0,16,32],
	[304,128,192,0,16,32],
	[0,96,144,0,16,32],
	[0,128,176,0,16,32],
	[0,160,208,0,16,32],
	[304,160,224,0,16,32],
	[312,192,240,24,8,8],
	[296,192,240,16,16,8],
	[280,192,240,8,16,8],
	[264,192,240,0,16,8],
	[296,160,88,104,8,24],
	[296,112,88,104,8,24],
	[296,184,88,112,8,8],
	[0,192,0,104,88,8],
	[88,192,0,112,88,8],
	[176,192,0,120,88,8],
	[0,200,128,32,128,40],
	[128,200,128,72,128,40],
	[256,200,128,112,64,16],
	[256,216,192,112,64,16],
	[256,232,0,128,64,8],
]
const POINTER := 0xf4c000
## Fields the frame needs from one opponent to the next.
const TRAVEL := 8
var raster := FMDuelRaster.new()
var sound: FMDiscAudio
var choices := {}
var records := {}
var cursor := 0
var scroll := 0
var prompt := true
var elapsed := 0.0
## The frame's place in the whole list, in half pixels, and the way it goes.
var place := Vector2i.ZERO
var way := Vector2i.ZERO
var step := 0
var roll := 0
var rolling := false
## Fading copies of the frame: place, palette and light.
var echoes: Array = []
var pad := FMHeldPad.new()
var _clock := 0.0
var base := PackedInt32Array()


func configure(cache: String, catalog: Array, progress: Dictionary, initial := 0) -> bool:
	if not raster.open(cache):
		return false
	for opponent in catalog:
		if opponent.id in progress.unlocked_opponents:
			choices[int(opponent.retail_id)] = opponent
	records = progress.rematch_records
	cursor = initial
	scroll = maxi(0,cursor/5-2)
	_settle()
	name = "FreeDuelFramebuffer"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	_render()
	return true


func _ready() -> void:
	grab_focus()
	FMPageCurtain.rise(self)


func _settle() -> void:
	place = Vector2i(112*(cursor%5),104*(cursor/5))
	roll = 104*scroll
	way = Vector2i.ZERO
	step = 0


static func _px(half: int) -> int:
	return (half+1)>>1


func _tiles(first: int, end: int, palette: int) -> void:
	for i in range(first,end):
		var t: Array = TILES[i]
		raster._sprite(0xf44000,palette,t[0],t[1],t[2],t[3],t[4],t[5],true)


func _render() -> void:
	var r := raster
	if base.is_empty() or r.lost(base):
		r.clear()
		_tiles(0,19,0xf54200)
		var top := _px(roll)
		for i in 40:
			var y := 40+52*(i/5)-top
			if y<=-48 or y>=240 or (i and not choices.has(i)):
				continue
			var src := 0xf55000+i*0x980
			r._sprite(src,src+0x900,20+56*(i%5),y,0,0,48,48,true,128,false,false,48)
		base = r.keep()
	r.bring(base)
	var tick := int(elapsed)
	if not prompt:
		for echo in echoes:
			r._sprite(POINTER,echo[1],20+_px(echo[0].x),40+_px(echo[0].y)-_px(roll),0,128,48,48,false,echo[2],false,false,128,true)
		r._sprite(POINTER,_shade(),20+_px(place.x),40+_px(place.y)-_px(roll),0,128,48,48)
	_tiles(19,TILES.size(),0xf54000)
	r._sprite(POINTER,0xf54680,296,37+72*place.y/728,48,128,8,88)
	if prompt:
		for y in [132,100]:
			var t := [0,48,y,0,0,160,272,y,0,0,160,40,116,0,0,128,280,116,0,0,128]
			r._triangle(t,1,6,11,-1,128,-1,-2)
			r._triangle(t,6,11,16,-1,128,-1,-2)
		r.text("SELECT OPPONENT!",80,110)
		var cell: Array = FMCardBox.ARROW[tick/FMCardBox.BLINK%4]
		r._sprite(r.ICON,0xb60880,256,108,cell[0],cell[1],16,16)
	elif not cursor:
		r.text("Build Deck",16,206)
	elif choices.has(cursor):
		var rival: Dictionary = choices[cursor]
		var score: Array = records.get(rival.id,[0,0])
		r.text(rival.name,16,206)
		r.text("WIN%3d"%int(score[0]),176,206)
		r.text("LOSS%3d"%int(score[1]),232,206)
	FMHdView.put(self,r.image())


func refresh_graphics() -> void:
	_render()


func _shade() -> int:
	return 0xf54600+32*(int(elapsed)/4%4)


func _process(delta: float) -> void:
	_clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	var fields := int(_clock)
	_clock -= fields
	for i in fields:
		advance()
	if fields and (int(elapsed)%4<fields or prompt and int(elapsed)%FMCardBox.BLINK<fields or way or echoes.size()):
		_render()


## One field.
func advance() -> void:
	elapsed += 1
	for echo in echoes:
		echo[2] -= 4
	echoes = echoes.filter(func(echo): return echo[2]>0)
	if way:
		step += 1
		place += Vector2i(14*way.x,13*way.y)
		if rolling:
			roll += 13*way.y
			base.clear()
		echoes.append([place,_shade(),60])
		if step==TRAVEL:
			cursor += way.x+5*way.y
			scroll = roll/104
			_settle()
			if sound:
				sound.cue("mark")
	elif pad.held() and not _leaving():
		_start(pad.held())


func _leaving() -> bool:
	var curtain := FMPageCurtain.over(self)
	return curtain!=null and curtain.leaving


func _start(next: Vector2i) -> void:
	var at := Vector2i(cursor%5,cursor/5)+next
	if prompt or way or at.x<0 or at.x>4 or at.y<0 or at.y>7:
		return
	way = next
	step = 0
	rolling = at.y<scroll or at.y>scroll+2


## Go there at once.
func _move(dx: int, dy: int) -> void:
	var col := clampi(cursor%5+dx,0,4)
	var row := clampi(cursor/5+dy,0,7)
	if cursor==row*5+col:
		return
	cursor = row*5+col
	if row<scroll or row>scroll+2:
		scroll = clampi(scroll,row-2,row)
	base.clear()
	echoes.clear()
	_settle()
	if sound:
		sound.cue("mark")
	_render()


func _accept() -> void:
	if way or _leaving():
		return
	if prompt:
		if sound:
			sound.cue("flip")
		prompt = false
		_render()
	elif not cursor or choices.has(cursor):
		if sound:
			sound.cue("page")
		if cursor:
			_leave(selected.emit.bind(choices[cursor].id))
		else:
			_leave(deck_requested.emit)


func _leave(then: Callable) -> void:
	pad.drop()
	FMPageCurtain.fall(self).finished.connect(then)


## The page is on screen again after the deck was changed.
func resume() -> void:
	grab_focus()
	FMPageCurtain.rise(self)


func _gui_input(event: InputEvent) -> void:
	var next := pad.feed(event)
	if not event.is_pressed() or _leaving():
		return
	accept_event()
	if next:
		_start(next)
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	if event.is_action_pressed("ui_cancel") or key==KEY_Z:
		if sound:
			sound.cue("cancel")
		_leave(closed.emit)
	elif event.is_action_pressed("ui_accept") or key==KEY_X:
		_accept()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position*Vector2(320,240)/size
		if prompt:
			_accept()
		elif p.x>=16 and p.x<296 and p.y>=36 and p.y<192:
			_move(int(p.x-16)/56-cursor%5,int(p.y-36)/52+scroll-cursor/5)
			_accept()
	elif not prompt:
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_move(0,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
