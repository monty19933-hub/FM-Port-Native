extends TextureRect

signal closed
signal purchase(code: String)
var raster := FMDuelRaster.new()
var sound: FMDiscAudio
var codes := {}
var digits := "00000000"
var cursor := 0
var item := {}
var selected := 0
var owned := []
var balance := 0
var elapsed := 0.0
## The page as it stays for a while, and what it shows.
var sheet := PackedInt32Array()
var state := []
## The empty panels, and the back of a card.
var panels := PackedInt32Array()
var cover: FMCardTurn.Layer
var waiting := false
enum Page { ASK, OFFER, KNOWN }
var page := Page.ASK
## The text comes one letter per field; a line break takes one, a symbol
## none. A symbol is as wide as two letters.
const TEXTS := {
	Page.ASK:["Please enter","'PASSWORD'","","    {OK }END"],
	Page.OFFER:["CARD NUMBER %03d","*x%d"," EXCHANGE"," QUIT"],
	Page.KNOWN:["CARD NUMBER %03d","*x%d"," This 'PASSWORD'","   has already","  been entered!"],
}
## Palette and place in the sheet. The top row of the first one stays empty.
const SIGNS := {"{":[0xb60800,16,1],"}":[0xb60800,64,0],"*":[0xb60820,80,0]}
const PLACE := Vector2i(152,154)
## Where the pointer and the bar are in their turns when the page opens.
const TILT := 190
const GLOW := 37
## The arrows began five fields earlier. Those at the sides (right, left)
## stand still for as long as they are hidden.
const ARROWS := 5
var sides := [ARROWS,0]
## The letters, as [letter, place, field in which it comes, palette].
var words := []
var length := 0
## Fields since the text began, and since all of it has been printed.
var typing := 0
var printed := 0
## The card turns in sixteen fields. Before that the page waits.
const TURN := 16
## A password is looked up on every second field only.
const LOOK := 13
const REPLY := 2
const EMPTY := 2
const CENTER := Vector2i(72,128)
## Fields since the turn began; negative while the page still waits.
var turning := TURN
var next_item := {}
var spins := _spins()
## What is still to be paid, and the fields before that begins.
var debit := 0
var pause := 0
## Enough star chips for the card on offer.
var able := true
## The pointer glides to the next digit in eight fields.
const TRAVEL := 8
const REPEAT := [23,4]
var way := 0
var step := 0
var wait := 0
var pad := FMHeldPad.new()

# WA panel sprites and the 256-position rotating pointer. The card itself
# is reassembled from the player's cache with the regular large-card raster.
const PANELS := [
	[144,144,0,0,128,8],
	[144,216,0,8,128,8],
	[272,144,0,16,48,8],
	[272,216,48,16,48,8],
	[144,152,0,24,8,64],
	[312,152,8,24,8,64],
	[144,81,0,0,128,8],
	[312,111,8,64,8,24],
	[144,113,0,64,8,24],
	[144,135,0,8,128,8],
	[144,72,0,8,128,8],
	[144,32,0,0,128,8],
	[272,81,0,16,48,8],
	[272,135,48,16,48,8],
	[272,72,48,16,48,8],
	[272,32,0,16,48,8],
	[144,40,0,24,8,16],
	[144,56,0,72,8,16],
	[312,40,8,24,8,16],
	[312,56,8,72,8,16],
	[144,89,0,24,8,24],
	[312,89,8,24,8,24],
	[151,151,16,24,112,72],
	[263,151,128,0,56,72],
	[151,88,16,24,112,24],
	[151,110,16,64,112,32],
	[263,88,128,0,56,24],
	[263,110,128,40,56,32],
	[151,39,16,24,112,24],
	[151,63,16,80,112,16],
	[263,39,128,0,56,24],
	[263,63,128,56,56,16],
]
const POINTER := [
	[15,-11,9,21,-17,-17,-23,14],[15,-10,8,21,-16,-17,-23,14],[15,-10,7,21,-16,-18,-24,13],[15,-10,7,21,-15,-18,-24,13],
	[16,-9,6,21,-15,-18,-24,12],[16,-9,6,22,-14,-19,-25,12],[16,-8,5,22,-14,-19,-25,11],[16,-8,5,22,-14,-19,-25,10],
	[16,-8,4,22,-13,-20,-25,10],[17,-7,4,22,-13,-20,-26,9],[17,-7,3,22,-12,-20,-26,9],[17,-6,3,22,-12,-21,-26,8],
	[17,-6,2,22,-11,-21,-26,7],[17,-5,1,22,-11,-21,-26,7],[17,-5,1,22,-10,-21,-27,6],[17,-5,0,23,-10,-22,-27,5],
	[18,-4,0,23,-9,-22,-27,5],[18,-4,-1,23,-9,-22,-27,4],[18,-3,-1,23,-8,-22,-27,3],[18,-3,-2,22,-7,-22,-27,3],
	[18,-2,-3,22,-7,-23,-27,2],[18,-2,-3,22,-6,-23,-27,1],[18,-1,-4,22,-6,-23,-27,1],[18,-1,-4,22,-5,-23,-27,0],
	[18,0,-5,22,-5,-23,-27,0],[18,0,-5,22,-4,-23,-27,-1],[18,0,-6,22,-4,-23,-27,-2],[18,1,-6,22,-3,-23,-27,-2],
	[18,1,-7,22,-3,-23,-27,-3],[18,2,-7,21,-2,-23,-27,-4],[18,2,-8,21,-1,-24,-27,-4],[18,3,-9,21,-1,-24,-27,-5],
	[18,3,-9,21,0,-24,-27,-6],[17,4,-10,21,0,-24,-27,-6],[17,4,-10,20,1,-23,-27,-7],[17,4,-11,20,1,-23,-26,-8],
	[17,5,-11,20,2,-23,-26,-8],[17,5,-12,20,3,-23,-26,-9],[17,6,-12,19,3,-23,-26,-10],[17,6,-13,19,4,-23,-26,-10],
	[16,7,-13,19,4,-23,-25,-11],[16,7,-14,18,5,-23,-25,-11],[16,7,-14,18,5,-23,-25,-12],[16,8,-14,18,6,-23,-25,-13],
	[16,8,-15,17,6,-22,-24,-13],[15,9,-15,17,7,-22,-24,-14],[15,9,-16,17,7,-22,-24,-14],[15,9,-16,16,8,-22,-23,-15],
	[15,10,-17,16,9,-22,-23,-15],[15,10,-17,16,9,-21,-22,-16],[14,10,-17,15,10,-21,-22,-17],[14,11,-18,15,10,-21,-22,-17],
	[14,11,-18,14,11,-21,-21,-18],[13,12,-18,14,11,-20,-21,-18],[13,12,-19,13,12,-20,-20,-19],[13,12,-19,13,12,-20,-20,-19],
	[13,13,-19,13,13,-19,-19,-19],[12,13,-20,12,13,-19,-19,-20],[12,13,-20,12,13,-19,-19,-20],[12,13,-20,11,14,-18,-18,-21],
	[11,14,-21,11,14,-18,-18,-21],[11,14,-21,10,15,-18,-17,-22],[10,14,-21,10,15,-17,-17,-22],[10,15,-21,9,16,-17,-16,-22],
	[10,15,-22,9,16,-17,-15,-23],[9,15,-22,8,16,-16,-15,-23],[9,15,-22,7,17,-16,-14,-24],[9,15,-22,7,17,-15,-14,-24],
	[8,16,-22,6,17,-15,-13,-24],[8,16,-23,6,18,-14,-13,-25],[7,16,-23,5,18,-14,-12,-25],[7,16,-23,5,18,-14,-11,-25],
	[7,16,-23,4,19,-13,-11,-25],[6,17,-23,4,19,-13,-10,-26],[6,17,-23,3,19,-12,-10,-26],[5,17,-23,3,20,-12,-9,-26],
	[5,17,-23,2,20,-11,-8,-26],[4,17,-23,1,20,-11,-8,-26],[4,17,-23,1,20,-10,-7,-27],[4,17,-24,0,21,-10,-6,-27],
	[3,18,-24,0,21,-9,-6,-27],[3,18,-24,-1,21,-9,-5,-27],[2,18,-24,-1,21,-8,-4,-27],[2,18,-23,-2,21,-7,-4,-27],
	[1,18,-23,-3,22,-7,-3,-27],[1,18,-23,-3,22,-6,-2,-27],[0,18,-23,-4,22,-6,-2,-27],[0,18,-23,-4,22,-5,-1,-27],
	[0,18,-23,-5,22,-5,0,-27],[-1,18,-23,-5,22,-4,0,-27],[-1,18,-23,-6,22,-4,1,-27],[-2,18,-23,-6,22,-3,1,-27],
	[-2,18,-23,-7,22,-3,2,-27],[-3,18,-22,-7,22,-2,3,-27],[-3,18,-22,-8,23,-1,3,-27],[-4,18,-22,-9,23,-1,4,-27],
	[-4,18,-22,-9,23,0,5,-27],[-5,17,-22,-10,23,0,5,-27],[-5,17,-21,-10,22,1,6,-27],[-5,17,-21,-11,22,1,7,-26],
	[-6,17,-21,-11,22,2,7,-26],[-6,17,-21,-12,22,3,8,-26],[-7,17,-20,-12,22,3,9,-26],[-7,17,-20,-13,22,4,9,-26],
	[-8,16,-20,-13,22,4,10,-25],[-8,16,-19,-14,22,5,10,-25],[-8,16,-19,-14,22,5,11,-25],[-9,16,-19,-14,22,6,12,-25],
	[-9,16,-18,-15,21,6,12,-24],[-10,15,-18,-15,21,7,13,-24],[-10,15,-18,-16,21,7,13,-24],[-10,15,-17,-16,21,8,14,-23],
	[-11,15,-17,-17,21,9,14,-23],[-11,15,-17,-17,20,9,15,-22],[-11,14,-16,-17,20,10,16,-22],[-12,14,-16,-18,20,10,16,-22],
	[-12,14,-15,-18,20,11,17,-21],[-13,13,-15,-18,19,11,17,-21],[-13,13,-14,-19,19,12,18,-20],[-13,13,-14,-19,19,12,18,-20],
	[-13,13,-13,-19,19,13,19,-19],[-14,12,-13,-20,18,13,19,-19],[-14,12,-13,-20,18,13,19,-19],[-14,12,-12,-20,17,14,20,-18],
	[-15,11,-12,-21,17,14,20,-18],[-15,11,-11,-21,17,15,21,-17],[-15,10,-11,-21,16,15,21,-17],[-16,10,-10,-21,16,16,21,-16],
	[-16,10,-10,-22,16,16,22,-15],[-16,9,-9,-22,15,16,22,-15],[-16,9,-8,-22,15,17,23,-14],[-16,9,-8,-22,14,17,23,-14],
	[-17,8,-7,-22,14,17,23,-13],[-17,8,-7,-23,13,18,24,-13],[-17,7,-6,-23,13,18,24,-12],[-17,7,-6,-23,13,18,24,-11],
	[-17,7,-5,-23,12,19,24,-11],[-18,6,-5,-23,12,19,25,-10],[-18,6,-4,-23,11,19,25,-10],[-18,5,-4,-23,11,20,25,-9],
	[-18,5,-3,-23,10,20,25,-8],[-18,4,-2,-23,10,20,25,-8],[-18,4,-2,-23,9,20,26,-7],[-18,4,-1,-24,9,21,26,-6],
	[-19,3,-1,-24,8,21,26,-6],[-19,3,0,-24,8,21,26,-5],[-19,2,0,-24,7,21,26,-4],[-19,2,1,-23,6,21,26,-4],
	[-19,1,2,-23,6,22,26,-3],[-19,1,2,-23,5,22,26,-2],[-19,0,3,-23,5,22,26,-2],[-19,0,3,-23,4,22,26,-1],
	[-19,0,4,-23,4,22,26,0],[-19,-1,4,-23,3,22,26,0],[-19,-1,5,-23,3,22,26,1],[-19,-2,5,-23,2,22,26,1],
	[-19,-2,6,-23,2,22,26,2],[-19,-3,6,-22,1,22,26,3],[-19,-3,7,-22,0,23,26,3],[-19,-4,8,-22,0,23,26,4],
	[-19,-4,8,-22,-1,23,26,5],[-18,-5,9,-22,-1,23,26,5],[-18,-5,9,-21,-2,22,26,6],[-18,-5,10,-21,-2,22,25,7],
	[-18,-6,10,-21,-3,22,25,7],[-18,-6,11,-21,-4,22,25,8],[-18,-7,11,-20,-4,22,25,9],[-18,-7,12,-20,-5,22,25,9],
	[-17,-8,12,-20,-5,22,24,10],[-17,-8,13,-19,-6,22,24,10],[-17,-8,13,-19,-6,22,24,11],[-17,-9,13,-19,-7,22,24,12],
	[-17,-9,14,-18,-7,21,23,12],[-16,-10,14,-18,-8,21,23,13],[-16,-10,15,-18,-8,21,23,13],[-16,-10,15,-17,-9,21,22,14],
	[-16,-11,16,-17,-10,21,22,14],[-16,-11,16,-17,-10,20,21,15],[-15,-11,16,-16,-11,20,21,16],[-15,-12,17,-16,-11,20,21,16],
	[-15,-12,17,-15,-12,20,20,17],[-14,-13,17,-15,-12,19,20,17],[-14,-13,18,-14,-13,19,19,18],[-14,-13,18,-14,-13,19,19,18],
	[],[-13,-14,19,-13,-14,18,18,19],[-13,-14,19,-13,-14,18,18,19],[-13,-14,19,-12,-15,17,17,20],
	[-12,-15,20,-12,-15,17,17,20],[-12,-15,20,-11,-16,17,16,21],[-11,-15,20,-11,-16,16,16,21],[-11,-16,20,-10,-17,16,15,21],
	[-11,-16,21,-10,-17,16,14,22],[-10,-16,21,-9,-17,15,14,22],[-10,-16,21,-8,-18,15,13,23],[-10,-16,21,-8,-18,14,13,23],
	[-9,-17,21,-7,-18,14,12,23],[-9,-17,22,-7,-19,13,12,24],[-8,-17,22,-6,-19,13,11,24],[-8,-17,22,-6,-19,13,10,24],
	[-8,-17,22,-5,-20,12,10,24],[-7,-18,22,-5,-20,12,9,25],[-7,-18,22,-4,-20,11,9,25],[-6,-18,22,-4,-21,11,8,25],
	[-6,-18,22,-3,-21,10,7,25],[-5,-18,22,-2,-21,10,7,25],[-5,-18,22,-2,-21,9,6,26],[-5,-18,23,-1,-22,9,5,26],
	[-4,-19,23,-1,-22,8,5,26],[-4,-19,23,0,-22,8,4,26],[-3,-19,23,0,-22,7,3,26],[-3,-19,22,1,-22,6,3,26],
	[-2,-19,22,2,-23,6,2,26],[-2,-19,22,2,-23,5,1,26],[-1,-19,22,3,-23,5,1,26],[-1,-19,22,3,-23,4,0,26],
	[0,-19,22,4,-23,4,0,26],[0,-19,22,4,-23,3,-1,26],[0,-19,22,5,-23,3,-2,26],[1,-19,22,5,-23,2,-2,26],
	[1,-19,22,6,-23,2,-3,26],[2,-19,21,6,-23,1,-4,26],[2,-19,21,7,-24,0,-4,26],[3,-19,21,8,-24,0,-5,26],
	[3,-19,21,8,-24,-1,-6,26],[4,-18,21,9,-24,-1,-6,26],[4,-18,20,9,-23,-2,-7,26],[4,-18,20,10,-23,-2,-8,25],
	[5,-18,20,10,-23,-3,-8,25],[5,-18,20,11,-23,-4,-9,25],[6,-18,19,11,-23,-4,-10,25],[6,-18,19,12,-23,-5,-10,25],
	[7,-17,19,12,-23,-5,-11,24],[7,-17,18,13,-23,-6,-11,24],[7,-17,18,13,-23,-6,-12,24],[8,-17,18,13,-23,-7,-13,24],
	[8,-17,17,14,-22,-7,-13,23],[9,-16,17,14,-22,-8,-14,23],[9,-16,17,15,-22,-8,-14,23],[9,-16,16,15,-22,-9,-15,22],
	[10,-16,16,16,-22,-10,-15,22],[10,-16,16,16,-21,-10,-16,21],[10,-15,15,16,-21,-11,-17,21],[11,-15,15,17,-21,-11,-17,21],
	[11,-15,14,17,-21,-12,-18,20],[12,-14,14,17,-20,-12,-18,20],[12,-14,13,18,-20,-13,-19,19],[12,-14,13,18,-20,-13,-19,19],
	[13,-13,13,19,-19,-13,-19,19],[13,-13,12,19,-19,-14,-20,18],[13,-13,12,19,-19,-14,-20,18],[13,-13,11,19,-18,-15,-21,17],
	[14,-12,11,20,-18,-15,-21,17],[14,-12,10,20,-18,-16,-22,16],[14,-11,10,20,-17,-16,-22,16],[15,-11,9,20,-17,-17,-22,15],
]


func configure(cache: String, catalog: Array, progress: Dictionary) -> bool:
	if not raster.open(cache):
		return false
	for card in catalog:
		if card.get("password") is String and card.password.length()==8 and card.get("retail_id",0)>0:
			codes[card.password] = card
	balance = int(progress.star_chips)
	owned = progress.get("purchases",[]).duplicate()
	_write()
	_finish()
	name = "PasswordFramebuffer"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	_render()
	return true


func _ready() -> void:
	grab_focus()
	FMPageCurtain.rise(self)


func _leaving() -> bool:
	var curtain := FMPageCurtain.over(self)
	return curtain!=null and curtain.leaving


func _close() -> void:
	_cue("cancel")
	pad.drop()
	FMPageCurtain.fall(self).finished.connect(closed.emit)


func _number(value: String, x: int, y: int) -> void:
	for digit in value:
		var n := int(digit)
		raster._sprite(raster.FONT,raster.TEXT,x,y,240 if n==0 else (n-1)*16,72 if n==0 else 88,16,16)
		x += 16


func _draw_panels() -> void:
	var r := raster
	r.clear()
	for i in PANELS.size():
		var p: Array = PANELS[i]
		r._sprite(r.PANEL,0xb83e00 if i<22 else 0xb83e20,p[0],p[1],p[2],p[3],p[4],p[5])
	for i in 8:
		var idx := "ABCDEFGHIJKLMNOPQRSTUVWXYZ".find("STARCHIP"[i])
		r._sprite(r.FONT,0xb61020,152+16*i,40,16*(idx%16),104+16*(idx/16),16,16)
	r._sprite(r.ICON,0xb60820,168,56,80,128,16,16)
	r._sprite(r.FONT,r.TEXT,184,56,128,152,16,16)
	panels = r.keep()
	cover = FMCardTurn.record(r,FMCardTurn.back.bind(r))


## Everything that stays as it is: the panels, a card that lies still and
## text that has arrived.
func _base() -> void:
	if panels.is_empty() or raster.lost(panels):
		_draw_panels()
	raster.bring(panels)
	if not _turns():
		FMCardTurn.lay(raster,cover if item.is_empty() else FMCardTurn.piece_of(raster,item,"front",spins),0,6)
	if _settled():
		_print()
	sheet = raster.keep()


## Every picture of a card that turns over here and back again.
static func _spins() -> Array:
	var out := []
	for opens in [true,false]:
		for i in range(1,TURN):
			if i!=TURN/2:
				out.append(_spin(i,opens))
		if opens:
			out.append("front")
	return out


static func _spin(step: int, opens: bool) -> Array:
	return [(step<TURN/2)!=opens,2048*step/TURN-(2048 if step>TURN/2 else 0),CENTER]


func _turns() -> bool:
	return turning>0 and turning<TURN


func _busy() -> bool:
	return turning<TURN or debit>0 or waiting


func _settled() -> bool:
	return typing>=(0 if page==Page.OFFER else length+FMDuelRaster.RISEN)


## Lay out the text of this page.
func _write() -> void:
	words = []
	length = -1
	able = item.is_empty() or balance>=int(item.starchip_cost)
	for i in TEXTS[page].size():
		var line: String = TEXTS[page][i]
		if "%" in line:
			line = line%int(item.retail_id if i==0 else item.starchip_cost)
		var ink := FMDuelRaster.TEXT
		if i==2 and page==Page.OFFER and not able:
			ink = 0xb61080
		elif i>1 and page==Page.KNOWN:
			ink = 0xb61020
		var at := PLACE+Vector2i(0,12*i)
		length += 1
		for letter in line:
			if letter!=" ":
				words.append([letter,at,length,ink])
			at.x += 16 if SIGNS.has(letter) else 8
			length += int(not SIGNS.has(letter))
	typing = -EMPTY
	printed = 0


## Print the rest at once.
func _finish() -> void:
	typing = length+FMDuelRaster.RISEN


func _print() -> void:
	if typing<0:
		return
	# Older letters are in front of their neighbors.
	for i in range(words.size()-1,-1,-1):
		var w: Array = words[i]
		var age: int = FMDuelRaster.RISEN if page==Page.OFFER else typing-int(w[2])
		if age<0:
			continue
		if SIGNS.has(w[0]):
			var sign: Array = SIGNS[w[0]]
			raster.rise(raster.ICON,sign[0],sign[1],128,16,16,w[1].x,w[1].y-2,age,sign[2])
		else:
			var cell := FMRetailBitmapFont.glyph_source(w[0])
			raster.rise(raster.FONT,w[3],int(cell.position.x),int(cell.position.y),8,12,w[1].x,w[1].y,age)


## Four pictures of five fields each. An arrow begins with the third one.
func _picture(fields: int) -> int:
	return (2+fields/5)%4


func _pointer(tick: int) -> void:
	var r := raster
	# The arrows follow the pointer one field behind it.
	var from := 168+16*(cursor-way)
	var x := from+2*way*step
	var turn := x+2*way
	var over := _picture(int(elapsed)+ARROWS)
	r._sprite(r.ICON,r.POINTER,x,88,[32,112,112,112][over],[200,176,224,176][over],16,16,false,128,false,false,128,true)
	r._sprite(r.ICON,r.POINTER,x,120,112,[208,160,192,160][over],16,16,false,128,false,false,128,true)
	for left in 2:
		if cursor==(0 if left else 7):
			continue
		r._sprite(r.ICON,r.POINTER,153 if left else 297,104,96,[176,160,192,160][_picture(sides[left])],16,16,false,128,false,left==1,128,true)
	var quad: Array = POINTER[(tick+TILT)%256]
	if quad.is_empty():
		# It stands upright once per turn.
		r._sprite(0xfa7800,0xf8f800,turn-5,99,16,128,31,31,false,128,false,false,128,true,true)
		return
	r.surface = r.wa
	r.surface_base = 0xfa7800
	r.additive = true
	var t := [0xf8f800]
	for i in 4:
		t.append_array([turn+8+quad[i*2],112+quad[i*2+1],16+(i&1)*31,128+(i>>1)*31,128])
	r._triangle(t,1,6,11)
	r._triangle(t,6,11,16)
	r.additive = false
	r.surface = PackedByteArray()
	r.surface_base = -1


func _render() -> void:
	var r := raster
	var now := [page,item.get("id",""),_turns(),_settled()]
	if now!=state or sheet.is_empty() or r.lost(sheet):
		state = now
		_base()
	r.bring(sheet)
	if _turns() and turning!=TURN/2:
		var card := item if next_item.is_empty() else next_item
		FMCardTurn.lay(r,FMCardTurn.piece_of(r,card,_spin(turning,not next_item.is_empty()),spins))
	_number(str(balance+debit),200,56)
	_number(digits,168,104)
	var tick := int(elapsed)
	_pointer(tick)
	if not _settled():
		_print()
	if page==Page.KNOWN and typing>=length and turning==TURN:
		var cell: Array = FMCardBox.ARROW[printed/FMCardBox.BLINK%4]
		r._sprite(r.ICON,0xb60880,296,200,cell[0],cell[1],16,16)
	elif page==Page.OFFER and typing>0:
		_light(tick)
	FMHdView.put(self,r.image())


## The bar over the chosen line.
func _light(tick: int) -> void:
	var r := raster
	var green := able or selected==1
	var cycle := (tick+GLOW)%128
	var peak := 128+cycle*2 if cycle<64 else 254-(cycle-64)*2
	if r.hd:
		var top := roundi(peak-(peak-(peak>>2)))/255.0
		r.hd.glow_row(Rect2(152,178+selected*12,160,12),top,peak/255.0,green)
	for dy in 12:
		var y := 178+selected*12+dy
		var value := roundi(peak-absf(dy-8)*(peak-(peak>>2))/(8 if dy<8 else 4))
		for x in range(152,312):
			var dither := int(FMRetailTitleScreen.DITHER_MATRIX[(y&3)*4+(x&3)])
			var light := (value+dither)>>3
			var c := r.pixels[320*y+x]
			var g := mini(31,((c>>5)&31)+(light if green else 0))
			r.pixels[320*y+x] = mini(31,(c&31)+light) | (g<<5) | (c&31744)


func refresh_graphics() -> void:
	_render()


func _process(delta: float) -> void:
	var from := int(elapsed)
	elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	var frames := int(elapsed)-from
	if not frames:
		return
	for i in mini(frames,200):
		_advance()
	_render()


## One field.
func _advance() -> void:
	sides[0] += int(cursor<7)
	sides[1] += int(cursor>0)
	typing += 1
	printed = printed+1 if typing>length else 0
	if turning<TURN:
		turning += 1
		if turning==TURN:
			_arrive()
	elif pause>0:
		pause -= 1
	elif debit>0:
		# The more is left, the faster it goes.
		debit -= maxi(1,debit/(10 if debit<100 else 20 if debit<1000 else 30 if debit<10000 else 40))
		if debit==0:
			_turn({},0)
	_steer()


## The card lies on its other side: now the text changes.
func _arrive() -> void:
	item = next_item
	next_item = {}
	selected = 0
	page = Page.ASK if item.is_empty() else (Page.KNOWN if item.id in owned else Page.OFFER)
	if not item.is_empty():
		_cue("summon")
	_write()


## Turn the card over, after a wait.
func _turn(to: Dictionary, wait_for: int) -> void:
	next_item = to
	turning = -wait_for
	if not to.is_empty():
		FMCardTurn.prepare(raster,to,spins)


func _exit_tree() -> void:
	FMCardTurn.finish()


func _cue(key: String) -> void:
	if sound:
		sound.cue(key)


## Held directions: the pointer glides on, a digit repeats.
func _steer() -> void:
	if way:
		step += 1
		if step<TRAVEL:
			return
		way = 0
		step = 0
	if page!=Page.ASK or not _listens():
		return
	var held := pad.held()
	if held.x:
		_glide(held.x)
	elif held.y:
		wait -= 1
		if wait<=0:
			wait = REPEAT[1]
			_move(0,-held.y)


func _glide(side: int) -> void:
	if way or cursor+side<0 or cursor+side>7:
		return
	cursor += side
	way = side
	step = 0
	_cue("mark")


## The page takes a choice while nothing moves. Leaving and the digits have
## to wait until the text has been printed.
func _listens() -> bool:
	return not _leaving() and not _busy() and typing>=(length if page==Page.ASK else 1)


func _move(dx: int, dy: int) -> void:
	if not _listens():
		return
	if page==Page.OFFER:
		var line := selected if dy==0 else int(dy<0)
		if line!=selected:
			selected = line
			_cue("move")
	elif page==Page.KNOWN:
		return
	elif dx:
		_glide(dx)
	elif not way:
		_digit(posmod(int(digits[cursor])+dy,10))
		_cue("ok")


func _digit(value: int) -> void:
	digits = digits.left(cursor)+str(value)+digits.substr(cursor+1)


func _accept() -> void:
	if _leaving() or _busy() or typing<int(page!=Page.ASK):
		return
	match page:
		Page.ASK:
			_finish()
			if not codes.has(digits):
				_cue("error")
				return
			_cue("confirm")
			_turn(codes[digits],LOOK-(int(elapsed)&1))
		Page.KNOWN:
			if typing<length:
				_finish()
				return
			_cue("flip")
			_turn({},0)
		Page.OFFER:
			if selected:
				_cue("ok")
				_turn({},REPLY)
			elif not able:
				_cue("error")
			else:
				waiting = true
				purchase.emit(digits)


func purchased(response: Dictionary) -> void:
	waiting = false
	if not response.ok:
		_cue("error")
		return
	debit = balance-int(response.star_chips)
	pause = REPLY
	balance = int(response.star_chips)
	owned = response.purchases.duplicate()
	_cue("ok")
	if debit<=0:
		debit = 0
		pause = 0
		_turn({},REPLY)


func _gui_input(event: InputEvent) -> void:
	var next := pad.feed(event)
	if not event.is_pressed() or _busy() or _leaving():
		return
	accept_event()
	if next:
		wait = REPEAT[0]
		_move(next.x,-next.y)
		_render()
		return
	if way and not event is InputEventMouseButton:
		return
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	if event.is_action_pressed("ui_cancel") or key==KEY_Z:
		# A card has to be answered with Cross or Square.
		if page==Page.ASK and _listens():
			_close()
		return
	elif event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X:
		if page!=Page.ASK:
			_accept()
	elif event.is_action_pressed("ui_accept") or key==KEY_X:
		_accept()
	elif event is InputEventKey and event.unicode>=48 and event.unicode<=57 and page==Page.ASK and _listens():
		_digit(event.unicode-48)
		cursor = mini(cursor+1,7)
		_cue("move")
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_click(event.position*Vector2(320,240)/size)
	if is_inside_tree():
		_render()


func _click(at: Vector2) -> void:
	if page==Page.ASK:
		if not _listens():
			return
		if at.y>=88 and at.y<136 and at.x>=168 and at.x<296:
			cursor = int(at.x-168)/16
			way = 0
			step = 0
			if at.y<104 or at.y>=120:
				_move(0,1 if at.y<104 else -1)
		elif at.y>=152 and at.y<216 and at.x>=152:
			if at.x>=222:
				_close()
			else:
				_accept()
	elif at.y>=152 and at.y<216 and at.x>=152:
		selected = int(page==Page.OFFER and at.y>=190)
		_accept()
