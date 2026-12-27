extends "res://controls/duel_results.gd"

## Results of a two-player duel. The columns belong to player 1 and
## player 2, and the rank to whoever won. Nobody receives anything. POW and
## TEC are left out, as they no longer mean anything in this port.
var names: Array
## Fields since the winner closed the page, or 0.
var closing := 0


## `table` holds both players as they were shown last, in the same order.
func open(target: FMDuelRaster, payload: Dictionary, titles: Array, table: Array) -> void:
	var sides := []
	for i in 2:
		var side: Dictionary = payload.state.players[i].duplicate()
		side.field = table[i].field
		side.back_row = table[i].back_row
		sides.append(side)
	if int(sides[0].index)==1:
		sides.reverse()
	names = titles
	var end: Dictionary = payload.result.duplicate()
	end.winner = int(payload.state.players[int(payload.state.winner)].index)
	r = target
	players = sides
	result = end
	r.terrain = int(payload.state.terrain)
	start_pose = POSES[end.winner]
	project(0)


func draw() -> void:
	if closing>0:
		r.bring(background)
		_darken((mini(255,DARK+STEP*closing)>>3)-(DARK>>3))
		var table := background
		background = r.keep()
		super()
		background = table
	else:
		super()


func _small(value: String, x: int, y: int) -> void:
	for i in value.length():
		if value[i] in "12":
			r._sprite(r.ICON,r.WHITE,x+8*i,y,128+8*int(value[i]),112,8,8)
	super(value,x,y)


func _heading(y: int) -> void:
	_small("1P",202,y)
	_small("2P",274,y)


func _winner() -> void:
	_small("WINNER ---  %dP"%(result.winner+1),178,112)


func _turns() -> int:
	return int(players[result.winner].statistics.turns)


func _rank() -> void:
	var badge := maxi(0,"SABCD".find(str(result.rank).left(1)))
	_tile(1,224,128,128,32,56,48)
	_tile(9+badge,230,131,40*(badge%3),128+40*(badge/3),40,40)
	_tile(8,254,149,232,104,24,24)


func _prize() -> void:
	r.text("WINNER  "+str(names[result.winner]),18,210,35)
