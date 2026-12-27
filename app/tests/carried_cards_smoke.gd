extends SceneTree

## Cards on their way over the table: a set card that goes to the middle and
## back, the cards of a combination on their way to each other, and cards that
## a spell draws in. The corners were read from the drawing lists of the
## original running privately; they are positions, not pictures.

## Back again, space, field, corners as x, y of the four corners.
const SET_CARD := [
	[false,0,0,[8,113,59,112,8,172,59,173]],
	[false,0,9,[118,91,159,94,118,154,159,151]],
	[false,1,4,[104,109,121,104,104,164,121,169]],
	[false,2,6,[155,98,162,103,155,163,162,158]],
	[false,3,2,[198,112,237,109,198,169,237,172]],
	[false,3,8,[158,93,190,97,158,158,190,154]],
	[false,4,5,[235,106,240,101,235,161,240,166]],
	[false,4,11,[135,89,186,90,135,150,186,149]],
	[true,0,3,[126,95,156,91,126,152,156,156]],
	[true,0,10,[18,108,65,111,18,171,65,168]],
	[true,1,7,[109,100,128,105,109,165,128,160]],
	[true,2,1,[137,92,182,89,137,149,182,152]],
	[true,2,5,[157,101,162,96,157,156,162,161]],
	[true,3,9,[189,106,230,109,189,169,230,166]],
	[true,4,0,[134,90,185,89,134,149,185,150]],
	[true,4,6,[217,98,224,103,217,163,224,158]]]
## Places of the two cards, which of them lie face down, then per field the
## first card and the second: a corner pair or the four corners of a turn.
const FLIGHTS := [
	# A set equip card and the open monster of the second space.
	[[-12,-2],[true,false],{
		0:[[71,114,122,113,71,173,122,174],[71,55]],
		1:[[71,113,120,111,71,172,120,174],[73,56]],
		3:[[78,112,115,108,78,169,115,173],[87,58]],
		6:[[88,106,99,101,88,161,99,166],[130,64]],
		7:[null,[147,66]],
		8:[[86,95,97,100,86,160,97,155],[165,68]],
		11:[[70,87,107,91,70,152,107,148],[217,75]],
		14:[[63,83,114,84,63,144,114,143],[251,80]],
		15:[[64,82],[260,82]]}],
	# An open monster and a covered card from the hand.
	[[-1,0],[false,true],{
		0:[[8,55],[14,146,65,145,14,205,65,206]],
		1:[[9,56],[18,145,67,143,18,204,67,206]],
		4:[[17,59],[62,137,92,133,62,194,92,198]],
		7:[[31,66],null],
		9:[[41,70],[175,105,194,110,175,170,194,165]],
		14:[[61,80],[249,84,300,85,249,145,300,144]],
		15:[[64,82],[260,82]]}],
	# An equip card of the hand, which lies open.
	[[-1,0],[false,false],{
		0:[[8,55],[14,146]],
		3:[[13,58],[35,140]],
		10:[[46,72],[184,102]],
		14:[[61,80],[250,85]]}],
	# Two open cards of the hand.
	[[0,1],[false,false],{
		0:[[14,142],[74,142]],
		2:[[16,139],[82,139]],
		9:[[43,107],[185,107]],
		14:[[62,85],[252,85]]}],
	# Two players: a set equip card of the fifth space, shown before it flies.
	[[-15,-1],[false,false],{
		1:[[257,113],[11,56]],
		4:[[230,109],[45,59]],
		8:[[161,98],[134,68]],
		14:[[71,84],[250,80]]}]]

## Cards that a spell draws in from the opponent's fifth space: field, corners.
const DRAWN_IN := {
	"hole_foe14":{0:[89,75,111,75,94,68,115,68],5:[106,77,111,62,120,83,125,70],9:[125,82,122,75,133,75,130,67],12:[140,79,139,77,136,75,134,73],16:[153,78,153,78,153,78,153,78]},
	"jar_foe04":{0:[83,84,107,84,89,76,111,76],9:[104,68,117,63,108,86,121,80],18:[119,69,122,65,130,73,133,70],26:[140,67,139,67,143,62,142,62],32:[153,61,153,61,153,61,153,61]}}

var wrong := 0


# Notes where the cards are drawn and draws nothing.
class Notes extends FMVersusRaster:
	var seen := {}

	func _hud(_players: Array, _active: int, _remaining: int, _offset := 0, _lag := 0) -> void:
		pass

	func _small(card: Dictionary, x: int, y: int, _shade := 128, back := false) -> void:
		seen[card.id] = [[x,y],back]

	func _angled(c: Array, card: Dictionary, _shade: int, back: bool, _lying := false, _digits := []) -> void:
		seen[card.id] = [Array(c),back]


func _init() -> void:
	var notes := Notes.new()
	for entry in SET_CARD:
		var carried: Array = notes._coming({"id":"set"},entry[1],entry[2],entry[0],not entry[0],entry[0])
		_expect(carried[0]=="real" and Array(carried[1])==entry[3],"set card %s: %s"%[entry,carried])
	for back in [false,true]:
		for slot in 5:
			var still: Array = notes._coming({"id":"set"},slot,99,true,true,back)
			var goal := Vector2i(FMVersusRaster.COLUMNS[slot],113) if back else FMVersusRaster.RAISED
			_expect(still[0]!="real" and still[2]==goal.x and still[3]==goal.y,"end of the way to space %d: %s"%[slot,still])
	for flight in FLIGHTS:
		var steps: Array[Dictionary] = [{"first":{"id":"a"},"next":{"id":"b"},"covered":flight[1][0],"next_covered":flight[1][1]}]
		var order: Array[int] = []
		order.assign(flight[0])
		for field in flight[2]:
			notes.seen.clear()
			FMMergeShow.render(notes,[],order,steps,FMMergeShow.FLIGHT+int(field))
			for i in 2:
				var there: Variant = notes.seen.get("ab"[i])
				var goal: Variant = flight[2][field][i]
				_expect((there==null)==(goal==null) and (goal==null or there[0]==goal),"flight %s, field %d, card %d: %s, not %s"%[flight[0],field,i,there,goal])
				if goal!=null:
					_expect(there[1]==(flight[1][i] and int(field)<7),"flight %s, field %d, card %d shows the wrong side"%[flight[0],field,i])
	_expect(FMSpellShow._load(),"the recorded spells load")
	for path in DRAWN_IN:
		var bytes := FMSpellShow._track(path)
		_expect(not bytes.is_empty(),"%s is missing"%path)
		for field in DRAWN_IN[path]:
			_expect(FMSpellShow._corners(bytes,field)==DRAWN_IN[path][field],"%s, field %d: %s"%[path,field,FMSpellShow._corners(bytes,field)])
	# Whoever sits opposite sees the cards first. The computer needs no showing.
	var pair := FMVersusScreen.new()
	var alone := FMSoloScreen.new()
	_expect(not pair._turns_in_flight(),"two players: the cards are shown first")
	alone.mover = 0
	_expect(alone._turns_in_flight(),"alone: the own cards turn on their way")
	alone.mover = 1
	_expect(not alone._turns_in_flight(),"alone: the computer shows its cards first")
	pair.free()
	alone.free()
	if wrong==0:
		print("FM_CARRIED_CARDS_OK")
	quit(wrong)


func _expect(right: bool, what: String) -> void:
	if not right:
		wrong += 1
		printerr("WRONG ",what)
