extends RefCounted

# The opening is an FA wait on a blank illustration, three close-up
# pages, then a 300-field pan behind two pages. The final FA is absent:
# F7 0A waits for the wall, F7 0F waits 60 more fields.
var stage := 0
var tick := -1
var phase := 0
var elapsed := 0.0
var title := PackedInt32Array()
var palace := PackedInt32Array()


func _cue() -> int:
	return maxi(74,416-phase)


func music_id() -> int:
	# Disc sequence selector (RAM 0x1ea800); 0xff is silence.
	if stage!=5:
		return 1
	var t := tick-_cue()
	if t<0:
		return 1
	if t<74:
		return -1
	if t<973:
		return 2
	return -1 if t<1085 else 12


func advance(st: FMOpeningStory, delta: float) -> bool:
	elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	return present(st,int(elapsed))


func accept(st: FMOpeningStory) -> bool:
	if stage==5 and tick>=_cue()+64:
		return true
	var ready: int = 24 if stage==0 else [0,120,16,16,117,16][stage]+st.pages[stage-1].length()*2+1
	if tick<ready:
		elapsed = ready+12
		return present(st,int(elapsed))
	if stage==5:
		elapsed = _cue()+64
		return present(st,int(elapsed))
	if st.sound:
		st.sound.cue("page")
	# Phase advances through a wait, but a new illustration resets it.
	match stage:
		0: phase = (tick-1)%128
		1: phase = (tick+1-95)%128
		2,3: phase = (tick+1+phase)%128
		4: phase = tick+1
	stage += 1
	st.page = stage-1
	elapsed = 0
	tick = -1
	return present(st,0)


func present(st: FMOpeningStory, field: int) -> bool:
	if tick==field:
		return false
	var last := tick
	tick = field
	if stage==5:
		var t := field-_cue()
		if t>=1144:
			return true
		if st.sound:
			st.sound.score(music_id())
		for window in [[187,340],[414,881],[925,1095]]:
			if t>=window[0] and t<window[1] and last-_cue()>=window[0]:
				return false
		if t>=1095:
			if palace.is_empty() or FMDuelRaster.lost(palace):
				st.raster.clear()
				st._layer(0x10fb000,0x110b000,st.SCENERY)
				st._layer(st.PORTRAITS[0][0],0x1dd8000,st.PORTRAITS[0][1],true,128,true)
				st._dialogue_frame()
				palace = st.raster.keep()
			st.raster.bring(palace)
			iris(st.raster,t-1094,8,true)
		else:
			render(st,stage,tick,phase)
	else:
		render(st,stage,tick,phase)
	FMHdView.put(st,st.raster.image())
	return false


var lighting := preload("res://controls/story_light.gd").new()


func _logo(r: FMDuelRaster) -> void:
	if not title.is_empty() and not FMDuelRaster.lost(title):
		r.bring(title)
		return
	r.clear()
	for x in [0,256]:
		r._sprite(0xfe3800,0xfeba00,x,0,0,0,mini(320-x,256),240)
	if r.hd:
		r.hd.polygon([Vector2(0,0),Vector2(320,0),Vector2(320,240),Vector2(0,240)],[Color.BLACK,Color.BLACK,Color.WHITE,Color.WHITE],FMHdList.Blend.SUBTRACT)
	for y in 240:
		for x in 320:
			var dither: int = FMRetailTitleScreen.DITHER_MATRIX[4*(y&3)+(x&3)]
			var shade := clampi((255*y+120)/240+dither,0,255)>>3
			var pos := 320*y+x
			r.pixels[pos] = r._subtract(r.pixels[pos],shade*1057)
	for item in FMRetailTitleScreen.LOGO_RECTS:
		var dst: Rect2 = item[0]
		var src: Rect2 = item[1]
		r._sprite(0xfd3800,0xfeb800,int(dst.position.x),int(dst.position.y),int(src.position.x),int(src.position.y),int(src.size.x),int(src.size.y),true)
	title = r.keep()


static func _darken(r: FMDuelRaster, value: int, start := 0, rows := 240) -> void:
	var mask := (clampi(value,0,255)>>3)*1057
	if mask==0:
		return
	var pixels := r.pixels
	if r.hd:
		r.hd.fill(Rect2(0,start,320,rows),FMDuelRaster.rgb(mask),FMHdList.Blend.SUBTRACT)
	for i in range(320*start,320*(start+rows)):
		var c := pixels[i]
		pixels[i] = maxi(0,(c&31)-(mask&31)) | maxi(0,(c&992)-(mask&992)) | maxi(0,(c&31744)-(mask&31744))


static func iris(r: FMDuelRaster, t: int, speed: int, reveal: bool) -> void:
	for row in 30:
		var distance := mini(row,29-row)
		var amount := 255-speed*(t-14+distance) if reveal else speed*(t-distance)
		_darken(r,amount,8*row,8)


func render(st: FMOpeningStory, shot: int, age: int, shift: int) -> void:
	var r := st.raster
	var wall := shot>=4
	var time := shift+age
	var cue := maxi(74,416-shift) if shot==5 else 0
	var finish := age-cue+200
	var left := 0
	var glyph := -1
	var dim := 0
	var old := false
	var prompt := false
	var level := 0
	if shot==5 and finish>=387:
		if finish<540 or finish>=1125:
			r.clear()
			return
		_logo(r)
		if finish<614:
			iris(r,finish-538,4,true)
		elif finish>=1081:
			iris(r,finish-1080,8,false)
		return
	if shot==0:
		level = st._wall_phase(21+maxi(0,age-23))
		dim = maxi(0,243-age*12)
		prompt = age>=24
	elif shot==1 or shot==4:
		var begin := 4 if shot==1 else 19
		var reveal := 95 if shot==1 else 89
		old = age<reveal
		wall = wall and not old
		if old:
			level = st._wall_phase(shift+(age if age<begin else begin-3))
			dim = maxi(0,(age-begin+1)*12)
		else:
			level = 128 if age==reveal else st._wall_phase(age-reveal)
			dim = maxi(0,243-(age-reveal)*12)
		glyph = age-(120 if shot==1 else 117)
	else:
		level = st._wall_phase((time+(39 if wall else 0))%128)
		glyph = age-16
		if shot==5 and finish>=264:
			dim = 2*(finish-263)
	if wall:
		left = roundi(clampi((age if shot==4 else time)-115,0,300)*192.0/300)
	r.clear()
	if dim>=248 and shot==5:
		return
	var base := 0x1423800 if shot==0 or (shot==1 and old) else 0x144c000
	lighting.paint(st,0x1ac8800 if wall else base,left,level)
	if shot not in [0,5]:
		_darken(r,dim)
	st._dialogue_frame()
	if shot>0 and age<13 and shot!=1:
		var y := 174
		for line in st.pages[shot-2].split("\n"):
			r.fading_line(line,16,y,age)
			y += 12
	elif glyph>=0 and not (shot==5 and finish>=264):
		var line_age := glyph
		var y := 174
		for line in st.pages[shot-1].split("\n"):
			r.rising_line(line,16,y,line_age)
			line_age -= (line.length()+1)*2
			y += 12
		glyph -= 2*st.pages[shot-1].length()+1
		prompt = shot<5 and glyph>=0
	if prompt:
		var index := ((age-24 if shot==0 else glyph)/9)%4
		r._sprite(r.ICON,0xb60880,288,208,[16,16,32,16][index],64 if not index else 48,16,16)
	if shot in [0,5]:
		_darken(r,dim)
