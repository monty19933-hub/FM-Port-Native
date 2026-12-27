class_name FMVersusRaster
extends FMBattleRaster

## The table of 2P DUEL. The camera belongs to the player whose turn it is
## and really travels: from the hand down to the cards, across to the other
## side, and around the table between turns.
const Views := preload("res://controls/table_views.gd")
const MONSTERS := 0
const BACK := 1
const SHADOW := 0xb83020
const DIMMED := 64
const COLUMNS := [8,71,134,196,259]
const FRAMES := [2,65,128,190,253]
## Where the rows lie once the camera stands still straight above them:
## own monsters, own back row, enemy monsters, enemy back row.
const REST := {"zone":[-4,55,240,240],"place":[55,114,240,240],"field":[54,113,240,240],"far":[240,240,114,55],"over":[240,240,114,55],"target":[227,240,56,-3]}
const CHAIN := -2
## Any later field of a camera that has arrived.
const STILL := 40
const RAISED := Vector2i(134,90)
const STAR := Vector2i(134,42)

static var _tables := {}
static var _table_terrain := -1
static var _guard := Mutex.new()

## The player to move: 0 or 1. Always side 0 in the state from fmcore.
var mover := 0
## Against the computer the panel names YOU and COM instead of two players.
var single := false
## DECK NUMBER hides every card behind its place in the deck.
var swapping := false
var dusk := 128
## Life points on their way to a new value, by player: what was shown before,
## then the field and the goal of each change.
var tally := {}
var tally_at := 0


static func seat(side: int, player: int) -> int:
	return player if side==0 else 1-player


## Camera positions of a move for the player to move.
func path(title: String) -> PackedInt32Array:
	return Views.moves[title if title=="opening" else "p%d%s"%[mover+1,title]]


# Boards take longest to draw and return every turn. All lanes share them.
const KEPT := 260

func _table(index: int, ground := 128) -> Dictionary:
	var key := index+1000*(128-ground)
	_guard.lock()
	if _table_terrain!=terrain:
		_tables.clear()
		_table_terrain = terrain
	var known: Dictionary = _tables.get(key,{})
	_guard.unlock()
	if known.is_empty() or remaster and known.hd==null:
		clear()
		var view := Views.frame(index)
		for t in view.faces:
			if ground<128:
				for i in range(5,t.size(),5):
					t[i] = t[i]*ground/128
			_triangle(t,1,6,11)
			if t.size()>16:
				_triangle(t,6,11,16)
		known = {"view":view,"pixels":pixels.duplicate(),"hd":hd.copy() if hd else null}
		_guard.lock()
		if _table_terrain==terrain:
			if _tables.size()>=KEPT:
				_tables.erase(_tables.keys()[0])
			_tables[key] = known
		_guard.unlock()
	pixels = known.pixels.duplicate()
	hd = known.hd.copy() if remaster and known.hd else null
	return known.view


static var _warming := -1
static var _helper: FMVersusRaster
static var _halt := false


## Draw the boards of the moves a player can make next ahead of time, on
## another thread. The first flight of the camera would stutter otherwise.
func warm(titles: Array) -> void:
	if _warming>=0:
		if not WorkerThreadPool.is_task_completed(_warming):
			return
		WorkerThreadPool.wait_for_task_completion(_warming)
		_warming = -1
	var views := []
	_guard.lock()
	for title in titles:
		for index in path(title):
			var known: Dictionary = _tables.get(index,{}) if _table_terrain==terrain else {}
			if (known.is_empty() or remaster and known.hd==null) and not views.has(index):
				views.append(index)
	_guard.unlock()
	if not views.is_empty():
		_helper = twin()
		_warming = WorkerThreadPool.add_task(_helper._warm.bind(views))


func _warm(views: Array) -> void:
	for index in views:
		_guard.lock()
		var stale := _halt or _table_terrain!=terrain
		_guard.unlock()
		if stale:
			return
		_table(index)


## Stop that before the page closes.
static func rest() -> void:
	if _warming<0:
		return
	_halt = true
	WorkerThreadPool.wait_for_task_completion(_warming)
	_warming = -1
	_helper = null
	_halt = false


# From the corners as the card's owner sees them to those of the picture.
static func _order(back: bool, defending: bool) -> Array:
	if defending:
		return [3,1,2,0] if back else [2,0,3,1]
	return [1,0,3,2] if back else [0,1,2,3]


# The front of a card that does not show what it is.
static func _blank(card: Dictionary) -> Vector2i:
	var kind := type_index(card)
	if card.get("hidden",false) or kind<20:
		return Vector2i(0,GOLD)
	return Vector2i(56,GOLD+(512 if kind==23 else 512*(kind-19)))


# Small card in any position. Corners are left top, right top, left bottom
# and right bottom on the screen. A blank front stands in for the picture.
# Light is one value or one for each corner of the picture.
func _card_quad(c: Array, card: Dictionary, back: bool, light: Variant, order := [0,1,2,3], underside := false) -> void:
	var front := _blank(card)
	var u := 56 if back or underside else front.x
	var v := 128 if back else 192
	var t := [GOLD if back else front.y]
	for i in 4:
		var k: int = order[i]
		t.append_array([c[2*k],c[2*k+1],u+52*(i&1),v+60*(i>>1),light if light is int else light[k]])
	_triangle(t,1,6,11,SMALL)
	_triangle(t,6,11,16,SMALL)


# One card lying on the table while the camera moves. It never shows its
# picture then: a back, or the empty front.
func _lying(place: Dictionary, corners: Array, card: Dictionary, back: bool, defending: bool, spent: bool) -> void:
	var light := []
	for level in place.light:
		light.append((level if back else level*4/7)/(2 if spent else 1))
	_card_quad(corners,card,back,light,_order(back,defending))


func _shadow(c: Array, order: Array, light := 0xe7) -> void:
	surface = wa
	surface_base = STONE
	subtract_texture = true
	var t := [SHADOW]
	for i in 4:
		var k: int = order[i]
		t.append_array([c[2*k],c[2*k+1],128+47*(i&1),55*(i>>1),light])
	_triangle(t,1,6,11)
	_triangle(t,6,11,16)
	subtract_texture = false
	surface_base = -1
	surface = PackedByteArray()


## The table from one camera position with everything that lies on it.
## `lifted` holds the places [side, row, slot] that are drawn elsewhere.
func table(index: int, players: Array, lifted := [], rows := [], ground := 128, turn := []) -> void:
	var view := _table(index,ground)
	if view.cards.is_empty() and rows.is_empty():
		return
	_players = players
	if not spell.is_empty() and rows.is_empty():
		FMSpellShow.draw(self,spell[0],spell[1],FMSpellShow.Layer.BEHIND)
	var things := []
	for side in [1,0]:
		var base := 15*seat(side,mover)
		var back: Array = players[side].get("back_row",[])
		for slot in range(back.size()-1,-1,-1):
			if back[slot]!=null and not [side,BACK,slot] in lifted:
				things.append([base+10+slot,not back[slot].get("laid_open",false),false,back[slot].get("spent",false),back[slot],slot])
		var field: Array = players[side].get("field",[])
		for i in range(field.size()-1,-1,-1):
			var item: Dictionary = field[i]
			if not [side,MONSTERS,int(item.slot)] in lifted:
				var defending: bool = item.get("defending",false)
				things.append([base+5*int(defending)+int(item.slot),item.get("face_down",false),defending,item.get("has_attacked",false),item.card,int(item.slot)])
	if rows.size():
		for thing in things:
			var enemy: bool = thing[0]/15!=mover
			var row := 1 if int(thing[0])%15>=10 else 0
			var y: int = rows[2*int(enemy)+row]
			if y<240:
				var column: int = 4-thing[5] if enemy else thing[5]
				if turn.size() and not thing[1]:
					_rising(thing,column,y,enemy,turn[0],turn[1])
					continue
				var inset: int = 0 if rows.size()<5 or not enemy else [rows[4],0,0,0,-rows[4]][column]
				_above(thing,Vector2i(COLUMNS[column]+inset-(4 if thing[2] else 0),y+(4 if thing[2] else 0)))
		return
	var turning := {}
	if not spell.is_empty():
		for side in 2:
			turning[side] = FMSpellShow.turned(spell[0],spell[1],side)
	# The view of the whole table is known exactly.
	_seen_from = FMTableEyes.rows(index)
	for thing in things:
		var j: int = turning.get(int(int(thing[0])/15!=mover),0) if thing[1] and int(thing[0])%15<10 else 0
		if j==16:
			thing[1] = false
		if j%16:
			_shadow(_narrow(view.cards[thing[0]].shadow,thing[2],j),_order(true,thing[2]))
		else:
			_shadow(_leaning(view.cards[thing[0]].shadow,thing,0),_order(thing[1],thing[2]))
	var layer := FMSpellShow.Layer.FAR
	for thing in things:
		var own: bool = int(thing[0])/15==mover
		if not spell.is_empty():
			# The light of a spell goes between the rows.
			while layer<FMSpellShow.Layer.TABLE and (own or layer==FMSpellShow.Layer.FAR and int(thing[0])%15<10):
				FMSpellShow.draw(self,spell[0],spell[1],layer)
				layer += 1
		var j: int = turning.get(int(not own),0) if thing[1] and int(thing[0])%15<10 else 0
		if j:
			_flipping_over(view.cards[thing[0]],j,thing)
			continue
		_lying(view.cards[thing[0]],_leaning(view.cards[thing[0]].corners,thing),thing[4],thing[1],thing[2],thing[3])
	while not spell.is_empty() and layer<=FMSpellShow.Layer.TABLE:
		FMSpellShow.draw(self,spell[0],spell[1],layer)
		layer += 1


# A card lying on the table turns about a line that runs away from the
# player, eleven and a quarter degrees a field: 16 fields for half a turn. The
# edge on the left of the screen goes up; on a card in defense of the other
# side it is the right one. Measured in the view of the table before a spell.
const TILT := 0.4086
const AWAY := 635.9
const ABOVE := -39.14
const ROW := [-71.6,142.7]
const COLUMN := 74.7
const EDGES := [26.5,28.1,31.4,32.4]

# The corners of a back as [x, y, distance].
static func _tipped(foe: bool, slot: int, defending: bool, j: int) -> Array:
	var turn := PI*j/16*(-1 if foe and defending else 1)
	var side := 1 if foe else -1
	var c := []
	for k in 4:
		var across: float = -EDGES[0] if k&1==0 else EDGES[1]
		var along: float = EDGES[2] if k<2 else -EDGES[3]
		var x := side*(-along if defending else across)
		var z: float = side*(-across if defending else -along)
		z = ROW[int(foe)]+z
		var away := AWAY+z*cos(TILT)+x*sin(turn)*sin(TILT)
		c.append(Vector3(160+320*((2-slot)*side*COLUMN+x*cos(turn))/away,120+320*(ABOVE+x*sin(turn)*cos(TILT)-z*sin(TILT))/away,away))
	return c


# Its shadow only becomes narrow.
static func _narrow(shadow: Variant, defending: bool, j: int) -> Array:
	var c := Array(shadow)
	for k in ([0,1] if defending else [0,2]):
		var other: int = k+(2 if defending else 1)
		for axis in 2:
			var middle := (int(c[2*k+axis])+int(c[2*other+axis]))/2.0
			var half := (int(c[2*other+axis])-int(c[2*k+axis]))/2.0*cos(PI*j/16)
			c[2*k+axis] = roundi(middle-half)
			c[2*other+axis] = roundi(middle+half)
	return c


func _flipping_over(cell: Dictionary, j: int, thing: Array) -> void:
	var foe: bool = int(thing[0])/15!=mover
	var order := _order(true,thing[2])
	var rest := _tipped(foe,thing[5],thing[2],0)
	var now := _tipped(foe,thing[5],thing[2],j)
	var c := []
	var light := []
	for k in 4:
		c.append(int(cell.corners[2*order[k]])+roundi(now[k].x-rest[k].x))
		c.append(int(cell.corners[2*order[k]+1])+roundi(now[k].y-rest[k].y))
		light.append(int(FMSpellShow.TURNING[j]*clampf(4154.1/now[k].z-4.657,0,1))/(2 if thing[3] else 1))
	var back: bool = (c[2]-c[0])*(c[5]-c[1])<(c[3]-c[1])*(c[4]-c[0])
	_card_quad(c,thing[4],back,light)


## A card on its way into a vortex. Its flight is known for one that lies
## upright on player 1's table; `rest` says how much of the difference is left.
func sucked(place: Array, from: Array, to: Array, rest: float) -> void:
	var item := {}
	var back := true
	if place[1]==MONSTERS:
		for other in _players[place[0]].field:
			if int(other.slot)==place[2]:
				item = other
		back = item.get("face_down",false)
	else:
		item = {"card":_players[place[0]].back_row[place[2]]}
		back = not item.card.get("laid_open",false)
	var defending: bool = item.get("defending",false)
	var cell: Dictionary = Views.frame(path("zone")[0]).cards[15*seat(place[0],mover)+(10 if place[1]==BACK else 5*int(defending))+int(place[2])]
	var c := []
	for i in 4:
		var j: int = [1,0,3,2][i]
		for axis in 2:
			c.append(roundi(to[2*j+axis]+(int(cell.corners[2*i+axis])-from[2*j+axis])*rest))
	_lying(cell,c,item.card,back,defending,item.get("has_attacked",false))


var _players := []
## The spell that works on the table and its field, or nothing.
var spell := []


# The camera of the picture being drawn.
var _seen_from := []


# A card lying face up is one unit further right than one lying face down.
# The recorded corners are those of cards lying face down.
func _leaning(corners: Variant, thing: Array, height := FMTableCamera.HEIGHT) -> Array:
	var c := Array(corners)
	if thing[1] or _seen_from.is_empty():
		return c
	var place := int(thing[0])%15
	var order := _order(false,thing[2])
	var exact := FMTableCamera.card(_seen_from,int(thing[0])/15,int(place>=10),thing[5],false,thing[2],height)
	for i in 4:
		c[2*order[i]] = exact[i].x
		c[2*order[i]+1] = exact[i].y
	return c


# A card seen from straight above.
func _above(thing: Array, at: Vector2i) -> void:
	var shade := (DIMMED if thing[3] else 128)*dusk/128
	if thing[2]:
		_angled([at.x,at.y+52,at.x,at.y,at.x+60,at.y+52,at.x+60,at.y],thing[4],shade,thing[1],true)
	else:
		_small(thing[4],at.x,at.y,shade,thing[1])


# Straight from above a card shows its picture, from anywhere else its empty
# front. It turns over once when the camera has arrived, and back before the
# camera leaves. j: 0 to 6; only on the way back it is seen from the edge.
func _rising(thing: Array, column: int, y: int, enemy: bool, j: int, leaving: bool) -> void:
	var defending: bool = thing[2]
	var shade := (DIMMED if thing[3] else 128)*dusk/128
	var c: Array = (SIDE if defending else REVEAL)[j]
	if j>3:
		_angled(_moved(c,COLUMNS[column],y),thing[4],shade,false,defending,
			(SIDE_FACES if defending else REVEAL_FACES)[j-4].map(func(part): return _moved(part,COLUMNS[column],y) if part.size() else part))
		return
	if j==3 and not leaving:
		return
	var owner := int(thing[0])/15
	var aside := owner if j<3 else 0
	var left: int = (SIDE_LEFT if defending else RISE_LEFT)[j][column]+aside
	var right: int = (SIDE_RIGHT if defending else RISE_RIGHT)[j][column]+aside
	var dark: Array = (SIDE_SHADOW if defending else RISE_SHADOW)[j][column]
	if enemy and not defending:
		y -= 2
	var top := y+(7 if defending else 4)
	var low := y+(53 if defending else 57)
	_shadow([dark[0]+aside,top,dark[1]+aside,top,dark[0]+aside,low,dark[1]+aside,low],[0,1,2,3])
	var corners := [left,y+int(c[0]),right,y+int(c[1]),left,y+int(c[2]),right,y+int(c[3])]
	if enemy:
		corners = [corners[6],corners[7],corners[4],corners[5],corners[2],corners[3],corners[0],corners[1]]
	_card_quad(corners,thing[4],left>right,int(REVEAL_LIGHT[j])*shade/128,_order(false,defending))


# Hidden cards show their place in the deck instead of what they are.
func _small(card: Dictionary, x: int, y: int, shade := 128, back := false) -> void:
	back = back or card.get("turned",false)
	if back or not card.get("hidden",false):
		super(card,x,y,shade,back)
	else:
		_sprite(SMALL,GOLD,x,y,0,192,52,60,true,shade)
	var number := int(card.get("deck_number",0)) if back or card.get("hidden",false) else 0
	if number>0:
		for i in 2:
			var digit := number/10 if i==0 else number%10
			var left := x+15+12*i
			if back:
				_card_part([left,y+15,left+12,y+15,left,y+31,left+12,y+31],12*digit,112,12,16,shade)
			else:
				_sprite(SMALL,GOLD,left,y+15,12*digit,112,12,16,true,shade)


func _hud(players: Array, _active: int, remaining: int, offset := 0, lag := 0) -> void:
	_field_name(offset)
	_sprite(ICON,0xb609c0+32*mover,248+offset,16,128 if single else 192,128,64,40)
	for side in 2:
		var player := seat(side,mover)
		var light := 128 if (side==0)!=swapping else 64
		var rest := int(players[side].get("deck_remaining",35))+(remaining if side==0 else 0)
		_digits(rest,302+lag,27 if player else 37,2,light)
		var life := int(players[side].life_points)
		if tally.has(player):
			life = counted(tally[player],tally_at)
		_digits(life,301+lag,19 if player else 45,4,light)


## Everything on top of the table for one field. All parts are optional.
## low, high: [y, card] of the two stone strips
## hand: [y, focus, count, shifts, marks]; all but the focus are dimmed, or
## all but the marked ones if it is CHAIN
##   loose: cards away from the table
## frame, sight: the two cursors   turning: tick of the arrows
func compose(o: Dictionary) -> void:
	dusk = o.get("shade",128)
	spell = o.get("spell",[])
	if not o.has("still") or not _again(o.still):
		table(o.view,o.players,o.get("lifted",[]),o.get("rows",[]),o.get("ground",dusk),o.get("turn",[]))
		if o.has("still"):
			_kept = {"key":o.still,"terrain":terrain,"pixels":pixels.duplicate(),"hd":hd.copy() if hd else null}
	dusk = 128
	for item in o.get("under",[]):
		_loose(item)
	if o.has("fading"):
		_dissolve(o.fading[0],o.fading[1],o.fading[2])
	if o.has("frame"):
		_frame(o.frame,o.get("tick",0))
	if o.has("sight"):
		_sight(o.sight,o.get("since",o.get("tick",0)))
	if o.has("cover"):
		_loose(o.cover)
	if o.has("sides"):
		for i in 2:
			_sprite(ICON,0xb831e0,o.sides.x+58-67*i,o.sides.y-10,128+64*i+16*mini(int(o.get("arrow",o.get("tick",0)))%36/8,3),168,16,16)
	if o.has("hud"):
		_hud(o.players,0,o.get("remaining",0),o.hud[0],o.hud[1])
	var info: bool = o.has("high") and o.high[0]<240
	if info:
		var y: int = o.high[0]
		_sprite(STONE,0xb83000,0,y,128,64,128,64,false,128,false,true)
		_sprite(STONE,0xb83000,128,y,64,64,64,64)
		_sprite(STONE,0xb83000,192,y,128,64,128,64)
	if info and o.high.size()>1:
		var y: int = o.high[0]
		if not o.high[1].is_empty():
			_tell(o.high[1],y+7,true)
			if not o.has("hand"):
				var ink := _omen(o.low[1] if o.has("low") else {},o.high[1])
				text("GUARDIAN",240,y+33,8,ink)
				text("STAR",256,y+45,4,ink)
	if o.has("low") and o.low[0]<240:
		_strip({},o.low[0]-174)
		_tell(o.low[1],o.low[0]+36,o.low[2] if o.low.size()>2 else false)
	if o.has("hand"):
		_hand(o)
	if o.has("turning"):
		var v: int = [192,160,176,160][(int(o.turning)/5)%4]
		_sprite(ICON,POINTER,110,120,96,v,16,16,false,128,false,true)
		_sprite(ICON,POINTER,194,120,96,v,16,16)
	for item in o.get("loose",[]):
		_loose(item)
	if not spell.is_empty():
		FMSpellShow.draw(self,spell[0],spell[1],FMSpellShow.Layer.PANELS)
	if o.has("box"):
		_box(o.box)
	if o.has("pointer"):
		var cell := (int(o.pointer[1])/4)%8
		_sprite(ICON,POINTER,6+60*int(o.pointer[0]),186,16*cell,144,16,8 if cell==4 else 16,false,128,false,true)


const RINGS_OF_STARS := [["sun","moon","venus","mercury"],["mars","jupiter","saturn","uranus","pluto","neptune"]]


## Whether a guardian star is stronger than another. Each beats the next one.
static func beats(star: String, other: String) -> bool:
	for ring in RINGS_OF_STARS:
		var i: int = ring.find(star.to_lower())
		if i>=0:
			return ring[(i+1)%ring.size()]==other.to_lower()
	return false


# The words above the attacker's strip are yellow if its star is the stronger
# one, red if the other monster's is, and grey if neither counts.
static func _omen(fighter: Dictionary, target: Dictionary) -> int:
	var star := str(fighter.get("guardian",""))
	var other := str(target.get("guardian",""))
	return 0xb61020 if beats(star,other) else 0xb610c0 if beats(other,star) else 0xb61080


# While a player is thinking only the pointers above the table move.
var _kept := {}


func _again(key: String) -> bool:
	if _kept.get("key","")!=key or _kept.terrain!=terrain or remaster and _kept.hd==null:
		return false
	pixels = _kept.pixels.duplicate()
	hd = _kept.hd.copy() if remaster and _kept.hd else null
	return true


# What the strip says about a card. A hidden card on the table only tells
# its guardian star, one in the hand nothing at all.
func _tell(card: Dictionary, y: int, field: bool) -> void:
	if card.is_empty():
		return
	if card.get("veiled",false) or card.get("hidden",false):
		if field and card.has("guardian"):
			_star(str(card.guardian),279,y)
		return
	_facts(card,y,field)


func _hand(o: Dictionary) -> void:
	var cards: Array = o.players[0].hand
	var y: int = o.hand[0]
	var focus: int = o.hand[1]
	var count: int = o.hand[2] if o.hand.size()>2 else cards.size()
	var shifts: Array = o.hand[3] if o.hand.size()>3 else []
	var marks: Array = o.hand[4] if o.hand.size()>4 else []
	var gone: Array = o.hand[5] if o.hand.size()>5 else []
	for i in mini(count,cards.size()):
		if i==focus or gone.has(i):
			continue
		var order := marks.find(i)
		var x: int = 14+60*i+(int(shifts[i]) if i<shifts.size() else 0)
		_small(cards[i],x,y-(4 if order>=0 else 0),DIMMED if focus!=-1 and order<0 else 128,o.get("faces",[]).has(i))
		if order>=0:
			_sprite(ICON,0xb608a0,x,y-4,order*16,184,16,16)


func _loose(item: Array) -> void:
	match item[0]:
		"card": _small(item[1],item[2],item[3],item[4],item[5])
		"quad": _card_quad(item[1],item[2],item[3],item[4],item[5] if item.size()>5 else [0,1,2,3],item[6] if item.size()>6 else false)
		"real": _angled(item[1],item[2],item[3],item[4],false,item[5] if item.size()>5 else [])
		"turned": _angled(item[1],item[2],128,item[3],true)
		"shadow": _shadow(item[1],item[3] if item.size()>3 else [1,0,3,2],item[2])
		"big": _swing(item[1],item[2],item[3])
		"flat": _above([0,item[3],false,false,item[1],0],item[2])
		"flip": _flipping(item[1],item[2],item[3],item[4])


# A large card opening like a door: its angle, 4096 to the full turn.
const OPENING := [-1024,-928,-832,-736,-640,-544,-448,-352,-256,-160,-64]


# A used card grows and fades. It is taken away from the table and added
# again, so the brighter of the two remains. Texture steps and dither are
# those of the console's two triangles.
func _dissolve(card: Dictionary, step: int, show: Dictionary) -> void:
	var src := _capture_face(card,false,128,false,true)
	if int(show.get("linger",0)):
		src = _lit(card,show)
	var size := 1.0+step/32.0
	var x0 := floori(160-70*size)
	var y0 := floori(120-98*size)
	var w := floori(160+70*size)-x0
	var h := floori(120+98*size)-y0
	var level := 128-4*step
	if hd:
		var tint := Color.WHITE*(level/128.0)
		tint.a = 1
		for blend in [FMHdList.Blend.SUBTRACT,FMHdList.Blend.ADD]:
			hd.stamp(_captured,Rect2(x0,y0,w,h),tint,blend)
	var first := maxi(0,x0)
	var last := mini(320,x0+w)
	var du := (139<<12)/w
	var dv := (195<<12)/h
	var columns := PackedInt32Array()
	for x in range(first,last):
		columns.append(2+((2048+(x-x0)*du)>>12))
	var matrix: Array = FMRetailTitleScreen.DITHER_MATRIX
	for y in range(maxi(0,y0),mini(240,y0+h)):
		var dst := y*320+first
		var bias := (y&3)*4
		# The lower right triangle counts its rows from the lower edge.
		var upper := (24+((2048+(y-y0)*dv)>>12))*320
		var lower := (24+(((195<<12)+2048+(y-y0-h)*dv)>>12))*320
		var split := x0+w-ceili(float((y-y0)*w)/h)-first
		for i in columns.size():
			var c := src[(upper if i<split else lower)+columns[i]]
			var d: int = matrix[bias+((first+i)&3)]
			var p := pixels[dst+i]
			pixels[dst+i] = maxi(p&31,clampi((((c&31)*level>>4)+d)>>3,0,31))|(maxi((p>>5)&31,clampi((((c>>5&31)*level>>4)+d)>>3,0,31))<<5)|(maxi((p>>10)&31,clampi((((c>>10&31)*level>>4)+d)>>3,0,31))<<10)


# What fades is a picture of the screen, with the light that lay on the card.
func _lit(card: Dictionary, show: Dictionary) -> PackedInt32Array:
	var key := str(card.id)+":lit"
	if not faces.has(key) or (hd and not _prints.has(key)):
		var old := pixels
		var record := hd
		if hd:
			hd = FMHdList.new()
		pixels = _capture_face(card,false,128,false,true).duplicate()
		if hd:
			hd.stamp(_captured,Rect2(2,24,140,196))
		shift = Vector2i(-88,2)
		FMSpellShow.draw(self,show,-3,FMSpellShow.Layer.PANELS)
		shift = Vector2i.ZERO
		faces[key] = pixels
		if hd:
			_prints[key] = FMHdList.capture(hd,Rect2(2,24,140,196))
		hd = record
		pixels = old
	_captured = _prints.get(key)
	return faces[key]


## The bracket around a card. It pulses in the color of its player.
func _frame(at: Vector2i, tick: int) -> void:
	var clut := (0xb830e0 if mover else 0xb83060)+32*int([0,1,2,3,2,1][(tick/6)%6])
	for part in FRAME:
		_sprite(STONE,clut,at.x+part[0],at.y+part[1],part[2],part[3],part[4],part[5],false,128,false,part[6]==1)


const FRAME := [[31,0,176,8,32,8,0],[31,56,208,8,32,8,0],[31,24,176,16,32,16,0],[31,8,176,32,8,16,0],[31,40,176,32,8,16,0],
	[55,8,184,32,8,16,0],[55,40,192,32,8,16,0],[0,0,176,8,32,8,1],[0,8,184,32,8,16,1],[0,40,192,32,8,16,1],[0,56,208,8,32,8,1],[0,24,176,16,32,16,1]]


## The cross-hairs on the other side of the table.
func _sight(at: Vector2i, tick: int) -> void:
	var clut := (0xb830e0 if mover else 0xb83060)+32*int([0,1,2,3,2,1][(tick/6)%6])
	for part in SIGHT:
		_sprite(STONE,clut,at.x+part[0],at.y+part[1],part[2],part[3],part[4],part[5],false,128,false,part[6]==1)


const SIGHT := [[31,0,208,16,32,32,0],[0,0,208,16,32,32,1],[47,32,240,0,16,32,0],[0,32,240,0,16,32,1],
	[31,32,240,32,16,24,0],[16,32,240,32,16,24,1],[31,56,224,48,16,8,0],[16,56,224,48,16,8,1]]


# ---- Moves. Everything below is a function of the field number, traced
# from the original at 60 fields a second.

const DOWN := [[134,90],[131,91],[126,94],[116,99],[104,104],[89,111],[74,118],[59,125],[45,131],[32,137],[23,142],[17,144],[14,146]]
const FLY := [[16,144],[19,142],[25,137],[32,130],[41,122],[52,113],[63,104],[74,94],[85,84],[96,75],[107,66],[116,58],[123,51],[129,46],[134,42]]
## Height of the lower strip while it leaves, and per board while it comes.
const SINK := [175,176,177,180,182,186,189,194,199,204,209,215,221,228,234]
const RAISE := [240,240,234,228,221,215,209,204,199,194,189,186,182,180,177,176,174]
## The same for the upper strip.
const DROP := [116,116,117,119,122,126,131,137,145,153,162,172,182,193,205,216,228]
const CLIMB := [240,240,228,216,205,193,182,172,162,153,145,137,131,126,122,119,116]
const SIGHT_CLIMB := [111,108,104,101,96,93,89,85,83,79,76,72,67,64,60,57,53]
const FRAME_AWAY := [52,63,74,84,95,106,117,127,138,148,159,171,181,192,203,214,225]
const SIGHT_SWAY := [-1,-1,-1,-1,-1,0,0,0,0,-2,-2,-1,-1,0,0,0,0]
const ATTACKER := [[251,221],[245,217],[238,213],[229,207],[219,200],[208,193],[196,185],[183,176],[170,168],[157,159],[145,151],
	[132,142],[119,134],[107,126],[96,119],[86,112],[77,106],[70,101],[64,97],[59,94],[57,92],[56,92]]
const ATTACKER_LEFT := [10,12,13,15,18,20,23,26,29,32,34,38,41,43,46,48,50,52,54,55,55,56]
const DEFENDER := [[16,58],[22,59],[30,60],[39,62],[49,63],[60,65],[72,68],[85,70],[98,72],[112,74],[124,76],
	[138,78],[151,80],[163,82],[174,84],[184,86],[193,88],[201,89],[207,90],[212,91],[214,91],[216,92]]
## A defending card turns upright on the same way.
const RISING := [[7,107,17,56,66,119,76,68],[12,106,25,56,70,121,83,71],[19,106,34,56,77,123,92,73],[27,106,45,57,84,126,102,77],
	[37,105,57,57,92,128,112,80],[47,105,69,58,102,131,124,84],[59,106,83,60,112,135,136,89],[71,106,98,62,123,137,150,93],
	[84,106,113,63,134,140,163,97],[98,107,129,65,146,142,177,100],[110,107,143,66,156,145,189,104],[124,107,159,68,168,147,203,108],
	[137,107,174,70,179,149,216,112],[149,107,188,72,189,151,228,116],[160,107,201,74,198,153,239,120],[171,107,213,76,206,155,248,124],
	[180,107,223,78,214,157,257,128],[189,106,233,79,220,158,264,131],[195,105,241,81,224,158,270,134],[201,104,248,82,227,159,274,137],
	[204,103,252,83,227,158,275,138]]
const HUD_OUT := [0,0,2,5,11,19,29,40,52,64]
const SHRINK := [[0,0,52,0,0,60,52,60],[0,0,51,-1,0,59,51,60],[1,0,50,-1,1,59,50,60],[2,1,49,-2,2,58,49,61],[4,1,48,-2,4,58,48,61],
	[7,1,46,-2,7,58,46,61],[10,1,43,-3,10,58,43,62],[12,2,40,-3,12,57,40,62],[16,2,35,-3,16,57,35,62],[19,2,32,-3,19,57,32,62],[23,2,28,-3,23,57,28,62]]
## A card on the table turns its face up.
const REVEAL := [[-1,2,57,57],[-3,3,58,57],[-4,4,58,57],[-4,5,58,57],
	[16,2,35,-3,16,57,35,62],[8,1,45,-3,8,58,45,62],[1,0,50,-2,1,59,50,61]]
const REVEAL_LIGHT := [93,86,85,95]
## The picture, the figures and the star on its face, then the word of a
## magic card, during the last three fields.
const REVEAL_FACES := [
	[[18,7,33,4,18,37,33,38],[30,48,33,49,30,57,33,57],[30,40,33,40,30,48,33,49],[27,48,30,48,27,56,30,57],[27,40,30,40,27,48,30,48],[24,47,27,48,24,55,27,56],[24,39,27,40,24,47,27,48],[21,47,24,47,21,55,24,55],[21,39,24,39,21,47,24,47],[17,39,21,39,17,54,21,54],[19,39,30,40,19,54,30,57]],
	[[11,7,40,4,11,37,40,38],[34,48,40,48,34,56,40,57],[34,40,40,40,34,48,40,48],[28,48,34,48,28,56,34,56],[28,40,34,40,28,48,34,48],[23,47,28,48,23,55,28,56],[23,39,28,40,23,47,28,48],[17,47,23,47,17,55,23,55],[17,39,23,39,17,47,23,47],[11,39,16,39,11,54,16,55],[14,39,36,40,14,55,36,57]],
	[[7,6,44,5,7,37,44,38],[37,48,44,48,37,56,44,56],[37,40,44,40,37,48,44,48],[29,48,37,48,29,56,37,56],[29,40,37,40,29,48,37,48],[22,47,29,48,22,55,29,56],[22,39,29,40,22,47,29,48],[14,47,22,47,14,55,22,55],[14,39,22,39,14,47,22,47],[6,39,13,39,6,55,13,55],[9,39,39,40,9,55,39,56]],
]
## Left and right edges of the card and its shadow for each space during the
## first three fields. The camera sees the outer ones more from the side.
const RISE_LEFT := [[-4,66,136,205,275],[-2,69,141,213,284],[3,76,149,222,295],[13,86,160,233,306]]
const RISE_RIGHT := [[51,116,182,248,313],[48,112,176,240,304],[42,105,168,230,293],[35,97,160,222,284]]
const RISE_SHADOW := [[[13,56],[75,118],[138,181],[201,244],[263,306]],[[18,50],[81,113],[143,176],[206,238],[269,301]],[[25,42],[88,105],[151,168],[213,230],[276,293]],[[34,34],[97,97],[160,160],[222,222],[285,285]]]
## The same for a card in defence, which lies on its side.
const SIDE := [[1,5,53,53],[0,7,53,53],[-1,7,53,53],[-2,8,52,53],
	[14,53,14,6,38,58,38,1],[5,54,5,5,48,58,48,1],[-2,55,-2,4,54,57,54,2]]
const SIDE_LEFT := [[-8,62,132,203,273],[-7,65,138,210,283],[-1,73,147,221,295],[11,85,160,234,308]]
const SIDE_RIGHT := [[54,119,185,250,315],[52,115,178,242,305],[45,107,169,231,294],[36,98,160,221,283]]
const SIDE_SHADOW := [[[10,58],[73,121],[135,184],[198,246],[261,309]],[[15,53],[78,116],[141,178],[203,241],[266,304]],[[23,44],[86,107],[149,169],[211,232],[274,295]],[[34,34],[97,97],[160,160],[222,222],[285,285]]]
const SIDE_FACES := [
	[[16,48,16,11,29,50,29,9],[32,17,32,8,35,16,35,8],[29,17,29,9,32,17,32,8],[32,25,32,17,35,25,35,16],[29,25,29,17,32,25,32,17],[32,34,32,25,35,34,35,25],[29,34,29,25,32,34,32,25],[32,42,32,34,35,43,35,34],[29,42,29,34,32,42,32,34],[29,51,29,43,35,52,35,44],[]],
	[[9,48,9,11,31,50,31,9],[38,17,38,9,45,17,45,8],[33,17,33,9,38,17,38,9],[38,25,38,17,45,25,45,17],[33,25,33,17,38,25,38,17],[38,34,38,25,45,34,45,25],[33,34,33,25,38,34,38,25],[38,42,38,34,45,42,45,34],[33,42,33,34,38,42,38,34],[33,51,33,43,45,52,45,43],[]],
	[[3,49,3,10,33,50,33,9],[42,17,42,9,50,17,50,9],[35,17,35,9,42,17,42,9],[42,25,42,17,50,25,50,17],[35,25,35,17,42,25,42,17],[42,34,42,25,50,34,50,25],[35,34,35,25,42,34,42,25],[42,42,42,34,50,42,50,34],[35,42,35,34,42,42,42,34],[35,51,35,43,50,51,50,43],[]],
]
## A monster changes between attack and defence.
const TWIST := [[0,0,52,0,0,60,52,60],[-6,5,45,-5,6,64,57,54],[-10,12,38,-8,13,67,61,47],[-13,19,30,-10,21,69,64,40],[-14,27,23,-10,28,69,65,32],
	[-14,34,15,-9,36,68,65,25],[-12,42,8,-6,43,65,63,17],[-9,49,1,-2,50,61,60,10],[-4,56,-4,4,56,56,56,4]]
## A card of the back row comes up to be used, from the fifth space.
const COMING := [[259,113,310,112,259,172,310,173],[259,113,304,110,259,170,304,173],[257,112,296,109,257,169,296,172],
	[251,110,281,106,251,167,281,171],[244,109,261,104,244,164,261,169],[235,106,240,101,235,161,240,166],
	[217,98,224,103,217,163,224,158],[196,95,215,100,196,160,215,155],[173,93,205,97,173,158,205,154],
	[155,91,196,94,155,154,196,151],[143,89,190,92,143,152,190,149],[135,89,186,90,135,150,186,149]]
const OPENED := 303
const DEALT := 65


## The part of a way between a place in the hand and the middle, for the
## first place in the hand. The other places cover the same share of it.
static func _along(index: int, point: Array) -> Vector2i:
	return Vector2i(roundi(lerpf(14+60*index,134,(point[0]-14)/120.0)),point[1])


# How the computer moves a card of its hand: half a wave of 16 fields that
# stops one step before its goal.
static func _drift(from: Vector2i, to: Vector2i, i: int) -> Vector2i:
	if i>15:
		return to
	var wave := roundi(4096*cos(PI*i/16))
	var middle := (from+to)/2
	return middle+(from-middle)*wave/4096


## Where the computer holds up a card, and where that card lies afterwards.
static func held(index: int) -> Vector2i:
	return _drift(Vector2i(14+60*index,146),RAISED,15)


static func laid_back(index: int) -> Vector2i:
	return _drift(held(index),Vector2i(14+60*index,146),15)


## From the button until the card is up, and until it lies in the hand again
## with its back to the other side.
const TAKEN := 17
const COVERED := 51


# The computer's card on its way. It goes up with its empty front, turns its
# back to the player and comes down.
func _considered(card: Dictionary, index: int, k: int) -> Array:
	if k<TAKEN:
		return _shown_at(card,_drift(Vector2i(14+60*index,146),RAISED,maxi(0,k-1)),false)
	var up := held(index)
	var j := k-TAKEN-1
	if j<0 or j>14:
		return _shown_at(card,_drift(up,Vector2i(14+60*index,146),clampi(j-16,0,15)),j>14)
	if j==7:
		return ["none"]
	if j<7:
		return ["real",_moved(NARROW[j],up.x,up.y),card,128,false]
	var c: Array = NARROW[14-j]
	return ["real",_moved([50-int(c[2]),c[3],50-int(c[0]),c[1],50-int(c[6]),c[7],50-int(c[4]),c[5]],up.x,up.y),card,128,true]


func _shown_at(card: Dictionary, at: Vector2i, back: bool, shade := 128) -> Array:
	return ["card",card,at.x,at.y,shade,back]


## Life points count up while the camera flies in.
static func counting(goal: int, field: int) -> int:
	return counted([0,[-1,goal]],field)


## The same in a duel, up or down.
static func counted(run: Array, field: int) -> int:
	var shown: int = run[0]
	var goal := shown
	var next := 1
	for t in range(run[1][0],field+1):
		while next<run.size() and run[next][0]<=t:
			goal = run[next][1]
			next += 1
		var left := absi(goal-shown)
		if left==0 and next>=run.size():
			break
		shown += signi(goal-shown)*(97 if left>=3000 else (47 if left>=1000 else (19 if left>=300 else mini(left,9))))
	return shown


## The same count, seen from another field.
static func later(run: Array, fields: int) -> Array:
	return [run[0]]+run.slice(1).map(func(change): return [change[0]-fields,change[1]])


## Fields in which a scene shows the hand's pointer. Its colours only
## change while it is visible. It leaves before the cards do.
const LETS_GO := 19

static func pointed(clip: Dictionary) -> int:
	match clip.scene:
		"choose": return (20 if clip.get("marks",[]).is_empty() else 18)+_settling(clip.players)
		"leave": return (18 if clip.get("marks",[]).is_empty() else 17)+_calm(clip.players)
		"put","lay": return LETS_GO+_calm(clip.before)
		"gather": return LETS_GO+_calm(clip.players)
	return 0


static func length_of(clip: Dictionary) -> int:
	match clip.scene:
		"opening": return OPENED+DEALT
		"raise": return TAKEN
		"choose": return 18+(0 if not clip.get("marks",[]).is_empty() else COVERED if clip.has("rest") else 13)+_settling(clip.players)
		"leave": return (32 if clip.get("marks",[]).is_empty() else 17)+_calm(clip.players)
		"put": return (52 if clip.has("rest") else 55)+_calm(clip.before)
		"summon": return 72+_settling(clip.players)+(FMSpellShow.WEAKENED if clip.has("show") else 0)
		"lay": return 125+_calm(clip.before)+_settling(clip.players)
		"aim": return 16
		"unaim": return 17
		"strike": return LEAD+58-_alone(clip)
		"settle": return 6
		"down": return 18+_settling(clip.players)
		"reveal","unreveal": return 12
		"twist": return 8
		"use":
			var show: Dictionary = clip.get("show",{})
			return FADES+17+_settling(clip.after)+int(show.get("camera",FMSpellShow.NOTHING))+int(show.get("linger",0))-int(clip.get("skip",26 if clip.from=="hand" else 0))
		"gather": return 37+_calm(clip.players)
		"fetch": return 61
		"climb": return 17
		"descend": return 18
		"trap": return LEAD+ANSWER+8
		"victory": return parting(clip).y+_letters(clip).spin.size()+4
		"around": return LATE+DEALS+13-int(clip.get("early",0))+8*maxi(0,int(clip.drawn)-1)
	return 1


func _place(o: Dictionary, clip: Dictionary, k: int) -> void:
	# The falling half of a summon: from the top of the screen to its space.
	var slot: int = clip.slot
	var row: int = clip.get("row_id",MONSTERS)
	var back: bool = clip.back
	var card: Dictionary = clip.card
	if clip.has("show") and k>=55:
		# A trap turns the equip card around before the camera goes down.
		var e := k-55
		if e<FMSpellShow.WEAKENED:
			o.players = clip.players
			o.view = path("trap")[FMSpellShow.trip(e)]
			o.spell = [clip.show,e]
			o.lifted = FMSpellShow.lifted(clip.show,e)
			return
		k -= FMSpellShow.WEAKENED
	var b := clampi(k-54,0,16)
	_stand(o,"field",k-54)
	o.players = clip.players
	o.low = [RAISE[b],{}]
	if k<55:
		o.lifted = [[0,row,slot]]
	if k<4:
		o.loose = [_shown_at(card,STAR,back)]
	elif k<19:
		var p: Array = Views.rise[slot+5*row][k]
		o.loose = [_shown_at(card,Vector2i(p[0],p[1]),back)]
	elif k>=27 and k<55:
		var under: bool = k<30
		var c := _falling(row,slot,back,FALLS[k-27])
		o.under = [["shadow",_falling(row,slot,back,0),int(Views.shade[k-27]),[1,0,3,2] if back else [0,1,2,3]],
			["quad",c,card,back!=under,(LIGHT if back!=under or under else LIGHT*4/7),[1,0,3,2] if back else [0,1,2,3],under and back]]
	elif k>=70 and not back:
		_turning_up(o,k-70,row,slot,clip.get("face",card) if k>72 else card,false)


# How high a card is above the table while it falls onto it.
const FALLS := [240,240,227,213,199,185,172,159,146,134,122,111,100,90,80,71,63,55,48,42,37,33,30,27,25,24,24,24]
func _falling(row: int, slot: int, back: bool, height: int) -> Array:
	var c := FMTableCamera.card(FMTableCamera.at(713+1024*mover),mover,row,slot,back,false,-height)
	var order := [1,0,3,2] if back else [0,1,2,3]
	var list := []
	for i in order:
		list.append_array([c[i].x,c[i].y])
	return list


const LIGHT := 168
## A trap answers an attack: when the camera leaves for it, and when the two
## large cards open after it is back.
const SPRUNG := 52
## An attack begins with three quiet fields: the cross-hairs go, the panels
## start to leave, both cards stir.
const LEAD := 3
const STIRS := [[[259,227],[257,225],[255,224]],[[8,56],[9,57],[12,57]]]
const STIRS_LEFT := [8,8,9]
const STIRS_RISING := [[2,110,5,58,62,113,65,61],[2,109,7,57,62,115,67,63],[4,108,12,57,63,117,71,66]]
const LYING := [3,112,3,60,63,112,63,60]
const ANSWER := 163


# j: 0 to 6. The card is drawn apart from the others while it turns.
func _turning_up(o: Dictionary, j: int, row: int, slot: int, card: Dictionary, spent: bool) -> void:
	if j>6:
		return
	o.lifted = [[0,row,slot]]
	var c: Array = REVEAL[maxi(j,0)]
	if j==3:
		return
	var y := 113 if row==BACK else 54
	if j>3:
		o.under = [["real",_moved(c,COLUMNS[slot],y),card,DIMMED if spent else 128,false,
			REVEAL_FACES[j-4].map(func(part): return _moved(part,COLUMNS[slot],y))]]
		return
	# Player 2 sees everything one pixel further right, but for three edges.
	var left: int = RISE_LEFT[j][slot]+mover
	var right: int = RISE_RIGHT[j][slot]+(0 if j==2 and slot==2 or j==1 and slot==4 else mover)
	var dark: Array = RISE_SHADOW[j][slot]
	var aside := 0 if j==2 and slot==2 else mover
	o.under = [["shadow",[dark[0]+aside,y+4,dark[1]+aside,y+4,dark[0]+aside,y+57,dark[1]+aside,y+57],0xe7],
		["quad",[left,y+c[0],right,y+c[1],left,y+c[2],right,y+c[3]],card,left>right,REVEAL_LIGHT[j]/(2 if spent else 1)]]


# Camera position on one of the ways to the near views. It arrives with the
# cards lying flat; only the first field of a departure still shows them
# tilted at the end of the way.
func _stand(o: Dictionary, way: String, b: int, leaving := false) -> void:
	o.view = path(way)[clampi(b,0,16)]
	if b>16 or (b==16 and not leaving):
		o.rows = REST[way]
	else:
		o.erase("rows")
	_let_turn(o,b,leaving)


# The cards that lie open turn over next to the still camera.
func _let_turn(o: Dictionary, b: int, leaving: bool) -> void:
	var j := b-16-int(leaving)
	if j>=0 and j<=6:
		o.turn = [j,leaving]
	else:
		o.erase("turn")


## Whether anything lies on the table. The camera then waits before it
## leaves, even if there is nothing to turn over.
static func laden(players: Array) -> bool:
	return players.any(func(player): return not player.get("field",[]).is_empty() or player.get("back_row",[]).any(func(card): return card!=null))


const CALM := 7
static func _calm(players: Array) -> int:
	return CALM if laden(players) else 0


# The cursor appears after the open cards have turned over.
static func _settling(players: Array) -> int:
	return CALM if players.any(func(player): return player.get("field",[]).any(func(item): return not item.get("face_down",false)) \
		or player.get("back_row",[]).any(func(card): return card!=null and card.get("laid_open",false))) else 0


# From the own side of the table to the other one the camera only slides.
const ACROSS := [-119,-108,-97,-86,-75,-62,-51,-40,-30,-20,-9,2,13,24,35,45,56]
const BEHIND := [59,59,59,60,59,59,59,60,59,60,59,59,59,59,59,59,59]
func _between(b: int) -> Array:
	var own := _away(b)+2
	return [own,own+BEHIND[b],ACROSS[b],ACROSS[b]-59,int(b<9)]


# The same for the cursor on its way between the monsters of both players: the
# table moves down by fourteen or fifteen lines a field.
const CROSSING := [54,69,83,97,112,126,140,155,170,184,199,213,227,240,240,240,240]
const FACING := [-61,-61,-61,-61,-58,-44,-30,-16,0,14,28,43,57,71,86,100,114]
const CROSSED := [52,56,59,63,67,71,75,78,83,85,89,93,97,101,104,108,111]
func _crossing(o: Dictionary, b: int) -> void:
	if b<=0 or b>=16:
		_stand(o,"far" if b>0 else "field",STILL)
		return
	o.view = path("far")[b]
	o.rows = [CROSSING[b],CROSSING[b]+59,FACING[b],FACING[b]-59,int(b<7)]


# Left edge of the cross-hairs on their way from one column to another, in
# sixteenths of a column.
const GLIDE := [2,6,10,14,18,22,25,30,33,37,42,45,50,53,57,61,
	65,68,73,76,81,85,88,93,96,100,104,108,112,116,119,124,
	128,131,136,139,144,147,151,155,159,162,167,170,175,179,182,187,
	190,194,198,202,206,210,213,218,222,225,230,233,238,241,245,249,
	253]
func _glide(from: int, to: int, b: int) -> int:
	var at := 16*from+(to-from)*b
	return GLIDE[at]-int(mover==1 and at%8==4)


func _climbing(b: int) -> int:
	return SIGHT_CLIMB[b]+(int({4:1,8:-1,12:1}.get(b,0)) if mover else 0)


func _away(b: int) -> int:
	return 137 if mover and b==8 else FRAME_AWAY[b]


func moment(clip: Dictionary, k: int) -> Dictionary:
	var players: Array = clip.players
	var o := {"view":path("zone")[0],"players":players,"hud":[0,0],"tick":k+int(clip.get("beat",0)),"since":k+int(clip.get("aimed",1)),
		"dots":k+int(clip.get("dots",clip.get("beat",0)))}
	match clip.scene:
		"raise":
			o.low = [174,clip.card]
			o.hand = [146,clip.index]
			o.loose = [_considered(clip.card,clip.index,k)]
			if k==0:
				o.pointer = [clip.index,o.dots]
		"choose","leave":
			var index: int = clip.index
			var marks: Array = clip.get("marks",[])
			# A single card moves down first, marked ones lie there already.
			var wait := 0 if not marks.is_empty() else COVERED if clip.has("rest") else 13
			var calm := _calm(players)
			var b: int = clampi(k-wait,0,16)
			if clip.scene=="choose":
				_stand(o,clip.row,k-wait)
			else:
				_stand(o,clip.row,16+(calm+1 if calm else 0)-k,true)
			o.low = [174,clip.card]
			o.hand = [146,index if marks.is_empty() else CHAIN,players[0].hand.size(),[],marks]
			var point: Array = DOWN[mini(k,12)]
			if clip.scene=="choose":
				o.high = [CLIMB[b]]
				# The pointer comes back a field before the camera moves. The
				# computer's was still there when it took the card.
				if not marks.is_empty() or k==0 and clip.has("rest"):
					o.pointer = [index,o.dots]
				elif k>=wait-1:
					o.pointer = [index,o.dots-wait+2]
			else:
				o.high = [DROP[k] if k<DROP.size() else 240]
				var up := k-18-calm
				point = LIFT[clampi(up,0,13)]
				if up<1 or not marks.is_empty():
					o.pointer = [index,o.dots]
			if marks.is_empty():
				o.loose = [_considered(clip.card,index,k) if clip.has("rest") else _shown_at(clip.card,_along(index,point),clip.back)]
		"put","lay":
			var zone: bool = clip.scene=="lay"
			var calm := _calm(clip.before)
			var sink: int = k-21-calm
			var fly: int = k-38-calm
			var index: int = clip.index
			var marks: Array = clip.get("marks",[])
			if zone and k>=53+calm:
				_place(o,clip,k-53-calm)
				return o
			o.players = clip.before
			if k==0:
				o.frame = Vector2i(FRAMES[clip.slot],53)
			_stand(o,"zone" if zone else "place",16+(calm+1 if calm else 0)-k,true)
			o.high = [DROP[k] if k<DROP.size() else 240]
			if sink<SINK.size():
				var y: int = SINK[sink] if sink>=0 else 174
				o.low = [y,clip.card]
				o.hand = [y-28,index if marks.is_empty() else CHAIN,o.players[0].hand.size(),[],marks]
				if k<LETS_GO+calm:
					o.pointer = [index,o.dots]
			if marks.is_empty():
				var at := _along(index,FLY[mini(fly,14)]) if fly>=0 else Vector2i(14+60*index,146)
				if clip.has("rest"):
					at = _drift(clip.rest,STAR,fly+1 if fly<14 else 16) if fly>=0 else clip.rest
				o.loose = [_shown_at(clip.card,at,clip.back)]
		"gather":
			_gather(o,clip,k)
		"fetch":
			_fetch(o,clip,k)
		"climb":
			# The cross-hairs rise from an equip card to the first monster space.
			_stand(o,"field" if k<8 else "place",STILL)
			o.low = [174,{}]
			o.high = [CLIMB[k],clip.get("under",{})]
			o.frame = Vector2i(FRAMES[clip.slot],111 if k<8 else 112)
			o.sight = Vector2i(_glide(clip.slot,0,k),_climbing(k))
		"descend":
			_stand(o,"place" if k<9 else "field",STILL)
			o.low = [174,{}]
			o.high = [DROP[k] if k<DROP.size() else 240,clip.get("under",{})]
			o.frame = Vector2i(FRAMES[clip.slot],112 if k<9 else 111)
			o.sight = Vector2i(_glide(clip.column,clip.slot,mini(k,16)),_climbing(16-mini(k,16)))
		"summon":
			_place(o,clip,k)
		"aim":
			var b := k+1
			o.view = path("aim")[b]
			o.rows = _between(b)
			o.low = [174,clip.card,true]
			o.high = [CLIMB[b],clip.get("other",{})]
			o.frame = Vector2i(FRAMES[clip.slot],_away(b))
			o.sight = Vector2i(_glide(clip.slot,clip.column,b),53+SIGHT_SWAY[b]-int(mover==1 and b in [4,8,12]))
		"unaim":
			var b := maxi(0,15-k)
			o.view = path("aim")[b]
			o.rows = _between(b)
			o.low = [174,clip.card,true]
			if k<16:
				o.high = [DROP[k+1],clip.get("other",{})]
			o.frame = Vector2i(FRAMES[clip.slot],_away(b))
			o.sight = Vector2i(_glide(clip.slot,clip.column,b),53+SIGHT_SWAY[b]-int(mover==1 and b in [4,8,12]))
		"strike","trap":
			_charge(o,clip,k)
		"settle":
			_stand(o,"field",k+19)
			o.low = [174,{}]
			_turning_up(o,k+3,MONSTERS,clip.slot,clip.card,true)
		"down":
			_stand(o,"field",k)
			o.low = [RAISE[clampi(k,0,16)],{}]
		"reveal","unreveal":
			var j: int = k if clip.scene=="reveal" else 11-k
			_stand(o,"field",STILL)
			o.lifted = [[0,BACK,clip.slot]]
			o.shade = maxi(32,120-8*j)
			o.ground = 128-8*j
			o.low = [174,{}]
			o.loose = [_coming(clip.card,clip.slot,j,clip.get("open",false))]
		"twist":
			var j: int = 8-k if clip.defending else k
			_stand(o,"field",STILL)
			o.lifted = [[0,MONSTERS,clip.slot]]
			o.low = [174,clip.card,true]
			o.under = [["turned",_moved(TWIST[j],COLUMNS[clip.slot],54),clip.card,clip.back]]
			o.frame = Vector2i(FRAMES[clip.slot],52)
			o.sides = o.frame
			o.arrow = clip.get("arrow",o.tick)
		"use":
			_use(o,clip,k)
		"around":
			_around(o,clip,k)
		"opening":
			_open(o,clip,k)
	# A player's pointer is there a field before the hand can be used.
	if clip.scene in ["around","opening"] and k==length_of(clip)-1 and not (single and mover==1):
		o.pointer = [0,0]
	return o


# With no other card on the table than the two that fight, the camera has
# nothing to wait for and starts two fields sooner. The strips do not.
static func _alone(clip: Dictionary) -> int:
	var others := -1-int(int(clip.target)>=0)
	for player in clip.players:
		others += player.get("field",[]).size()
		others += player.get("back_row",[]).filter(func(card): return card!=null).size()
	return 0 if others>0 else 2


# Both cards leave the table and meet as the camera goes back up.
func _charge(o: Dictionary, clip: Dictionary, tick: int) -> void:
	var k := tick-LEAD
	var c := k+(_alone(clip) if clip.scene=="strike" else 0)
	var lifted := [[0,MONSTERS,clip.slot]]
	if clip.target>=0:
		lifted.append([1,MONSTERS,clip.target])
	o.lifted = lifted
	o.view = path("aim")[16] if c<24 else path("strike")[mini(c-23,16)]
	var door := c-50
	if clip.scene=="trap":
		door = k-ANSWER
		if k>=SPRUNG:
			o.view = path("trap")[FMSpellShow.trip(k-SPRUNG)]
			o.spell = [clip.show,k-SPRUNG]
			o.lifted = lifted+FMSpellShow.lifted(clip.show,k-SPRUNG)
	if c<23:
		o.rows = REST.target
		_let_turn(o,39-c,true)
	if k<6:
		o.hud = [HUD_OUT[k+4],HUD_OUT[k+3]]
	else:
		o.erase("hud")
	if k<14:
		o.high = [DROP[k+3],clip.get("other",{})]
	if k<16:
		o.frame = Vector2i(FRAMES[clip.slot],225)
	if k-17<SINK.size():
		o.low = [SINK[k-17] if k>=17 else 174,clip.card,true]
	var both := [clip.fighters[0],clip.fighters[1]]
	o.loose = []
	o.under = []
	for side in 2:
		var card: Dictionary = both[side]
		if door>=0 and not clip.shown[side].is_empty():
			o.loose.append(["big",clip.shown[side],80+160*side,DOOR[door] if door<8 else 0])
			continue
		if card.is_empty():
			continue
		var back: bool = clip.backs[side]
		var goal := 56+160*side
		if c<41:
			var p: Array = [ATTACKER,DEFENDER][side][mini(k,21)] if k>=0 else STIRS[side][tick]
			var from := 259 if side==0 else 8
			var start: int = COLUMNS[clip.slot if side==0 else clip.column]
			var across := lerpf(start,goal,float(p[0]-from)/(goal-from))
			var x := roundi(across) if k>=0 else floori(across)
			if side==0:
				x = roundi(lerpf(ATTACKER_LEFT[mini(k,21)] if k>=0 else STIRS_LEFT[tick],p[0],clip.slot/4.0))
			if side==1 and k<21 and clip.get("defending",false):
				o.under.append(["turned",_moved(RISING[k] if k>=0 else STIRS_RISING[tick],x-int(p[0]),0),card,back])
			else:
				o.under.append(_shown_at(card,Vector2i(x,p[1]),back))
		elif c<48:
			var w: Array = NARROW_DIGITS[c-41]
			o.loose.append(["real",_moved(NARROW[c-41],goal,92),card,128,back,
				[[goal+w[0],107,goal+26,106,goal+w[0],122,goal+26,123],[goal+26,106,goal+w[1],106,goal+26,123,goal+w[1],123]]])


# The cards to combine stay where they are on the screen while the camera
# goes back up, and turn their faces before they fly together.
func _gather(o: Dictionary, clip: Dictionary, k: int) -> void:
	var marks: Array = clip.get("marks",[])
	var order: Array = clip.order
	var focus: int = order[0] if marks.is_empty() else CHAIN
	var calm := _calm(clip.players)
	_stand(o,"place",16+(calm+1 if calm else 0)-k,true)
	o.high = [DROP[k] if k<DROP.size() else 240,clip.get("under",{})]
	if k==0:
		o.frame = Vector2i(FRAMES[clip.space],53)
	var sink := k-21-calm
	if k<LETS_GO+calm:
		o.pointer = [clip.index,o.dots]
	o.loose = []
	if clip.slot>=0:
		o.lifted = [[0,MONSTERS,clip.slot]]
		o.under = [_turning_over(clip.monster,Vector2i(COLUMNS[clip.slot],55),clip.monster_back,sink+1)]
	if sink<SINK.size():
		var y: int = SINK[sink] if sink>=0 else 174
		o.low = [y,clip.card]
		o.hand = [y-28,focus,o.players[0].hand.size(),[],marks if sink<0 else [],order if sink>=0 else []]
	if sink>=0 or marks.is_empty():
		for i in order.size():
			var at := Vector2i(14+60*int(order[i]),142 if order.size()>1 else 146)
			o.loose.append(_turning_over(clip.cards[i],clip.get("rest",at),clip.back,sink+1,true))


# j: 0 to 14, one field each. The card turns about its middle. In the hand
# even an open card shows the other player no more than its number.
func _turning_over(card: Dictionary, at: Vector2i, back: bool, j: int, numbered := false) -> Array:
	var turns := back or numbered
	var covered: bool = turns and j<7
	var face: Dictionary = card.get("cover",card) if covered else card
	if j<0:
		return ["flat",face,at,back]
	if not turns or j>14:
		return _shown_at(face,at,back and covered)
	if j<7:
		var w: Array = NARROW_DIGITS[j]
		return ["real",_moved(NARROW[j],at.x,at.y),face,128,back,
			[_moved([w[0],15,26,14,w[0],30,26,31],at.x,at.y),_moved([26,14,w[1],14,26,31,w[1],31],at.x,at.y)]]
	if j==7:
		return ["none"]
	var c: Array = NARROW[14-j]
	return ["real",_moved([50-int(c[2]),c[3],50-int(c[0]),c[1],50-int(c[6]),c[7],50-int(c[4]),c[5]],at.x,at.y),face,128,false,
		NARROW_FACES[j-8].map(func(part): return _moved(part,at.x,at.y))]


# The same with an equip card from the back row and the monster it is for.
func _fetch(o: Dictionary, clip: Dictionary, k: int) -> void:
	_stand(o,"place",42-k,true)
	o.lifted = [[0,MONSTERS,clip.slot],[0,BACK,clip.equip_slot]]
	o.high = [DROP[k],clip.get("under",{})] if k<DROP.size() else [240]
	if k<19:
		o.frame = Vector2i(FRAMES[clip.equip_slot],112)
	if k-20<SINK.size():
		o.low = [SINK[k-20] if k>=20 else 174,{}]
	o.under = []
	for row in 2:
		o.under.append(_turning_over(clip.equip if row else clip.monster,
			Vector2i(COLUMNS[clip.equip_slot if row else clip.slot],114 if row else 55),row==1 or clip.monster_back,k-45))


const NARROW_DIGITS := [[15,38],[15,38],[16,36],[18,35],[19,33],[21,30],[23,28]]


# A card of the back row on its way to the middle.
func _coming(card: Dictionary, slot: int, j: int, open: bool) -> Array:
	var c: Array = COMING[j]
	var share: float = (285.0-(c[0]+c[2])/2.0)/125.0
	return ["real",_moved(c,roundi((COLUMNS[slot]-259)*(1.0-share)),0),card,128,j<6 and not open]


# A magic or trap card is used: back up to the hand view, the card opens
# large, grows and fades, does its work, and the camera returns to the table.
func _use(o: Dictionary, clip: Dictionary, k: int) -> void:
	var hand: bool = clip.from=="hand"
	var t := k+int(clip.get("skip",26 if hand else 0))
	var low := k-4 if hand else t-17
	var show: Dictionary = clip.get("show",{})
	var linger := int(show.get("linger",0))
	var comes: bool = clip.get("comes",false)
	o.lifted = [[0,BACK,clip.slot]] if clip.from=="back" else []
	if clip.from=="back":
		# The computer does not wait until its card is up.
		_stand(o,"field",39-t-int(comes),true)
		low += int(comes)
		if t<13 and not comes:
			o.shade = mini(128,32+8*t)
			o.ground = 32+8*maxi(0,t-1)
	if low<SINK.size():
		var y: int = SINK[low] if low>=0 else 174
		o.low = [y,clip.card if hand else {}]
		if hand:
			o.hand = [y-28,clip.index]
	var place: Vector2i = clip.get("at",RAISED)
	if comes and k<COMING.size():
		o.loose = [_coming(clip.card,clip.slot,k,clip.get("open",false))]
	elif t<69:
		o.loose = [_shown_at(clip.card,place,false)]
	elif t<79:
		o.loose = [["real",_moved(SHRINK[t-68],place.x,place.y),clip.card,128,false]]
	elif t<FADES-1+linger:
		o.loose = [["big",clip.shown,160,OPENING[t-79] if t<90 else 0]]
	elif t<FADES+31+linger:
		o.fading = [clip.shown,t-FADES+1-linger,show]
	var s := t-FADES-linger
	var camera := int(show.get("camera",FMSpellShow.NOTHING))
	if s>=camera:
		o.players = clip.after
		o.lifted = []
		_stand(o,clip.get("to","field"),s-camera+1)
		o.low = [RAISE[clampi(s-camera+1,0,16)],{}]
		if s<camera+int(show.get("tail",0)) and clip.get("to","field")=="field":
			o.spell = [show,s]
	elif s>=-linger and not show.is_empty():
		o.spell = [show,s]
		o.ground = FMSpellShow.ground(show,s)
		o.lifted = o.lifted+FMSpellShow.lifted(show,s)
		var trip: int = s-int(show.get("leave",camera))
		if trip>=0 and trip<FMSpellShow.TRIP:
			o.view = path("trap")[FMSpellShow.trip(trip)]


## The field in which a large card begins to fade.
const FADES := 124
## The turn changes a moment after the button.
const LATE := 5
## The first new card comes, counted from then on. The next ones follow
## every eight fields.
const DEALS := 93


func _around(o: Dictionary, clip: Dictionary, k: int) -> void:
	# The camera leaves sooner if the table is empty.
	k -= LATE
	var sunk := k
	k += int(clip.get("early",0))
	if k<24:
		# On an empty table the camera starts before the strip.
		_stand(o,"over" if clip.get("far",false) else "field",22-sunk-(CALM+1 if clip.get("early",0) else 0),true)
	if sunk<0:
		o.low = [174,clip.get("card",{}),true]
		if clip.has("frame"):
			o.frame = clip.frame
			if clip.has("arrow_at"):
				o.sides = clip.frame
				o.arrow = LATE+sunk+int(clip.arrow_at)
		return
	if k<74:
		if k<25:
			if k==24:
				_stand(o,"over" if clip.get("far",false) else "field",0,true)
			if sunk<SINK.size():
				o.low = [SINK[sunk],clip.get("card",{}),true]
		else:
			o.view = path("turn")[mini(k-24,48)]
		return
	o.players = clip.after
	var kept: int = clip.after[0].hand.size()-int(clip.drawn)
	var y: int = RAISE[clampi(k-74,0,16)]
	var shifts := []
	var count := kept
	for i in clip.after[0].hand.size():
		var t: int = k-DEALS-8*(i-kept)
		shifts.append(0 if i<kept else SLIDE[clampi(t,0,11)])
		if i>=kept and t>=0:
			count = i+1
	o.low = [y,{}]
	if k>74:
		o.hand = [y-28,-1,count,shifts]
	o.remaining = clip.after[0].hand.size()-mini(clip.after[0].hand.size(),kept+maxi(0,1+floori((k-DEALS+1)/8.0)))


func _open(o: Dictionary, clip: Dictionary, k: int) -> void:
	var cards: Array = clip.players[0].hand
	o.remaining = cards.size()
	if k<OPENED:
		o.view = path("opening")[mini(k,300)]
		var count := []
		for player in clip.players:
			var copy: Dictionary = player.duplicate()
			copy.life_points = counting(int(player.life_points),k)
			count.append(copy)
		o.players = count
		return
	var t := k-OPENED
	var shifts := []
	for i in cards.size():
		shifts.append(SLIDE[clampi(t-20-8*i,0,11)])
	o.low = [[240,234,228,221,215,209,204,199,194,189,186,182,180,177,176,174][mini(t,15)],{}]
	var visible_hand := 0 if t<20 else clampi(1+(t-20)/8,0,cards.size())
	o.hand = [146,-1,visible_hand,shifts]
	o.remaining = cards.size()-(0 if t<19 else clampi(1+(t-19)/8,0,cards.size()))


## Any clip can be drawn on a worker thread, in any order.
func clash(clip: Dictionary, frame: int) -> Image:
	mover = clip.get("mover",mover)
	terrain = clip.get("terrain",terrain)
	tally = clip.get("tally",{})
	tally_at = frame-(IMPACT.held(clip,frame) if clip.kind=="battle" else 0)
	if clip.kind!="table":
		_battle = clip
		return super(clip,frame)
	if clip.scene=="victory":
		_victory(clip,frame)
		return image()
	var early := int(clip.get("early",0))
	swapping = clip.scene=="around" and frame+early-LATE==73
	if clip.scene=="around" and frame+early-LATE>=74:
		mover = 1-mover
	if clip.scene=="use" and clip.has("next_terrain") and frame+int(clip.get("skip",26 if clip.from=="hand" else 0))>=FADES+int(clip.get("show",{}).get("white",31)):
		terrain = clip.next_terrain
	compose(moment(clip,frame))
	return image()


# ---- Scenes shared with the one-player duel, on this table.

var _battle := {}


func twin() -> FMBattleRaster:
	var copy := super() as FMVersusRaster
	copy.mover = mover
	copy.single = single
	return copy


# Life points may still be running while cards combine.
func merging(clip: Dictionary, frame: int) -> Image:
	tally = clip.tally
	tally_at = frame+clip.tally_since
	return super(clip,frame)


func _scene(state: Dictionary, skip := -1) -> void:
	var lifted: Array = state.get("lifted",[]).duplicate()
	if skip>=0 and skip<5:
		lifted.append([0,MONSTERS,skip])
	elif skip>=10:
		lifted.append([0,BACK,skip-10])
	table(path("zone")[0],state.players,lifted)


# Where the two fighters left the table.
func _camera(_index: int) -> void:
	table(path("strike")[16],_battle.players,_battle.get("lifted",[]))


func pan_back(clip: Dictionary, t: int) -> bool:
	var o := {"view":0,"players":clip.after}
	_stand(o,"field",t-2)
	if clip.get("revealed",-1)>=0:
		# It lies there with its empty front up until the camera has arrived.
		if t>=18:
			_turning_up(o,t-18,MONSTERS,clip.revealed,clip.fighter,true)
	compose(o)
	IMPACT._dim(self,255-12*(t+1))
	if IMPACT.PANEL[t]<66:
		_strip({},IMPACT.PANEL[t])
	return true


func _material(place: int, marks: bool) -> Vector2i:
	if place>=0:
		return super(place,marks)
	return Vector2i(COLUMNS[-place-1],55) if place>-10 else Vector2i(COLUMNS[-place-11],113)


# ---- What a player sees while choosing.

## One field while the game waits. `age` counts from the start of the
## phase, `tick` runs on through all of them.
func standing(v: Dictionary) -> Image:
	mover = v.mover
	terrain = v.terrain
	tally = v.get("tally",{})
	tally_at = v.get("tally_at",0)
	var players: Array = v.players
	var hand: Array = players[0].hand
	var index: int = v.get("selected",0)
	var card: Dictionary = v.get("card",{})
	var o := {"view":path("zone")[0],"players":players,"hud":[0,0],"tick":v.tick,"since":v.get("since",v.tick)}
	match v.phase:
		"hand":
			o.low = [174,card]
			o.hand = [146,-1,hand.size(),[],v.get("marks",[])]
			o.pointer = [index,v.get("dots",v.tick)]
		"lift","flip","turn","lower":
			o.low = [174,card]
			o.hand = [146,index]
			if v.phase=="lift" or v.phase=="lower":
				var way: Array = LIFT if v.phase=="lift" else DOWN
				o.loose = [_shown_at(card,_along(index,way[clampi(v.age,0,way.size()-1)]),false)]
				if v.phase=="lower" and v.age==12:
					o.pointer = [index,v.get("dots",0)+1]
			else:
				o.loose = [_raised(v,card)]
			if v.arrows>=0:
				o.turning = v.arrows
		"zone","place":
			var marks: Array = v.get("marks",[])
			_stand(o,v.phase,STILL)
			o.low = [174,card]
			o.high = [116,v.get("under",{})]
			o.hand = [146,index if marks.is_empty() else CHAIN,hand.size(),[],marks]
			if marks.is_empty():
				o.loose = [_shown_at(card,v.get("rest",Vector2i(14+60*index,146)),v.back)]
			o.pointer = [index,v.get("dots",v.tick)]
			o.frame = v.frame
		"mount":
			_stand(o,"place",STILL)
			o.low = [174,{}]
			o.high = [116,v.get("under",{})]
			o.frame = Vector2i(FRAMES[v.slot],112)
			o.sight = v.frame
		"guardian":
			o.loose = [_shown_at(card,STAR,v.back)]
			o.box = ["guardian",v.choice,v.get("clock",v.age),v.stars]
			o.lifted = v.get("lifted",[])
		"table":
			_crossing(o,v.get("across",0))
			o.low = [174,card,true]
			o.frame = v.frame
			if v.get("sides",false):
				o.sides = v.frame
				o.arrow = v.get("arrow",v.tick)
		"target":
			o.view = path("aim")[16]
			o.rows = REST.target
			o.low = [174,card,true]
			o.high = [116,v.get("under",{})]
			o.frame = Vector2i(FRAMES[v.slot],225)
			o.sight = v.frame
			if v.has("struck"):
				var hit: Array = v.struck
				var x: int = COLUMNS[hit[3]]
				o.cover = ["turned",_moved(LYING,x-8,0),hit[0],hit[1]] if hit[2] else _shown_at(hit[0],Vector2i(x,55),hit[1])
		"raised":
			_stand(o,"field",STILL)
			o.lifted = [[0,BACK,v.slot]]
			o.shade = 32
			o.ground = 32
			o.low = [174,{}]
			o.loose = [_raised(v,card)]
			o.turning = v.arrows
	if v.has("asked"):
		o.box = ["quit",v.asked,v.get("clock",v.age)]
	if v.has("still"):
		o.still = v.still
	compose(o)
	return image()


# The card in the middle, at rest or turning over.
func _raised(v: Dictionary, card: Dictionary) -> Array:
	if v.turning<0 or v.turning>=7:
		return _shown_at(card,RAISED,not v.face_up)
	return ["flip",card,v.turning,v.face_up,v.get("backwards",false)]


# The two digits of a hidden card in each step of FLIP.
const FLIP_DIGITS := [[[149,105,160,104,149,120,160,121],[160,104,172,104,160,121,172,121]],
	[[152,105,160,104,152,120,160,121],[160,104,169,104,160,121,169,121]],
	[[155,105,160,104,155,120,160,121],[160,104,164,104,160,121,164,121]],[],
	[[154,104,160,105,154,121,160,121],[160,105,163,105,160,121,163,120]],
	[[151,104,160,105,151,121,160,121],[160,105,168,105,160,121,168,120]],
	[[148,104,160,105,148,121,160,121],[160,105,171,105,160,121,171,120]]]


# Right turns a card the other way round than left.
func _flipping(card: Dictionary, step: int, face_up: bool, backwards: bool) -> void:
	if not card.get("hidden",false):
		_turn_card(card,step,face_up,backwards)
		return
	var e: Array = FLIP[6-step if backwards else step]
	if e.is_empty():
		return
	var back := face_up if step<3 else not face_up
	_angled([e[0],e[2],e[1],e[3],e[0],e[4],e[1],e[5]],card,128,back,false,FLIP_DIGITS[6-step if backwards else step])


## Light of a highlighted line: 63 steps up and down, two per field. The
## counter behind it never starts again.
static func pulse(age: int) -> int:
	var k := (96+age)&127
	return 128+2*(k if k<64 else 127-k)


# The dark panel behind a question, brightest at its edges.
func _box(box: Array) -> void:
	var quit: bool = box[0]=="quit"
	var outer := [120,200] if quit else [72,248]
	var inner := [112,208] if quit else [64,256]
	var rows := [80,106,132] if quit else [102,134,166]
	surface_base = -1
	subtract_texture = true
	for y in [rows[2],rows[0]]:
		var t := [0,outer[0],y,0,0,0xa0,outer[1],y,0,0,0xa0,inner[0],rows[1],0,0,0x80,inner[1],rows[1],0,0,0x80]
		_triangle(t,1,6,11,-1,128,-1,-2)
		_triangle(t,6,11,16,-1,128,-1,-2)
	subtract_texture = false
	if quit:
		text("QUIT DUEL?",120,90)
		text("NO",128,102)
		text("YES",128,114)
	else:
		text("SELECT A GUARDIAN STAR",72,112)
		for i in 2:
			_star(str(box[3][i]),120,126+16*i)
			text(str(box[3][i]).capitalize(),144,128+16*i)
	var middle := pulse(box[2])
	var lit := [102,110,114] if quit else [126,142,142]
	var step := 12 if quit else 16
	colored = true
	additive = true
	for y in [lit[2],lit[0]]:
		if y!=lit[1]:
			var t := [0]
			for edge in [y,lit[1]]:
				for x in outer:
					t.append_array([x,edge+step*int(box[1]),0,0,(middle if edge==lit[1] else middle/4)*257])
			_triangle(t,1,6,11,-1,128,-1,-5)
			_triangle(t,6,11,16,-1,128,-1,-5)
	additive = false
	colored = false


# ---- The end: letters fly in along fixed paths and turn away again.

const WIN_PAGE := 0xedd800
const HEAD := 0xee5a00
const TRAIL := 0xee5b00
## Texture corner and width of 1, P, W, I, N, ! and 2.
const GLYPHS := [[128,0,24],[192,0,40],[0,48,48],[48,48,16],[64,48,40],[104,48,16],[152,0,40]]
## Fields from the last blow to the first letter, and how long they stay.
const LETTERS := 166
const HOLD := 313
const HUD_LEAVES := [0,0,0,0,1,1,2,3,4,5,7,9,11,13,16,19,22,25,28,32,35,39,43,47,51,55,59,63,66,70,76]
static var _win := {}


static func _unpack(file: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(file)
	return JSON.parse_string(b.slice(8).decompress(b.decode_u32(4),FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())


## The letters of one ending: 1P WIN!, 2P WIN!, YOU WIN! or YOU LOSE.
static func _letters(clip: Dictionary) -> Dictionary:
	_guard.lock()
	if _win.is_empty():
		_win = _unpack("res://controls/solo_letters.fmfx")
		var both := _unpack("res://controls/win_letters.fmfx")
		for winner in 2:
			var film := {"first":LETTERS,"hold":HOLD,"spin":both.spin,"paths":both.paths.slice(0,6),"glyphs":GLYPHS.slice(0,6)}
			if winner:
				film.paths[0] = both.paths[6]
				film.glyphs[0] = GLYPHS[6]
			_win[str(winner)] = film
	_guard.unlock()
	return _win[clip.get("letters",str(int(clip.winner)))]


## The fields between which a button sends the letters away.
static func parting(clip: Dictionary) -> Vector2i:
	var film := _letters(clip)
	var there: int = int(film.first)+film.paths[0].size()-1
	return Vector2i(there,there+int(film.hold))


func _victory(clip: Dictionary, k: int) -> void:
	var o := {"view":path("zone")[0],"players":clip.players}
	compose(o)
	if k<21 and not clip.get("bright",false):
		IMPACT._dim(self,255-12*(k+1))
	# The panels are lit from the start.
	var slide: int = HUD_LEAVES[mini(k,HUD_LEAVES.size()-1)]
	if slide<76:
		# Their numbers follow one field behind, also when they have just come
		# back from a fight.
		var lag: int = HUD_LEAVES[clampi(k-1,0,HUD_LEAVES.size()-1)] if k or clip.get("bright",false) else 5
		_hud(o.players,0,0,slide,lag)
	var film := _letters(clip)
	var t := k-int(film.first)
	var rest: int = film.paths[0].size()-1
	var turn := t-rest-int(film.hold)
	if t<0 or turn>=film.spin.size():
		return
	var blue := int(clip.letters=="lose") if clip.has("letters") else int(clip.winner)
	var glyphs: Array = film.glyphs
	surface = wa
	surface_base = WIN_PAGE
	if turn>=0:
		for i in glyphs.size():
			var e: Array = film.spin[turn][i]
			var g: Array = glyphs[i]
			if i==0 and blue and not clip.has("letters"):
				# The 2 is wider and turns about its own middle.
				e = [131-(133-int(e[0]))*20/12,e[1],140+(int(e[2])-133)*20/12,e[3],e[4],e[5]]
			var q := [HEAD+32*blue,e[0],e[1],g[0],g[1],128,e[2],e[3],g[0]+g[2]-1,g[1],128,
				e[0],e[4],g[0],g[1]+47,128,e[2],e[5],g[0]+g[2]-1,g[1]+47,128]
			_triangle(q,1,6,11)
			_triangle(q,6,11,16)
	surface = PackedByteArray()
	surface_base = -1
	if turn>=0:
		return
	for age in range(17,1,-1):
		var drop := t-age
		if drop<0 or drop%2==0:
			continue
		for i in glyphs.size():
			var at: Variant = film.paths[i][mini(drop,rest)]
			var level := 128-8*(age-1)
			if at==null or level<=0 or drop>=rest:
				continue
			var g: Array = glyphs[i]
			_sprite(WIN_PAGE,TRAIL+32*blue,at[0],at[1],g[0],g[1],g[2],48,false,level,false,false,128,true,true)
	for i in glyphs.size():
		var at: Variant = film.paths[i][mini(t,rest)]
		if at!=null:
			var g: Array = glyphs[i]
			_sprite(WIN_PAGE,HEAD+32*blue,at[0],at[1],g[0],g[1],g[2],48)
