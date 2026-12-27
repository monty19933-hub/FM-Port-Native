extends SceneTree

## Cards that turn over on the table. The corners were read from the drawing
## lists of the original running privately; they are positions, not pictures.
const VIEWS := ["zone","place","field","far","over","aim"]
## View, field j of the near views, [owner, defending], corners per space as
## [first corner x, y, second x, y, third x, y, fourth x, y], back.
const NEAR := [
	["over",3,1,true,4,[36,121,36,166,10,124,10,178],false],
	["over",3,1,true,0,[283,121,283,166,309,124,309,178],true],
	["over",2,1,true,4,[45,121,45,166,-2,123,-2,178],false],
	["over",2,1,true,0,[294,121,294,166,295,123,296,178],true],
	["over",1,1,true,2,[178,121,178,167,137,123,137,176],false],
	["over",0,1,true,3,[119,121,119,169,61,123,61,174],false],
	["field",2,0,false,0,[3,50,42,58,3,112,42,111],false],
	["field",1,0,false,2,[141,51,176,57,141,112,176,111],false],
	["field",0,0,false,4,[275,53,313,56,275,111,313,111],false]]
## A spell on the whole table: owner, defending, space, sixteenth, corners.
const SPELL := [
	[1,false,0,1,[212,81,235,86,208,74,230,78],true],
	[1,false,0,12,[233,76,214,91,227,68,210,83],false],
	[1,true,4,3,[88,69,82,76,110,83,107,90],true],
	[1,true,4,12,[107,68,103,74,90,85,85,92],false],
	[0,false,0,4,[90,116,67,97,82,130,57,110],true]]

var raster: FMVersusRaster
var wrong := 0


func _init() -> void:
	FMTableViews.ready()
	raster = FMVersusRaster.new()
	for player in 2:
		raster.mover = player
		for title in VIEWS:
			_expect(not FMTableEyes.rows(raster.path(title)[16]).is_empty(),"no camera for %s of player %d"%[title,player+1])
	raster.mover = 0
	for entry in NEAR:
		raster._seen_from = FMTableEyes.rows(raster.path(entry[0])[16])
		var seen := raster._on_edge([15*int(entry[2])+int(entry[4]),false,entry[3],false,{},entry[4]],entry[1])
		_expect(seen[1]==entry[5] and seen[2]==entry[6],"%s: %s"%[entry,seen])
	raster._seen_from = FMTableEyes.rows(raster.path("zone")[0])
	for entry in SPELL:
		var turned := raster._half_over([15*int(entry[0])+int(entry[2]),true,entry[1],false,{},entry[2]],entry[3])
		_expect(turned[0]==entry[4] and turned[2]==entry[5],"%s: %s"%[entry,turned])
	# Player 2 sees his own side as player 1 sees his, but for rounding.
	for j in 4:
		for slot in 5:
			var both := []
			for player in 2:
				raster.mover = player
				raster._seen_from = FMTableEyes.rows(raster.path("field")[16])
				both.append(raster._on_edge([15*player+slot,false,false,false,{},slot],j))
			for i in 8:
				_expect(absi(both[0][1][i]-both[1][1][i])<=1,"player 2, field %d, space %d"%[j,slot])
	# At the end of the turn the card lies exactly where a still one lies.
	for owner in 2:
		for slot in 5:
			for defending in [false,true]:
				raster.mover = 0
				raster._seen_from = FMTableEyes.rows(raster.path("zone")[0])
				var thing := [15*owner+slot,true,defending,false,{},slot]
				_expect(raster._half_over(thing,16)[0]==raster._tipped(thing,false,0)[0],"end of the turn")
				_expect(raster._half_over(thing,0)[0]==raster._tipped(thing,true,0)[0],"start of the turn")
	if wrong==0:
		print("FM_TURNING_CARDS_OK")
	quit(wrong)


func _expect(right: bool, what: String) -> void:
	if not right:
		wrong += 1
		printerr("WRONG ",what)
