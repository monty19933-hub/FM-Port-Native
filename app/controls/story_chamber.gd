extends RefCounted

## SLUS 1ab5b2..1abe78: directing the map and drawing cuts.
## Each row: first outgoing shade, first incoming shade, first text,
## first portrait fold (or -1). One tick per display field.
const ENTER := {
	"valley3":[49,105,152,130],   # Sadin walks off left, remains in inset
	"valley4":[28,141,189,167], "valley22":[28,143,191,169],
	"valley5":[28,115,141,-1],
	"valley6":[28,125,151,-1], "valley21":[28,125,151,-1],
	"valley18":[31,86,111,-1], "valley19":[31,101,126,-1],
}
const WALK := [1,4,7,13,19,27,37,47,59,72,85,99,114,129,145,160]
const SADIN := 0xf35000+12*0x980
const Prologue := preload("res://controls/story_prologue.gd")
var age := -1.0
var tick := -1
var times: Array
var returning := false
var empty_room := false
var keep_frame := false
var first_map := false
var seto := false
const EXCHANGES := {12:40,13:40,18:40,19:40,21:56,22:58}
var exchange := 0
var chamber := PackedInt32Array()
var lettering := PackedStringArray()
var start_phase := 0
var blank_room := PackedInt32Array()


func enter(st: FMOpeningStory, previous: FMOpeningStory) -> void:
	times = ENTER[st.scene_id]
	first_map = st.scene_id=="valley3"
	empty_room = not previous._has_actor()
	keep_frame = empty_room or first_map
	chamber = previous.backdrop
	lettering = previous.pages[-1].split("\n")
	present(st,0)


# F8 11 02 closes the inset. F7 05 18 00 transfers back to the
# chamber before F8 0E 80 71 and F6 04 00 introduce Seto.
func enter_seto(st: FMOpeningStory) -> void:
	seto = true
	returning = true
	keep_frame = true
	times = [41,79,251,16]
	lettering = st.pages[st.page-1].split("\n")
	start_phase = int(st.pan_time)
	st._background()
	chamber = st.backdrop
	present(st,0)


func exchange_speaker(st: FMOpeningStory) -> void:
	exchange = st.page
	times = [0,0,EXCHANGES[exchange],0]
	lettering = st.pages[exchange-1].split("\n")
	st._background()
	chamber = st.backdrop
	present(st,0)


func _exchange(st: FMOpeningStory, t: int) -> void:
	var r := st.raster
	r.bring(chamber)
	if exchange<21:
		FMStoryActor.draw(r,3,0,-1,-1,-16)
	elif exchange==21 and t<32:
		var offset: int = WALK[t-16] if t>=16 else 0
		FMStoryActor.draw(r,3,0,-1,-1,-16-offset)
	elif exchange==22 and t>=39:
		var offset: int = WALK[54-t] if t<55 else 0
		FMStoryActor.draw(r,22,0,-1,-1,-16-offset)
	var opening := exchange in [12,18,21]
	var step := (53 if exchange==21 else 37)-t if opening else t-15
	if step<=0:
		r._sprite(SADIN,SADIN+0x900,240,96,0,0,48,48,true,128,false,false,48)
	elif step<=19:
		r.speaker_fold(SADIN,step)
	st._dialogue_frame()
	if t<13:
		for i in lettering.size():
			r.fading_line(lettering[i],16,174+12*i,t)
	FMHdView.put(st,r.image())


func score() -> int:
	if exchange:
		return 24 if exchange!=22 or tick<15 else (-1 if tick<59 else 25)
	return 25 if tick<103 else (-1 if tick<225 else 24)


func leave(st: FMOpeningStory) -> void:
	returning = true
	empty_room = not st._has_actor()
	keep_frame = empty_room
	start_phase = int(st.pan_time)
	lettering = st.pages[st.page-1].split("\n")
	chamber = st.backdrop
	if empty_room:
		times = [19,56,82,-1]
	elif st.speaker_insets.has(st.page-1):
		times = [38,121,148,16]
	else:
		times = [16,100,127,-1]
	present(st,0)


func _room(st: FMOpeningStory, t: int) -> void:
	var r := st.raster
	r.bring(chamber)
	if seto:
		if t>=232:
			var shift: int = WALK[247-t] if t<248 else 0
			FMStoryActor.draw(r,3,0,-1,-1,-16-shift)
		st._dialogue_frame()
		return
	if not empty_room:
		if not first_map and not blank_room.is_empty() and not FMDuelRaster.lost(blank_room):
			r.bring(blank_room)
		elif not first_map or t<44:
			var distance: int = WALK[t-28] if first_map and t>=28 else 0
			FMStoryActor.draw(r,22,0,-1,-1,-16-distance)
			st._dialogue_frame()
			if not first_map: blank_room = r.keep()
		else:
			st._dialogue_frame()
	if not returning and t<23:
		r.turn_menu(lettering,t)
	elif returning and t==times[2]-1:
		var rows := st.pages[st.page].split("\n")
		for i in rows.size():
			r.text(rows[i],16,174+12*i,36)


func _art(st: FMOpeningStory, t: int) -> void:
	var r := st.raster
	var phase := start_phase+mini(t,40 if seto else times[0]) if returning else _light(t)
	# F7 05: the later visit freezes the outgoing picture on
	# the 160-line display transfer; it does not show the room yet.
	if returning and empty_room and t>=times[0]:
		phase = start_phase+16
	if returning:
		st.page -= 1
	st.pan_time = phase
	st._background()
	if returning:
		st.page += 1
	r.bring(st.backdrop)
	if returning and empty_room and t>=times[0]:
		if r.hd:
			r.hd.fill(Rect2(0,238,320,2),Color.BLACK)
		for i in range(320*238,320*240):
			r.pixels[i] = 0
	if times[3]>=0:
		var fold: int = t-times[3]
		var step := fold+1 if returning else 19-fold
		if step<=0:
			r._sprite(SADIN,SADIN+0x900,240,96,0,0,48,48,true,128,false,false,48)
		elif step<=19:
			r.speaker_fold(SADIN,step)
			st._dialogue_frame()
	if returning and t<13:
		for row in lettering.size():
			r.fading_line(lettering[row],16,174+12*row,t)


func _light(t: int) -> int:
	var phase: int = t-times[1]
	# The first frame uses unmodulated art; a held field before
	# the text routine leaves the torch one tick behind.
	if phase<=0: return 96
	if not keep_frame and phase>=26: phase -= 1
	return phase


func present(st: FMOpeningStory, t: int) -> void:
	if t==tick:
		return
	tick = t
	if (seto or exchange) and st.sound:
		st.sound.score(score())
	if exchange and t<times[2]:
		_exchange(st,t)
		return
	if t>=times[2]:
		st.chamber_cut = null
		st.pan_tick = -1
		if exchange:
			st.elapsed = t-times[2]
			st._dialogue_at(int(st.elapsed),true)
		elif returning:
			st.backdrop = chamber
			st.pan_time = 0
			if seto:
				st.elapsed = t-times[2]
				st._dialogue_at(int(st.elapsed),true)
			else:
				st.menu_time = (t-times[2])*2
				st._render()
		else:
			st.pan_time = _light(t)
			st._background()
			st.elapsed = t-times[2]
			st._dialogue_at(int(st.elapsed),true)
		return
	var reveal: bool = t>=times[1]
	var shade: int = 255-12*(t-times[1]+1) if reveal else 12*(t-times[0]+1)
	if shade>=248:
		st.raster.clear()
		if keep_frame: st._dialogue_frame()
	else:
		if returning==reveal:
			_room(st,t)
		else:
			_art(st,t)
		if shade>0:
			# The stone box is opaque on lines 154..237. When the
			# shade precedes it, only the exposed image darkens.
			Prologue._darken(st.raster,shade,0,154 if keep_frame else 240)
			if keep_frame: Prologue._darken(st.raster,shade,238,2)
	FMHdView.put(st,st.raster.image())


func advance(st: FMOpeningStory, delta: float) -> void:
	# Godot's first delta may include the synchronous scene load.
	# Keep fractional time but never consume an undrawn field. Do
	# not build a backlog that can rush the next dialogue page.
	if age<0.0:
		age = 0.0
		return
	age = minf(age+delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE,tick+1.999)
	present(st,int(age))


func skip(st: FMOpeningStory) -> void:
	present(st,times[2])
