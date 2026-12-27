extends "res://controls/deck_raster.gd"

## Main menu, TRADE. Both chests side by side, traced from the USA disc.
const BLUE := 0xb61040
const RED := 0xb610c0
const FADED := 0xb61080
const DIM_WHITE := 0xb605a0
const BOX := BASE+160
const SORTS := [[176,64],[192,64],[208,64],[224,64],[240,64],[208,112]]
const PAD := {"cross":[16,128],"circle":[64,128],"square":[48,128]}
const OPTIONS := [["EXECUTE TRADE",108,78],["RE-SELECT",124,102],["RETURN TO TITLE",100,126]]


## One side of the page:
## rows: [card or {}, remaining copies] for the seven visible lines
## stats, row, sort, picks: [card…], settled, pulse
func side(player: int, view: Dictionary) -> void:
	var x := 160*player
	_tile(x,9,184+32*player,104,32,24,BASE+32)
	_tile(x+77,10,40,32,88,24)
	_tile(x+21,10,72,32,56,24,BASE,128,true)
	for r in 7:
		var y := 33+22*r
		var v := 56 if r==0 else 104
		if view.stats:
			# Player 2's columns are one pixel off, like the original.
			_tile(x-2,y,0,v,72,24)
			_tile(x+(69 if player else 70),y,48,128 if r==0 else 152,56,24)
			_tile(x+125,y,0 if r==0 else 40,176,40,24)
		else:
			_tile(x-2,y,0,v,96,24)
			_tile(x+94,y,40,v,56,24)
			_tile(x+150,y,224 if r==0 else 240,24,16,24)
	_tile(x-2,181,128,40,8,8)
	_tile(x+22,181,144,40,8,8)
	if view.stats:
		for at in ([65,85,126] if player else [66,86,126]):
			_tile(x+at,181,144,40,8,8)
	for part in [[0,32,40],[40,40,32],[72,40,32],[104,40,16],[120,40,40]]:
		_tile(x+part[0],189,part[1],224,part[2],32)


func highlight(player: int, view: Dictionary) -> void:
	var x := 160*player+30
	var y: int = 36+22*view.row
	var ink := BASE+64
	_tile(x,y,0,200,64,24,ink,view.pulse)
	_polygon(SHEET,[ink,x+64,y,63,200,view.pulse,x+127,y,0,200,view.pulse,x+64,y+24,63,224,view.pulse,x+127,y+24,0,224,view.pulse])


# A shaded quad. The console dithers these, unlike plain sprites.
func _polygon(page: int, t: Array) -> void:
	surface = wa
	surface_base = page
	_triangle(t,1,6,11)
	_triangle(t,6,11,16)
	surface = PackedByteArray()
	surface_base = -1


func _shaded(clut: int, x: int, y: int, u: int, v: int, size: int, shade: int) -> void:
	_polygon(ICON,[clut,x,y,u,v,shade,x+size,y,u+size,v,shade,x,y+size,u,v+size,shade,x+size,y+size,u+size,v+size,shade])


func offers(player: int, picks: Array) -> void:
	for i in range(picks.size()-1,-1,-1):
		var at := Vector2i(160*player+12+28*(i%5),188+17*(i/5))
		var kind := type_index(picks[i])
		var ink: int = 0xb608c0+32*{20:1,23:1,21:2,22:3}.get(kind,0)
		_shaded(ink,at.x+4,at.y,0,200,16,128)
		var number := "%03d"%int(picks[i].get("retail_id",0))
		for j in 3:
			_shaded(WHITE,at.x+8*j,at.y+4,128+8*int(number[j]),112,8,255)


func _small_number(value: int, right: int, y: int, digits := 1, ink := WHITE, shade := 128) -> void:
	while digits>0 or value>0:
		_sprite(ICON,ink,right,y,128+8*(value%10),112,8,8,false,shade)
		right -= 8
		value /= 10
		digits -= 1


func contents(player: int, view: Dictionary) -> void:
	var x := 160*player
	for i in SORTS.size():
		_sprite(ICON,0xb60620+32*i,x+36+20*i,13,SORTS[i][0],SORTS[i][1],16,16,false,128 if i==view.sort else 32)
	for r in 7:
		var row: Array = view.rows[r]
		if row[0].is_empty():
			continue
		var card: Dictionary = row[0]
		var left: int = row[1]
		var y := 41+22*r
		var ink := WHITE if left else DIM_WHITE
		_small_number(int(card.get("retail_id",0)),x+18,y,3,ink)
		if not view.stats:
			text(card.name,x+30,y-2,16,TEXT if left else FADED)
			continue
		var kind := type_index(card)
		_type_icon(kind,x+75,y-4)
		_small_number(left,x+149,y,1,ink)
		if kind>=20:
			_kind_word(kind,x+95,y-4)
			continue
		for i in 2:
			_sprite(ICON,ink,x+30,y-4+8*i,208+8*i,88,8,8)
			_small_number(int(card.defense if i else card.attack),x+62,y-4+8*i,1,WHITE,128 if left else 64)
			_star(str(stars(card)[i]),x+95+20*i,y-4)


func settled(player: int, label: bool) -> void:
	var x := 160*player
	FMCardTurn.dim(self,64,x,160)
	if not label:
		return
	_tile(x+40,112,200,144,56,32,BOX)
	_tile(x+96,112,200,176,24,32,BOX)
	text("SETTLED!",x+48,122)


func question(choice: int) -> void:
	for x in [64,128]:
		_tile(x,56,128,128,64,128,BOX)
	_tile(192,56,128,128,64,128,BOX)
	_tile(64,56,192,128,8,128,BOX)
	for x in [72,128,184]:
		_tile(x,56,200,128,56,8,BOX)
		_tile(x,176,200,136,56,8,BOX)
	_tile(240,56,248,128,8,8,BOX)
	_tile(240,176,248,136,8,8,BOX)
	_tile(248,56,192,128,8,120,BOX,128,true)
	_tile(248,176,120,128,8,8,BOX)
	for i in 3:
		text(OPTIONS[i][0],OPTIONS[i][1],OPTIONS[i][2],40,TEXT if i==choice else FADED)


func background() -> void:
	clear()
	for j in 7:
		for i in 10:
			_tile(i*32,j*32,0,224,32,32,BASE+128)


## The instructions lie on a second, half transparent sheet of the background.
func instructions(dy: int) -> void:
	for j in 7:
		for i in 10:
			_sprite(SHEET,BASE+128,i*32,j*32+dy,0,224,32,32,false,128,false,false,128,true)
	for edge in [24,200]:
		var t := [0,24,edge+dy,0,0,160,296,edge+dy,0,0,160,16,112+dy,0,0,128,304,112+dy,0,0,128]
		_triangle(t,1,6,11,-1,128,-1,-2)
		_triangle(t,6,11,16,-1,128,-1,-2)
	text("SELECT CARD TO TRADE",32,34+dy)
	for i in 3:
		_pad(["cross","circle","square"][i],32,68+24*i+dy)
		text("Button",48,70+24*i+dy)
		text(["OK","CANCEL","SELECTION COMPLETE"][i],120,70+24*i+dy)
		_pad(["cross","circle","square"][i],152+16*i,140+dy)
	text("SELECT CARD",200,142+dy,40,BLUE)


func _pad(button: String, x: int, y: int) -> void:
	_sprite(ICON,0xb60800,x,y,PAD[button][0],PAD[button][1],16,16)
