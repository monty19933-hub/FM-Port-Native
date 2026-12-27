class_name FMTradeScreen
extends ColorRect

## Main menu, TRADE: both players choose from their own chest at the same
## time. Rules, sort orders and timing are decoded from the USA disc. The
## page runs once every two fields.
signal closed
const Raster := preload("res://controls/trade_raster.gd")
const LIMIT := 10
const ROWS := 7
const SLIDE := 32
const REPEAT := [22,4]
## Steps in which the page stays as it is before something moves.
const PAUSE := {Phase.HELP_OUT:1,Phase.CARD:1,Phase.CARD_OUT:2,Phase.FADE_OUT:1}
enum Phase { FADE_IN, HELP, HELP_OUT, PICK, CARD, CARD_OUT, ASK, BUSY, FADE_OUT, OVER }
enum Work { NONE, ACCESS, TRADING, RESULT }

class Seat extends RefCounted:
	var chest := {}
	var left := {}
	var slots := []
	var picks := []
	var cursor := 0
	var scroll := 0
	var target := 0
	var sort := 0
	var stats := false
	var settled := false
	var pulse := 128
	var fading := true

var raster: FMDuelRaster = Raster.new()
var display := TextureRect.new()
var box := FMCardBox.new()
## Both players after a trade. The lists change once the box is gone.
var traded := []
var pads := FMTwoPads.new()
var sound: FMDiscAudio
var sides: Array[Seat] = [Seat.new(),Seat.new()]
var catalog := {}
## Called with both lists of card IDs. Returns the bridge's answer.
var trade: Callable
var phase := Phase.FADE_IN
var work := Work.NONE
var tick := 0
var fields := 0
var option := 0
var shown := {}
var clock := 0.0
var held := {}
var pointer_side := 0
var last_focus: Control


func configure(cache: String, saves: Array, cards: Array, lookup: Callable, commit: Callable) -> bool:
	if not raster.open(cache) or not box.open(cache):
		return false
	name = "TradeScreen"
	# One picture of the arrow lasts five steps of this page.
	box.blink = 5
	color = Color.BLACK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	trade = commit
	for card in cards:
		catalog[card.id] = card
	if not _load(saves,lookup):
		return false
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	display.name = "TradeFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.focus_mode = Control.FOCUS_ALL
	display.gui_input.connect(_pointer)
	aspect.add_child(display)
	aspect.add_child(box)
	return true


func _load(saves: Array, lookup := Callable()) -> bool:
	for player in 2:
		var side := sides[player]
		var state: Dictionary = saves[player]
		var chest: Array = state.inventory.duplicate()
		for id in state.equipped_deck:
			if not id in chest:
				return false
			chest.erase(id)
		side.chest = {}
		for id in chest:
			side.chest[id] = 1+int(side.chest.get(id,0))
			if not catalog.has(id):
				var card: Dictionary = lookup.call(id) if lookup.is_valid() else {}
				if card.is_empty():
					return false
				catalog[id] = card
		side.left = side.chest.duplicate()
		side.picks.clear()
		side.settled = false
		_arrange(side)
	return true


func _ready() -> void:
	last_focus = get_viewport().gui_get_focus_owner()
	display.grab_focus()
	_draw_page()


func _exit_tree() -> void:
	FMCardTurn.finish()
	if is_instance_valid(last_focus) and last_focus.is_visible_in_tree():
		last_focus.grab_focus()


# The page always has 722 lines. Cards that are not in the chest leave
# empty lines when sorted by number, and are at the end otherwise.
func _arrange(side: Seat) -> void:
	var owned := side.chest.keys()
	side.slots = []
	side.slots.resize(722)
	side.slots.fill("")
	if side.sort==0:
		for id in owned:
			side.slots[int(catalog[id].retail_id)-1] = id
		return
	var keys := {}
	for id in owned:
		keys[id] = _order(catalog[id],side.sort)
	owned.sort_custom(func(a,b): return keys[a]<keys[b])
	for i in owned.size():
		side.slots[i] = owned[i]


func _order(card: Dictionary, sort: int) -> Array:
	var title := str(card.name).to_lower().replace("-","")
	var number := int(card.retail_id)
	var kind := FMDuelRaster.type_index(card)
	var a := int(card.attack)
	var d := int(card.defense)
	var magic := int(kind>=20)
	match sort:
		1: return [title,number]
		2: return [magic,-maxi(a,d),-mini(a,d),title,number]
		3: return [magic,-a,-d,title,number]
		4: return [magic,-d,-a,title,number]
	return [kind,title,number]


func _under(side: Seat) -> String:
	return side.slots[side.scroll+side.cursor]


func _cue(id: String) -> void:
	if sound:
		sound.cue(id)


func _enter(next: Phase) -> void:
	phase = next
	# Fades count fields, not steps.
	tick = -int(PAUSE.get(next,0))*(2 if next==Phase.FADE_OUT else 1)


func _process(delta: float) -> void:
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	while clock>=1:
		clock -= 1
		advance()


## One field.
func advance() -> void:
	if phase==Phase.OVER:
		return
	fields += 1
	if phase in [Phase.FADE_IN,Phase.FADE_OUT]:
		tick += 1
		if fields%2==0:
			_pulse()
			_draw_page()
		if tick>=FMPageFade.FIELDS:
			if phase==Phase.FADE_IN:
				_enter(Phase.HELP)
			else:
				phase = Phase.OVER
				closed.emit()
		return
	if phase==Phase.BUSY:
		if fields%2==0:
			_work()
		return
	for player in held:
		for button in held[player]:
			held[player][button] += 1
			var age: int = held[player][button]
			if phase==Phase.PICK and age>=REPEAT[0] and (age-REPEAT[0])%REPEAT[1]==0:
				_navigate(sides[player],button)
	if fields%2:
		return
	tick += 1
	for side in sides:
		if side.scroll!=side.target:
			side.scroll += signi(side.target-side.scroll)
	_pulse()
	if phase==Phase.HELP_OUT and tick>=SLIDE or phase==Phase.CARD_OUT and tick>=FMCardTurn.CLOSED:
		_enter(Phase.PICK)
	if phase==Phase.PICK and sides[0].settled and sides[1].settled:
		option = 0
		_enter(Phase.ASK)
	_draw_page()


# The frame around the chosen line glows. It rests once the choice is made.
func _pulse() -> void:
	for side in sides:
		if side.settled:
			side.pulse = 64
			side.fading = false
			continue
		side.pulse += -2 if side.fading else 2
		if side.pulse<=64:
			side.fading = false
		elif side.pulse>=128:
			side.fading = true


# The box moves with the steps of this page.
func _work() -> void:
	if work==Work.ACCESS and box.lines.is_empty() and box.move==FMCardBox.Move.FALLING:
		_draw_page()
	box.tick()
	tick += 2
	if box.moving():
		tick = 0
		return
	match work:
		Work.ACCESS:
			if box.lines.is_empty():
				if tick>=6:
					box.say(FMCardBox.ACCESS)
					tick = 0
			elif tick>=FMCardLoader.MESSAGE:
				work = Work.TRADING
				box.say(FMCardBox.TRADING)
				tick = 0
		Work.TRADING:
			if tick>=FMCardLoader.MESSAGE:
				var answer: Dictionary = trade.call(sides[0].picks.duplicate(),sides[1].picks.duplicate())
				if answer.get("ok",false):
					traded = answer.players
					box.say(FMCardBox.message("TRADE COMPLETE!"),true)
				else:
					box.say(FMCardBox.message("TRADE FAILED!"),true)
					_cue("error")
				work = Work.RESULT
		Work.RESULT:
			if box.move==FMCardBox.Move.GONE:
				work = Work.NONE
				for side in sides:
					side.settled = false
				if not traded.is_empty():
					_load(traded)
					traded = []
				_enter(Phase.PICK)


func _navigate(side: Seat, button: String) -> bool:
	if side.settled or side.scroll!=side.target:
		return false
	var before := Vector2i(side.cursor,side.scroll)
	match button:
		"up":
			if side.cursor: side.cursor -= 1
			else: side.scroll = maxi(0,side.scroll-1)
		"down":
			if side.cursor<ROWS-1: side.cursor += 1
			else: side.scroll = mini(722-ROWS,side.scroll+1)
		"l1": side.target = maxi(0,side.scroll-ROWS)
		"r1": side.target = mini(722-ROWS,side.scroll+ROWS)
		"l2": side.scroll = maxi(0,side.scroll-50)
		"r2": side.scroll = mini(722-ROWS,side.scroll+50)
		_: return false
	if button in ["l1","r1"]:
		if side.target!=side.scroll:
			_cue("move")
		return true
	side.target = side.scroll
	if before!=Vector2i(side.cursor,side.scroll):
		_cue("move")
	return true


func press(player: int, button: String) -> void:
	var side := sides[player]
	var other := sides[1-player]
	match phase:
		Phase.HELP:
			if button in ["cross","circle","square"]:
				_cue("flip")
				_enter(Phase.HELP_OUT)
		Phase.CARD:
			if tick>=FMCardTurn.SETTLED and button=="circle":
				_cue("inspect")
				_enter(Phase.CARD_OUT)
		Phase.PICK:
			_choose(side,other,button)
		Phase.ASK:
			match button:
				"up","down":
					option = (option+(2 if button=="up" else 1))%3
					_cue("move")
				"circle":
					side.settled = false
					_cue("cancel")
					_enter(Phase.PICK)
				"cross","square":
					_cue("confirm")
					match option:
						0:
							work = Work.ACCESS
							_enter(Phase.BUSY)
							box.enter([],false,3)
						1:
							sides[0].settled = false
							sides[1].settled = false
							_enter(Phase.PICK)
						2:
							_enter(Phase.FADE_OUT)
		Phase.BUSY:
			if work==Work.RESULT and player==0 and box.move==FMCardBox.Move.STILL and button in ["cross","square"]:
				_cue("flip")
				box.exit(1)


func _choose(side: Seat, other: Seat, button: String) -> void:
	if side.settled:
		if button=="circle":
			side.settled = false
			_cue("cancel")
		return
	var id := _under(side)
	match button:
		"cross":
			if id=="" or side.picks.size()>=LIMIT or int(side.left.get(id,0))<1:
				_cue("error")
			else:
				side.picks.append(id)
				side.left[id] -= 1
				_cue("ok")
		"circle":
			if not side.picks.is_empty():
				var back: String = side.picks.pop_back()
				side.left[back] += 1
				_cue("cancel")
			elif other.picks.is_empty() and not other.settled:
				_cue("cancel")
				_enter(Phase.FADE_OUT)
			else:
				_cue("error")
		"square":
			if other.settled and side.picks.is_empty() and other.picks.is_empty():
				_cue("error")
			else:
				side.settled = true
				_cue("confirm")
		"triangle":
			if id!="":
				shown = catalog[id]
				_cue("inspect")
				_enter(Phase.CARD)
		"start","select":
			side.sort = posmod(side.sort+(1 if button=="start" else -1),6)
			_arrange(side)
			_cue("sort")
		"left","right":
			if side.stats!=(button=="right"):
				side.stats = button=="right"
				_cue("view")
		_:
			_navigate(side,button)


func _view(side: Seat) -> Dictionary:
	var rows := []
	for i in ROWS:
		var id: String = side.slots[side.scroll+i]
		rows.append([catalog[id],int(side.left.get(id,0))] if id!="" else [{},0])
	return {"rows":rows,"row":side.cursor,"stats":side.stats,"sort":side.sort,"pulse":side.pulse}


func _draw_page() -> void:
	var views := [_view(sides[0]),_view(sides[1])]
	raster.background()
	for player in [1,0]:
		raster.side(player,views[player])
	for player in 2:
		raster.highlight(player,views[player])
	for player in 2:
		raster.offers(player,sides[player].picks.map(func(id): return catalog[id]))
		raster.contents(player,views[player])
	for player in 2:
		if sides[player].settled:
			raster.settled(player,phase==Phase.PICK)
	match phase:
		Phase.FADE_IN, Phase.HELP: raster.instructions(0)
		Phase.HELP_OUT: raster.instructions(240-floori(240*cos(clampi(tick,0,SLIDE)*PI/64)))
		Phase.CARD: FMCardTurn.opening(raster,shown,maxi(tick,0))
		Phase.CARD_OUT: FMCardTurn.closing(raster,shown,maxi(tick,0))
		Phase.ASK: raster.question(option)
	if phase in [Phase.FADE_IN,Phase.FADE_OUT]:
		FMPageFade.apply(raster,tick,phase==Phase.FADE_OUT)
	FMHdView.put(display,raster.image())


func refresh_graphics() -> void:
	_draw_page()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if FMTwoPads.uses(event):
		get_viewport().set_input_as_handled()
	for change in pads.feed(event):
		var player: int = change[0]
		var button: String = change[1]
		if not held.has(player):
			held[player] = {}
		if not change[2]:
			held[player].erase(button)
			continue
		if button in ["up","down","l1","r1","l2","r2"]:
			held[player] = {button:0}
		press(player,button)


# The mouse works both sides. It is an addition for one person at a desk.
func _pointer(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	display.accept_event()
	var frame := Vector2(320,240)*minf(display.size.x/320,display.size.y/240)
	var pos: Vector2 = (event.position-(display.size-frame)/2)/frame*Vector2(320,240)
	var player := clampi(int(pos.x/160),0,1)
	if phase==Phase.ASK and event.button_index==MOUSE_BUTTON_LEFT:
		var row := int((pos.y-72)/24)
		if row in range(3) and pos.y>=72:
			option = row
			press(player,"cross")
	elif phase!=Phase.PICK:
		press(player,"circle" if event.button_index==MOUSE_BUTTON_RIGHT else "cross")
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		press(player,"up" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "down")
	elif event.button_index==MOUSE_BUTTON_RIGHT:
		press(player,"circle")
	elif event.button_index==MOUSE_BUTTON_LEFT and not sides[player].settled:
		var column := pos.x-160*player
		if pos.y<33:
			var sort := int((column-36)/20)
			if column>=36 and sort<6:
				sides[player].sort = posmod(sort-1,6)
				press(player,"start")
		elif pos.y<187:
			var row := mini(6,int((pos.y-36)/22))
			if row==sides[player].cursor:
				press(player,"cross")
			elif sides[player].scroll==sides[player].target:
				sides[player].cursor = row
				_cue("move")
		else:
			press(player,"square")
