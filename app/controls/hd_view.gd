class_name FMHdView
extends Control

## Replays a recorded frame over the 320x240 picture at window resolution.
const CANVAS := preload("res://controls/hd_canvas.gdshader")
const SUBTRACT := preload("res://controls/hd_subtract.gdshader")
const FLAT := preload("res://controls/hd_flat.gdshader")
const MASK := preload("res://controls/hd_mask.gdshader")
const LENS := preload("res://controls/hd_lens.gdshader")
const SMOOTH := preload("res://controls/modern.gdshader")
const CAPTURES := 96
const CAPTURE_SCALE := 6
static var _materials: Array[ShaderMaterial] = []
static var _white: ImageTexture
static var _captures := {}
var _items: Array[RID] = []
var _keep: Array = []
var _root := RID()
var list: FMHdList
## Part of the 320x240 frame to show, and where. By default all of it.
var region := FMHdList.SCREEN
var place := Rect2()


## Every framebuffer display goes through here instead of texture.update().
static func put(target: TextureRect, image: Image) -> void:
	if FMHdPack.survey:
		return
	if target.texture is ImageTexture and target.texture.get_size()==Vector2(image.get_size()):
		(target.texture as ImageTexture).update(image)
	else:
		target.texture = ImageTexture.create_from_image(image)
	attach(target,image.get_meta("hd") if image.has_meta("hd") else null)


## Cover a display with its remastered list, or uncover it.
static func attach(target: Control, record: FMHdList) -> FMHdView:
	var view: FMHdView = target.get_node_or_null("HdView")
	if record and FMDuelRaster.remaster:
		if not view:
			view = FMHdView.new()
			view.name = "HdView"
			target.add_child(view)
			target.move_child(view,0)
		view.present(record)
	elif view:
		view.clear()
	return view


func clear() -> void:
	hide()
	list = null
	_keep.clear()
	for item in _items:
		RenderingServer.canvas_item_clear(item)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	show_behind_parent = false


func _ready() -> void:
	get_parent().resized.connect(_fit)
	_fit()


func _exit_tree() -> void:
	if get_parent() and get_parent().resized.is_connected(_fit):
		get_parent().resized.disconnect(_fit)


func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		for item in _items:
			RenderingServer.free_rid(item)
		_items.clear()
		if _root.is_valid():
			RenderingServer.free_rid(_root)


# Match the picture inside its display, including centered aspect fits.
func _fit() -> void:
	var owner_rect := get_parent() as Control
	var area := Rect2(Vector2.ZERO,owner_rect.size)
	var target := owner_rect as TextureRect
	if place.has_area():
		area = place
	elif target and target.stretch_mode in [TextureRect.STRETCH_KEEP_ASPECT_CENTERED,TextureRect.STRETCH_KEEP_ASPECT] and target.texture:
		var full := target.texture.get_size()
		var zoom := minf(target.size.x/full.x,target.size.y/full.y)
		area.size = full*zoom
		if target.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
			area.position = (target.size-area.size)/2
	position = area.position
	size = area.size
	if _root.is_valid():
		RenderingServer.canvas_item_set_transform(_root,Transform2D(0,size/region.size,0,-region.position*size/region.size))


func present(record: FMHdList) -> void:
	FMHdPack.clock += 1
	list = record
	if not _root.is_valid():
		_root = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_root,get_canvas_item())
	_fit()
	show()
	_keep = paint(_root,_items,record,get_viewport_rid())


func get_viewport_rid() -> RID:
	return get_viewport().get_viewport_rid() if is_inside_tree() else RID()


static func _shared() -> void:
	if _white:
		return
	var pixel := Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(pixel)
	for shader in [CANVAS,SUBTRACT,MASK,LENS,SMOOTH,FLAT]:
		var material := ShaderMaterial.new()
		material.shader = shader
		_materials.append(material)


## Returns the textures, which must outlive the submitted commands.
static func paint(root: RID, items: Array[RID], record: FMHdList, viewport: RID, clear := false) -> Array:
	_shared()
	var keep := []
	var used := 0
	var current := -1
	var item := RID()
	# Every frame starts from black, not from the picture underneath.
	# A clear capture starts from nothing.
	var base := FMHdList.Op.new()
	base.to = FMHdList.SCREEN
	base.tint = Color(0,0,0,1)
	var start := [] if clear else [base]
	for op: FMHdList.Op in start+record.ops:
		var style := 0
		if op.kind==FMHdList.Kind.LENS:
			style = 3
		elif op.kind==FMHdList.Kind.SNAPSHOT:
			style = 4
		elif op.blend==FMHdList.Blend.SUBTRACT:
			style = 1
		elif op.blend==FMHdList.Blend.MASK:
			style = 2
		elif op.kind==FMHdList.Kind.RECT and op.source is FMHdPack.Slot:
			style = 5
		var source: Variant = op.source
		var wrap: bool = source is FMHdPack.Slot and source.window!=0
		var state := style+(8 if wrap else 0)
		if state!=current or style in [3,4]:
			if used==items.size():
				items.append(RenderingServer.canvas_item_create())
				RenderingServer.canvas_item_set_parent(items[used],root)
				RenderingServer.canvas_item_set_draw_index(items[used],used)
			item = items[used]
			used += 1
			current = state
			RenderingServer.canvas_item_clear(item)
			RenderingServer.canvas_item_set_visible(item,true)
			RenderingServer.canvas_item_set_material(item,_materials[style].get_rid())
			RenderingServer.canvas_item_set_default_texture_filter(item,RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST if style==4 else RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
			RenderingServer.canvas_item_set_default_texture_repeat(item,RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_ENABLED if wrap else RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_DISABLED)
			RenderingServer.canvas_item_set_copy_to_backbuffer(item,style==3,Rect2())
		if style==4:
			var shot := ImageTexture.create_from_image(op.picture)
			keep.append(shot)
			RenderingServer.canvas_item_add_texture_rect(item,FMHdList.SCREEN,shot.get_rid())
			continue
		var texture := _white.get_rid()
		var cells := Vector2.ONE
		if source is FMHdPack.Slot:
			var picture: Texture2D = source.texture(op.layer)
			keep.append(picture)
			texture = picture.get_rid()
			cells = picture.get_size()
		elif source is Texture2D:
			keep.append(source)
			texture = source.get_rid()
			cells = source.get_size()
		elif source is FMHdList.Capture:
			texture = _captured(source,viewport)
		if op.kind==FMHdList.Kind.RECT:
			if source is FMHdPack.Slot:
				var from := Rect2((op.from.position-source.region.position)/source.region.size*cells,op.from.size/source.region.size*cells)
				# Half a texel more than the clip, so that the smaller mipmap
				# can't pick up what lies beside this piece on its page.
				if cells.x>source.region.size.x*2:
					# A mirrored piece has a negative width.
					from = Rect2(from.position+Vector2(0.5,0.5),from.size-from.size.sign())
				RenderingServer.canvas_item_add_texture_rect_region(item,op.to,texture,from,op.tint,false,true)
			else:
				RenderingServer.canvas_item_add_texture_rect(item,op.to,texture,false,op.tint)
		else:
			var indices := PackedInt32Array(range(op.points.size()))
			RenderingServer.canvas_item_add_triangle_array(item,indices,op.points,op.colors,op.uvs,PackedInt32Array(),PackedFloat32Array(),texture)
	for i in range(used,items.size()):
		RenderingServer.canvas_item_clear(items[i])
		RenderingServer.canvas_item_set_visible(items[i],false)
		RenderingServer.canvas_item_set_copy_to_backbuffer(items[i],false,Rect2())
	return keep


## A card face rendered once and reused while it moves.
static func _captured(source: FMHdList.Capture, viewport: RID) -> RID:
	if _captures.has(source.id):
		var known: Dictionary = _captures[source.id]
		known.used = FMHdPack.clock
		return known.texture
	if _captures.size()>=CAPTURES:
		var ids := _captures.keys()
		ids.sort_custom(func(a,b): return _captures[a].used<_captures[b].used)
		for id in ids.slice(0,CAPTURES/4):
			if _captures[id].used<FMHdPack.clock-2:
				_free_capture(id)
	var pixels := Vector2i(source.region.size)*CAPTURE_SCALE
	var made := {"used":FMHdPack.clock,"items":[] as Array[RID]}
	made.view = RenderingServer.viewport_create()
	RenderingServer.viewport_set_size(made.view,pixels.x,pixels.y)
	RenderingServer.viewport_set_disable_3d(made.view,true)
	RenderingServer.viewport_set_transparent_background(made.view,source.clear)
	if viewport.is_valid():
		RenderingServer.viewport_set_parent_viewport(made.view,viewport)
	made.canvas = RenderingServer.canvas_create()
	RenderingServer.viewport_attach_canvas(made.view,made.canvas)
	made.root = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(made.root,made.canvas)
	RenderingServer.canvas_item_set_transform(made.root,Transform2D(0,Vector2.ONE*CAPTURE_SCALE,0,-source.region.position*CAPTURE_SCALE))
	made.keep = paint(made.root,made.items,source.list,viewport,source.clear)
	RenderingServer.viewport_set_active(made.view,true)
	RenderingServer.viewport_set_clear_mode(made.view,RenderingServer.VIEWPORT_CLEAR_ALWAYS)
	RenderingServer.viewport_set_update_mode(made.view,RenderingServer.VIEWPORT_UPDATE_ONCE)
	made.texture = RenderingServer.viewport_get_texture(made.view)
	_captures[source.id] = made
	return made.texture


static func _free_capture(id: int) -> void:
	var made: Dictionary = _captures[id]
	for item in made.items:
		RenderingServer.free_rid(item)
	RenderingServer.free_rid(made.root)
	RenderingServer.free_rid(made.canvas)
	RenderingServer.free_rid(made.view)
	_captures.erase(id)


## Drop every picture, once no view shows one any more.
static func forget() -> void:
	for id in _captures.keys():
		_free_capture(id)
