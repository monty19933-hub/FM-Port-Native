class_name FMRetailMainMenu
extends Control

## Vanilla main-menu topology rendered from the private, disc-decoded SU.MRG
## label atlas and exact-disc GPU packets. Static draw order, raw coordinates,
## and the subtractive title dimmer are traced; transition timing remains open.

signal action_confirmed(action_id: String)
signal developer_hub_requested
signal profile_closed

const LOGICAL_SIZE := Vector2i(320, 240)
const ATLAS_ASSET_ID := "main-menu-label-page"
const SOURCE_STATUS := "disc-exact-atlas-gpu-traced-static-menu"

# GP1 display registers span 600..3160 clocks at eight clocks per pixel, and
# lines 16..256: the game outputs all 320x240 pixels. Previous 299-pixel scaling
# and eight-row masks reproduced an emulator screenshot crop, not game data.
const RAW_FRAMEBUFFER_DESTINATION := Rect2(0, 0, 320, 240)
const RETAIL_VISIBLE_APERTURE := Rect2(0, 0, 320, 240)
const ORDERED_ACTION_IDS := [
	"new_game",
	"load",
	"2p_duel",
	"trade",
	"option",
]

# Raw 320x240 destinations. All five selected states were compared to fresh
# original GPU-dump framebuffers with zero different RGB pixels.
const RAW_SELECTED_DESTINATIONS := {
	"new_game": Rect2(108, 34, 104, 32),
	"load": Rect2(124, 66, 72, 32),
	"2p_duel": Rect2(124, 98, 72, 32),
	"trade": Rect2(124, 130, 72, 32),
	"option": Rect2(116, 162, 88, 32),
}
const RAW_UNSELECTED_PANEL_DESTINATIONS := {
	"new_game": Rect2(112, 34, 96, 32),
	"load": Rect2(128, 66, 64, 32),
	"2p_duel": Rect2(128, 98, 64, 32),
	"trade": Rect2(128, 130, 64, 32),
	"option": Rect2(116, 162, 88, 32),
}
const RAW_HIT_DESTINATIONS := {
	"new_game": Rect2(108, 34, 104, 32),
	"load": Rect2(124, 66, 72, 32),
	"2p_duel": Rect2(124, 98, 72, 32),
	"trade": Rect2(124, 130, 72, 32),
	"option": Rect2(116, 162, 88, 32),
}

# Each pair is [raw destination, atlas source]. These selected and unselected
# frame assemblies registered at RGB MAE 0.0 in all five settled states.
const RAW_SELECTED_FRAGMENTS := {
	"new_game": [
		[Rect2(108, 34, 104, 32), Rect2(0, 160, 104, 32)],
	],
	"load": [
		[Rect2(124, 66, 12, 32), Rect2(0, 0, 12, 32)],
		[Rect2(136, 66, 48, 32), Rect2(64, 32, 48, 32)],
		[Rect2(184, 66, 12, 32), Rect2(60, 0, 12, 32)],
	],
	"2p_duel": [
		[Rect2(124, 98, 8, 32), Rect2(0, 0, 8, 32)],
		[Rect2(132, 98, 56, 32), Rect2(0, 64, 56, 32)],
		[Rect2(188, 98, 8, 32), Rect2(64, 0, 8, 32)],
	],
	"trade": [
		[Rect2(124, 130, 4, 32), Rect2(0, 0, 4, 32)],
		[Rect2(128, 130, 64, 32), Rect2(56, 64, 64, 32)],
		[Rect2(192, 130, 4, 32), Rect2(68, 0, 4, 32)],
	],
	"option": [
		[Rect2(116, 162, 4, 32), Rect2(0, 0, 4, 32)],
		[Rect2(120, 162, 80, 32), Rect2(128, 64, 80, 32)],
		[Rect2(200, 162, 4, 32), Rect2(156, 0, 4, 32)],
	],
}
# The whole plate and the whole label. They overlap, which shows in the trail,
# where both are added to the picture.
const ECHO_SELECTED_FRAGMENTS := {
	"new_game": [[Rect2(108, 34, 104, 32), Rect2(0, 160, 104, 32)]],
	"load": [[Rect2(124, 66, 72, 32), Rect2(0, 0, 72, 32)], [Rect2(136, 66, 48, 32), Rect2(64, 32, 48, 32)]],
	"2p_duel": [[Rect2(124, 98, 72, 32), Rect2(0, 0, 72, 32)], [Rect2(132, 98, 56, 32), Rect2(0, 64, 56, 32)]],
	"trade": [[Rect2(124, 130, 72, 32), Rect2(0, 0, 72, 32)], [Rect2(128, 130, 64, 32), Rect2(56, 64, 64, 32)]],
	"option": [[Rect2(116, 162, 64, 32), Rect2(0, 0, 64, 32)], [Rect2(180, 162, 24, 32), Rect2(136, 0, 24, 32)],
		[Rect2(120, 162, 80, 32), Rect2(128, 64, 80, 32)]],
}
const RAW_UNSELECTED_PANEL_FRAGMENTS := {
	"new_game": [
		[Rect2(112, 34, 96, 32), Rect2(128, 160, 96, 32)],
	],
	"load": [
		[Rect2(128, 66, 64, 32), Rect2(0, 32, 64, 32)],
	],
	"2p_duel": [
		[Rect2(128, 98, 64, 32), Rect2(0, 32, 64, 32)],
	],
	"trade": [
		[Rect2(128, 130, 64, 32), Rect2(0, 32, 64, 32)],
	],
	"option": [
		[Rect2(116, 162, 56, 32), Rect2(0, 32, 56, 32)],
		[Rect2(172, 162, 32, 32), Rect2(160, 0, 32, 32)],
	],
}

# The gray labels are exact atlas fragment assemblies. 2P DUEL, TRADE, and
# OPTION wrap through discontiguous SU.MRG page regions; drawing one broad crop
# introduced neighboring labels and was the visible source of the old spill.
# Each pair is [raw destination, atlas source].
const RAW_UNSELECTED_TEXT_FRAGMENTS := {
	"load": [
		[Rect2(136, 70, 48, 24), Rect2(48, 96, 48, 24)],
	],
	"2p_duel": [
		[Rect2(132, 102, 32, 24), Rect2(96, 96, 32, 24)],
		[Rect2(164, 102, 8, 24), Rect2(120, 8, 8, 24)],
		[Rect2(172, 102, 16, 24), Rect2(112, 32, 16, 24)],
	],
	"trade": [
		[Rect2(132, 134, 56, 8), Rect2(0, 120, 56, 8)],
		[Rect2(132, 142, 56, 8), Rect2(56, 120, 56, 8)],
		[Rect2(140, 150, 16, 8), Rect2(112, 56, 16, 8)],
		[Rect2(156, 150, 16, 8), Rect2(112, 120, 16, 8)],
		[Rect2(172, 150, 8, 8), Rect2(120, 0, 8, 8)],
	],
	"option": [
		[Rect2(124, 166, 40, 24), Rect2(216, 24, 40, 24)],
		[Rect2(164, 166, 32, 24), Rect2(208, 48, 32, 24)],
	],
}

# The same atlas also supplies the six actions after LOAD or a shop
# return. Each row contains selected, then unselected fragments as
# [destination x, y, source u, v, width, height] in raw PS1 coordinates.
const PROFILE_ACTIONS := ["campaign","free_duel","build_deck","library","password","save"]
const PROFILE_FRAGMENTS := [
	[[[108,26,0,128,104,32]],[[112,26,128,128,96,32]]],
	[[[100,58,0,192,120,32]],[[104,58,128,192,112,32]]],
	[[[116,90,0,0,64,32],[180,90,136,0,24,32],[120,90,128,32,80,32]],
	 [[120,90,0,32,56,32],[176,90,168,0,24,32],[124,94,192,0,64,24],[188,94,208,24,8,24]]],
	[[[108,122,0,224,104,32]],[[112,122,128,224,96,32]]],
	[[[116,154,0,0,64,32],[180,154,136,0,24,32],[120,154,128,96,80,32]],
	 [[120,154,0,32,56,32],[176,154,168,0,24,32],[124,158,240,48,16,24],[140,158,208,72,48,24],[188,158,208,96,8,24]]],
	[[[124,186,0,0,72,32],[136,186,72,0,48,32]],[[128,186,0,32,64,32],[136,190,0,96,48,24]]],
]
## Fields a row needs to slide in or out, and the first repeat of a held
## direction, then the time between repeats.
const TRAVEL := 16
const REPEAT := [23,4]
## Page fades start this long after the choice.
const DUSK := 16
enum Act { IDLE, RISE, ENTER, LEAVE, GONE }
var profile := false
var act := Act.IDLE
var fields := 0
## What the sliding rows leave behind: profile, row, style, place and light.
var echoes: Array = []
var _clock := 0.0
var _then := Callable()
var _glows: Node2D
var _atlas: Texture2D
var _held := 0
var _wait := 0
var _assets: FMPrivateRetailAssets
var _content_valid := false
var _selected_index := 0
var _selected_layers: Array[Node2D] = []
var _unselected_layers: Array[Node2D] = []
var _item_destinations: Array[Rect2] = []
var _notice_label: Label
var _notice_copy: Label
var _display: TextureRect


func configure(asset_service: FMPrivateRetailAssets) -> void:
	_assets = asset_service
	if is_inside_tree():
		_build_observed_menu()


func content_valid() -> bool:
	return _content_valid


func source_status() -> String:
	return SOURCE_STATUS


func ordered_action_ids() -> PackedStringArray:
	return PackedStringArray(PROFILE_ACTIONS if profile else ORDERED_ACTION_IDS)


func selected_index() -> int:
	return _selected_index


func selected_action_id() -> String:
	return ordered_action_ids()[_selected_index]


var sound: FMDiscAudio


func move_selection(delta: int) -> void:
	if delta == 0 or ORDERED_ACTION_IDS.is_empty():
		return
	var count := ordered_action_ids().size()
	_selected_index = posmod(_selected_index + delta, count)
	if sound:
		sound.cue("move")
	set_notice("")
	_update_selection_presentation()


static func slide(field: int) -> int:
	# In the console's fixed point.
	return (320*roundi(4096*sin(clampi(field,0,TRAVEL)*PI/32)))>>12


## The rows come from alternate sides, and the profile menu starts on the right.
func offset(row: int) -> int:
	var side := 1 if (row%2==0)==profile else -1
	match act:
		Act.RISE, Act.GONE: return 320*side
		Act.ENTER: return side*(320-slide(fields))
		Act.LEAVE: return side*slide(fields)
	return 0


static func row_fragments(in_profile: bool, row: int, style: int, echo := false) -> Array:
	if in_profile:
		return PROFILE_FRAGMENTS[row][style].map(func(f): return [Rect2(f[0],f[1],f[4],f[5]),Rect2(f[2],f[3],f[4],f[5])])
	var id: String = ORDERED_ACTION_IDS[row]
	if style==0:
		return ECHO_SELECTED_FRAGMENTS[id] if echo else RAW_SELECTED_FRAGMENTS[id]
	return RAW_UNSELECTED_PANEL_FRAGMENTS[id]+RAW_UNSELECTED_TEXT_FRAGMENTS.get(id,[])


## Slide the rows in, after the picture behind them has faded in if `faded`.
func arrive(faded: bool, old_echoes := []) -> void:
	if not _content_valid:
		return
	echoes = old_echoes
	act = Act.RISE if faded else Act.ENTER
	fields = 0
	if faded:
		FMPageCurtain.rise(_display).finished.connect(func():
			act = Act.ENTER
			fields = 0)
	_place_rows()


## Slide the rows out, then call `next`. The page also goes dark if `dusk`.
func depart(next: Callable, dusk: bool) -> void:
	act = Act.LEAVE
	fields = 0
	_then = next
	if dusk:
		FMPageCurtain.fall(_display,DUSK).finished.connect(_finish)


func _finish() -> void:
	act = Act.GONE
	var next := _then
	_then = Callable()
	if next.is_valid():
		next.call()


## A row was chosen with a button or the mouse. It first moves as in the
## original; activate_selection() acts at once.
func choose() -> void:
	if not _content_valid or act!=Act.IDLE:
		return
	var id := selected_action_id()
	if is_inside_tree():
		get_viewport().set_input_as_handled()
	if sound:
		sound.cue("ok")
	var emit := func(): action_confirmed.emit(id)
	if id=="new_game" and playable:
		act = Act.GONE
		_then = emit
		FMPageCurtain.fall(_display).finished.connect(_finish)
	elif profile and id!="save":
		depart(emit,true)
	else:
		emit.call()


## Without the imported disc data the choices only lead to a notice.
var playable := true


func _process(delta: float) -> void:
	_clock += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	while _clock>=1:
		_clock -= 1
		advance()


func advance() -> void:
	if _held and act==Act.IDLE:
		_wait -= 1
		if _wait<=0:
			_wait = REPEAT[1]
			move_selection(_held)
	if act in [Act.IDLE,Act.RISE,Act.GONE] and echoes.is_empty():
		return
	for echo in echoes:
		echo[4] -= 8
	echoes = echoes.filter(func(echo): return echo[4]>0)
	if act in [Act.ENTER,Act.LEAVE]:
		fields += 1
		if fields>TRAVEL:
			var left := act==Act.LEAVE
			act = Act.GONE if left else Act.IDLE
			if left and not FMPageCurtain.over(_display):
				_finish()
				return
		elif fields%2==1:
			for row in ordered_action_ids().size():
				echoes.append([profile,row,int(row!=_selected_index),offset(row),120])
	_place_rows()


func _place_rows() -> void:
	for row in _selected_layers.size():
		_selected_layers[row].position.x = offset(row)
		_unselected_layers[row].position.x = offset(row)
	for child in _glows.get_children():
		_glows.remove_child(child)
		child.free()
	for echo in echoes:
		var layer := Node2D.new()
		layer.position.x = echo[3]
		for pair in row_fragments(echo[0],echo[1],echo[2],true):
			var level: float = echo[4]/128.0
			var sprite := _region_sprite(_atlas,pair[0],pair[1],Color(level,level,level))
			sprite.material = _light()
			layer.add_child(sprite)
		_glows.add_child(layer)
	refresh_graphics()


static var _added: CanvasItemMaterial
static func _light() -> CanvasItemMaterial:
	if not _added:
		_added = CanvasItemMaterial.new()
		_added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _added


## Choose a row without a sound, for a menu that opens on it.
func point_at(row: int) -> void:
	_selected_index = posmod(row,ordered_action_ids().size())
	_update_selection_presentation()


func activate_selection() -> void:
	if _content_valid:
		# A synchronous listener can replace this screen immediately. Consume
		# the input before that happens so the same Enter/Cross cannot also
		# dismiss the first prompt on the newly created screen.
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		if sound:
			sound.cue("ok")
		action_confirmed.emit(selected_action_id())


func set_notice(message: String) -> void:
	if _notice_label == null:
		return
	_notice_label.text = message
	_notice_label.visible = not message.is_empty()
	if act==Act.GONE and not message.is_empty():
		# The page that should follow cannot open.
		arrive(FMPageCurtain.over(_display)!=null)
	_fit_framebuffer()


func _ready() -> void:
	name = "NativeRetailMainMenu"
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 320.0), maxf(custom_minimum_size.y, 240.0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit_framebuffer)
	_build_observed_menu()
	call_deferred("_claim_focus")


func _claim_focus() -> void:
	if is_inside_tree() and focus_mode != Control.FOCUS_NONE:
		grab_focus()


func _build_observed_menu() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_content_valid = false
	_selected_layers.clear()
	_unselected_layers.clear()
	_item_destinations.clear()
	_notice_label = null
	_notice_copy = null
	_display = null
	if _assets == null or not _assets.ready() or not _assets.has_asset(ATLAS_ASSET_ID):
		return
	for asset_id in ["title-background-page", "title-logo-page", "title-copyright-page"]:
		if not _assets.has_asset(asset_id):
			return

	var atlas := FMRetailTitleScreen._modulate_ps1_sprite(_assets.texture(ATLAS_ASSET_ID), 128)
	var title_background := _assets.texture("title-background-page")
	var title_logo := _assets.texture("title-logo-page")
	var title_copyright := _assets.texture("title-copyright-page")
	if atlas == null or title_background == null or title_logo == null or title_copyright == null:
		return

	var raw_viewport := SubViewport.new()
	raw_viewport.name = "RetailMainMenuRawViewport"
	raw_viewport.size = LOGICAL_SIZE
	raw_viewport.transparent_bg = false
	raw_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(raw_viewport)

	var raw_layers := Node2D.new()
	raw_layers.name = "RetailMainMenuRawLayers"
	raw_layers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	raw_viewport.add_child(raw_layers)
	var framebuffer_black := Polygon2D.new()
	framebuffer_black.name = "RetailMainMenuRawFramebufferBlack"
	framebuffer_black.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(320, 0), Vector2(320, 240), Vector2(0, 240),
	])
	framebuffer_black.color = Color.BLACK
	raw_layers.add_child(framebuffer_black)

	var base := FMRetailTitleScreen.compose_base(_assets, 16)
	var base_sprite := _region_sprite(base, Rect2(0, 0, 320, 240), Rect2(0, 0, 320, 240), Color.WHITE)
	base_sprite.name = "RetailMainMenuTracedTitleBase"
	raw_layers.add_child(base_sprite)
	_atlas = atlas
	_glows = Node2D.new()
	raw_layers.add_child(_glows)

	for index in ordered_action_ids().size():
		var action_id := ordered_action_ids()[index]
		if profile:
			var bounds := Rect2()
			for style in 2:
				var layer := Node2D.new()
				for f in PROFILE_FRAGMENTS[index][style]:
					var dest := Rect2(f[0],f[1],f[4],f[5])
					var src := Rect2(f[2],f[3],f[4],f[5])
					layer.add_child(_region_sprite(atlas,dest,src,Color.WHITE))
					bounds = bounds.merge(dest) if bounds.has_area() else dest
				raw_layers.add_child(layer)
				if style==0:
					_selected_layers.append(layer)
				else:
					_unselected_layers.append(layer)
			_item_destinations.append(bounds)
			continue
		var selected_layer := Node2D.new()
		selected_layer.name = "RetailMenuSelected_" + action_id.validate_node_name()
		for fragment in RAW_SELECTED_FRAGMENTS[action_id]:
			selected_layer.add_child(_region_sprite(atlas, fragment[0], fragment[1], Color.WHITE))
		raw_layers.add_child(selected_layer)
		_selected_layers.append(selected_layer)

		var unselected_layer := Node2D.new()
		unselected_layer.name = "RetailMenuUnselected_" + action_id.validate_node_name()
		for fragment in RAW_UNSELECTED_PANEL_FRAGMENTS[action_id]:
			unselected_layer.add_child(_region_sprite(atlas, fragment[0], fragment[1], Color.WHITE))
		if RAW_UNSELECTED_TEXT_FRAGMENTS.has(action_id):
			for fragment in RAW_UNSELECTED_TEXT_FRAGMENTS[action_id]:
				unselected_layer.add_child(_region_sprite(atlas, fragment[0], fragment[1], Color.WHITE))
		raw_layers.add_child(unselected_layer)
		_unselected_layers.append(unselected_layer)
		_item_destinations.append(RAW_HIT_DESTINATIONS[action_id])

	_notice_label = Label.new()
	_notice_label.name = "RetailMainMenuPortStatus"
	_notice_label.position = Vector2(8, 211)
	_notice_label.size = Vector2(304, 22)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_label.add_theme_font_size_override("font_size", 7)
	_notice_label.add_theme_color_override("font_color", Color("#e5c96f"))
	_notice_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_notice_label.add_theme_constant_override("outline_size", 2)
	_notice_label.visible = false
	raw_viewport.add_child(_notice_label)

	# Keep the output framebuffer at the GPU's actual 320x240 aperture. The
	# operating-system window is letterboxed only after this complete image.
	var viewport := SubViewport.new()
	viewport.name = "RetailMainMenuViewport"
	viewport.size = LOGICAL_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var output_layers := Node2D.new()
	output_layers.name = "RetailMainMenuOutputLayers"
	output_layers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(output_layers)
	var output_black := Polygon2D.new()
	output_black.name = "RetailMainMenuOutputBlack"
	output_black.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(320, 0), Vector2(320, 240), Vector2(0, 240),
	])
	output_black.color = Color.BLACK
	output_layers.add_child(output_black)

	var raw_frame := Sprite2D.new()
	raw_frame.name = "RetailMainMenuRawFrame"
	raw_frame.texture = raw_viewport.get_texture()
	raw_frame.centered = false
	raw_frame.position = RAW_FRAMEBUFFER_DESTINATION.position
	raw_frame.scale = RAW_FRAMEBUFFER_DESTINATION.size / Vector2(LOGICAL_SIZE)
	raw_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	output_layers.add_child(raw_frame)

	# Complete the 320x240 retail framebuffer first, then scale it. This keeps
	# the imported pixels and observed logical coordinates nearest-neighbour.
	var display := TextureRect.new()
	display.name = "RetailMainMenuFramebuffer"
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(display)
	_display = display
	_fit_framebuffer()

	_content_valid = true
	_selected_index = 0
	_update_selection_presentation()


func framebuffer_rect() -> Rect2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	var scale_factor := minf(size.x / float(LOGICAL_SIZE.x), size.y / float(LOGICAL_SIZE.y))
	var frame_size := Vector2(LOGICAL_SIZE) * scale_factor
	return Rect2((size - frame_size) * 0.5, frame_size)


func _fit_framebuffer() -> void:
	if _display == null:
		return
	var rectangle := framebuffer_rect()
	_display.position = rectangle.position
	_display.size = rectangle.size
	if _notice_copy:
		# The remastered view covers the small framebuffer and its label.
		var zoom := rectangle.size/Vector2(LOGICAL_SIZE)
		_notice_copy.text = _notice_label.text
		_notice_copy.visible = _notice_label.visible
		_notice_copy.position = _notice_label.position*zoom
		_notice_copy.size = _notice_label.size*zoom
		_notice_copy.add_theme_font_size_override("font_size",maxi(1,roundi(7*zoom.y)))
		_notice_copy.add_theme_constant_override("outline_size",maxi(1,roundi(2*zoom.y)))


func _region_sprite(texture: Texture2D, destination: Rect2, source: Rect2, modulation: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.region_enabled = true
	sprite.region_rect = source
	sprite.centered = false
	sprite.position = destination.position
	sprite.scale = destination.size / source.size
	sprite.modulate = modulation
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return sprite


func _update_selection_presentation() -> void:
	for index in _selected_layers.size():
		_selected_layers[index].visible = index == _selected_index
		_unselected_layers[index].visible = index != _selected_index
	refresh_graphics()


func refresh_graphics() -> void:
	if not _content_valid:
		return
	var view := FMHdView.attach(_display,FMHdScreens.menu(_assets,profile,_selected_index,range(ordered_action_ids().size()).map(offset),echoes) if FMHdScreens.active() else null)
	if view and not _notice_copy:
		_notice_copy = _notice_label.duplicate()
		view.add_child(_notice_copy)
	_fit_framebuffer()


func _gui_input(event: InputEvent) -> void:
	if _handle_navigation_event(event):
		if is_inside_tree():
			accept_event()
		return
	if act!=Act.IDLE:
		return
	if event is InputEventMouseMotion:
		var hovered := _item_at_position(event.position)
		if hovered >= 0 and hovered != _selected_index:
			_selected_index = hovered
			set_notice("")
			_update_selection_presentation()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var clicked := _item_at_position(event.position)
		if clicked >= 0:
			_selected_index = clicked
			_update_selection_presentation()
			choose()
			if is_inside_tree():
				accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if has_focus() and _handle_navigation_event(event):
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func _handle_navigation_event(event: InputEvent) -> bool:
	if not _content_valid:
		return false
	if event is InputEventKey and event.echo:
		return false
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	for way in [[-1,"ui_up",KEY_W],[1,"ui_down",KEY_S]]:
		if event.is_action_pressed(way[1]) or (event.is_pressed() and key==way[2]):
			_held = way[0]
			_wait = REPEAT[0]
			if act==Act.IDLE:
				move_selection(way[0])
			return true
		if _held==way[0] and (event.is_action_released(way[1]) or (not event.is_pressed() and key==way[2])):
			_held = 0
			return true
	var controller_start: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if event.is_action_pressed("ui_accept") or controller_start or (event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE,KEY_X]):
		choose()
		return true
	if profile and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode==KEY_Z)):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		if act==Act.IDLE:
			if sound:
				sound.cue("cancel")
			depart(profile_closed.emit,false)
		return true
	# Circle/B does nothing at the retail top-level menu. Escape is a desktop
	# escape hatch, deliberately separate from the emulated controller action.
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		developer_hub_requested.emit()
		return true
	if event.is_action_pressed("ui_cancel"):
		return true
	return false


func _item_at_position(local_position: Vector2) -> int:
	var raw := _local_to_raw(local_position)
	if not is_finite(raw.x) or not is_finite(raw.y):
		return -1
	for index in _item_destinations.size():
		if _item_destinations[index].grow(3.0).has_point(raw):
			return index
	return -1


func _local_to_raw(local_position: Vector2) -> Vector2:
	var frame := framebuffer_rect()
	if frame.size.x <= 0.0 or frame.size.y <= 0.0 or not frame.has_point(local_position):
		return Vector2(INF, INF)
	var output := Vector2(
		(local_position.x - frame.position.x) * float(LOGICAL_SIZE.x) / frame.size.x,
		(local_position.y - frame.position.y) * float(LOGICAL_SIZE.y) / frame.size.y
	)
	if output.x < RETAIL_VISIBLE_APERTURE.position.x or output.x >= RETAIL_VISIBLE_APERTURE.end.x:
		return Vector2(INF, INF)
	if output.y < RETAIL_VISIBLE_APERTURE.position.y or output.y >= RETAIL_VISIBLE_APERTURE.end.y:
		return Vector2(INF, INF)
	return Vector2(
		(output.x - RAW_FRAMEBUFFER_DESTINATION.position.x) * float(LOGICAL_SIZE.x) / RAW_FRAMEBUFFER_DESTINATION.size.x,
		output.y
	)
