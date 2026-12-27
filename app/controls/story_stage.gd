class_name FMStoryStage
extends RefCounted

## Everything that happens on the story screen between two pieces of
## dialogue: the old text goes, characters walk in and out, portraits fold,
## the picture fades. The order comes from the disc's script; the lengths
## were measured in the original, in fields. Waiting for the disc is left out.
const WALK := [1,4,7,13,19,27,37,47,59,72,85,99,114,129,145,160]
enum Do { DISSOLVE, TURN, WALK_IN, WALK_OUT, MELT_IN, MELT_OUT, POSE, UNFOLD, FOLD, DARKEN, LIGHTEN, WAIT, MENU_IN, MENU_OUT }
## Fields from one command of the script to the next.
const FIELDS := { Do.DISSOLVE:15, Do.WALK_IN:18, Do.WALK_OUT:18, Do.MELT_IN:18, Do.MELT_OUT:19, Do.POSE:18,
	Do.UNFOLD:22, Do.FOLD:22, Do.MENU_IN:16, Do.MENU_OUT:17 }
const TO_BLACK_PAUSE := 4
const AFTER_RISE := 2
const AFTER_FADE := 4
const AFTER_WHITE := 1
## A new picture without a fade command takes a little longer.
const BEFORE_ROOM := 3
const AFTER_ROOM := 5
## Somebody who is not there gets an order.
const UNSEEN := 2


## What stands on the screen, without any text.
class View extends RefCounted:
	var room := PackedInt32Array()
	## Which picture that is.
	var place := ""
	## Each entry is [character, pose, dx].
	var cast: Array = []
	var inset := -1

	func copy() -> View:
		var view := View.new()
		view.room = room
		view.place = place
		view.cast = cast.duplicate(true)
		view.inset = inset
		return view

	func find(who: int) -> int:
		for i in cast.size():
			if cast[i][0]==who:
				return i
		return -1


class Beat extends RefCounted:
	var kind := Do.WAIT
	var start := 0
	var length := 0
	var view: View
	var who: Array = []
	var pose := 0
	var from := -160
	var style := FMPageCurtain.Style.BANDS


var beats: Array[Beat] = []
var length := 0
var lines := PackedStringArray()
## Called when the last beat is over, for a scene that ends.
var after := Callable()
var _view: View
var _begun := -1
var _dark := false
var _style := FMPageCurtain.Style.BANDS


func _add(kind: Do, fields := -1) -> Beat:
	var beat := Beat.new()
	beat.kind = kind
	beat.start = length
	beat.length = FIELDS.get(kind,0) if fields<0 else fields
	beat.view = _view.copy()
	beats.append(beat)
	length += beat.length
	return beat


## The old text goes. Answers turn over letter by letter.
func leave_text(text: String, menu: bool) -> void:
	lines = PackedStringArray(text.split("\n").slice(0,4))
	if not menu:
		_add(Do.DISSOLVE)
		return
	var last := 0
	for row in lines.size():
		last = maxi(last,15+maxi(0,lines[row].length()-1)/2+maxi(0,row*2-1))
	_add(Do.TURN,last+4)


func start(view: View, dark := false, style := FMPageCurtain.Style.BANDS) -> void:
	_view = view.copy()
	_dark = dark
	_style = style


## Who and what remains after everything planned so far.
func standing() -> View:
	return _view


## The picture comes up at once, before anybody moves.
func light() -> void:
	_lighten()


func _darken(style: FMPageCurtain.Style) -> void:
	if _dark:
		return
	_dark = true
	_style = style
	_add(Do.DARKEN,FMPageCurtain.FIELDS[style]+TO_BLACK_PAUSE).style = style


func _lighten(pause := -1) -> void:
	if not _dark:
		return
	_dark = false
	if pause<0:
		pause = {FMPageCurtain.Style.BANDS:AFTER_RISE,FMPageCurtain.Style.WHITE:AFTER_WHITE}.get(_style,AFTER_FADE)
	_add(Do.LIGHTEN,FMPageCurtain.FIELDS[_style]+pause).style = _style


func _fade(code: int) -> void:
	var style: int = {0xa:FMPageCurtain.Style.EVEN,0xc:FMPageCurtain.Style.PICTURE,0x9:FMPageCurtain.Style.WHITE,
		0x2:FMPageCurtain.Style.BANDS}.get(code>>4,-1)
	if style<0:
		return
	if code&1:
		_darken(style)
	else:
		if _style==FMPageCurtain.Style.BANDS:
			_style = style
		_lighten()


func _portrait(face: int, mode: int) -> void:
	if mode==0:
		if _view.inset==face:
			return
		if _view.inset>=0:
			_portrait(_view.inset,0x80)
		if not _dark:
			_add(Do.UNFOLD).pose = face
		_view.inset = face
	elif mode in [0x80,0x82] and _view.inset==face:
		if mode==0x80 and not _dark:
			_add(Do.FOLD).pose = face
		_view.inset = -1


func _person(who: int, mode: int, now: View) -> void:
	var at := _view.find(who)
	if mode in [0,1,8,0x12,0x13]:
		if at>=0:
			return
		var goal := now.find(who) if now else -1
		var entry: Array = now.cast[goal].duplicate() if goal>=0 else [who,0,-16]
		if not _dark:
			var beat := _add(Do.MELT_IN if mode==8 else Do.WALK_IN)
			beat.who = entry
			beat.from = 160 if mode in [1,0x13] else -160
		_view.cast.append(entry)
	elif at<0:
		return
	elif mode in [0x80,0x81,0x82]:
		if mode!=0x82 and not _dark:
			_add(Do.WALK_OUT if mode==0x80 else Do.MELT_OUT).who = _view.cast[at]
		_view.cast.remove_at(at)
	elif mode>=0x40 and mode<0x50:
		# The same pose once more fades into itself, as in the original.
		if not _dark:
			var beat := _add(Do.POSE)
			beat.who = _view.cast[at].duplicate()
			beat.pose = mode-0x40
		_view.cast[at][1] = mode-0x40


## `now` is the picture the script leads to, or null where a scene ends.
func play(commands: Array[PackedInt32Array], now: View) -> void:
	for c in commands:
		var before := length
		match c[0]:
			0xf6:
				if c[1]>=FMStoryScript.FACES:
					_portrait(c[1]-FMStoryScript.FACES,c[2])
				else:
					_person(c[1]-1,c[2],now)
				if length==before and not _dark:
					_add(Do.WAIT,UNSEEN)
			0xf7:
				if c[1]==5 and now and now.place!=_view.place:
					# Without a fade of its own the picture changes behind the
					# dialogue, which stays lit.
					var alone := not _dark
					if alone:
						_add(Do.WAIT,BEFORE_ROOM)
					_darken(FMPageCurtain.Style.PICTURE)
					_view.room = now.room
					_view.place = now.place
					if alone:
						_lighten(AFTER_ROOM)
				elif c[1]==0x0f and not _dark:
					_add(Do.WAIT,(c[2]|(c[3]<<8))+3)
			0xf8:
				if c[1]==0x15:
					_fade(c[2])
	if now:
		if _dark:
			_view = now.copy()
		_lighten()


## Without a script to follow, change only what is different.
func change(now: View) -> void:
	if now.place!=_view.place:
		_darken(FMPageCurtain.Style.EVEN)
		_view = now.copy()
		_lighten()
		return
	if _view.inset>=0 and _view.inset!=now.inset:
		_portrait(_view.inset,0x80)
	for entry: Array in _view.cast.duplicate():
		var goal := now.find(entry[0])
		if goal<0:
			_person(entry[0],0x80,now)
		elif now.cast[goal][1]!=entry[1]:
			_person(entry[0],0x40+int(now.cast[goal][1]),now)
	for entry: Array in now.cast:
		_person(entry[0],0,now)
	if now.inset>=0:
		_portrait(now.inset,0)


func finish_dark() -> void:
	_darken(FMPageCurtain.Style.BANDS)


func menu(leaving: bool) -> void:
	if not leaving:
		_add(Do.WAIT,3)
	_add(Do.MENU_OUT if leaving else Do.MENU_IN)


func beat_at(tick: int) -> int:
	var found := -1
	for i in beats.size():
		if beats[i].start<=tick:
			found = i
	return found


func _melt(r: FMDuelRaster, old: Array, new: Array, n: int, blink: int) -> void:
	var weight := 8*n
	for mask in [true,false]:
		if not new.is_empty():
			FMStoryActor.draw(r,new[0],new[1],blink,-1,new[2]+(n-16 if not old.is_empty() else 0),weight,mask)
		if not old.is_empty():
			FMStoryActor.draw(r,old[0],old[1],blink,-1,old[2]-(n if not new.is_empty() else 0),128-weight,mask)


## Draw field `tick`. False when nothing moves, so the last picture may stay.
func draw(st: FMOpeningStory, tick: int) -> void:
	var r := st.raster
	var index := beat_at(tick)
	var beat := beats[index]
	var age := tick-beat.start
	while _begun<index:
		_begun += 1
		var next := beats[_begun]
		if next.kind==Do.DARKEN:
			FMPageCurtain.fall(st,0,next.style)
		elif next.kind==Do.LIGHTEN:
			FMPageCurtain.rise(st,next.style)
	var view := beat.view
	r.bring(view.room)
	var blink := tick-st.blink_due
	for i in view.cast.size():
		var entry: Array = view.cast[i]
		var dx: int = entry[2]
		if not beat.who.is_empty() and beat.who[0]==entry[0]:
			if beat.kind==Do.WALK_OUT:
				if age>16:
					continue
				dx -= 0 if age<1 else int(WALK[age-1])
			elif beat.kind==Do.MELT_OUT or beat.kind==Do.POSE:
				var n := clampi(age if beat.kind==Do.POSE else age-1,0,16)
				var fresh: Array = [entry[0],beat.pose,entry[2]] if beat.kind==Do.POSE else []
				if n==16:
					if not fresh.is_empty():
						FMStoryActor.draw(r,fresh[0],fresh[1],blink,-1,fresh[2])
					continue
				if n>0:
					_melt(r,entry,fresh,n,blink)
					continue
		FMStoryActor.draw(r,entry[0],entry[1],blink if i==0 else (blink+38)%107,-1,dx)
	if beat.kind==Do.WALK_IN:
		var dx: int = 0 if age>=16 else (beat.from/160)*int(WALK[15-age])
		FMStoryActor.draw(r,beat.who[0],beat.who[1],blink,-1,beat.who[2]+dx)
	elif beat.kind==Do.MELT_IN:
		var n := clampi(age,0,16)
		if n==16:
			FMStoryActor.draw(r,beat.who[0],beat.who[1],blink,-1,beat.who[2])
		elif n>0:
			_melt(r,[],beat.who,n,blink)
	st._dialogue_frame()
	var face := beat.pose if beat.kind==Do.UNFOLD else view.inset
	if face>=0:
		var step := 0
		if beat.kind==Do.UNFOLD:
			step = maxi(0,20-age) if age>0 else 20
		elif beat.kind==Do.FOLD:
			step = age
		if step==0:
			st._draw_inset(face)
		elif step<20:
			r.speaker_fold(0xf35000+face*0x980,step)
			st._dialogue_frame()
	if beat.kind==Do.TURN:
		r.turn_menu(lines,age)
	elif beat.kind==Do.DISSOLVE and age<13:
		for i in lines.size():
			r.fading_line(lines[i],16,174+12*i,age)
	if beat.kind in [Do.MENU_IN,Do.MENU_OUT]:
		var dx: int = -WALK[15-mini(age,15)] if beat.kind==Do.MENU_IN else (0 if age<1 else -int(WALK[mini(age-1,15)]))
		st.menu_time += 2
		st.shop.draw(r,st.selected,int(st.menu_time)%128,int(st.menu_time/16),dx)


## True while the only change is the text itself, which a press may cut short.
func plain() -> bool:
	return not after.is_valid() and beats.size()==1 and beats[0].kind in [Do.DISSOLVE,Do.TURN]
