class_name FMMergeShow
extends RefCounted

## What cards do on their way to become one: a fusion, a monster that puts
## on equipment, a pair that does not match. Traced from the original at 60
## fields a second. All positions follow from the field number, so a scene
## can be drawn from any moment on.
##
## The clock of a scene starts while the camera is still on its way. The
## cards fly from tick 38 on and the second one sets out for the first at 54.
const START := 54
const FLIGHT := 37
const PLACE := Vector2i(64,82)
const STAR := Vector2i(134,42)
enum Kind { FUSION, EQUIPMENT, SWORD, MISMATCH }
## What happens to the last card.
enum Tail { NONE, STAR, RISE }
const TAILS := [0,17,20]
const FUSION := 154
## A pair that does not match ends when the thrown card is gone.
const MISMATCH := 10
const COUNT := 31
## The light of an equip card, all others are pink. Two of them show a sword.
const LIGHTS := {301:[192,192,255],302:[255,192,255],657:[255,255,208]}
const PINK := [255,128,255]
const BLUE := [192,160,255]
const SWORD := 301
## Where a rising card leaves the screen, for each space of a row.
const AWAY := [45,88,133,176,220]
## What is left of the way after each field, in 4096ths.
const LEFT := [4082,4060,4023,3967,3895,3808,3703,3584,3450,3309,3159,2986,2803,2611,2409,2195]
const SQUARE := [0,0,52,0,0,60,52,60]
## The parts of a small card while it turns its edge to the front: picture,
## defence and attack from the last figure on, the attribute, the word.
const CLOSING := [
	[[6,6,45,5,6,37,45,38],[37,48,45,48,37,56,45,56],[37,40,45,40,37,48,45,48],[29,48,37,48,29,56,37,56],[29,40,37,40,29,48,37,48],[22,48,29,48,22,56,29,56],[22,40,29,40,22,48,29,48],[14,47,22,48,14,55,22,56],[14,39,22,40,14,47,22,48],[5,39,13,39,5,55,13,55],[10,39,41,40,10,55,41,56]],
	[[7,6,44,5,7,37,44,38],[37,48,44,48,37,56,44,56],[37,40,44,40,37,48,44,48],[29,48,37,48,29,56,37,56],[29,40,37,40,29,48,37,48],[22,47,29,48,22,55,29,56],[22,39,29,40,22,47,29,48],[14,47,22,47,14,55,22,55],[14,39,22,39,14,47,22,47],[6,39,13,39,6,55,13,55],[11,39,40,40,11,55,40,56]],
	[[9,6,42,5,9,37,42,38],[35,48,42,48,35,56,42,57],[35,40,42,40,35,48,42,48],[29,48,35,48,29,56,35,56],[29,40,35,40,29,48,35,48],[22,47,29,48,22,55,29,56],[22,39,29,40,22,47,29,48],[16,47,22,47,16,55,22,55],[16,39,22,39,16,47,22,47],[8,39,15,39,8,55,15,55],[12,39,39,40,12,55,39,56]],
	[[11,7,40,4,11,37,40,38],[34,48,40,48,34,56,40,57],[34,40,40,40,34,48,40,48],[28,48,34,48,28,56,34,56],[28,40,34,40,28,48,34,48],[23,47,28,48,23,55,28,56],[23,39,28,40,23,47,28,48],[17,47,23,47,17,55,23,55],[17,39,23,39,17,47,23,47],[11,39,16,39,11,54,16,55],[14,39,37,40,14,55,37,57]],
	[[14,7,37,4,14,37,37,38],[32,48,37,49,32,56,37,57],[32,40,37,40,32,48,37,49],[28,48,32,48,28,56,32,56],[28,40,32,40,28,48,32,48],[23,47,28,48,23,55,28,56],[23,39,28,40,23,47,28,48],[19,47,23,47,19,55,23,55],[19,39,23,39,19,47,23,47],[14,39,18,39,14,54,18,55],[17,39,34,40,17,54,34,57]],
	[[18,7,33,4,18,37,33,38],[30,48,33,49,30,57,33,57],[30,40,33,40,30,48,33,49],[27,48,30,48,27,56,30,57],[27,40,30,40,27,48,30,48],[24,47,27,48,24,55,27,56],[24,39,27,40,24,47,27,48],[21,47,24,47,21,55,24,55],[21,39,24,39,21,47,24,47],[17,39,21,39,17,54,21,54],[19,39,32,40,19,54,32,57]],
	[[22,7,29,4,22,37,29,38],[28,48,29,49,28,57,29,57],[28,40,29,40,28,48,29,49],[26,48,28,48,26,56,28,57],[26,40,28,40,26,48,28,48],[25,47,26,48,25,55,26,56],[25,39,26,40,25,47,26,48],[23,47,25,47,23,55,25,55],[23,39,25,39,23,47,25,47],[21,39,23,39,21,54,23,54],[22,39,29,40,22,54,29,57]],
]
## The first card of a fusion around the middle at 102. The other one is
## always opposite.
const ORBIT := [[65,81],[65,80],[65,78],[65,75],[66,72],[67,69],[68,66],[70,62],[74,59],[77,55],[82,52],[87,49],
	[93,47],[100,47],[106,47],[113,49],[120,53],[126,58],[131,65],[133,74],[135,82],[132,90],[127,98],[120,105],[112,109],
	[102,109],[94,107],[86,102],[81,94],[79,85],[81,77],[86,70],[93,66],[101,65],[107,68],[112,73],[113,79],[111,84],
	[108,87],[104,87]]
## A card that does not match is thrown out of the screen, in 256ths of a
## point: how fast at least, what it loses on the way and how it falls.
## Chance decides how hard the throw is.
const THROW := 768
const DRAG := 8
const LIFT := -640
const FALL := 96
const FASTEST := 2048
const OUTSIDE := Vector2i(-52,240)
const HIGHER := -6
## The panel at the top left.
const FIELD := Rect2i(12,24,55,24)
const TURN := 7
const IMPACT := preload("res://controls/card_impact.gd")
const FILE := "res://controls/merge_keys.fmfx"
const HEADER := 8
enum Light { FLASH, RAY, STAR, RING, SPOKE, FILL, BLADE }
const OWN := 255
## Rays and sparks fly in directions of chance around the middle of a card.
## Each kind of light: middle, rays, their turn, first length, growth and
## full length (4096ths of the last number), half the width of tip and foot,
## length; sparks, speed, turn, fields.
const CHANCE := [[64,12,32,4096,128,32768,1,2,48,64,16,32,32],[26,16,128,0,4096,28672,1,3,24,0,0,0,0],[26,16,128,0,4096,28672,1,3,24,24,12,0,17]]
const MIDDLE := 112
const DISTANCE := 300
## Half of a turn that the sparks of a fusion are ahead by, in fields.
const AHEAD := 40
const SPARK := 4

static var _keys := PackedByteArray()
static var _guard := Mutex.new()


## Lays the steps out on the clock and returns the length of the scene.
## `moment` stands for the state of the duel. The same scene at the same
## moment looks the same in every picture.
static func plan(steps: Array[Dictionary], tail: Tail, moment := 0) -> int:
	var t := START
	var x := PLACE.x
	var chance := IMPACT.Cursor.new()
	chance.seed = moment&0xffffffff
	for step in steps:
		chance.seed = (chance.roll()<<16)^chance.seed^(int(step.first.get("retail_id",0))*1024+int(step.next.get("retail_id",0)))
		step.begin = t
		step.x = x
		step.tail = Tail.NONE
		step.cues = [[t-2,"approach"]]
		if not step.success:
			step.kind = Kind.MISMATCH
			step.throw = _thrown(chance.roll()&255)
			step.length = MISMATCH+step.throw.size()
			step.cues.append([t+7,"reject"])
		elif step.get("equip",false):
			step.kind = Kind.SWORD if _light_of(step) in [SWORD,SWORD+1] else Kind.EQUIPMENT
			var bearer := _bearer(step)
			var gain := maxi(absi(int(step.result.attack)-int(bearer.attack)),absi(int(step.result.defense)-int(bearer.defense)))
			step.length = 113+ceili(gain/float(COUNT))+_late(step)
			step.cues.append([t+26,"empower"])
			step.light = _directions(chance,2 if step.kind==Kind.SWORD else 1)
			x = PLACE.x
		else:
			step.kind = Kind.FUSION
			step.light = _directions(chance,0)
			step.length = FUSION
			step.cues.append([t+26,"whirl"])
			step.cues.append([t+68,"fuse"])
			x = PLACE.x+1
		step.end = x
		t += step.length
	if not steps.is_empty():
		steps[-1].tail = tail
	return t+int(TAILS[tail])


# Where the card is in each field, from the one after the throw on.
static func _thrown(more: int) -> Array[Vector2i]:
	var way: Array[Vector2i] = []
	var at := Vector2i(PLACE.x*256+128,PLACE.y*256+128)
	var speed := Vector2i(THROW+more,LIFT)
	while true:
		speed = Vector2i(speed.x-DRAG,mini(FASTEST,speed.y+FALL))
		at += Vector2i(-speed.x,speed.y)
		var place := Vector2i(at.x>>8,at.y>>8)
		if place.x<OUTSIDE.x or place.y>=OUTSIDE.y:
			break
		way.append(place)
	return way


# In the order in which the original asks for its random numbers.
static func _directions(chance: IMPACT.Cursor, track: int) -> Dictionary:
	var kind: Array = CHANCE[track]
	var rays: Array[Vector3i] = []
	var sparks: Array[Vector3i] = []
	var pictures := PackedByteArray()
	for i in int(kind[1]):
		rays.append(Vector3i(chance.delta(),chance.delta(),chance.delta()))
	for i in int(kind[9]):
		var way := Vector3i(chance.delta(),chance.delta(),chance.delta())*int(kind[10])
		sparks.append(way/4096)
	for i in int(kind[12])*sparks.size():
		var u := chance.roll()&1
		pictures.append(u+2*(chance.roll()&1))
	return {"rays":rays,"sparks":sparks,"pictures":pictures}


static func _bearer(step: Dictionary) -> Dictionary:
	return step.next if FMDuelRaster.type_index(step.first)==23 else step.first


static func _equipment(step: Dictionary) -> Dictionary:
	return step.first if FMDuelRaster.type_index(step.first)==23 else step.next


static func _light_of(step: Dictionary) -> int:
	return int(_equipment(step).get("retail_id",0))


static func _late(step: Dictionary) -> int:
	return 12 if step.kind==Kind.SWORD else 0


## i: 1 to 14, one field each, along half a turn of the cosine.
static func glide(from: Vector2i, to: Vector2i, i: int) -> Vector2i:
	if i<=0:
		return from
	if i>14:
		return to
	var wave := roundi(4096*cos(PI*i/16.0))
	var middle := (from+to)/2
	return middle+(from-middle)*wave/4096


## i: 1 to 16. A card leaves the hand view for its space on the table.
static func rise(from: Vector2i, slot: int, i: int) -> Vector2i:
	if i<=0:
		return from
	var goal := Vector2i(AWAY[slot],-202)
	return goal-(goal-from)*int(LEFT[mini(i,LEFT.size())-1])/4096


static func render(r: FMBattleRaster, players: Array, order: Array[int], steps: Array[Dictionary], tick: int) -> void:
	var count := order.size()
	if tick<START:
		r._hud(players,0,0)
		var marks := order.filter(func(place): return place>=0).size()>1
		for i in range(count-1,-1,-1):
			var to := Vector2i(PLACE.x if i==0 else _queue(count,i),PLACE.y)
			var card: Dictionary = steps[0].first if i==0 else steps[i-1].next
			var j := tick-FLIGHT
			var at := glide(r._material(order[i],marks),to,j)
			var covered: bool = steps[0].get("covered",false) if i==0 else i==1 and steps[0].get("next_covered",false)
			if not covered or j>2*TURN:
				r._small(card,at.x,at.y)
			elif j<0:
				r._small(card,at.x,at.y,128,true)
			elif j<TURN:
				# A card that lay face down turns over on its way.
				r._angled(r._moved(r.NARROW[j],at.x,at.y),card,128,true)
			elif j>TURN:
				_turn(r,card,at,j-1)
		return
	for i in steps.size():
		var step := steps[i]
		var t: int = tick-step.begin
		if t>=step.length and i<steps.size()-1:
			continue
		# Only the large card lies under the panels.
		_stand(r,step,t)
		r._hud(players,0,0)
		_name_again(r)
		for j in range(count-1,i+1,-1):
			r._small(steps[j-1].next,_queue(count,j),PLACE.y)
		if t>=step.length:
			_leave(r,step,t-step.length,int(step.get("slot",_space(order))))
		elif t<9:
			r._small(step.first,step.x,PLACE.y)
			var from := _queue(count,i+1)
			r._small(step.next,from-(from-int(step.x))*t/8,PLACE.y)
		else:
			_join(r,step,t)
		return


static func _queue(count: int, i: int) -> int:
	return 260-16*(count-1-i)


# The monster on the table that takes part, if there is one.
static func _space(order: Array[int]) -> int:
	for place in order:
		if place<0 and place>-6:
			return -place-1
	return 2


static func _leave(r: FMBattleRaster, step: Dictionary, t: int, slot: int) -> void:
	var at := Vector2i(step.end,PLACE.y)
	match step.tail:
		Tail.STAR: at = glide(at,STAR,t-2)
		Tail.RISE:
			if t>=20:
				return
			at = rise(at,slot,t-3)
	r._small(step.result,at.x,at.y)


static func _stand(r: FMBattleRaster, step: Dictionary, t: int) -> void:
	if step.kind==Kind.FUSION:
		_large(r,step.result,64+int(step.x),t-82,37)
	elif step.kind!=Kind.MISMATCH:
		var late := _late(step)
		var k := t-late-55
		_large(r,_counting(_bearer(step),step.result,k-8),26+int(step.x),k,step.length-late-90)


static func _join(r: FMBattleRaster, step: Dictionary, t: int) -> void:
	var x: int = step.x
	var place := Vector2i(x,PLACE.y)
	match step.kind:
		Kind.MISMATCH:
			var keeps: bool = step.get("retain",false)
			if keeps:
				r._small(step.first,x,PLACE.y)
			if t-9<step.throw.size():
				var p: Vector2i = step.throw[t-9]
				r._angled(r._moved(SQUARE,p.x+x-PLACE.x,p.y),step.next if keeps else step.first,128,false)
			if not keeps:
				r._small(step.next,x,PLACE.y)
		Kind.FUSION:
			if t<16:
				_turn(r,step.next,place,t-9)
			elif t>=18 and t<30:
				_turn(r,step.first,place,t-18+TURN)
				_turn(r,step.next,place+Vector2i(76,0),t-18+TURN)
			elif t>=30 and t<70:
				var p: Array = ORBIT[t-30]
				r._small(step.first,p[0]+x-PLACE.x,p[1])
				r._small(step.next,204-int(p[0])+x-PLACE.x,164-int(p[1]))
			elif t>=128:
				_settle(r,step.result,Vector2i(x+38,PLACE.y),t-128)
			_light(r,step.light,0,t,BLUE,x-PLACE.x)
		_:
			var late := _late(step)
			var bearer := _bearer(step)
			if t<16:
				_turn(r,_equipment(step),place,t-9)
			elif t>=18 and t<46+late:
				_turn(r,bearer,place,t-18+TURN)
			elif t>=46+late and t<53+late:
				_turn(r,bearer,place,t-46-late)
			else:
				_settle(r,step.result,Vector2i(x,PLACE.y),t-step.length+26)
			var id := _light_of(step)
			_light(r,step.light,2 if late else 1,t,LIGHTS.get(id,PINK),x-PLACE.x,id==SWORD+1)


# j: 0 to 6 closes a small card, 7 to 13 opens one. Then it stays.
static func _turn(r: FMBattleRaster, card: Dictionary, at: Vector2i, j: int) -> void:
	if j>2*TURN:
		r._small(card,at.x,at.y)
		return
	var c: Array = SQUARE
	var parts := []
	if j<TURN:
		c = r.NARROW[j]
		parts = CLOSING[j]
	elif j<2*TURN:
		var n: Array = r.NARROW[2*TURN-1-j]
		c = [50-int(n[2]),n[3],50-int(n[0]),n[1],50-int(n[6]),n[7],50-int(n[4]),n[5]]
		parts = r.NARROW_FACES[j-TURN]
	r._angled(r._moved(c,at.x,at.y),card,128,false,false,parts.map(func(part): return r._moved(part,at.x,at.y)))


# The large card opens during fields 1 to 7, stands from 8 on and closes
# after `stay`. The first field of either turn hides behind the table.
static func _large(r: FMBattleRaster, card: Dictionary, center: int, k: int, stay: int) -> void:
	if k<1:
		return
	if k<8:
		_swing(r,card,center,r.DOOR[k])
	elif k<=stay:
		r._swing(card,center,0,HIGHER,false)
		r.standing_name = [card,center-58,36+HIGHER]
	elif k-stay-1<8:
		_swing(r,card,center,r.STEP*(k-stay-1) if k>stay+1 else 4096)


static func _swing(r: FMBattleRaster, card: Dictionary, center: int, angle: int) -> void:
	r._swing(card,center,angle,HIGHER,false)
	r.standing_name = [card,center,0,angle]


# The original draws the name of a large card after the panels, so its first
# letters are also seen on the FIELD panel.
static func _name_again(r: FMBattleRaster) -> void:
	if r.standing_name.size()>3:
		r._swing_name(r.standing_name[0],r.standing_name[1],r.standing_name[3],HIGHER,FIELD)
	elif not r.standing_name.is_empty() and r.standing_name[1]>=FIELD.position.x and r.standing_name[1]<FIELD.end.x:
		r._card_name(r.standing_name[0],r.standing_name[1],r.standing_name[2],mini(96,FIELD.end.x-r.standing_name[1]))
	r.standing_name = []


# The new card becomes small again and slides to where the next one meets it.
static func _settle(r: FMBattleRaster, card: Dictionary, at: Vector2i, k: int) -> void:
	if k<0:
		return
	if k<=TURN:
		_turn(r,card,at,k+TURN)
		return
	var x := at.x
	if k>10:
		# The way back rounds half of the distance, not the middle.
		x = (at.x+PLACE.x)/2-int((PLACE.x-at.x)/2*cos(PI*mini(k-10,15)/16.0))
	r._small(card,x,PLACE.y)


static func _counting(from: Dictionary, to: Dictionary, k: int) -> Dictionary:
	var card := to.duplicate()
	for stat in ["attack","defense"]:
		var change := int(to[stat])-int(from[stat])
		card[stat] = int(from[stat])+clampi(change,-COUNT*maxi(0,k),COUNT*maxi(0,k))
	return card


static func _load() -> bool:
	_guard.lock()
	if _keys.is_empty():
		var file := FileAccess.get_file_as_bytes(FILE)
		if file.size()>HEADER and file.slice(0,4).get_string_from_ascii()=="FMMG":
			_keys = file.slice(HEADER).decompress(file.decode_u32(4),FileAccess.COMPRESSION_DEFLATE)
	_guard.unlock()
	return not _keys.is_empty()


# One field of a recorded track. The shapes are the same for every card.
# Their color is the card's own, dimmed by what the field says.
static func _light(r: FMBattleRaster, light: Dictionary, track: int, t: int, base: Array, dx: int, second := false) -> void:
	if not _load():
		return
	var key := _keys.decode_u16(2*track)+t
	if key>=_keys.decode_u16(2*track+2):
		return
	var frames := _keys.decode_u16(6)
	var data := 8+4*(frames+1)
	var pos := data+_keys.decode_u32(8+4*key)
	var end := data+_keys.decode_u32(12+4*key)
	var rise_to := _keys[pos]
	var fall := _keys[pos+1]
	var full: Array = base.map(func(c): return mini(rise_to,maxi(0,int(c)-fall)))
	pos += 2
	r.surface = r.wa
	r.surface_base = 0xb99000
	r.colored = true
	while pos<end:
		var kind := _keys[pos]
		var shift := _keys[pos+1]
		var own := _keys[pos+2]
		var lit := _keys[pos+3]
		pos += 4
		var tint := own*65793 if shift==OWN else (int(full[0])>>shift)|((int(full[1])>>shift)<<8)|((int(full[2])>>shift)<<16)
		if kind==Light.RAY or kind==Light.STAR:
			var middle: int = CHANCE[track][0]+PLACE.x+dx
			r.additive = true
			if kind==Light.RAY:
				_rays(r,light.rays,CHANCE[track],own,middle,tint,int(full[0])>>(shift+1)|((int(full[1])>>(shift+1))<<8)|((int(full[2])>>(shift+1))<<16))
			else:
				_sparks(r,light,CHANCE[track],own,middle,tint)
			continue
		if kind==Light.FILL:
			pos += 24
			_whiten(r,own)
			continue
		var blade := kind==Light.BLADE
		var t4 := [0xb98000 if kind==Light.FLASH else 0xb98400 if kind==Light.RING else
			(0xb98280 if second else 0xb98260) if blade else 0xb98220 if kind==Light.STAR else 0xb98200]
		for i in 4:
			t4.append_array([_keys.decode_s16(pos)+dx,_keys.decode_s16(pos+2),_keys[pos+4]+(64 if blade and second else 0),_keys[pos+5],
				tint if lit&(1<<i) else 0])
			pos += 6
		r.surface_8bit = kind in [Light.FLASH,Light.RING]
		r.additive = not (blade and own==128)
		if kind==Light.SPOKE:
			r._triangle(t4,1,6,11,-1,128,-1,-5)
			r._triangle(t4,6,11,16,-1,128,-1,-5)
		else:
			IMPACT._quad(r,t4)
	r.surface_8bit = false
	r.additive = false
	r.colored = false
	r.surface_base = -1
	r.surface = PackedByteArray()


# Every ray is drawn twice, the second time twice as large and half as bright.
static func _rays(r: FMBattleRaster, rays: Array, kind: Array, age: int, middle: int, bright: int, dim: int) -> void:
	var size := mini(int(kind[3])+int(kind[4])*(age+1),int(kind[5]))
	for angles: Vector3i in rays:
		var axes: Array = IMPACT.Cursor.turned(angles+Vector3i.ONE*int(kind[2])*age)
		var along: Vector3i = axes[1]*size
		along = Vector3i(along.x>>12,along.y>>12,along.z>>12)
		for large in [2,1]:
			var tint := dim if large==2 else bright
			var quad := [0xb98200]
			for corner in [[-kind[6],-kind[8],128,0,0],[kind[6],-kind[8],159,0,0],[-kind[7],0,128,63,tint],[kind[7],0,159,63,tint]]:
				_corner(quad,axes[0]*int(corner[0])*large+along*int(corner[1])*large,DISTANCE,middle,corner[2],corner[3],corner[4])
			if quad.size()==21:
				IMPACT._quad(r,quad)


static func _sparks(r: FMBattleRaster, light: Dictionary, kind: Array, age: int, middle: int, tint: int) -> void:
	var axes: Array = IMPACT.Cursor.turned(Vector3i(0,0,int(kind[11])*(AHEAD+age)))
	var count: int = light.sparks.size()
	for i in count:
		var at: Vector3i = light.sparks[i]*age
		var picture: int = light.pictures[age*count+i]
		var u := 160+32*(picture&1)
		var v := 32*(picture>>1)
		var quad := [0xb98220]
		for corner in [[-SPARK,-SPARK,0,0],[SPARK,-SPARK,31,0],[-SPARK,SPARK,0,31],[SPARK,SPARK,31,31]]:
			_corner(quad,axes[0]*(at.x+int(corner[0]))+axes[1]*(at.y+int(corner[1])),DISTANCE+at.z,middle,u+int(corner[2]),v+int(corner[3]),tint)
		if quad.size()==21:
			IMPACT._quad(r,quad)


# One corner on the screen, unless it is too close or too far out.
static func _corner(quad: Array, at: Vector3i, away: int, middle: int, u: int, v: int, tint: int) -> void:
	var z := away+(at.z>>12)
	if 2*z<=DISTANCE:
		return
	var factor := FMMonsterArena._perspective(z)
	var x := middle+(((at.x>>12)*factor)>>16)
	var y := MIDDLE+(((at.y>>12)*factor)>>16)
	if x>=-1024 and x<1024 and y>=-1024 and y<1024:
		quad.append_array([x,y,u,v,tint])


static func _whiten(r: FMBattleRaster, level: int) -> void:
	var amount := level>>3
	if r.hd:
		r.hd.fill(FMHdList.SCREEN,FMDuelRaster.rgb(amount*1057),FMHdList.Blend.ADD)
	var p := r.pixels
	var green := amount<<5
	var blue := amount<<10
	for i in p.size():
		var c := p[i]
		p[i] = mini(31,(c&31)+amount)|mini(992,(c&992)+green)|mini(31744,(c&31744)+blue)
