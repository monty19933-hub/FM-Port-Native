class_name FMOpeningMovie
extends Control

## What the game shows before its title: two signs, then the opening movie.
## Everything comes from the private import. The fm-import helper unpacks the
## movie each time and nothing of it stays on the disk. The pauses the
## original needs to read its disc are left out.
signal finished(skipped: bool)
enum Part { READY, SIGNS, MOVIE, OVER }

const PAGE := 0xfc2800
const INKS := [0xfd2800,0xfd2820]
## Pieces of each sign: x, y, width, height, place on the page and palette.
const FIRST := [[64,0,128,128,0,0,0],[192,0,40,128,128,0,0],[192,128,40,64,88,192,0],[0,0,64,128,192,0,0],
	[0,128,64,112,192,0,0],[64,192,128,40,128,0,0],[192,192,128,40,128,0,0],[64,232,128,8,128,0,0],
	[192,232,128,8,128,0,0],[232,0,88,128,168,0,0],[88,128,104,64,24,128,0],[64,128,24,32,0,128,0],
	[64,160,24,32,0,128,0],[256,128,64,64,192,0,1],[232,128,24,32,0,128,0],[232,160,24,32,0,160,0]]
const SECOND := [[0,104,128,32,128,128,1],[128,104,128,32,128,160,1],[256,104,32,32,128,192,1],[288,104,32,32,224,0,1],
	[0,136,80,104,176,0,1],[80,136,80,104,176,0,1],[160,136,80,104,176,0,1],[240,136,80,104,176,0,1],
	[0,0,80,104,176,0,1],[80,0,80,104,176,0,1],[160,0,80,104,176,0,1],[240,0,80,104,176,0,1]]
## Fields: the first sign lights up, stays, turns into the second within
## sixteen fields, and that one goes dark.
const LIT := 20
const CHANGE := 427
const STEPS := 16
const LEAVES := 693
const DARK := 21
const DITHER := [-4,0,-3,1,2,-2,3,-1,-3,1,-4,0,3,-1,2,-2]
const PICTURE := 115200
const LIGHT := 76800
const PICTURES_PER_SECOND := 15.0
## The title takes over while the picture is white.
const LENGTH := 20.24
const FADE := 8

var signs := true
var smooth := false
var sound: FMDiscAudio
var cache_dir := ""
var helper := ""
var part := Part.READY
var clock := 0.0
var shown := -1
var frames := {}
var display := TextureRect.new()
var screen := TextureRect.new()
var player := AudioStreamPlayer.new()
var pictures := PackedByteArray()
var track: AudioStreamWAV
var light: ImageTexture
var tones: ImageTexture
var tasks: Array[int] = []
var guard := Mutex.new()
var skipped := false
var leaving := 0.0


static func available(cache: String, importer: String) -> bool:
	return not importer.is_empty() and FileAccess.file_exists(cache.path_join("raw/DATA/MOVIE.STR.raw2352")) \
			and FileAccess.file_exists(cache.path_join("files/DATA/WA_MRG.MRG"))


func configure(cache: String, importer: String, with_signs := true) -> bool:
	name = "OpeningMovie"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	cache_dir = cache
	helper = importer
	signs = with_signs
	if not available(cache,importer):
		return false
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	display.name = "SignFramebuffer"
	screen.name = "MoviePicture"
	for picture: TextureRect in [display,screen]:
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.hide()
		aspect.add_child(picture)
	add_child(player)
	return true


func _ready() -> void:
	grab_focus.call_deferred()
	if signs:
		tasks.append(WorkerThreadPool.add_task(_paint_signs))
	tasks.append(WorkerThreadPool.add_task(_unpack))


func _exit_tree() -> void:
	for task in tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	tasks.clear()


# --- the signs

static func _sign(r: FMDuelRaster, pieces: Array) -> PackedInt32Array:
	r.clear()
	for p in pieces:
		r._sprite(PAGE,INKS[p[6]],p[0],p[1],p[4],p[5],p[2],p[3])
	return r.keep()


## A sign at `shade`/128 with `dark` of 31 levels taken off again.
static func _lit(colors: PackedInt32Array, shade: int, dark: int) -> PackedInt32Array:
	var out := colors.duplicate()
	var known := {}
	for i in out.size():
		var c := out[i]
		if not known.has(c):
			var mixed := 0
			for at in [0,5,10]:
				mixed |= maxi(0,((c>>at&31)*shade>>7)-dark)<<at
			known[c] = mixed
		out[i] = known[c]
	return out


## Where each point of an enlarged row comes from. Every piece is stretched
## between its first and its last point, like all textures of the console. The
## lower right half of a piece counts its rows from the bottom instead.
static func _stretched(edges: Array, center: int, size: int, step: int, from_end := false) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size)
	for i in edges.size()-1:
		var from := _grown(edges[i],center,step)
		var to := _grown(edges[i+1],center,step)
		var each: int = ((edges[i+1]-edges[i]-1)<<12)/(to-from)
		var rest: int = ((edges[i+1]-edges[i]-1)<<12)-each*(to-from) if from_end else 0
		for x in range(maxi(0,from),mini(size,to)):
			out[x] = edges[i]+(((x-from)*each+rest+2048)>>12)
	return out


## Whether a point lies in the lower right half of its piece.
static func _lower(x: int, y: int, columns: Array, rows: Array, step: int) -> bool:
	var i := 0
	while x>=_grown(columns[i+1],160,step):
		i += 1
	var j := 0
	while y>=_grown(rows[j+1],120,step):
		j += 1
	var left := _grown(columns[i],160,step)
	var top := _grown(rows[j],120,step)
	var width := _grown(columns[i+1],160,step)-left
	var height := _grown(rows[j+1],120,step)-top
	return (x-left)*height+(y-top)*width>=width*height


static func _grown(at: int, center: int, step: int) -> int:
	return center+(at-center)*(64-3*step)/16


static func _between(one: PackedInt32Array, two: PackedInt32Array, step: int) -> PackedInt32Array:
	var out := _lit(one,128-8*step,0)
	const ACROSS := [0,128,256,288,320]
	const DOWN := [0,104,136,240]
	var columns := _stretched(ACROSS,160,320,step)
	var rows := _stretched(DOWN,120,240,step)
	var lower := _stretched(DOWN,120,240,step,true)
	for y in 240:
		var line := rows[y]*320
		for x in 320:
			var c := two[line+columns[x]]
			if lower[y]!=rows[y] and _lower(x,y,ACROSS,DOWN,step):
				c = two[lower[y]*320+columns[x]]
			var under := out[y*320+x]
			var noise: int = DITHER[(y&3)*4+(x&3)]
			var mixed := 0
			for at in [0,5,10]:
				mixed |= mini(31,(under>>at&31)+(clampi(((c>>at&31)*8*step>>4)+noise,0,255)>>3))<<at
			out[y*320+x] = mixed
	return out


## All changing pictures of the signs, drawn before they are needed.
func _paint_signs() -> void:
	var r := FMDuelRaster.new()
	if not r.open(cache_dir):
		return
	var one := _sign(r,FIRST)
	var first := FMHdList.capture(r.hd.copy(),FMHdList.SCREEN) if r.hd else null
	var two := _sign(r,SECOND)
	var second := FMHdList.capture(r.hd.copy(),FMHdList.SCREEN) if r.hd else null
	var jobs := []
	for i in range(LIT,0,-1):
		jobs.append(["in",i])
	for i in STEPS+1:
		jobs.append(["mix",i])
	for i in DARK:
		jobs.append(["out",i])
	for job in jobs:
		var n: int = job[1]
		var colors: PackedInt32Array
		var list: FMHdList = FMHdList.new() if first else null
		match job[0]:
			"in":
				var shade := mini(128,8*n)
				var dark := maxi(0,243-12*n)>>3
				colors = _lit(one,shade,dark)
				if list:
					list.stamp(first,FMHdList.SCREEN,Color(shade/128.0,shade/128.0,shade/128.0))
					list.fill(FMHdList.SCREEN,FMDuelRaster.rgb(dark*1057),FMHdList.Blend.SUBTRACT)
			"mix":
				colors = one if n==0 else (two if n==STEPS else _between(one,two,n))
				if list:
					var fresh := n/float(STEPS)
					list.stamp(first,FMHdList.SCREEN,Color(1-fresh,1-fresh,1-fresh))
					var scale := 4-3*fresh
					list.stamp(second,Rect2(160-160*scale,120-120*scale,320*scale,240*scale),Color(fresh,fresh,fresh),FMHdList.Blend.ADD)
			"out":
				colors = _lit(two,128,12*n>>3)
				if list:
					list.stamp(second,FMHdList.SCREEN)
					list.fill(FMHdList.SCREEN,FMDuelRaster.rgb((12*n>>3)*1057),FMHdList.Blend.SUBTRACT)
		r.pixels = colors
		r.hd = list
		var picture := r.image()
		guard.lock()
		frames[job] = picture
		guard.unlock()


## Which picture of the signs a field shows, and none before and after them.
static func scene(field: int) -> Array:
	if field<1 or field>=LEAVES+DARK:
		return []
	if field<CHANGE:
		return ["in",mini(field,LIT)]
	if field<LEAVES:
		return ["mix",mini(field-CHANGE+1,STEPS)]
	return ["out",field-LEAVES+1] if field<LEAVES+DARK-1 else []


# --- the movie

func _unpack() -> void:
	var folder := cache_dir.get_base_dir().path_join("music-v1")
	DirAccess.make_dir_recursive_absolute(folder)
	var base := folder.path_join("opening-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var output := []
	var status := OS.execute(helper,["movie",cache_dir,base+".bin",base+".wav"],output,false)
	var meta: Variant = JSON.parse_string("".join(output)) if status==0 else null
	var data := FileAccess.get_file_as_bytes(base+".bin")
	var wave := FileAccess.get_file_as_bytes(base+".wav")
	for end in [".bin",".wav"]:
		if FileAccess.file_exists(base+end):
			DirAccess.remove_absolute(base+end)
	if not meta is Dictionary or not meta.get("ok",false):
		return
	if data.is_empty() or data.size()!=int(meta.pictures)*PICTURE or wave.size()!=44+int(meta.samples)*4:
		return
	var song := AudioStreamWAV.new()
	song.format = AudioStreamWAV.FORMAT_16_BITS
	song.mix_rate = int(meta.rate)
	song.stereo = true
	song.data = wave.slice(44)
	guard.lock()
	track = song
	pictures = data
	guard.unlock()


## The number of the picture at a moment of the movie. The first one appears
## one picture after the sound begins; before it the screen is black.
static func picture_at(seconds: float) -> int:
	return floori(seconds*PICTURES_PER_SECOND)-1


func _project(number: int) -> void:
	number = mini(number,pictures.size()/PICTURE-1)
	if number==shown or number<0:
		return
	shown = number
	var start := number*PICTURE
	var bright := Image.create_from_data(320,240,false,Image.FORMAT_L8,pictures.slice(start,start+LIGHT))
	var tint := Image.create_from_data(160,120,false,Image.FORMAT_RG8,pictures.slice(start+LIGHT,start+PICTURE))
	if light:
		light.update(bright)
		tones.update(tint)
		return
	light = ImageTexture.create_from_image(bright)
	tones = ImageTexture.create_from_image(tint)
	var look := ShaderMaterial.new()
	look.shader = preload("res://controls/movie.gdshader")
	look.set_shader_parameter("light",light)
	look.set_shader_parameter("tones",tones)
	look.set_shader_parameter("smooth_look",smooth)
	screen.texture = light
	screen.material = look
	screen.show()


## A picture without the graphics card, for tests.
func _developed(number: int) -> Image:
	var start := number*PICTURE
	var out := PackedByteArray()
	out.resize(320*240*3)
	for i in LIGHT:
		var at := start+LIGHT+((i/640)*160+(i%320)/2)*2
		var y := pictures[start+i]-128
		var blue := pictures[at]-128
		var red := pictures[at+1]-128
		out[i*3] = clampi(y+((359*red+128)>>8),-128,127)+128
		out[i*3+1] = clampi(y+(((-88*blue&~31)+(-183*red&~7)+128)>>8),-128,127)+128
		out[i*3+2] = clampi(y+((454*blue+128)>>8),-128,127)+128
	return Image.create_from_data(320,240,false,Image.FORMAT_RGB8,out)


func _process(delta: float) -> void:
	player.volume_db = FMDiscAudio.MIX if sound and not sound.muted else -80.0
	match part:
		Part.READY:
			if not signs:
				_begin_movie()
			elif frames.size()>=LIT or WorkerThreadPool.is_task_completed(tasks[0]):
				part = Part.SIGNS
				clock = 0
		Part.SIGNS:
			clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
			var field := int(clock)
			var next := scene(field)
			guard.lock()
			var picture: Image = frames.get(next)
			guard.unlock()
			display.visible = picture!=null
			if picture and display.get_meta("scene",[])!=next:
				display.set_meta("scene",next)
				FMHdView.put(display,picture)
			if field>=LEAVES+DARK:
				_begin_movie()
		Part.MOVIE:
			if skipped:
				leaving += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
				player.volume_db += linear_to_db(clampf(1-leaving/FADE,0.001,1))
				if leaving>=FADE:
					_end()
				return
			clock += delta
			if player.playing:
				# Stay with the sound, whatever the speakers' own clock does.
				var heard := player.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
				if absf(heard-clock)>0.03:
					clock = move_toward(clock,heard,delta*0.25)
			_project(picture_at(clock))
			if clock>=LENGTH:
				_end()


func _begin_movie() -> void:
	display.hide()
	# The last task is the movie. It is usually ready long before.
	if not WorkerThreadPool.is_task_completed(tasks[-1]):
		return
	guard.lock()
	frames.clear()
	guard.unlock()
	if pictures.is_empty():
		skipped = true
		_end()
		return
	part = Part.MOVIE
	clock = 0
	player.stream = track
	player.play()


func _end() -> void:
	if part==Part.OVER:
		return
	part = Part.OVER
	player.stop()
	finished.emit(skipped)


## START leaves the movie, as in the original. The port lets it leave the
## signs as well.
func skip() -> void:
	if part==Part.SIGNS:
		clock = maxf(clock,LEAVES+DARK)
	elif part==Part.MOVIE and not skipped:
		skipped = true
		screen.hide()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE,KEY_E]
	elif event is InputEventJoypadButton:
		pressed = event.button_index==JOY_BUTTON_START
	elif event is InputEventMouseButton:
		pressed = event.button_index==MOUSE_BUTTON_LEFT
	if pressed:
		get_viewport().set_input_as_handled()
		skip()
