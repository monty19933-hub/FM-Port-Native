extends RefCounted

# Relative to the start of the two-card view, in NTSC fields.
# Side zero is always the attacker. Match the card stream even for a
# headless duel; never read random values from Godot's global generator.
const POWER := preload("res://controls/star_power.gd")
const LIGHT := 0
const GUARD := 1
const HEAVY := 2
const DIRECT := 3
const BREAK := 4
const RETURN_LIGHT := 5
const RETURN_BREAK := 6
const STARTS := [0,33,66,106,139,172,205,238]
const HEADER := 239*4
static var motion := PackedByteArray()

class Cursor:
	var seed: int

	func roll() -> int:
		seed = (seed*1103515245+12345)&0xffffffff
		return (seed>>16)&32767

	func delta() -> int:
		var first := roll()
		return (first-roll())%4096

	func direction() -> Array:
		return turned(Vector3i(delta(),delta(),delta()))

	static func turned(angles: Vector3i) -> Array:
		# The effect uses XYZ rotation, not MODEL.MRG's joint order.
		var sx := roundi(sin(angles.x*TAU/4096)*4096)
		var sy := roundi(sin(angles.y*TAU/4096)*4096)
		var sz := roundi(sin(angles.z*TAU/4096)*4096)
		var cx := roundi(cos(angles.x*TAU/4096)*4096)
		var cy := roundi(cos(angles.y*TAU/4096)*4096)
		var cz := roundi(cos(angles.z*TAU/4096)*4096)
		var c := -cz*sy>>12
		var s := -sz*sy>>12
		return [Vector3i(cz*cy>>12,(sz*cx>>12)-(c*sx>>12),(sz*sx>>12)+(c*cx>>12)),
			Vector3i(-sz*cy>>12,(cz*cx>>12)+(s*sx>>12),(cz*sx>>12)-(s*cx>>12))]

	func burn() -> Array:
		var tiles := []
		for i in 35:
			var uv := roll()%4
			var size := 14+roll()%7
			var first := roll()
			var jitter := (first-roll())%12
			tiles.append([uv,size,jitter,0])
		var window := [4,4,4,4,4]
		var row := [6,6,6,6,6]
		for age in range(1,29):
			for x in 5:
				if row[x]<0:
					continue
				if roll()%int(window[x])==0:
					tiles[x*7+row[x]][3] = age
					row[x] -= 1
					window[x] = 4
				else:
					window[x] -= 1
		return tiles

	func hit(at: int, side: int, kind: int, damage: int, destroy: bool) -> Dictionary:
		var large := kind in [GUARD,HEAVY,BREAK]
		var velocities: Array[Vector3i] = []
		var axes := []
		var choices := PackedByteArray()
		for i in (64 if large else 32):
			velocities.append(Vector3i(delta()/256,delta()/256,delta()/256))
		for i in 64:
			if kind==HEAVY and damage>=2000:
				axes.append(direction())
			else:
				for j in 6:
					roll()
		var shake := []
		for i in (46 if damage and destroy else 32):
			if i<32:
				for j in velocities.size():
					var u := roll()&1
					choices.append(u+2*(roll()&1))
			if destroy and (damage or i<31):
				var x := roll()%4-2
				shake.append(Vector2i(x,roll()%4-2))
		return {"at":at,"side":side,"kind":kind,"damage":damage,"shake":shake,
			"velocities":velocities,"axes":axes,"choices":choices,
			"burn":at+(60 if damage else 45),
			"tiles":burn() if destroy else []}

static func plan(clip: Dictionary) -> void:
	var cursor := Cursor.new()
	cursor.seed = clip.get("seed",0)
	var direct: bool = clip.cards[1].is_empty()
	var damage := int(clip.get("damage",0))
	var hits := []
	var at := 30
	if clip.has("star"):
		clip.power = POWER.plan(cursor,clip.star,int(clip.get("star_defends",false)))
		at += POWER.length(clip.power)
	if direct or damage:
		var side := int(not clip.get("returned",false))
		if not side:
			hits.append(cursor.hit(at,1,GUARD,0,false))
			at += 45
		var kind := HEAVY if damage>=1000 else (DIRECT if direct else LIGHT)
		hits.append(cursor.hit(at,side,kind,damage,clip.lost[side]))
		hits[-1].red = direct and kind==HEAVY
		if _halts(hits[-1]):
			hits[-1].burn += 7
		clip.length = at+(63 if direct else 133 if clip.lost[side] else 73)+int(_halts(hits[-1]))*7-int(not side and clip.lost[side])
	elif clip.lost[1]:
		hits.append(cursor.hit(at,1,BREAK,0,true))
		if clip.lost[0]:
			at += 104
			hits.append(cursor.hit(at,0,BREAK,0,true))
		clip.length = at+118-int(clip.lost[0])
	else:
		hits.append(cursor.hit(at,1,GUARD,0,false))
		# Equal ATK vs DEF skips the damage pause: fade begins on
		# field 74, field return on 89, instead of 88 and 103.
		clip.length = at+59
	clip.hits = hits
	clip.hud_start = clip.length-7
	clip.cut = clip.length-(15 if clip.lost[0] and clip.lost[1] else 0)
	if clip.has("hud"):
		clip.length = clip.cut+21
	# SPU channels 20–23 start the hit one field before the first
	# flash; the lower pitch impact is the destruction, not the blow.
	clip.cues = [[POWER.STARTS,"reveal"]] if clip.has("power") else []
	for hit in hits:
		clip.cues.append([hit.at-1,"attack" if hit.side else "counter"])
		if not hit.tiles.is_empty():
			clip.cues.append([hit.burn-1,"impact"])


## Palette, page and first corner of a burning tile's picture.
const ORANGE := [0xb98240,0xb99000,128,64]
const PURPLE := [0xb98600,0xba1000,0,128]


## A trap answers the attack instead: no blow, only the attacker or a fake
## trap goes up in purple flames.
static func plan_trap(clip: Dictionary) -> void:
	var cursor := Cursor.new()
	cursor.seed = clip.get("seed",0)
	clip.hits = [{"at":1000,"side":int(clip.lost[1]),"kind":BREAK,"damage":0,"shake":[],"velocities":[],"axes":[],
		"choices":PackedByteArray(),"burn":29,"tiles":cursor.burn(),"flame":PURPLE}]
	clip.hud_start = 93
	clip.cut = 100
	clip.length = 121
	clip.cues = [[27,"impact"]]


# With 64 long rays and a second card behind them the console falls behind.
# They come with 2,000 points of damage.
static func _halts(hit: Dictionary) -> bool:
	return not hit.axes.is_empty() and not hit.get("red",false)


## Fields in which a heavy blow stood still so far. Nothing else moves then.
static func held(clip: Dictionary, frame: int) -> int:
	var sum := 0
	for hit in clip.get("hits",[]):
		if _halts(hit):
			var age: int = frame-hit.at
			sum += clampi((age-9)/2,0,7)
	return sum


static func _load_motion() -> bool:
	if not motion.is_empty():
		return motion.size()>HEADER
	var raw := FileAccess.get_file_as_bytes("res://controls/card_impact.fmfx")
	if raw.size()<8 or raw.slice(0,4).get_string_from_ascii()!="FMI2":
		return false
	motion = raw.slice(8).decompress(raw.decode_u32(4),FileAccess.COMPRESSION_DEFLATE)
	return motion.size()>HEADER

static func _quad(r, t: Array) -> void:
	# The GPU rejects oversized primitives before clipping. The
	# long rays of a heavy strike can cross either limit.
	for a in [1,6]:
		var low := mini(t[a+1],mini(t[a+6],t[a+11]))
		var high := maxi(t[a+1],maxi(t[a+6],t[a+11]))
		var left := mini(t[a],mini(t[a+5],t[a+10]))
		var right := maxi(t[a],maxi(t[a+5],t[a+10]))
		if high-low<512 and right-left<1024:
			r._triangle(t,a,a+5,a+10,-1,128,-1,-7 if r.additive else -1)


static func _rect(r, palette: int, x: int, y: int, w: int, h: int, u: int, v: int, du: int, dv: int, tint: int) -> void:
	_quad(r,[palette,x,y,u,v,tint,x+w,y,u+du,v,tint,x,y+h,u,v+dv,tint,x+w,y+h,u+du,v+dv,tint])


static func _number(r, hit: Dictionary, age: int) -> void:
	if age<0 or age>=47 or not hit.damage:
		return
	var main := mini(255,31+age*15) if age<=15 else 255-8*(age-15)
	var edge := mini(64,8+age*15) if age<=15 else maxi(0,64-8*(age-15))
	var tint := main|((main if hit.side else edge)<<8)|(edge<<16)
	var label := "-"+str(hit.damage)
	for i in label.length():
		var id := 1 if i==0 else label.unicode_at(i)-48
		var x: int = 80+160*hit.side-16*label.length()+32*i
		_rect(r,0xb982e0,x,104,32,32,224 if i==0 else (240 if id in [0,2,4,5,7,9] else 224),[0,32,32,224,224,16,48,48,240,240][id] if i else 16,15,15,tint)


static func _rays(r, axes: Array, age: int, center: int, tint: int) -> void:
	for i in range(axes.size()-1,-1,-1):
		var axis: Array = axes[i]
		var a: Vector3i = axis[0]
		var b: Vector3i = axis[1]*mini(age,12)
		b = Vector3i(b.x>>1,b.y>>1,b.z>>1)*32
		var corners := [-a-b,a-b,-3*a,3*a]
		for scale in [2,1]:
			var q := [0xb98200]
			var ink := (tint>>2)&0x3f3f3f if scale==2 else (tint>>1)&0x7f7f7f
			for k in 4:
				var v: Vector3i = corners[k]*scale
				var z := 300+(v.z>>12)
				if z<=150:
					break
				var factor := FMMonsterArena._perspective(z)
				var x := center+(((v.x>>12)*factor)>>16)
				var y := 120+(((v.y>>12)*factor)>>16)
				if x< -1024 or y< -1024 or x>1023 or y>1023:
					break
				q.append_array([x,y,128+31*(k&1),63*(k>>1),ink if k>=2 else 0])
			if q.size()==21:
				_quad(r,q)


static func _sparks(r, hit: Dictionary, age: int, center: int, tint: int) -> void:
	var speeds: Array = hit.velocities
	for i in range(speeds.size()-1,-1,-1):
		var at: Vector3i = speeds[i]*age
		var depth := 300+at.z
		if depth<=150:
			continue
		var factor := FMMonsterArena._perspective(depth)
		var horizontal := (at.y-at.x)*2896
		var vertical := (-at.y-at.x)*2896
		var x := center+(((horizontal>>12)*factor)>>16)
		var y := 120+(((vertical>>12)*factor)>>16)
		if x< -16 or x>335 or y< -16 or y>255:
			continue
		var l := center+((((horizontal-23168)>>12)*factor)>>16)
		var h := center+((((horizontal+23168)>>12)*factor)>>16)
		var top := 120+((((vertical-23168)>>12)*factor)>>16)
		var bottom := 120+((((vertical+23168)>>12)*factor)>>16)
		var variant: int = hit.choices[age*speeds.size()+i]
		var u := 160+32*(variant&1)
		var v := 32*(variant>>1)
		_quad(r,[0xb98220,x,bottom,u,v,tint,l,y,u+31,v,tint,h,y,u,v+31,tint,x,top,u+31,v+31,tint])


static func _swapped(color: int) -> int:
	return (color&0xff)<<16|(color&0xff00)|color>>16


static func _burst(r, hit: Dictionary, age: int, local: int) -> void:
	var track: int = hit.kind
	if not hit.side:
		if track==LIGHT: track = RETURN_LIGHT
		if track==BREAK: track = RETURN_BREAK
	var step := age
	if track==HEAVY and not _halts(hit) and age>=10:
		# The track was taken with its pauses.
		step = 11+2*(age-10) if age<17 else age+7
	var key: int = STARTS[track]+step+1
	if age< -1 or key>=STARTS[track+1] or not _load_motion():
		return
	var center := 80+160*int(hit.side)
	var tint := 257*maxi(0,208-8*local)+((255-8*local)<<16)
	# A heavy blow without a monster in its way glows red instead of blue.
	var red: bool = hit.get("red",false)
	if red:
		tint = _swapped(tint)
	if local>=0 and not hit.axes.is_empty():
		_rays(r,hit.axes,local,center,tint)
	var pos := HEADER+motion.decode_u32(key*4)
	var end := HEADER+motion.decode_u32(key*4+4)
	if track==HEAVY and hit.axes.is_empty() and end-pos>128*37:
		# The inner ring belongs to the long rays, too.
		pos += 64*37
	while pos<end:
		var bank := motion[pos]
		var t := [0xb98000 if bank==0 else 0xb98200+32*(bank-1)]
		pos += 1
		for i in 4:
			t.append_array([motion.decode_s16(pos)-160*(1-hit.side),motion.decode_s16(pos+2),
				motion[pos+4],motion[pos+5],motion[pos+(8 if red else 6)]|(motion[pos+7]<<8)|(motion[pos+(6 if red else 8)]<<16)])
			pos += 9
		# Only the strongest blow has this ray at the top right.
		if track==HEAVY and not _halts(hit) and t[1]==center+138 and t[2]==-16:
			for i in 2:
				t[1+5*i] = center-136-3*i
				t[2+5*i] = 258-3*i
		r.surface_8bit = bank==0
		_quad(r,t)
		if bank==0 and (pos==end or motion[pos]!=0):
			r.surface_8bit = false
			_sparks(r,hit,local,center,tint)
	r.surface_8bit = false

static func _tiles(r, _print, src: PackedInt32Array, x: int, tiles: Array, frame: int, flame := ORANGE) -> void:
	# Each of the five columns ignites from bottom to top. The top and
	# bottom edges of a tile darken at different rates.
	for step in 70:
		var i := 34-step%35
		var tile: Array = tiles[i]
		if (step<35)!=(frame<tile[3]):
			continue
		var age: int = frame-tile[3]
		if age>=16:
			continue
		var u := 28*(i/7)
		var v := 28*(i%7)
		var top := maxi(0,128-maxi(0,age)*15)
		var bottom := maxi(0,128-maxi(0,age)*31)
		# Unlit tiles precede the fire pass, lit tiles are interleaved
		# with their own flame. The PSX dithers the sampled card on both.
		# The second triangle starts at the bottom-left. Rounding
		# the gradient once leaves a subpixel remainder at its far edge.
		var slope := (bottom-top)*4096/28
		if r.hd:
			r.hd.tile(_print,Rect2(u,v,28,28),Rect2(x+u,22+v,28,28),top/128.0,bottom/128.0,age>=0)
		for j in 28:
			var upper := (top*4096+2048+slope*j)>>12
			var lower := (bottom*4096+2048+slope*(j-28))>>12
			var dst := (22+v+j)*320+x+u
			var from := (24+v+j)*320+2+u
			for k in 28:
				var light := upper if k+j<28 else lower
				var c := src[from+k]
				var d := int(FMRetailTitleScreen.DITHER_MATRIX[((22+v+j)&3)*4+((x+u+k)&3)])
				var pixel := clampi((((c&31)*light>>4)+d)>>3,0,31)
				pixel |= clampi(((((c>>5)&31)*light>>4)+d)>>3,0,31)<<5
				pixel |= clampi(((((c>>10)&31)*light>>4)+d)>>3,0,31)<<10
				r.pixels[dst+k] = r._plus(r.pixels[dst+k],pixel) if age>=0 else pixel
		if age>=0:
			var radius: int = tile[1]
			var px: int = x+u+tile[2]-radius
			var py: int = 22+v+tile[2]-3*radius
			r.surface_base = flame[1]
			_rect(r,flame[0],px,py,28+2*radius,28+4*radius,flame[2]+32*((tile[0]+age)%4),flame[3],31,63,(128-age*8)*65793)
			r.surface_base = ORANGE[1]


static var cameras := []
const SLIDE := [76,64,52,40,29,19,11,5,0]
const PANEL := [66,66,66,66,60,54,47,41,35,30,25,20,15,12,8,6,3,2,0,0,0]


static func _load_return() -> void:
	if not cameras.is_empty():
		return
	var b := FileAccess.get_file_as_bytes("res://controls/card_return.fmfx")
	var views: Array = JSON.parse_string(b.slice(4).decompress(b.decode_u32(0),FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	for view in views:
		for frame in view:
			for layer in frame:
				for face in layer:
					for i in face.size():
						face[i] = int(face[i])
	cameras = views


static func _dim(r, intensity: int) -> void:
	var p: PackedInt32Array = r.pixels
	var amount := intensity>>3
	if r.hd:
		r.hd.fill(FMHdList.SCREEN,FMDuelRaster.rgb(amount*1057),FMHdList.Blend.SUBTRACT)
	var green := amount<<5
	var blue := amount<<10
	for i in p.size():
		var rgb := p[i]
		p[i] = maxi(0,(rgb&31)-amount) | maxi(0,(rgb&992)-green) | maxi(0,(rgb&31744)-blue)


static func _pan_back(r, clip: Dictionary, t: int) -> void:
	if r.pan_back(clip,t):
		return
	_load_return()
	r.clear()
	for f in cameras[clip.actor][t][0]:
		r._row_face(f,1,6,11)
		if f.size()>16:
			r._row_face(f,6,11,16)
	for side in 2:
		var card: Dictionary = clip.cards[side]
		if card.is_empty() or clip.lost[side]:
			continue
		var guard: bool = side==1 and clip.get("defending",false)
		# The two views have different card/shadow paths even when the
		# surviving monster is on the left in both.
		var camera := 2 if guard else (3 if side==0 and clip.actor==0 else 1-int(side))
		var track: Array = cameras[camera][t]
		var shadow: Array = track[1][-1 if guard else 0]
		r.surface = r.wa
		r.surface_base = r.STONE
		r.subtract_texture = true
		var s := shadow.duplicate()
		s[0] = 0xb83020
		_quad(r,s)
		r.subtract_texture = false
		r.surface_base = -1
		r.surface = PackedByteArray()
		var face: Array = track[2][0]
		if guard and track[2][1][1]>face[1]:
			face = track[2][1]
		# The moving marker uses the blank 8-bit frame at v=192;
		# the actual thumbnail only appears once the field settles.
		var projected := face.duplicate()
		projected[0] = r.GOLD
		r._triangle(projected,1,6,11,r.SMALL)
		r._triangle(projected,6,11,16,r.SMALL)
	# With both monsters gone the field selector is already visible
	# behind the last fade. The ordinary return still shows the card.
	if t==20 and clip.lost[0] and clip.lost[1]:
		r._zone_cursor(0,15,true)
	_dim(r,255-12*(t+1))
	if PANEL[t]<66:
		r._strip({},PANEL[t])


# Both of its values climb.
static func _stronger(card: Dictionary, by: int) -> Dictionary:
	if not by:
		return card
	var strong := card.duplicate()
	for value in ["attack","defense"]:
		strong[value] = int(card[value])+by
	return strong


static func _panel(r, clip: Dictionary, frame: int) -> void:
	if frame>=clip.hud_start and clip.has("hud"):
		var k := mini(8,frame-int(clip.hud_start))
		r._hud(clip.hud,clip.actor,0,SLIDE[mini(8,k+1)],SLIDE[k])


static func render(r, clip: Dictionary, frame: int) -> Image:
	if not clip.has("hits"):
		plan(clip)
	if frame>=clip.cut and clip.has("hud"):
		_pan_back(r,clip,mini(20,frame-int(clip.cut)))
		_panel(r,clip,frame)
		return r.image()
	if frame<22:
		r._camera(11 if clip.get("actor",1)==1 else 0)
		if frame:
			_dim(r,12*frame)
	else:
		r.clear()
	var hit: Dictionary = clip.hits[-1] if frame>=clip.hits[-1].at-1 else clip.hits[0]
	var age: int = frame-hit.at
	# The seven extra GPU fields are holds of the *preceding*
	# display, not repeats of the incoming (partially drawn) bank.
	# The first held pair is age 9/10, the last is 21/22.
	if _halts(hit) and age>=10 and age<=22 and age%2==0:
		age -= 1
	var local := age
	if _halts(hit) and age>=10:
		local = 10+(age-10)/2 if age<24 else age-7
	var faces := []
	var prints := []
	var buffer: PackedInt32Array = r.pixels
	var light := mini(128,8*(int(clip.cut)-frame))
	for side in 2:
		var card: Dictionary = clip.cards[side]
		# CLUT modulation precedes the subtractive labels. Workshop
		# textures stay on the main thread, using the prebuilt face.
		var level := 128 if card.has("_workshop_art") else light
		if clip.has("power") and clip.power.side==side and not card.is_empty():
			card = _stronger(card,POWER.gained(clip.power,frame))
		faces.append(r._capture_face(card,false,level,side==1 and clip.get("defending",false),true) if not card.is_empty() else PackedInt32Array())
		prints.append(r._captured if not card.is_empty() else null)
	r.surface = r.wa
	r.surface_base = 0xb99000
	r.colored = true
	r.additive = true
	# Draw the intact face before fire that can extend across the gap.
	for side in ([1,0] if clip.lost[0] and not clip.lost[1] else [0,1]):
		var src: PackedInt32Array = faces[side]
		if src.is_empty():
			continue
		var x: int = 10+160*side
		var fade := light if clip.cards[side].has("_workshop_art") else 128
		var pos := Vector2i(x,22)
		var burning := false
		for stage in clip.hits:
			if stage.side==side and not stage.tiles.is_empty() and frame>=stage.burn:
				_tiles(r,prints[side],src,x,stage.tiles,frame-stage.burn,stage.get("flame",ORANGE))
				burning = true
				break
		if burning:
			continue
		if hit.side==side and local>=0 and local<hit.shake.size():
			pos += hit.shake[local]
		if r.hd:
			var level := mini(128,fade)/128.0
			r.hd.stamp(prints[side],Rect2(pos,Vector2(140,196)),Color(level,level,level))
		for j in 196:
			var dst := (pos.y+j)*320+pos.x
			var row := (24+j)*320+2
			for k in 140:
				if src[row+k]:
					buffer[dst+k] = src[row+k] if fade>=128 else r._shade(src[row+k],fade*65793)
	if clip.has("power"):
		POWER.draw(r,clip.power,frame,Cursor.turned)
		r.surface = r.wa
		r.surface_base = 0xb99000
		r.colored = true
		r.additive = true
	_burst(r,hit,age,local)
	_number(r,hit,local)
	r.colored = false
	r.additive = false
	r.surface_base = -1
	r.surface = PackedByteArray()
	if local>=0 and local<17:
		var p: PackedInt32Array = r.pixels
		var amount := (255-15*local)>>3
		if r.hd:
			r.hd.fill(FMHdList.SCREEN,FMDuelRaster.rgb(amount*1057),FMHdList.Blend.ADD)
		var green := amount<<5
		var blue := amount<<10
		for i in p.size():
			var rgb := p[i]
			p[i] = mini(31,(rgb&31)+amount) | mini(992,(rgb&992)+green) | mini(31744,(rgb&31744)+blue)
	_panel(r,clip,frame)
	return r.image()
