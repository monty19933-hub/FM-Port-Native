extends TextureRect

signal finished
const Keys := preload("res://controls/ending_keys.gd")
const LENGTH := 5510
const FPS := FMRetailTitleScreen.PRESENTATION_FRAME_RATE/2.0
const BASE := 0x263800
# Start frame, row interval, top left, visibility group, initial phase.
const PAGES := [
	[0,0,5,64,70,0,0],[189,5,9,40,78,0,0],[379,9,12,40,40,0,0],
	[568,12,15,40,40,0,0],[758,15,19,40,40,0,0],[947,19,22,40,40,0,0],
	[1137,22,28,40,40,0,0],[1326,28,31,40,40,0,0],
	[1516,31,60,64,38,4,0],[1683,31,60,64,38,3,0],
	[1849,31,60,64,38,2,-1],[2016,31,60,64,38,1,-1],
	[2206,60,82,8,38,3,0],[2372,60,82,8,38,2,-1],[2540,60,82,8,38,1,0],
	[2730,82,87,64,70,0,0],[2919,87,90,40,40,0,0],[3109,90,93,40,40,0,0],
	[3298,93,103,80,30,0,0],[3488,103,107,40,40,0,0],[3677,107,111,40,40,0,0],
	[3867,111,137,80,46,5,0],[4033,111,137,80,46,4,-1],[4200,111,137,80,46,3,-1],
	[4367,111,137,80,46,2,-1],[4534,111,137,80,46,1,-1],
	[4724,137,143,40,40,0,0],[4914,143,146,40,40,0,0],
	[5103,146,149,40,40,0,0],[5293,149,153,24,78,0,0]
]
var raster := FMDuelRaster.new()
var rows := []
var font := PackedByteArray()
var rigs := {}
var elapsed := 0.0
var tick := -1
var done := false


func configure(cache: String) -> bool:
	var path := cache.path_join("files/DATA/SU.MRG")
	if not raster.open(cache) or not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=FMMonsterArena.SU_SHA:
		return false
	var su := FileAccess.get_file_as_bytes(path)
	for i in 153:
		var offset := BASE+0x1d38+i*8
		var ptr := su.decode_u32(offset+4)
		var line := ""
		if ptr:
			var start := BASE+ptr-0x80180000
			line = su.slice(start,su.find(0,start)).get_string_from_ascii().replace("_"," ")
		rows.append([su.decode_u16(offset),line])
	font = raster.wa.slice(raster.FONT,raster.FONT+128*72)
	for channel in [1057,1,32]:
		for j in 16:
			var c := 0 if not j else (32768+j*1057+(mini(2*j+1,3*j-2)-j)*int(channel))
			font.append(c&255)
			font.append(c>>8)
	if FMMonsterRig.open_archive(cache):
		for id in [13,20,28,29,67,74,77,78,80,93,120,124,125]:
			var model := FMMonsterRig.new()
			if model.load_card(id):
				rigs[id] = model
	name = "EndingFramebuffer"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	_present(0)
	return true


func _ready() -> void:
	grab_focus()


func _letter(c: String, x: int, y: int, style: int, light: Array) -> void:
	var rect := FMRetailBitmapFont.glyph_source(c)
	if not rect.size.x:
		return
	var t := [128*72+32*style]
	for k in 4:
		var dx := (k&1)*8
		var dy := (k>>1)*12
		t.append_array([x+dx,y+dy,int(rect.position.x)+dx,int(rect.position.y)+dy,light[k]])
	raster._triangle(t,1,6,11)
	raster._triangle(t,6,11,16)


func _text(frame: int) -> void:
	var index := 0
	while index+1<PAGES.size() and PAGES[index+1][0]<=frame:
		index += 1
	# A phase of -1 arms a group one draw before its first fade tick.
	var p: Array = PAGES[index]
	var age: int = maxi(0,frame-p[0]+p[6])
	if age>=152 and p[5]<=1 and index<PAGES.size()-1:
		return
	var light := []
	for divisor in ([128,96,64,32] if age>=114 else [32,64,96,128]):
		var brightness := clampi((age*4-24)*128/int(divisor),0,128)
		if age>=114 and index<PAGES.size()-1:
			brightness = 128-clampi(((age-114)*4-24)*128/int(divisor),0,128)
		light.append(brightness)
	var y: int = p[4]
	raster.surface = font
	raster.surface_base = 0
	raster.average_texture = true
	for i in range(p[1],p[2]):
		var bits: int = rows[i][0]
		if bits>>12 and (bits>>12)!=p[5]:
			continue
		var solid: bool = p[5]!=0 and (bits>>12)==0 and (age<114 and index>0 and PAGES[index-1][1]==p[1] or age>=114 and p[5]>1)
		var x: int = p[3]
		for c in rows[i][1]:
			# The final group changes just one glyph to the heading palette.
			var style := 1 if i==151 and x==264 else (bits>>8)&3
			_letter(c,x,y,style,[128,128,128,128] if solid else light)
			x += 8
		y += 16
	raster.surface = PackedByteArray()
	raster.average_texture = false


static func _transform(data: PackedByteArray, pos: int) -> Transform3D:
	var view := Transform3D.IDENTITY
	for c in 3:
		var at := pos+c*2
		view.basis[c] = Vector3(data.decode_s16(at),data.decode_s16(at+6),data.decode_s16(at+12))/4096.0
		view.origin[c] = data.decode_s16(at+18)
	return view


func _line(a: Vector2i, b: Vector2i, shade: Vector3i) -> void:
	var delta := b-a
	if absi(delta.y)>511 or absi(delta.x)>1023:
		return
	if raster.hd:
		var ink := Color8(shade.x,shade.y,shade.z)
		raster.hd.line(a,b,ink,ink)
	var steps := maxi(absi(delta.x),absi(delta.y))
	# Segment endpoints are inclusive (even for zero-length strips).
	# At half steps X ties round left and Y ties follow the slope.
	var denom := maxi(1,2*steps)
	var pt := a*denom+Vector2i(maxi(0,steps-1),maxi(0,steps-int(delta.x*delta.y<0)))
	var inc := delta*2
	for j in steps+1:
		var x := floori(float(pt.x)/denom)
		var y := floori(float(pt.y)/denom)
		pt += inc
		if x<0 or y<0 or x>=320 or y>=240:
			continue
		var d := int(FMRetailTitleScreen.DITHER_MATRIX[(y&3)*4+(x&3)])
		var at := 320*y+x
		var old := raster.pixels[at]
		var red := mini(31,(old&31)+maxi(0,(shade.x+d)>>3))
		var green := mini(31,((old>>5)&31)+maxi(0,(shade.y+d)>>3))
		var blue := mini(31,((old>>10)&31)+maxi(0,(shade.z+d)>>3))
		raster.pixels[at] = red | green<<5 | blue<<10


func _model(view: Transform3D, data: PackedByteArray, pos: int) -> void:
	var id := data[pos]
	if not rigs.has(id):
		return
	var rig: FMMonsterRig = rigs[id]
	var shade := Vector3i(data[pos+4],data[pos+5],data[pos+6])
	if shade.x<5 and shade.y<5 and shade.z<5:
		return
	# The overlay's pending motion byte can change one tick before
	# its clock resets. The key stores the displayed clip and entry.
	# A clip change can also restart the idle motion from its preceding
	# pose. 255 means a normal idle loop with no carry-in.
	var entry := int(data[pos+3])
	var restart := data[pos+1]==FMMonsterRig.IDLE and entry!=255
	rig.sample(data[pos+1],data[pos+2],entry,FMMonsterRig.IDLE,false,{},rig.parents[0],_transform(data,pos+7),restart)
	var transforms: Array[Transform3D] = []
	for bone in rig.bones:
		transforms.append(FMMonsterRig._compose(view,bone))
	# Near-plane divide overflow rejects the whole wire primitive.
	var clipped := PackedByteArray()
	clipped.resize(rig.vertices.size())
	var pts := PackedVector2Array()
	pts.resize(rig.vertices.size())
	for i in rig.vertices.size():
		var v := (transforms[rig.owners[i]]*rig.vertices[i]).floor()
		clipped[i] = int(v.z<=150)
		var scale := FMMonsterArena._perspective(int(v.z))
		pts[i] = Vector2(160+(int(v.x)*scale>>16),120+(int(v.y)*scale>>16))
	for face in rig.faces:
		var idx: PackedInt32Array = face[0]
		if clipped[idx[0]] or clipped[idx[1]] or clipped[idx[2]] or (idx.size()==4 and clipped[idx[3]]):
			continue
		var prev := Vector2i(pts[idx[0]])
		for i in [1,2,0] if idx.size()==3 else [1,3,2,0]:
			var q := Vector2i(pts[idx[i]])
			_line(prev,q,shade)
			prev = q


func _present(frame: int) -> void:
	tick = frame
	raster.clear()
	var block := Keys.at(frame)
	var pos := (frame%Keys.BLOCK)*Keys.STRIDE
	var view := _transform(block,pos)
	_model(view,block,pos+24)
	_model(view,block,pos+55)
	_text(frame)
	FMHdView.put(self,raster.image())


func refresh_graphics() -> void:
	_present(tick)


func _process(delta: float) -> void:
	if done:
		return
	elapsed += delta*FPS
	var next := mini(LENGTH-1,int(elapsed))
	if next!=tick:
		_present(next)
	if next==LENGTH-1:
		# The original holds this frame; allow desktop players to exit.
		set_process(false)


func _finish() -> void:
	if not done:
		done = true
		finished.emit()


func _gui_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode in [KEY_Z,KEY_X,KEY_ENTER]) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START):
		accept_event()
		_finish()
