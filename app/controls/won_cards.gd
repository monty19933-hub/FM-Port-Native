extends "res://controls/duel_results.gd"

## Results of a duel against the computer, as this port shows them: first
## every card that was won, at full size, and then the original's pages. How
## the duel was won decides nothing here, so POW, TEC and the rank are gone.
const CARD := Vector2i(52,60)
const ROW := Rect2i(16,160,288,60)

## One entry for each different card: card, count and the first copy's place.
var won := []
var total := 0
## The field that is on the screen, and the one in which the card arrived.
var now := 0
var arrived := 0
var turned := {}
var _shelf: FMCardTurn.Layer


func collect(lookup: Callable) -> void:
	if result.winner!=0:
		return
	var ids: Array = result.get("rewards",[])
	if ids.is_empty() and not str(result.get("reward_card_id","")).is_empty():
		ids = [result.reward_card_id]
	var places := {}
	for id in ids:
		if places.has(id):
			won[places[id]].count += 1
			continue
		var card: Dictionary = lookup.call(str(id))
		if not card.is_empty():
			places[id] = won.size()
			won.append({"card":card,"count":1,"first":0})
	for entry in won:
		entry.first = total
		total += entry.count


func sheet() -> int:
	return page-won.size()


func turn(direction: int) -> void:
	if direction==0:
		return
	if sheet()<0:
		turned[page] = true
	page = posmod(page+direction,won.size()+3)
	arrived = now


## The confirm button: turn the card over at once, then go to the next one.
## False on the last pages, where it closes the results.
func confirm() -> bool:
	if sheet()>=0:
		return false
	if _step()<FMCardTurn.SETTLED:
		turned[page] = true
	else:
		turn(1)
	return true


## Straight to the results. False when they are already there.
func skip() -> bool:
	if sheet()>=0:
		return false
	turn(-sheet())
	return true


## True while the picture changes by itself.
func tick(field: int) -> bool:
	var before := _step()
	now = field
	return sheet()<0 and _step()!=before


func _step() -> int:
	if sheet()>=0 or turned.has(page):
		return FMCardTurn.SETTLED
	return clampi((now-arrived)/2,0,FMCardTurn.SETTLED)


func draw() -> void:
	if sheet()>=0:
		super()
		return
	var entry: Dictionary = won[page]
	r.bring(background)
	for side in 2:
		r._sprite(r.ICON,r.POINTER,4+296*side,4,96,arrow_v,16,16,false,128,false,side==0)
	var place := "CARD %d OF %d"%[entry.first+1,total]
	if entry.count>1:
		place = "CARDS %d-%d OF %d"%[entry.first+1,entry.first+entry.count,total]
	if total==1:
		place = "YOU WON A CARD"
	r.text(place,160-4*place.length(),6)
	var step := _step()
	FMCardTurn.reveal(r,entry.card,step)
	if step<FMCardTurn.SETTLED:
		return
	if entry.count>1:
		r.text("YOU WON %d OF THESE"%entry.count,4,226)
	var last := page==won.size()-1
	r._sprite(r.ICON,0xb60800,168,224,16,128,16,16)
	r.text("RESULTS" if last else "NEXT",186,226)
	if not last:
		r._sprite(r.ICON,0xb60800,232,224,64,128,16,16)
		r.text("RESULTS",250,226)


func _spoils() -> void:
	if result.winner!=0:
		_name_strip()
		return
	if _shelf==null or (_shelf.list!=null)!=FMDuelRaster.remaster:
		_shelf = FMCardTurn.record(r,_draw_shelf)
	FMCardTurn.lay(r,_shelf)


# Everything below WINNER. It never moves, so it is drawn once.
func _draw_shelf() -> void:
	_tile(2,24,132,128,80,120,24)
	for i in int(result.star_chips):
		r._sprite(r.ICON,0xb60820,152+20*i,142,80,128,16,16)
	if won.size()==1 and total==1:
		var card: Dictionary = won[0].card
		r._small(card,24,ROW.position.y)
		if int(card.get("retail_id",0))>0:
			r._digits(int(card.retail_id),96,ROW.position.y+16,3,128,true)
		r.text(str(card.name),88,ROW.position.y+28,27)
		return
	if won.is_empty():
		r.text(str(result.get("reward_name","")),24,ROW.position.y+24,34)
		return
	# Each copy is a card of its own. Many cards overlap like a hand.
	var step := mini(CARD.x+4,(ROW.size.x-CARD.x)/(total-1))
	var x := 160-(CARD.x+step*(total-1))/2
	for entry in won:
		for copy in entry.count:
			r._small(entry.card,x,ROW.position.y)
			x += step
