class_name FMRetailTitleScreen
extends Control

signal start_pressed
## Nobody pressed START for a while, and the title has gone dark.
signal idled
var sound: FMDiscAudio

const LOGICAL_SIZE := Vector2i(320, 240)
const TRACE_LAYOUT_ID := "slus-01411-title-gpu-v1"
const DITHER_MATRIX := [-4, 0, -3, 1, 2, -2, 3, -1, -3, 1, -4, 0, 3, -1, 2, -2]
# NTSC 320x240 timing corroborated by consecutive VSync timestamps in the
# title trace. Presentation ticks never feed the deterministic gameplay core.
const PRESENTATION_FRAME_RATE := 53693175.0 / (3413.0 * 263.0)
const PROMPT_CYCLE_FRAMES := 124
## The movie's white picture fades off the title, and after this many fields
## without START the movie comes back.
const FLASH := 21
const PATIENCE := 3005
const PROMPT_ATLAS_ORIGIN := Vector2(128, 128)

const BACKGROUND_RECTS := [
	[Rect2(256, 0, 64, 240), Rect2(0, 0, 64, 240)],
	[Rect2(192, 0, 64, 240), Rect2(192, 0, 64, 240)],
	[Rect2(128, 0, 64, 240), Rect2(128, 0, 64, 240)],
	[Rect2(64, 0, 64, 240), Rect2(64, 0, 64, 240)],
	[Rect2(0, 0, 64, 240), Rect2(0, 0, 64, 240)],
]
const LOGO_RECTS := [
	[Rect2(0, 0, 128, 128), Rect2(0, 0, 128, 128)],
	[Rect2(128, 0, 128, 128), Rect2(128, 0, 128, 128)],
	[Rect2(128, 128, 128, 40), Rect2(0, 168, 128, 40)],
	[Rect2(256, 56, 56, 80), Rect2(128, 176, 56, 80)],
	[Rect2(256, 136, 64, 32), Rect2(192, 224, 64, 32)],
	[Rect2(256, 24, 64, 32), Rect2(192, 192, 64, 32)],
	[Rect2(0, 128, 128, 40), Rect2(0, 128, 128, 40)],
]
const COPYRIGHT_RECTS := [
	[Rect2(27, 200, 128, 16), Rect2(0, 208, 128, 16)],
	[Rect2(155, 200, 128, 16), Rect2(0, 224, 128, 16)],
	[Rect2(283, 200, 16, 16), Rect2(0, 240, 16, 16)],
]
const PUSH_START_RECTS := [
	[Rect2(46, 177, 56, 16), Rect2(128, 128, 56, 16)],
	[Rect2(102, 177, 72, 16), Rect2(184, 128, 72, 16)],
	[Rect2(174, 177, 104, 16), Rect2(128, 144, 104, 16)],
]

var _assets: FMPrivateRetailAssets
var _content_valid := false
var _start_requested := false
var _display: TextureRect
var _prompt_sprites: Array[Sprite2D] = []
var _prompt_textures: Dictionary = {}
var _prompt_elapsed := 0.0
var _prompt_shade := 128
## Set when there is a movie to go back to.
var attract := false
var _flash := -1.0
var _white: ColorRect
var _falling := false


func configure(asset_service: FMPrivateRetailAssets) -> void:
	_assets = asset_service
	if is_inside_tree():
		_build_exact_frame()


func content_valid() -> bool:
	return _content_valid


func _ready() -> void:
	name = "NativeExactRetailTitle"
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 320.0), maxf(custom_minimum_size.y, 240.0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_fit_framebuffer)
	_build_exact_frame()
	_focus_if_active.call_deferred()


func _focus_if_active() -> void:
	if is_inside_tree() and is_visible_in_tree():
		grab_focus()


func _build_exact_frame() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_content_valid = false
	_start_requested = false
	_display = null
	_prompt_sprites.clear()
	_prompt_textures.clear()
	_prompt_elapsed = 0.0
	_prompt_shade = 128
	if _assets == null or not _assets.ready():
		return
	for asset_id in ["title-background-page", "title-logo-page", "title-copyright-page", "title-push-start-page"]:
		if not _assets.has_asset(asset_id):
			return
	var background := _assets.texture("title-background-page")
	var logo := _assets.texture("title-logo-page")
	var copyright := _assets.texture("title-copyright-page")
	var push_start := _assets.texture("title-push-start-page")
	if background == null or logo == null or copyright == null or push_start == null:
		return

	var viewport := SubViewport.new()
	viewport.name = "RetailTitleViewport"
	viewport.size = LOGICAL_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var root := Node2D.new()
	root.name = "RetailTitleLayers"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(root)
	# Reproduce the traced PS1 arithmetic before uploading a completed base
	# texture. Host CanvasItem interpolation and 8-bit subtraction do not match
	# the console's affine UV stepping, dither, and 5-bit framebuffer.
	var base := _region_sprite(compose_base(_assets), Rect2(0, 0, 320, 240), Rect2(0, 0, 320, 240), Color.WHITE)
	base.name = "RetailTitleTracedBase"
	root.add_child(base)
	# GP0 sprite modulation operates on the palette's five-bit channels before
	# expanding the result for a modern display. Multiplying the decoded RGB8
	# texture by 0.625 creates colors the PS1 cannot output (white becomes 159
	# instead of the traced shade's 156). Rectangles do not receive dithering.
	# Only the 128x32 prompt region needs variants, not the entire 256x256
	# source page. Precompute all 33 observed integer shades once; no per-frame
	# image decoding, allocations, or floating-point host color multiplication.
	var prompt_region := ImageTexture.create_from_image(push_start.get_image().get_region(Rect2i(128, 128, 128, 32)))
	for shade in range(64, 129, 2):
		_prompt_textures[shade] = _modulate_ps1_sprite(prompt_region, shade)
	for pair in PUSH_START_RECTS:
		var source := Rect2(pair[1])
		source.position -= PROMPT_ATLAS_ORIGIN
		var prompt := _region_sprite(_prompt_textures[128], pair[0], source, Color.WHITE)
		root.add_child(prompt)
		_prompt_sprites.append(prompt)

	# Keep the renderer at the traced 320x240 coordinate space and only scale
	# its completed framebuffer. SubViewportContainer.stretch resizes the
	# viewport itself, which would turn the PS1 coordinates into an unscaled
	# island in the upper-left corner of the native stage.
	var display := TextureRect.new()
	display.name = "RetailTitleFramebuffer"
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(display)
	_display = display
	_fit_framebuffer()
	_content_valid = true
	refresh_graphics()


## START: the prompt goes out, the picture darkens to the menu's level, and
## the menu's rows follow.
const DIM := 16
const HANDOVER := 21
var _handover := -1.0


## Come out of the movie's last picture.
func flash() -> void:
	if not _content_valid:
		return
	_white = ColorRect.new()
	_white.name = "Flash"
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_white.material = glow
	_white.color = Color8(247,247,247)
	_display.add_child(_white)
	_flash = 0


func _shine(delta: float) -> void:
	_flash += delta*PRESENTATION_FRAME_RATE
	var level := (maxi(0,243-12*int(_flash))>>3)*255/31
	_white.color = Color8(level,level,level)
	if _flash>=FLASH:
		_flash = -1
		_white.queue_free()


var _shadow: ColorRect


func _hand_over(delta: float) -> void:
	_handover += delta*PRESENTATION_FRAME_RATE
	var field := int(_handover)
	if not _shadow:
		_shadow = ColorRect.new()
		_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var dark := CanvasItemMaterial.new()
		dark.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
		_shadow.material = dark
		_display.add_child(_shadow)
	var level := clampi(field-2,0,DIM)
	_shadow.color = Color8(level*255/31,level*255/31,level*255/31)
	_prompt_shade = maxi(0,prompt_shade_at_frame(int(_prompt_elapsed*PRESENTATION_FRAME_RATE))-16*maxi(0,field-1))
	for sprite in _prompt_sprites:
		sprite.texture = _prompt_textures[128]
		sprite.modulate = Color8(_prompt_shade*255/128,_prompt_shade*255/128,_prompt_shade*255/128)
		sprite.visible = _prompt_shade>0
	if FMHdScreens.active():
		refresh_graphics()
	if field>=HANDOVER:
		_handover = -1
		start_pressed.emit()


func _process(delta: float) -> void:
	if _handover>=0:
		_hand_over(delta)
	if _flash>=0:
		_shine(delta)
	if not _content_valid or _start_requested:
		return
	_prompt_elapsed += delta
	if attract and not _falling and _prompt_elapsed*PRESENTATION_FRAME_RATE>=PATIENCE:
		_falling = true
		FMPageCurtain.fall(self).finished.connect(idled.emit,CONNECT_DEFERRED)
	var shade := prompt_shade_at_frame(int(_prompt_elapsed * PRESENTATION_FRAME_RATE))
	if shade == _prompt_shade:
		return
	_prompt_shade = shade
	for sprite in _prompt_sprites:
		sprite.texture = _prompt_textures[shade]
	if FMHdScreens.active():
		refresh_graphics()


func refresh_graphics() -> void:
	if _content_valid:
		FMHdView.attach(_display,FMHdScreens.title(_assets,_prompt_shade/128.0) if FMHdScreens.active() else null)


static func prompt_shade_at_frame(frame: int) -> int:
	# Three cycles in a 359-frame trace establish 61 full-bright frames,
	# 32 descending frames (126..64), then 31 ascending frames (66..126).
	var phase := posmod(frame, PROMPT_CYCLE_FRAMES)
	if phase <= 60:
		return 128
	if phase <= 92:
		return 128 - (phase - 60) * 2
	return 64 + (phase - 92) * 2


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


static func _modulate_ps1_sprite(texture: Texture2D, modulation: int) -> Texture2D:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null or image.is_empty():
		return null
	modulation = clampi(modulation, 0, 255)
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	for offset in range(0, pixels.size(), 4):
		for channel in 3:
			var color5 := mini(31, ((int(pixels[offset + channel]) >> 3) * modulation) >> 7)
			pixels[offset + channel] = (color5 << 3) | (color5 >> 2)
	return ImageTexture.create_from_image(Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, pixels))


static func compose_base(assets: FMPrivateRetailAssets, subtract5: int = 0) -> Texture2D:
	var background := assets.texture("title-background-page").get_image().get_data()
	var pixels := PackedByteArray()
	pixels.resize(320 * 240 * 4)
	# These FT4 quads cover 64x240 pixels, but their endpoint UVs span 63x239.
	# The GPU interpolator uses 12 fractional bits, rounded at half a texel.
	# Each quad is split along top-right to bottom-left; the second triangle
	# anchors V at its lower vertex. The 224-unit remainder is 239*4096-240*4078.
	for y in 240:
		var shade8 := int((y * 255 + 120) / 240)
		for x in 320:
			var local_x := x % 64
			var u := (int(x / 64) % 4) * 64 + ((local_x * 4032 + 2048) >> 12)
			var triangle_remainder := 224 if local_x * 240 + y * 64 >= 15360 else 0
			var v := (y * 4078 + 2048 + triangle_remainder) >> 12
			var source_offset := (v * 256 + u) * 4
			var destination_offset := (y * 320 + x) * 4
			var dither := int(DITHER_MATRIX[(y & 3) * 4 + (x & 3)])
			var foreground5 := clampi(shade8 + dither, 0, 255) >> 3
			for channel in 3:
				var background5 := clampi(((int(background[source_offset + channel]) >> 3) * 8 + dither) >> 3, 0, 31)
				var color5 := maxi(background5 - foreground5, 0)
				pixels[destination_offset + channel] = (color5 << 3) | (color5 >> 2)
			pixels[destination_offset + 3] = 255
	_blit_rectangles(pixels, assets.texture("title-logo-page"), LOGO_RECTS)
	_blit_rectangles(pixels, assets.texture("title-copyright-page"), COPYRIGHT_RECTS)
	# Main menu GP0 0x2A808080, ABR2: subtract sixteen from every 5-bit channel
	# after copyright. It is a flat, untextured quad, so dithering is not applied.
	if subtract5 > 0:
		for offset in range(0, pixels.size(), 4):
			for channel in 3:
				var color5 := maxi((int(pixels[offset + channel]) >> 3) - subtract5, 0)
				pixels[offset + channel] = (color5 << 3) | (color5 >> 2)
	return ImageTexture.create_from_image(Image.create_from_data(320, 240, false, Image.FORMAT_RGBA8, pixels))


static func _blit_rectangles(destination: PackedByteArray, texture: Texture2D, rectangles: Array) -> void:
	var source := texture.get_image().get_data()
	for pair in rectangles:
		var target := Rect2i(pair[0])
		var uv := Rect2i(pair[1])
		for y in target.size.y:
			for x in target.size.x:
				var source_offset := ((uv.position.y + y) * 256 + uv.position.x + x) * 4
				if source[source_offset + 3] == 0:
					continue
				var destination_offset := ((target.position.y + y) * 320 + target.position.x + x) * 4
				for channel in 3:
					var color5 := int(source[source_offset + channel]) >> 3
					destination[destination_offset + channel] = (color5 << 3) | (color5 >> 2)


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


func _gui_input(event: InputEvent) -> void:
	if not _content_valid:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if framebuffer_rect().has_point(event.position):
			_request_start()
			if is_inside_tree():
				accept_event()
	elif _handle_navigation_event(event):
		if is_inside_tree():
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if has_focus() and _handle_navigation_event(event):
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func _handle_navigation_event(event: InputEvent) -> bool:
	if not _content_valid or (event is InputEventKey and event.echo):
		return false
	var keyboard_start: bool = event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var controller_start: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if event.is_action_pressed("ui_accept") or keyboard_start or controller_start:
		_request_start()
		return true
	return false


func _request_start() -> void:
	if _start_requested or _falling:
		return
	_start_requested = true
	# The listener may synchronously replace the title with the menu. Claim
	# this press before emitting so the next screen cannot also accept it.
	if is_inside_tree():
		get_viewport().set_input_as_handled()
		if sound:
			sound.cue("ok")
	_handover = 0
