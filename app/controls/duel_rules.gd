class_name FMDuelRules
extends ColorRect

## Main menu, 2P DUEL: how the hand is shown and both players' Life Points.
## Rules and timing are decoded from the USA disc. Runs at 60 Hz.
signal closed
## Life points of both players, and true for OPEN CARD.
signal begin(points: Array, open_cards: bool)
const Raster := preload("res://controls/rules_raster.gd")
const REPEAT := [22,4]
const TRAVEL := 10
const LIFE := 2
enum Phase { FADE_IN, SET, FADE_OUT, OVER }

class Seat extends RefCounted:
	var points := 8000
	var shown := 8000
	## 0 and 1 are the options at the top, LIFE is the player's own bar.
	var row := LIFE
	var moving := 0
	var goal := LIFE
	var from := Vector2i.ZERO

var raster: FMDuelRaster = Raster.new()
var display := TextureRect.new()
var pads := FMTwoPads.new()
var sound: FMDiscAudio
var seats: Array[Seat] = [Seat.new(),Seat.new()]
var names := ["",""]
var option := 0
var phase := Phase.FADE_IN
var starts := false
var tick := 0
var fields := 0
var clock := 0.0
var held := {}
## Buttons to handle in the next field: [player, button].
var queue := []
var last_focus: Control


func configure(cache: String, titles: Array) -> bool:
	if not raster.open(cache):
		return false
	name = "DuelRules"
	names = titles
	color = Color.BLACK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	display.name = "DuelRulesFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.focus_mode = Control.FOCUS_ALL
	display.gui_input.connect(_pointer)
	aspect.add_child(display)
	return true


func _ready() -> void:
	last_focus = get_viewport().gui_get_focus_owner()
	display.grab_focus()
	_draw_page()


func _exit_tree() -> void:
	if is_instance_valid(last_focus) and last_focus.is_visible_in_tree():
		last_focus.grab_focus()


func _process(delta: float) -> void:
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	var due := int(clock)
	clock -= due
	for i in due:
		advance(i==due-1)


func _cue(id: String) -> void:
	if sound:
		sound.cue(id)


# Where a player's star rests.
func _home(player: int, row: int) -> Vector2i:
	if row<LIFE:
		return Raster.OPTIONS[row]
	return Vector2i(168+seats[player].shown*128/8000,Raster.LINES[player]-3)


func _star(player: int) -> Vector2i:
	var seat := seats[player]
	if seat.moving==0:
		return _home(player,seat.row)
	# Both ends count from the star's center.
	var middle := Vector2i(8,8)
	var to := _home(player,option if seat.goal<LIFE else LIFE)+middle
	return (seat.from+middle)*seat.moving/TRAVEL+to*(TRAVEL-seat.moving)/TRAVEL-middle


## One field.
func advance(draw := true) -> void:
	if phase==Phase.OVER:
		return
	fields += 1
	if phase!=Phase.SET:
		tick += 1
		queue.clear()
		if tick>=FMPageFade.FIELDS:
			if phase==Phase.FADE_IN:
				phase = Phase.SET
			else:
				phase = Phase.OVER
				_draw_page()
				if starts:
					begin.emit([seats[0].points,seats[1].points],option==1)
				else:
					closed.emit()
				return
		if draw:
			_draw_page()
		return
	for player in held:
		for button in held[player]:
			held[player][button] += 1
			var age: int = held[player][button]
			if age>=REPEAT[0] and (age-REPEAT[0])%REPEAT[1]==0:
				queue.append([player,button])
	var busy := [false,false]
	for player in 2:
		var seat := seats[player]
		if seat.moving:
			seat.moving -= 1
			busy[player] = seat.moving>0
			if seat.moving==0:
				seat.row = option if seat.goal<LIFE else LIFE
		if seat.shown!=seat.points:
			var gap := absi(seat.points-seat.shown)
			var step := 99 if seat.shown<2 else mini(gap,100)
			seat.shown += step*signi(seat.points-seat.shown)
			busy[player] = true
	var asked := queue
	queue = []
	if not busy[0] and not busy[1]:
		for press_of in asked:
			if press_of[1] in ["circle","start"]:
				starts = press_of[1]=="start"
				_cue("ok" if starts else "cancel")
				phase = Phase.FADE_OUT
				tick = 0
				held.clear()
				_draw_page()
				return
	for press_of in asked:
		if not busy[press_of[0]]:
			_apply(press_of[0],press_of[1])
	if draw:
		_draw_page()


func _apply(player: int, button: String) -> void:
	var seat := seats[player]
	if button in ["left","right"]:
		_cue("move")
		if seat.row<LIFE:
			option = int(button=="right")
			for other in seats:
				if other.row<LIFE:
					other.row = option
		elif button=="left":
			seat.points = maxi(1,seat.points-500)
		else:
			seat.points = 500 if seat.points<2 else mini(8000,seat.points+500)
	elif button=="up" and seat.row==LIFE or button=="down" and seat.row<LIFE:
		seat.from = _star(player)
		seat.goal = option if button=="up" else LIFE
		seat.moving = TRAVEL


func _draw_page() -> void:
	raster.plate()
	for player in [1,0]:
		raster.points(player,seats[player].shown)
	for player in 2:
		var seat := seats[player]
		if seat.moving or seat.row==LIFE:
			raster.star(_star(player),fields)
	raster.star(Raster.OPTIONS[option],fields)
	raster.footer(names)
	if phase!=Phase.SET:
		FMPageFade.apply(raster,tick,phase!=Phase.FADE_IN)
	FMHdView.put(display,raster.image())


func refresh_graphics() -> void:
	_draw_page()


func press(player: int, button: String) -> void:
	if phase==Phase.SET:
		queue.append([player,button])


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if FMTwoPads.uses(event):
		get_viewport().set_input_as_handled()
	for change in pads.feed(event):
		var player: int = change[0]
		if not held.has(player):
			held[player] = {}
		if not change[2]:
			held[player].erase(change[1])
			continue
		if change[1] in ["up","down","left","right"]:
			held[player] = {change[1]:0}
		press(player,change[1])


# The mouse is an addition: click a bar, an option or a footer line.
func _pointer(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	display.accept_event()
	if phase!=Phase.SET:
		return
	var frame := Vector2(320,240)*minf(display.size.x/320,display.size.y/240)
	var pos: Vector2 = (event.position-(display.size-frame)/2)/frame*Vector2(320,240)
	if event.button_index==MOUSE_BUTTON_RIGHT or pos.y>=196:
		press(0,"circle")
	elif event.button_index!=MOUSE_BUTTON_LEFT:
		return
	elif pos.y>=174:
		press(0,"start")
	elif pos.y>=54 and pos.y<86:
		var picked := int(pos.x>=214)
		if picked!=option:
			option = picked
			for seat in seats:
				if seat.row<LIFE:
					seat.row = option
			_cue("move")
	elif pos.y>=98 and pos.y<150:
		var player := int(pos.y>=124)
		if seats[player].row==LIFE and seats[player].shown==seats[player].points:
			var bar := 176+seats[player].points*128/8000
			press(player,"left" if pos.x<bar else "right")
