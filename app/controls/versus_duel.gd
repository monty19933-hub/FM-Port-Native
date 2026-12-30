class_name FMVersusDuel
extends ColorRect

## Main menu, 2P DUEL: from the first camera flight to the results.
signal closed
signal score_changed
const Report := preload("res://controls/versus_results.gd")
const Queue := preload("res://controls/results_queue.gd")
## Fields from the winner's button until the page starts to fade.
const DARKEN := 14

var table := FMVersusScreen.new()
var display := TextureRect.new()
var bridge: FMNativeBridge
var cache_dir := ""
var session := ""
var names := ["",""]
var duel := {}
var report: Report
var queue: Queue
var raster: FMDuelRaster
var sound: FMDiscAudio
var clock := 0.0
var closing := -1
var pads := FMTwoPads.new()


func configure(cache: String, answer: Dictionary, titles: Array, open_cards: bool, lookup: Callable) -> bool:
	name = "VersusDuel"
	color = Color.BLACK
	cache_dir = cache
	session = str(answer.session_file)
	names = titles
	duel = answer
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not table.configure(cache,not open_cards):
		return false
	table.lookup = lookup
	table.submit.connect(act)
	table.quit.connect(func(): closed.emit())
	table.score_changed.connect(func(): score_changed.emit())
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0/3.0
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	aspect.add_child(table)
	display.name = "VersusResultsFramebuffer"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.focus_mode = Control.FOCUS_ALL
	display.visible = false
	aspect.add_child(display)
	return true


func _ready() -> void:
	table.sound = sound
	table.begin.call_deferred(duel)


func hushed() -> bool:
	return not report and table.hushed()


## Track numbers of the original: the duel, a 3D battle, the results.
func score() -> int:
	if report:
		return 46
	return 42 if table.phase=="animation" and not table.clips.is_empty() and table.clips[0].kind=="model" else 39


func act(id: String) -> void:
	var answer := bridge.versus_action(cache_dir,session,id)
	if not answer.ok:
		push_warning("The duel refused %s: %s"%[id,answer.get("error",{}).get("message","")])
		table.refuse()
		return
	duel = answer
	table.show_answer(answer,id,_continue)


func _continue() -> void:
	if FMVersusScreen.winner_of(duel)<0:
		table.wait()
	else:
		_show_results()


func _show_results() -> void:
	report = Report.new()
	raster = table.raster
	report.open(raster,duel,names,table.state.players)
	report.draw()
	table.visible = false
	display.visible = true
	if is_visible_in_tree():
		display.grab_focus()
	clock = 0.0
	queue = Queue.new()
	queue.start(report)
	_show_page()
	score_changed.emit()


func _show_page() -> void:
	report.closing = maxi(0,closing)
	report.draw()
	if closing>=DARKEN:
		FMPageFade.apply(raster,closing-DARKEN,true)
	FMHdView.put(display,raster.image())


func _exit_tree() -> void:
	if queue:
		queue.finish()
		queue = null


func _process(delta: float) -> void:
	if report==null or not is_visible_in_tree():
		return
	var old := int(clock)
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	if int(clock)==old:
		return
	var turned := queue.advance(int(clock)) if queue else false
	if closing>=0:
		closing += int(clock)-old
		if closing>=DARKEN+FMPageFade.FIELDS:
			report = null
			closed.emit()
			return
		turned = true
	if turned:
		_show_page()


func _input(event: InputEvent) -> void:
	if report==null or not is_visible_in_tree() or not FMTwoPads.uses(event):
		return
	get_viewport().set_input_as_handled()
	for change in pads.feed(event):
		if change[2]:
			press(change[0],change[1])


## Only the winner turns the pages and leaves.
func press(player: int, button: String) -> void:
	if report==null or closing>=0 or player!=report.result.winner:
		return
	match button:
		"left","right":
			report.page = posmod(report.page+(1 if button=="right" else -1),3)
			if sound:
				sound.cue("move")
			_show_page()
		"cross":
			if sound:
				sound.cue("page")
			closing = 0
