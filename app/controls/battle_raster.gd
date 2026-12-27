class_name FMBattleRaster
extends FMDuelRaster

# Transient projection cache. No card images or animation frames on disk.
static var _cameras := {}
var faces := {}
var _prints := {}


func _camera(index: int) -> void:
	var key := terrain*16+index
	var saved := _saved(_cameras,key)
	if saved.is_empty() or lost(saved):
		clear()
		for t in FMDuelCameras.VIEWS[index]:
			_triangle(t,1,6,11)
			if t.size()>16:
				_triangle(t,6,11,16)
		saved = keep()
		_save(_cameras,key,saved)
	bring(saved)


## Moves the light of a spell while it is drawn onto a single card.
var shift := Vector2i.ZERO
## Card, x and y of the name on a large card that stands still.
var standing_name := []


func _capture_face(card: Dictionary, small: bool, light := 128, defense_focus := false, current := false, fighting := true) -> PackedInt32Array:
	var key := str(card.id)+str(small)+":"+str(light)
	if current:
		key += ":%d:%d:%d"%[int(card.attack),int(card.defense),int(defense_focus)]
	if not fighting:
		key += ":both"
	if not faces.has(key) or (hd and not _prints.has(key)):
		var old := pixels
		var record := hd
		if hd:
			hd = FMHdList.new()
		pixels = PackedInt32Array()
		pixels.resize(WIDTH*HEIGHT)
		if small:
			_small(card,0,0)
		else:
			card_light = light
			_full(card,fighting,defense_focus,current)
			card_light = 128
		faces[key] = pixels
		if hd:
			_prints[key] = FMHdList.capture(hd,Rect2(0,0,52,60) if small else Rect2(2,24,140,196))
		hd = record
		pixels = old
	_captured = _prints.get(key)
	return faces[key]


## Another one for a worker thread, sharing the textures already read.
func twin() -> FMBattleRaster:
	var copy: FMBattleRaster = get_script().new()
	copy.wa = wa
	copy.terrain = terrain
	copy.faces = faces.duplicate()
	copy.pixels.resize(WIDTH*HEIGHT)
	return copy


# The table behind a scene, without the monster in the space `skip`.
func _scene(state: Dictionary, skip := -1) -> void:
	_board(false)
	for side in 2:
		for item in state.players[side].field:
			if side==0 and int(item.slot)==skip:
				continue
			_field_card(item.card,item.slot,side,item.get("face_down",false),item.get("defending",false))


## The way back from a battle. False leaves it to the usual camera.
func pan_back(_clip: Dictionary, _t: int) -> bool:
	return false


func magic(old: Dictionary, card: Dictionary, frame: int) -> Image:
	terrain = clampi(int(old.get("terrain",0)),0,6)
	_scene(old)
	_hud(old.players,int(old.get("active_player",0)),0)
	var src := _capture_face(card,false)
	var scale := clampi(mini(frame+1,88-frame),1,14)
	var w := 10*scale
	var h := 14*scale
	if hd:
		hd.stamp(_captured,Rect2(160-w/2,120-h/2,w,h))
	for j in h:
		var start := (120-h/2+j)*320+160-w/2
		for i in w:
			var c := src[(24+196*j/h)*320+2+140*i/w]
			if c:
				pixels[start+i] = c
	return image()


func summon(old: Dictionary, card: Dictionary, slot: int, frame: int, back: bool) -> Image:
	terrain = clampi(int(old.get("terrain",0)),0,6)
	if frame<54:
		_board(false)
	else:
		_camera(mini(10,(frame-54)/2))
	for side in 2:
		for item in old.players[side].field:
			if side==0 and int(item.slot)==slot:
				continue
			if frame<54:
				_field_card(item.card,item.slot,side,item.get("face_down",false),item.get("defending",false))
			elif side==0 and frame>68:
				_small(item.card,8+63*int(item.slot),54,128,item.get("face_down",false))
	_hud(old.players,0,0)
	var edge: Array = FMDuelMotion.SUMMON[mini(73,frame)]
	var shadow: Array = FMDuelMotion.SHADOW[mini(73,frame)]
	var span := 36+maxi(0,frame-54)*27/16
	if not shadow.is_empty():
		var height: int = shadow[6]-shadow[2]
		if hd:
			hd.card_shadow(self,shadow,slot*span)
		for j in maxi(0,height):
			var y: int = shadow[2]+j
			if y<0 or y>=240:
				continue
			var left: int = shadow[1]+(shadow[5]-shadow[1])*j/height+slot*span
			var right: int = shadow[3]+(shadow[7]-shadow[3])*j/height+slot*span
			for x in range(maxi(left,0),mini(320,right)):
				var u := 128+47*(x-left)/(right-left)
				var texel := (wa[STONE+128*(55*j/height)+(u>>1)]>>((u&1)*4))&15
				var color := wa.decode_u16(0xb83020+texel*2)
				var shade := mini(31,((color&31)*int(shadow[0]))>>7)
				pixels[y*320+x] = _subtract(pixels[y*320+x],shade*1057)
	if edge.size()==2:
		_small(card,edge[0],edge[1],128,back)
	elif edge.size()==8 and frame<70:
		var src := _capture_face(card,true)
		var height: int = edge[5]-edge[1]
		if hd:
			var over := slot*span
			hd.warp(_captured,Rect2(0,0,1,1),[Vector2(edge[0]+over,edge[1]),Vector2(edge[2]+over,edge[1]),Vector2(edge[4]+over,edge[5]),Vector2(edge[6]+over,edge[5])],Color(0.75,0.75,0.75))
		for j in maxi(0,height):
			var y: int = edge[1]+j
			if y<0 or y>=240:
				continue
			var left: int = edge[0]+(edge[4]-edge[0])*j/height+slot*span
			var right: int = edge[2]+(edge[6]-edge[2])*j/height+slot*span
			for x in range(maxi(left,0),mini(320,right)):
				var c := src[(60*j/height)*320+(x-left)*52/(right-left)]
				if c:
					pixels[y*320+x] = _shade(c,0x606060)
	elif frame>=70:
		_small(card,8+63*slot,54,128,back)
	return image()


static func _shade(c: int, rgb: int) -> int:
	return mini(31,((c&31)*(rgb&255))>>7) | (mini(31,(((c>>5)&31)*((rgb>>8)&255))>>7)<<5) | (mini(31,(((c>>10)&31)*(rgb>>16))>>7)<<10)


static func _plus(a: int,b: int) -> int:
	return mini(31,(a&31)+(b&31)) | mini(992,(a&992)+(b&992)) | mini(31744,(a&31744)+(b&31744))





## Cards that are combined. The first one waits in the middle and the others
## come to it one after another. Intermediate definitions come from fmcore.
func merge(state: Dictionary, order: Array[int], steps: Array[Dictionary], tick: int, _duration: int) -> Image:
	terrain = clampi(int(state.get("terrain",0)),0,6)
	_scene(state,-order[0]-1)
	FMMergeShow.render(self,state.players,order,steps,tick)
	return image()


## The same from everything it needs in one place, for the drawing threads.
func merging(clip: Dictionary, frame: int) -> Image:
	return merge(clip.state,clip.order,clip.steps,frame,clip.length)


# Where a card to combine comes from: a place in the hand, or a monster.
# Marked cards stand a little higher.
func _material(place: int, marks: bool) -> Vector2i:
	return Vector2i(14+60*place,142 if marks else 146) if place>=0 else Vector2i(8+63*(-place-1),55)


# ---- Cards at an angle.

## A small card turns until only its edge shows.
const NARROW := [[0,0,51,-1,0,59,51,60],[1,0,50,-2,1,59,50,61],[4,1,48,-2,4,58,48,61],[8,1,45,-3,8,58,45,62],
	[11,1,41,-3,11,58,41,62],[16,2,35,-3,16,57,35,62],[20,2,31,-3,20,57,31,62]]

# The inner parts of a face in the seven steps after the edge: picture,
# defence and attack from the last figure on, the attribute, and the word
# on a card that is no monster.
const NARROW_FACES := [
	[[21,4,28,7,21,38,28,37],[27,47,28,46,27,55,28,54],[27,39,28,39,27,47,28,46],[26,47,27,47,26,55,27,55],[26,39,27,39,26,47,27,47],[24,48,26,47,24,56,26,55],[24,40,26,39,24,48,26,47],[22,48,24,48,22,57,24,56],[22,40,24,40,22,48,24,48],[20,40,22,40,20,57,22,57],[21,40,28,39,21,57,28,54]],
	[[17,4,32,7,17,38,32,37],[29,47,32,46,29,55,32,54],[29,39,32,39,29,47,32,46],[26,47,29,47,26,55,29,55],[26,39,29,39,26,47,29,47],[23,48,26,47,23,56,26,55],[23,40,26,39,23,48,26,47],[20,48,23,48,20,57,23,56],[20,40,23,40,20,48,23,48],[16,40,20,40,16,57,20,57],[18,40,31,39,18,57,31,54]],
	[[13,4,36,7,13,38,36,37],[31,47,36,47,31,55,36,54],[31,39,36,39,31,47,36,47],[27,47,31,47,27,55,31,55],[27,39,31,39,27,47,31,47],[22,48,27,47,22,56,27,55],[22,40,27,39,22,48,27,47],[18,48,22,48,18,56,22,56],[18,40,22,40,18,48,22,48],[13,40,17,40,13,57,17,56],[16,40,33,39,16,57,33,54]],
	[[10,4,39,7,10,38,39,37],[33,47,39,47,33,55,39,54],[33,39,39,39,33,47,39,47],[27,47,33,47,27,55,33,55],[27,39,33,39,27,47,33,47],[22,48,27,47,22,56,27,55],[22,40,27,39,22,48,27,47],[16,48,22,48,16,56,22,56],[16,40,22,40,16,48,22,48],[10,40,15,40,10,57,15,56],[13,40,36,39,13,57,36,55]],
	[[8,5,41,6,8,38,41,37],[34,47,41,47,34,55,41,55],[34,39,41,39,34,47,41,47],[28,47,34,47,28,55,34,55],[28,39,34,39,28,47,34,47],[21,48,28,47,21,56,28,55],[21,40,28,39,21,48,28,47],[15,48,21,48,15,56,21,56],[15,40,21,40,15,48,21,48],[7,40,14,40,7,57,14,56],[11,40,38,39,11,56,38,55]],
	[[6,5,43,6,6,38,43,37],[36,47,43,47,36,55,43,55],[36,39,43,39,36,47,43,47],[28,47,36,47,28,55,36,55],[28,39,36,39,28,47,36,47],[21,48,28,47,21,56,28,55],[21,40,28,39,21,48,28,47],[13,48,21,48,13,56,21,56],[13,40,21,40,13,48,21,48],[5,40,12,40,5,56,12,56],[10,40,39,39,10,56,39,55]],
	[[5,5,44,6,5,38,44,37],[36,47,44,47,36,55,44,55],[36,39,44,39,36,47,44,47],[29,48,36,47,29,56,36,55],[29,40,36,39,29,48,36,47],[21,48,29,48,21,56,29,56],[21,40,29,40,21,48,29,48],[13,48,21,48,13,56,21,56],[13,40,21,40,13,48,21,48],[4,40,12,40,4,56,12,56],[9,40,40,39,9,56,40,55]],
]

static func _moved(c: Array, dx: int, dy: int) -> Array:
	var list := []
	for i in 8:
		list.append(int(c[i])+(dy if i&1 else dx))
	return list


# A piece of the small card texture as a flat quad. Its last row and column
# of texels fall outside, as in the original, unless the card is not turned.
func _card_part(c: Array, u: int, v: int, w: int, h: int, shade: int, page := SMALL, clut := GOLD, stride := 128, inside := 1) -> void:
	var t := [clut,c[0],c[1],u,v,shade,c[2],c[3],u+w-inside,v,shade,
		c[4],c[5],u,v+h-inside,shade,c[6],c[7],u+w-inside,v+h-inside,shade]
	_triangle(t,1,6,11,page,stride)
	_triangle(t,6,11,16,page,stride)


# Where a part of a small card lies while the card turns about its upright
# axis (in perspective) or lies on the table at an angle.
static func _project(c: Array, lying: bool, x: int, y: int, w: int, h: int) -> Array:
	var list := []
	var near := float(c[5]-c[1])
	var far := float(c[7]-c[3])
	for corner in 4:
		var s := (x+(w if corner&1 else 0))/52.0
		var t := (y+(h if corner>1 else 0))/60.0
		if lying:
			list.append(roundi(c[0]+(c[2]-c[0])*s+(c[4]-c[0])*t))
			list.append(roundi(c[1]+(c[3]-c[1])*s+(c[5]-c[1])*t))
		else:
			var f := s*near/(far*(1.0-s)+near*s)
			list.append(floori(lerpf(c[0],c[2],f)+0.9))
			list.append(floori(lerpf(c[1],c[3],f)+lerpf(near,far,f)*t+0.5))
	return list


# A card at an angle: the frame, the picture and each figure are quads of
# their own.
func _angled(c: Array, card: Dictionary, shade: int, back: bool, lying := false, digits := []) -> void:
	back = back or card.get("turned",false)
	if back or card.get("hidden",false):
		_card_part(c,56 if back else 0,128 if back else 192,52,60,shade)
		var number := int(card.get("deck_number",0))
		if number>0:
			for i in 2:
				_card_part(digits[i] if digits.size() else _project(c,lying,15+12*i,15,12,16),
					12*(number/10 if i==0 else number%10),112,12,16,shade)
		return
	var id := int(card.get("retail_id",0))
	if id>0 and id<=722 and type_index(card)>=20 and digits.size()==11:
		var kind := type_index(card)
		_card_part(c,0,128,52,60,shade,SMALL,GOLD+512*(1 if kind==23 else kind-19))
		_card_part(digits[0],0,0,40,32,shade,0x800*(id-1),0x800*(id-1)+0x500,40)
		_card_part(digits[10],[0,64,96,32][kind-20],96,32,16,shade)
		return
	if id<1 or id>722 or type_index(card)>=20:
		_whole(c,card,shade,lying)
		return
	var turned := 0 if int(c[2])-int(c[0])==52 and int(c[5])-int(c[1])==60 and c[1]==c[3] else 1
	_card_part(c,0,128,52,60,shade,SMALL,GOLD,128,turned)
	var page := 0x800*(id-1)
	if digits.size()==11:
		_card_part(digits[0],0,0,40,32,shade,page,page+0x500,40)
		for stat in 2:
			var value := int(card.defense if stat==0 else card.attack)
			for digit in 4:
				_card_part(digits[1+digit*2+stat],(value%10 if digit==0 or value>0 else 10)*8,88,8,8,shade)
				value /= 10
		_card_part(digits[9],120,112,8,16,shade)
		return
	_card_part(_project(c,lying,6,6,40,32),0,0,40,32,shade,page,page+0x500,40,turned)
	_card_part(_project(c,lying,5,40,8,16),120,112,8,16,shade,SMALL,GOLD,128,turned)
	for stat in 2:
		var value := int(card.attack if stat==0 else card.defense)
		for digit in 4:
			var n := value%10 if digit==0 or value>0 else 10
			_card_part(_project(c,lying,38-8*digit,40+8*stat,8,8),n*8,88,8,8,shade,SMALL,GOLD,128,turned)
			value /= 10


# Cards with a word instead of figures, and cards from Card Studio, are
# turned as one picture.
func _whole(c: Array, card: Dictionary, shade: int, lying: bool) -> void:
	var tmp := _small_capture(card,shade,false)
	if hd:
		hd.warp(_captured,Rect2(0,0,1,1),[Vector2(c[0],c[1]),Vector2(c[2],c[3]),Vector2(c[4],c[5]),Vector2(c[6],c[7])])
	if not lying:
		_stretch(tmp,Vector2i(0,0),Vector2i(52,60),c)
		return
	var at := Vector2(c[0],c[1])
	var inverse := Transform2D((Vector2(c[2],c[3])-at)/52.0,(Vector2(c[4],c[5])-at)/60.0,at).affine_inverse()
	for y in range(maxi(0,[c[1],c[3],c[5],c[7]].min()),mini(240,[c[1],c[3],c[5],c[7]].max())):
		for x in range(maxi(0,[c[0],c[2],c[4],c[6]].min()),mini(320,[c[0],c[2],c[4],c[6]].max())):
			var q := inverse*Vector2(x+0.5,y+0.5)
			if q.x>=0 and q.y>=0 and q.x<52 and q.y<60:
				var color := tmp[int(q.y)*320+int(q.x)]
				if color:
					pixels[y*320+x] = color


# Draws an upright picture whose left and right edges have moved apart in
# depth. Each screen column samples one column, in perspective.
func _stretch(src: PackedInt32Array, from: Vector2i, extent: Vector2i, c: Array) -> void:
	var width := int(c[2])-int(c[0])
	if width<=0:
		return
	var near := float(c[5]-c[1])
	var far := float(c[7]-c[3])
	for i in width:
		var x := int(c[0])+i
		if x<0 or x>=320:
			continue
		var f := float(i)/width
		var u := int(f*far/((1.0-f)*near+f*far)*extent.x)
		var top := lerpf(c[1],c[3],f)
		var bottom := lerpf(c[5],c[7],f)
		var column := from.y*320+from.x+u
		for y in range(maxi(0,ceili(top)),mini(240,ceili(bottom))):
			var color := src[column+320*int((y-top)*extent.y/(bottom-top))]
			if color:
				pixels[y*320+x] = _subtract(color,1057) if ((x+y)&1)==0 else color


# The large card swings open in front of the camera, 11.25 degrees each field.
const STEP := 128
const DOOR := [-7*STEP,-7*STEP,-6*STEP,-5*STEP,-4*STEP,-3*STEP,-2*STEP,-STEP]


## A large card turned around its middle, by an angle in 4096ths of a circle.
## At 0 it is a flat picture; a full circle is the same card drawn in space.
func _swing(card: Dictionary, center: int, angle: int, lower := 0, fighting := true) -> void:
	var src := _capture_face(card,false,128,false,true,fighting)
	if angle==0:
		if hd:
			hd.stamp(_captured,Rect2(center-70,22+lower,140,196))
		for y in 196:
			var row := (24+y)*320+2
			var dst := (22+lower+y)*320+center-70
			for x in 140:
				if src[row+x]:
					pixels[dst+x] = src[row+x]
		return
	var middle := Vector2i(center,120+lower)
	if hd:
		hd.warp(_captured,Rect2(0,0,1,1),[Vector2i(-70,-98),Vector2i(70,-98),Vector2i(-70,98),Vector2i(70,98)].map(func(at): return FMCardTurn._project(at,angle,middle,false)))
	var list := hd
	hd = null
	folded = FMCardTurn._piece.bind(self,angle,middle)
	_full(card,fighting,false,true)
	folded = Callable()
	hd = list


## The name of a large card alone, turned like the card, as far as it covers
## an area of the screen.
func _swing_name(card: Dictionary, center: int, angle: int, lower: int, area: Rect2i) -> void:
	var middle := Vector2i(center,120+lower)
	var width := 0
	while width<96 and FMCardTurn._project(Vector2i(width-58,-84),angle,middle).x<area.end.x:
		width += 1
	if width==0:
		return
	var under := pixels.duplicate()
	var list := hd
	if list:
		hd = FMHdList.new()
		_card_name(card,14,38,width)
		var print := FMHdList.capture(hd,Rect2(2,24,140,196),true)
		list.warp(print,Rect2(0,0,1,1),[Vector2i(-70,-98),Vector2i(70,-98),Vector2i(-70,98),Vector2i(70,98)].map(func(at): return FMCardTurn._project(at,angle,middle,false)))
	hd = null
	folded = FMCardTurn._piece.bind(self,angle,middle)
	_card_name(card,14,38)
	folded = Callable()
	hd = list
	for y in range(area.position.y,area.end.y):
		for i in range(y*WIDTH+area.position.x,y*WIDTH+area.end.x):
			under[i] = pixels[i]
	pixels = under


const IMPACT := preload("res://controls/card_impact.gd")


func clash(clip: Dictionary, frame: int) -> Image:
	return IMPACT.render(self,clip,frame)
