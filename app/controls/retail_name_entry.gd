class_name FMRetailNameEntry
extends Control

## Native reconstruction from SLUS_014.11 GPU packets. Artwork is loaded only
## from the locally verified v2 cache. No captured framebuffer is distributed.
signal name_confirmed(profile_name: String)
signal canceled

const LOGICAL_SIZE := Vector2i(320, 240)
const MAX_NAME_LENGTH := 6
const ROWS := ["ABCDEFGHIJK", "LMNOPQRSTUV", "WXYZ       ", "abcdefghijk", "lmnopqrstuv", "wxyz       ", "0123456789 ", "+-*/&$%!?.:"]
const REQUIRED_ASSETS := ["name-entry-background-left", "name-entry-background-right", "name-entry-cursor", "retail-font-orange", "retail-font-page"]

var _assets: FMPrivateRetailAssets
var _pages: Dictionary = {}
var _base: Image
var _frame: Image
var _display: TextureRect
var _texture: ImageTexture
var _slots := "      "
var _caret := 0
var _selection := Vector2i.ZERO
var _prompt := true
var _valid := false
var _submitted := false


func configure(assets: FMPrivateRetailAssets) -> void:
	_assets = assets
	if is_inside_tree():
		_build()


func _ready() -> void:
	name = "RetailNameEntry"
	custom_minimum_size = Vector2(320, 240)
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit)
	_build()
	grab_focus()


func content_valid() -> bool:
	return _valid


func entered_name() -> String:
	return _slots.strip_edges()


func caret_index() -> int:
	return _caret


func raw_frame() -> Image:
	return _frame.duplicate() if _frame != null else null


func dismiss_prompt() -> void:
	_prompt = false
	_redraw_frame()


func insert_character(character: String) -> void:
	if _submitted or character.length() != 1 or (character != " " and large_glyph(character).size == Vector2i.ZERO):
		return
	_slots = _slots.left(_caret) + character + _slots.substr(_caret + 1)
	_caret = mini(_caret + 1, MAX_NAME_LENGTH - 1)
	_redraw_frame()


func move_caret(delta: int) -> void:
	_caret = clampi(_caret + delta, 0, MAX_NAME_LENGTH - 1)
	_redraw_frame()


func select_end() -> void:
	_selection = Vector2i(12, 6)
	_redraw_frame()


func activate_selection() -> void:
	if not _valid or _submitted:
		return
	if _prompt:
		dismiss_prompt()
	elif _selection.x >= 12:
		if _selection.y == 6:
			if not entered_name().is_empty():
				_submitted = true
				name_confirmed.emit(entered_name())
		else:
			move_caret(-1 if _selection.x == 12 else 1)
	else:
		insert_character(ROWS[_selection.y][_selection.x])


func resume_editing() -> void:
	_submitted = false
	grab_focus()


func move_selection(delta: Vector2i) -> void:
	if _prompt or _submitted:
		return
	if _selection.x >= 12:
		if delta.x < 0:
			_selection = Vector2i(12, 4) if _selection == Vector2i(13, 4) else Vector2i(10, _selection.y)
		elif delta.x > 0 and _selection.y == 4:
			_selection.x = 13 if _selection.x == 12 else 12
		elif delta.y != 0:
			_selection = Vector2i(12, 6 if _selection.y == 4 else 4)
	elif delta.x != 0:
		if delta.x > 0 and _selection.x == 10 and _selection.y in [4, 6]:
			_selection.x = 12
		else:
			_selection.x = posmod(_selection.x + delta.x, 11)
	else:
		_selection.y = posmod(_selection.y + delta.y, 8)
	_redraw_frame()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _valid or _submitted:
		return
	if event is InputEventKey and event.echo:
		return
	var handled := true
	var screen := get_viewport() # A name can lead to another page at once.
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		canceled.emit() # Desktop escape hatch, not a claimed retail button.
	elif event.is_action_pressed("ui_up"):
		move_selection(Vector2i.UP)
	elif event.is_action_pressed("ui_down"):
		move_selection(Vector2i.DOWN)
	elif event.is_action_pressed("ui_left"):
		move_selection(Vector2i.LEFT)
	elif event.is_action_pressed("ui_right"):
		move_selection(Vector2i.RIGHT)
	elif (event is InputEventKey and event.pressed and event.keycode == KEY_ENTER) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START):
		if _prompt:
			dismiss_prompt()
		else:
			select_end()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and event.keycode == KEY_X):
		activate_selection()
	elif event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode in [KEY_Z, KEY_BACKSPACE]):
		if _prompt:
			dismiss_prompt()
		else:
			move_caret(-1) # Observed Circle moves left without deleting.
	else:
		handled = false
	if handled:
		screen.set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not _valid or _submitted or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var rect := _frame_rect()
	if not rect.has_point(event.position):
		return
	var point: Vector2 = (event.position - rect.position) * Vector2(LOGICAL_SIZE) / rect.size
	if _prompt:
		dismiss_prompt()
	elif Rect2(260, 130, 40, 20).has_point(point):
		select_end()
		activate_selection()
	elif Rect2(260, 94, 40, 20).has_point(point):
		_selection = Vector2i(12 if point.x < 280 else 13, 4)
		activate_selection()
	elif Rect2(20, 22, 220, 144).has_point(point):
		_selection = Vector2i(clampi(int((point.x - 20) / 20), 0, 10), clampi(int((point.y - 22) / 18), 0, 7))
		activate_selection()
	accept_event()


func _build() -> void:
	_valid = false
	_pages.clear()
	if _assets == null:
		return
	for id in REQUIRED_ASSETS:
		if not _assets.has_asset(id):
			return
		_pages[id] = _assets.texture(id).get_image()
	for id in ["story-panel-page-palette-0", "story-panel-page-palette-1", "general-ui-icon-page"]:
		_pages[id] = _assets.texture(id).get_image()
	_base = Image.create(320, 240, false, Image.FORMAT_RGBA8)
	_base.fill(Color.BLACK)
	_blit(_base, _pages["name-entry-background-left"], Rect2i(0, 0, 256, 240), Vector2i.ZERO, 64)
	_blit(_base, _pages["name-entry-background-right"], Rect2i(0, 0, 64, 240), Vector2i(256, 0), 64)
	var font: Image = _pages["retail-font-page"]
	for row in ROWS.size():
		for column in ROWS[row].length():
			_blit(_base, font, large_glyph(ROWS[row][column]), Vector2i(22 + 20 * column, 24 + 18 * row))
	var orange: Image = _pages["retail-font-orange"]
	_blit(_base, orange, Rect2i(176, 120, 16, 16), Vector2i(262, 96))
	_blit(_base, orange, Rect2i(192, 120, 16, 16), Vector2i(282, 96))
	_blit(_base, orange, Rect2i(224, 120, 16, 16), Vector2i(264, 132))
	_blit(_base, orange, Rect2i(240, 120, 16, 16), Vector2i(280, 132))
	if _display == null:
		_display = TextureRect.new()
		_display.name = "NameEntryFramebuffer"
		_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_display.stretch_mode = TextureRect.STRETCH_SCALE
		_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_display)
	_valid = true
	_redraw_frame()
	_fit()


func _redraw_frame() -> void:
	if not _valid:
		return
	_frame = _base.duplicate()
	for index in MAX_NAME_LENGTH:
		_blit(_frame, _pages["retail-font-page"], large_glyph(_slots[index]), Vector2i(112 + index * 16, 204))
	_blit(_frame, _pages["name-entry-cursor"], Rect2i(144, 128, 32, 32), Vector2i(107 + _caret * 16, 199), 128, true)
	var center := Vector2i(30 + _selection.x * 20, 32 + _selection.y * 18)
	var half_width := 9
	if _selection.x >= 12:
		center = Vector2i(280, 140) if _selection.y == 6 else Vector2i(270 + (_selection.x - 12) * 20, 104)
		if _selection.y == 6:
			half_width = 19
	_glow_line(center + Vector2i(half_width - 3, 0), Vector2i(320, center.y), 255, 0)
	_glow_line(center - Vector2i(half_width - 3, 0), Vector2i(0, center.y), 255, 0)
	_glow_line(center + Vector2i(0, 6), Vector2i(center.x, 192), 255, 0)
	_glow_line(center - Vector2i(0, 6), Vector2i(center.x, 0), 255, 0)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var corner := center + Vector2i(sx * half_width, sy * 9)
			_glow_line(center + Vector2i(sx * half_width, sy * 5), corner, 255, 255)
			_glow_line(corner, corner - Vector2i(sx * 4, 0), 255, 255)
	if _prompt:
		for pair in FMRetailStoryDialogue.FRAME_PALETTE_0:
			_blit(_frame, _pages["story-panel-page-palette-0"], Rect2i(pair[1]), Vector2i(pair[0].position))
		for pair in FMRetailStoryDialogue.FRAME_PALETTE_1:
			_blit(_frame, _pages["story-panel-page-palette-1"], Rect2i(pair[1]), Vector2i(pair[0].position))
		var text := "Input your NAME!"
		for index in text.length():
			_blit(_frame, _pages["retail-font-page"], Rect2i(FMRetailBitmapFont.glyph_source(text[index])), Vector2i(56 + index * 8, 186))
		_blit(_frame, _pages["general-ui-icon-page"], Rect2i(16, 48, 16, 16), Vector2i(288, 208))
	if _texture == null:
		_texture = ImageTexture.create_from_image(_frame)
		_display.texture = _texture
	else:
		_texture.update(_frame)
	refresh_graphics()


func refresh_graphics() -> void:
	if _valid:
		FMHdView.attach(_display,FMHdScreens.name_entry(_assets,self) if FMHdScreens.active() else null)


static func large_glyph(character: String) -> Rect2i:
	if character.is_empty() or character == " ":
		return Rect2i()
	var code := character.unicode_at(0)
	var index := -1
	if code >= 33 and code <= 63:
		index = code - 33
	elif code >= 65 and code <= 90:
		index = code - 65 + 32
	elif code >= 96 and code <= 122:
		index = code - 96 + 64
	if index < 0:
		return Rect2i()
	return Rect2i((index % 16) * 16, 72 + (index / 16) * 16, 16, 16)


static func _expand5(value: int) -> int:
	return (value << 3) | (value >> 2)


static func _blit(target: Image, source: Image, region: Rect2i, destination: Vector2i, shade: int = 128, half_blend: bool = false) -> void:
	for y in region.size.y:
		for x in region.size.x:
			var point := destination + Vector2i(x, y)
			if point.x < 0 or point.y < 0 or point.x >= target.get_width() or point.y >= target.get_height():
				continue
			var pixel := source.get_pixelv(region.position + Vector2i(x, y))
			if pixel.a8 == 0:
				continue
			var channels := Vector3i((pixel.r8 >> 3) * shade / 128, (pixel.g8 >> 3) * shade / 128, (pixel.b8 >> 3) * shade / 128)
			if half_blend:
				var back := target.get_pixelv(point)
				channels = Vector3i((channels.x >> 1) + (back.r8 >> 4), (channels.y >> 1) + (back.g8 >> 4), (channels.z >> 1) + (back.b8 >> 4))
			target.set_pixelv(point, Color8(_expand5(channels.x), _expand5(channels.y), _expand5(channels.z)))


func _glow_line(from: Vector2i, to: Vector2i, start: int, finish: int) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for index in steps + 1:
		var t := float(index) / maxi(1, steps)
		var point := Vector2i(Vector2(from).lerp(Vector2(to), t).round())
		if point.x < 0 or point.y < 0 or point.x >= 320 or point.y >= 240:
			continue
		var back := _frame.get_pixelv(point)
		var dither := int(FMRetailTitleScreen.DITHER_MATRIX[(point.y & 3) * 4 + (point.x & 3)])
		var foreground := clampi(roundi(lerpf(start, finish, t)) + dither, 0, 255) >> 3
		var green := mini(31, (back.g8 >> 3) + foreground)
		_frame.set_pixelv(point, Color8(back.r8, _expand5(green), back.b8))


func _frame_rect() -> Rect2:
	var factor := minf(size.x / 320.0, size.y / 240.0)
	var fitted := Vector2(320, 240) * factor
	return Rect2((size - fitted) * 0.5, fitted)


func _fit() -> void:
	if _display != null:
		var rect := _frame_rect()
		_display.position = rect.position
		_display.size = rect.size
