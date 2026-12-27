extends RefCounted

# Results of Duel. These pages are rebuilt from replay statistics, not
# saved screenshots. All panels, fonts, rank emblems and stars are on WA.
const Motion := preload("res://controls/results_motion.gd")
const PAGE := 0xed5800
const PALETTE := 0xee5800
const LABEL := 0xb61040
const CPU := 0xb61080
const COMBAT := ["AVERAGE ATK FACTOR","CARD DESTRUCTION","EFFECTIVE ATTACKS",
	"AVERAGE DFD FACTOR","DEFENSIVE LOSSES","DEFENSIVE WINS"]
## Where the camera starts: on the side of the winner.
const POSES := [714,1738]
const ARTS := ["COMBO PLAYS","FACE-DOWN PLAYS","INITIATE FUSION","EQUIP MAGIC",
	"CHANGE FIELD","PURE MAGIC","TRIGGER TRAP"]

var r: FMDuelRaster
var players: Array
var result: Dictionary
var opponent: String
var background: PackedInt32Array
var page := 0
var arrow_v := 160
var start_pose := 0
var current_pose := -1
var block := -1
var keys := PackedByteArray()


func setup(target: FMDuelRaster, duel: Dictionary) -> void:
	r = target
	players = duel.state.players
	result = duel.result
	opponent = str(duel.get("opponent_name","COM"))
	r.terrain = int(duel.state.terrain)
	start_pose = POSES[result.winner]
	project(0)


func project(frame: int) -> void:
	arrow_v = [176,160,192,160][((frame+19)/5)%4]
	var pose := (start_pose+frame)&2047
	if pose==current_pose:
		return
	current_pose = pose
	if block!=pose/64:
		block = pose/64
		var source: Array = Motion.BLOCKS[block]
		keys = Marshalls.base64_to_raw(source[1]).decompress(source[0],FileAccess.COMPRESSION_DEFLATE)
	var offset := (pose%64)*4
	var cursor := 260+keys.decode_u32(offset)
	var end := 260+keys.decode_u32(offset+4)
	r.clear()
	var face := []
	face.resize(21)
	while cursor<end:
		var header := keys.decode_u16(cursor)
		cursor += 2
		face[0] = header&32767
		for n in (4 if header&32768 else 3):
			var j := 1+n*5
			face[j] = keys.decode_s16(cursor)
			face[j+1] = keys.decode_s16(cursor+2)
			face[j+2] = keys[cursor+4]
			face[j+3] = keys[cursor+5]
			face[j+4] = keys[cursor+6]
			cursor += 7
		r._row_face(face,1,6,11)
		if header&32768:
			r._row_face(face,6,11,16)
	_cards(pose)
	_darken(_shade(frame))
	background = r.keep()


# ---- The cards that are left lie on the table and turn with it.

## Everything on the table as [side, row, slot, card, back, defending, spent].
func _left() -> Array:
	var list := []
	for side in [1,0]:
		var back_row: Array = players[side].get("back_row",[])
		for slot in range(back_row.size()-1,-1,-1):
			if back_row[slot]!=null:
				list.append([side,1,slot,back_row[slot],not back_row[slot].get("laid_open",false),false,false])
		var field: Array = players[side].get("field",[])
		for i in range(field.size()-1,-1,-1):
			var item: Dictionary = field[i]
			list.append([side,0,int(item.get("slot",i)),item.get("card",{}),item.get("face_down",false),item.get("defending",false),item.get("has_attacked",false)])
	return list


func _cards(pose: int) -> void:
	var things := _left()
	if things.is_empty():
		return
	var rows := FMTableCamera.at(pose)
	for height in [0,FMTableCamera.HEIGHT]:
		if height==0:
			r.surface = r.wa
			r.surface_base = r.STONE
			r.subtract_texture = true
		for thing in things:
			var kind := 0 if thing[3].is_empty() or thing[3].get("hidden",false) else FMDuelRaster.type_index(thing[3])
			var back: bool = thing[4]
			var t := [0xb83020 if height==0 else r.GOLD+(0 if back or kind<20 else (512 if kind==23 else 512*(kind-19)))]
			var u := 128 if height==0 else (56 if back or kind>=20 else 0)
			var v := 0 if height==0 else (128 if back else 192)
			var places := FMTableCamera.card(rows,thing[0],thing[1],thing[2],back,thing[5],height)
			for i in 4:
				var p: Vector3i = places[i]
				var light := 231
				if height!=0:
					light = (168 if back else 96)/(2 if thing[6] else 1)
					light = FMTableCamera.dimmed(light,p.z)
				t.append_array([p.x,p.y,u+(47 if height==0 else 52)*(i&1),v+(55 if height==0 else 60)*(i>>1),light])
			if height==0:
				r._triangle(t,1,6,11)
				r._triangle(t,6,11,16)
			else:
				r._triangle(t,1,6,11,r.SMALL)
				r._triangle(t,6,11,16,r.SMALL)
		r.subtract_texture = false
		r.surface = PackedByteArray()
		r.surface_base = -1


# The table darkens by 12 of 255 levels in each field.
const STEP := 12
const DARK := 127

func _shade(frame: int) -> int:
	return mini(DARK,STEP*(frame+1))>>3


func _darken(level: int) -> void:
	var ink := level*1057
	if r.hd:
		r.hd.fill(FMHdList.SCREEN,FMDuelRaster.rgb(ink),FMHdList.Blend.SUBTRACT)
	r.darken(ink)


func _tile(p: int, x: int, y: int, u: int, v: int, w: int, h: int, mirror := false) -> void:
	r._sprite(PAGE,PALETTE+32*p,x,y,u,v,w,h,false,128,false,mirror)


func _small(value: String, x: int, y: int) -> void:
	for ch in value:
		var idx := "ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(ch)
		if idx>=0:
			r._sprite(r.ICON,r.WHITE,x,y,128+8*(idx%16),80+8*(idx/16),8,8)
		elif ch=="-":
			r._sprite(r.ICON,r.WHITE,x,y,224,88,8,8)
		x += 8


func _text(value: String, x: int, y: int, ink := LABEL) -> void:
	for ch in value:
		var cell := FMRetailBitmapFont.glyph_source(ch)
		if cell.size.x:
			r._sprite(r.FONT,ink,x,y,int(cell.position.x),int(cell.position.y),8,12)
		x += 8


func _turns() -> int:
	return int(players[0].statistics.turns)


func _heading(y: int) -> void:
	_small("YOU",194,y)
	_small("COM",266,y)


func _winner() -> void:
	_small("WINNER --- YOU" if result.winner==0 else "WINNER --- COM",178,112)


func _row(label: String, y: int, a: int, b: int) -> void:
	_tile(14,16,y,0,232,120,24)
	_tile(14,136,y,40,232,48,24)
	_tile(14,184,y,8,232,120,24)
	_text(label,26,y+4)
	_text(str(a),218-8*str(a).length(),y+4,r.TEXT if result.winner==0 else CPU)
	_text(str(b),290-8*str(b).length(),y+4,CPU if result.winner==0 else r.TEXT)


## The original page that is on the screen.
func sheet() -> int:
	return page


func turn(direction: int) -> void:
	page = posmod(page+direction,3)


## The confirm and cancel buttons. False when they do nothing here, so that
## confirm closes the results.
func confirm() -> bool:
	return false


func skip() -> bool:
	return false


## True when `field` changed the page itself.
func tick(_field: int) -> bool:
	return false


func draw() -> void:
	r.bring(background)
	_tile(0,67,12,0,0,128,24)
	_tile(0,195,12,0,24,56,24)
	_tile(4,71,12,80,48,48,24)
	_tile(4,119,12,0,72,128,24)
	_tile(2,72,16,128,0,112,16)
	_tile(2,184,16,216,16,8,16)
	for side in 2:
		r._sprite(r.ICON,r.POINTER,16+272*side,16,96,arrow_v,16,16,false,128,false,side==0)
	var a: Dictionary = players[0]
	var b: Dictionary = players[1]
	if sheet()==0:
		_row("CARDS USED",54,40-int(a.deck_remaining),40-int(b.deck_remaining))
		_row("REMAINING LP",86,maxi(0,a.life_points),maxi(0,b.life_points))
		_heading(48)
		_heading(80)
		_winner()
		_spoils()
	elif sheet()==1:
		_small("VICTORY CONDITIONS",26,40)
		_text("VICTORY BY ATTRITION" if a.life_points>0 and b.life_points>0 else "TOTAL ANNIHILATION",34,50,0xb61020)
		_text("TURNS",210,42)
		var turns := str(_turns())
		_text(turns,274-8*turns.length(),42,r.TEXT)
		for i in COMBAT.size():
			_row(COMBAT[i],70+24*i+(8 if i>=3 else 0),a.statistics.combat[i],b.statistics.combat[i])
		_small("OFFENSE STATISTICS",18,64)
		_small("DEFENSE STATISTICS",18,144)
		_heading(64)
		_heading(144)
	else:
		for i in ARTS.size():
			_row(ARTS[i],54+24*i,a.statistics.arts[i],b.statistics.arts[i])
		_small("SPECIAL ARTS",18,48)
		_heading(48)


func _spoils() -> void:
	_tile(5,24,132,208,32,48,24)
	_tile(5,72,132,208,56,48,24)
	_tile(5,120,132,248,80,8,24)
	_tile(2,24,174,128,80,120,24)
	_rank()
	_name_strip()


func _name_strip() -> void:
	_tile(15,284,206,96,168,24,24)
	_tile(15,12,206,80,168,24,24)
	_tile(15,32,206,0,208,128,24)
	# The reflected portion is a dithered quad, not a rectangle.
	r.surface = r.wa
	r.surface_base = PAGE
	var quad := [PALETTE+15*32,160,206,127,208,128,287,206,0,208,128,
		160,230,127,232,128,287,230,0,232,128]
	r._triangle(quad,1,6,11)
	r._triangle(quad,6,11,16)
	r.surface = PackedByteArray()
	r.surface_base = -1
	_prize()


func _rank() -> void:
	if result.winner!=0:
		return
	var tec: bool = result.rank.ends_with("TEC")
	_tile(6 if tec else 7,192,128,184,32 if tec else 56,24,24)
	var badge := 5-int(result.star_chips)
	_tile(1,224,128,128,32,56,48)
	_tile(9+badge,230,131,40*(badge%3),128+40*(badge/3),40,40)
	_tile(8,254,149,232,104,24,24)
	for i in int(result.star_chips):
		r._sprite(r.ICON,0xb60820,152+20*i,184,80,128,16,16)


func _prize() -> void:
	if result.winner==1:
		r.text("WINNER  "+opponent,18,210,35)
		return
	var id := str(result.reward_card_id)
	if id.begins_with("retail:"):
		r._digits(int(id.get_slice(":",1)),34,200,3,128,true)
	r.text(str(result.reward_name),18,210,35)
