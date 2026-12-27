extends FMDuelRaster

const SHEET := 0xb58000
const BASE := 0xb60000
const ORDER := [[176,64],[192,64],[208,64],[224,64],[240,64],[208,112],[240,112]]

func _tile(x: int, y: int, u: int, v: int, w: int, h: int, ink := BASE, shade := 128, flip := false) -> void:
	_sprite(SHEET,ink,x,y,u,v,w,h,false,shade,false,flip)


func _atlas(parts: Array) -> void:
	for p in parts:
		_tile(p[0],p[1],p[2],p[3],p[4],p[5])


func _deck_frame(arrow: int) -> void:
	for p in [[40,32,24],[192,48,24],[64,0,16],[176,16,16]]:
		_sprite(ICON,0xb601e0,0,p[0],p[1],216,16,p[2])
	_atlas([[66,12,0,32,112,24],[178,12,64,32,64,24],[237,8,128,48,72,32]])
	for i in 8:
		_tile(13,39+22*i,128 if i in [0,7] else 184,104 if i==7 else 80,56,24)
	for col in [[69,40],[109,24],[133,56]]:
		for slot in 8:
			var i := 1-slot if col[0]==133 and slot<2 else slot
			_tile(col[0],39+22*i,40,56 if not i or col[0]==133 and i==1 else 104,col[1],24)
	for i in 8:
		_tile(189,39+22*i,0,128 if not i else 152,120,24)
	for x in [189,233,253]:
		_tile(x,209,144,120,8,8)
	_tile(292,209,200,72,16,8)
	_tile(18,11,200,48,48,24)
	if arrow==2:
		_tile(-22,8,104,0,24,32)
		_tile(1,7,104,0,24,32,BASE,128,true)
	else:
		_tile(5,11,240 if arrow==0 else 64,80 if arrow==0 else 200,16,24,BASE,128,true)


func _chest_frame(arrow: int) -> void:
	_atlas([[0,8,0,0,80,32],[97,12,0,32,72,24],[168,12,40,32,72,24],[240,12,96,32,32,24],[192,39,0,80,128,24]])
	for j in 3:
		_tile(64*j,39,32*j,56,64,24)
	for j in 4:
		for i in range(1,8):
			_tile(64*j,39+22*i,128 if j==3 else 32*j,0 if j==3 else 104,128 if j==3 else 64,24)
	for pair in [[0,128],[24,144],[160,168],[200,176],[224,200]]:
		_tile(pair[0],209,pair[1],40,8,8)
	_tile(304,193,208,24,16,24)
	_tile(281,12,80,0,24,24)
	if arrow==2:
		_tile(298,8,104,0,24,32)
	else:
		_tile(302,12,240 if arrow==0 else 64,80 if arrow==0 else 200,16,24)


func _number(value: int, right: int, y: int, digits := 1, shade := 128) -> void:
	while digits>0 or value>0:
		_sprite(ICON,WHITE,right,y,128+8*(value%10),112,8,8,false,shade)
		right -= 8
		value /= 10
		digits -= 1


func _select_row(chest: bool, row: int, shade: int) -> void:
	var y := 42+22*row
	var ink := BASE+(64 if chest else 96)
	var x := 0 if chest else 8
	_tile(x,y,0,200,64,24,ink,shade)
	for i in 3:
		_tile(x+64+i*56,y,8,200,56,24,ink,shade)
	var width := 24 if chest else 8
	_tile(x+232,y,64-width,200,width,24,ink,shade)
	var left := x+232+width
	var t := [ink,left,y,63,200,shade,left+63,y,0,200,shade,left,y+24,63,224,shade,left+63,y+24,0,224,shade]
	surface = wa
	surface_base = SHEET
	_triangle(t,1,6,11)
	_triangle(t,6,11,16)
	surface = PackedByteArray()
	surface_base = -1

func _row(card: Dictionary, index: int, y: int, chest: bool, copies: int, equipped: int) -> void:
	var dx := -33 if chest else 0
	var shade := 64 if chest and copies==0 else 128
	if chest:
		_number(copies,279,y+8,1,shade)
		_number(equipped,298,y+8,1,shade)
	else:
		_number(index+1,25,y,2)
	var num := int(card.get("retail_id",0))
	if num>0:
		_number(num,53+dx,y,3,shade)
	else:
		text("MOD",37+dx,y)
	text(card.name,34 if chest else 66,y+2,16,0xb61080 if shade==64 else TEXT)
	var kind := type_index(card)
	_type_icon(kind,209 if chest else 241,y)
	if kind>=20:
		_kind_word(kind,229 if chest else 261,y)
		return
	for i in 2:
		_number(int(card.attack if i==0 else card.defense),229+dx,y+i*8,1,shade)
		_sprite(ICON,WHITE,197+dx,y+i*8,208+8*i,88,8,8,false,shade)
		_star(str(stars(card)[i]),(229 if chest else 261)+17*i,y)


func draw_inventory(rows: Array, chest: bool, first: int, cursor: int, total: int, equipped: int, remaining: int, sort_key: int, pulse: int, arrow: int) -> void:
	clear()
	for j in 7:
		for i in 10:
			_tile(i*32,j*32,0,224,32,32,BASE+128)
	if chest:
		_chest_frame(arrow)
	else:
		_deck_frame(arrow)
	var scroll := 41+(int(152.0*(cursor+1)/maxi(1,total)) if cursor else 0)
	_tile(310 if chest else 298,scroll,248,48,8,24)
	_select_row(chest,cursor-first,pulse)
	for i in 7:
		var key: Array = ORDER[i]
		if chest and i==6:
			key = [160,64]
		_sprite(ICON,0xb60600+32*((i+1)%7 if chest else i+1),(136 if chest else 106)+18*i,15,key[0],key[1],16,16,false,128 if i==sort_key else 32)
	for i in rows.size():
		var row: Array = rows[i]
		if not row.is_empty():
			_row(row[0],first+i,43+22*i,chest,row[1],row[2])
	_number(remaining,22 if chest else 52,28 if chest else 23)
	_number(equipped,292 if chest else 268,23 if chest else 28)
