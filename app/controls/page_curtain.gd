class_name FMPageCurtain
extends Control

## Darkens or uncovers whatever is below it. The pages of the main menu use
## thirty bands; the story also has even fades, one of them to white.
signal finished

enum Style {
	## Thirty bands. The middle goes last and comes first.
	BANDS,
	## The whole picture evenly.
	EVEN,
	## Evenly, but only the picture above the dialogue.
	PICTURE,
	## To white and back.
	WHITE,
	## The city map, much slower.
	MAP }
const SPEED := [0,12,12,4,2]
const FIELDS := [FMPageFade.FIELDS,22,22,64,128]
const PICTURE_ROWS := 154
var style := Style.BANDS
var leaving := false
## Fields to wait before anything changes.
var delay := 0
var field := 0
var clock := 0.0
var done := false
var bands: Array[ColorRect] = []


func _init() -> void:
	name = "PageCurtain"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _hang_strips() -> void:
	var veil := CanvasItemMaterial.new()
	veil.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if style==Style.WHITE else CanvasItemMaterial.BLEND_MODE_SUB
	var count := 30 if style==Style.BANDS else 1
	for band in count:
		var strip := ColorRect.new()
		strip.material = veil
		strip.anchor_right = 1
		strip.anchor_top = band/float(count)
		strip.anchor_bottom = PICTURE_ROWS/240.0 if style==Style.PICTURE else (band+1)/float(count)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(strip)
		bands.append(strip)


## Uncover `page`. The curtain removes itself when the page is fully lit.
static func rise(page: Control, how := Style.BANDS) -> FMPageCurtain:
	return _hang(page,false,0,how)


## Cover `page`. It stays dark until the page goes away.
static func fall(page: Control, wait := 0, how := Style.BANDS) -> FMPageCurtain:
	return _hang(page,true,wait,how)


static func over(page: Control) -> FMPageCurtain:
	return page.get_node_or_null("PageCurtain") as FMPageCurtain


## Take the curtain away at once.
static func lift(page: Control) -> void:
	var old := over(page)
	if old:
		page.remove_child(old)
		old.queue_free()


static func _hang(page: Control, down: bool, wait: int, how: Style) -> FMPageCurtain:
	lift(page)
	var curtain := FMPageCurtain.new()
	curtain.style = how
	curtain.leaving = down
	curtain.delay = wait
	curtain._hang_strips()
	curtain._show()
	page.add_child(curtain)
	return curtain


func fields() -> int:
	return FIELDS[style]


## How much is taken away (or added) in a strip, from 0 to 255.
func level(strip := 0) -> int:
	if delay>0:
		return 0 if leaving else 255
	if style==Style.BANDS:
		return FMPageFade.level(strip,field,leaving)
	var amount := mini(255,field*SPEED[style])
	return amount if leaving else 255-amount


func _show() -> void:
	for band in bands.size():
		var amount := (level(band)>>3)*255/31
		bands[band].visible = amount>0
		bands[band].color = Color8(amount,amount,amount)


func _process(delta: float) -> void:
	clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	while clock>=1:
		clock -= 1
		advance()


func advance() -> void:
	if done:
		return
	if delay>0:
		delay -= 1
		return
	field += 1
	_show()
	if field<fields():
		return
	done = true
	finished.emit()
	if not leaving:
		queue_free()
