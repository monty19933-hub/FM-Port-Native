class_name FMHdScreens
extends RefCounted

## Remastered lists for the screens that draw imported pages directly
## instead of going through the software rasterizer. Page and palette
## addresses come from the verified private manifest.
const FILES := {"files/DATA/WA_MRG.MRG":0,"files/DATA/SU.MRG":1}
static var _bytes := {}
static var _slots := {}
static var _root := ""


static func active() -> bool:
	return FMDuelRaster.remaster and FMHdPack.ready()


static func page(assets: FMPrivateRetailAssets, id: String) -> FMHdPack.Slot:
	if _slots.has(id):
		return _slots[id]
	var source: Dictionary = assets.asset(id).get("source",{})
	var file := str(source.get("cache_file",""))
	if not FILES.has(file):
		return null
	var root := assets.cache_folder()
	if root!=_root:
		_root = root
		_bytes.clear()
	if not _bytes.has(file):
		_bytes[file] = FileAccess.get_file_as_bytes(root.path_join(file))
	var eight := str(source.format).contains("P8")
	var key := Vector4i(FILES[file]*2+int(eight),str(source.page_offset).hex_to_int(),str(source.palette_offset).hex_to_int(),128)
	_slots[id] = FMHdPack.slot(key,_bytes[file])
	return _slots[id]


## Forget pages when the pack or the import changes.
static func forget() -> void:
	_slots.clear()


static func _put(list: FMHdList, slot: FMHdPack.Slot, to: Rect2, from: Rect2, level := 1.0, blend := FMHdList.Blend.OPAQUE) -> void:
	if not slot:
		return
	if not slot.covers(from.position.x,from.position.y,from.end.x,from.end.y):
		slot = slot.whole()
	var op := FMHdList.Op.new()
	op.source = slot
	op.blend = blend
	op.to = to
	op.from = from
	op.tint = FMHdList._weight(Color(level,level,level),blend)
	list.append(op)


static func _shade(list: FMHdList, top: float, bottom: float) -> void:
	var a := Color(top,top,top)
	var b := Color(bottom,bottom,bottom)
	list.polygon([Vector2.ZERO,Vector2(320,0),Vector2(320,240),Vector2(0,240)],[a,a,b,b],FMHdList.Blend.SUBTRACT)


static func title(assets: FMPrivateRetailAssets, prompt: float, dim := 0) -> FMHdList:
	var list := FMHdList.new()
	for pair in FMRetailTitleScreen.BACKGROUND_RECTS:
		_put(list,page(assets,"title-background-page"),pair[0],pair[1])
	_shade(list,0,1)
	for pair in FMRetailTitleScreen.LOGO_RECTS:
		_put(list,page(assets,"title-logo-page"),pair[0],pair[1])
	for pair in FMRetailTitleScreen.COPYRIGHT_RECTS:
		_put(list,page(assets,"title-copyright-page"),pair[0],pair[1])
	if dim:
		_shade(list,dim/31.0,dim/31.0)
	if prompt>0:
		for pair in FMRetailTitleScreen.PUSH_START_RECTS:
			_put(list,page(assets,"title-push-start-page"),pair[0],pair[1],prompt)
	return list


## `moved` holds each row's place while the rows slide. `echoes` are the
## fading copies they leave behind.
static func menu(assets: FMPrivateRetailAssets, profile: bool, selected: int, moved := [], echoes := []) -> FMHdList:
	var list := title(assets,0,16)
	var atlas := page(assets,FMRetailMainMenu.ATLAS_ASSET_ID)
	for echo in echoes:
		for pair in FMRetailMainMenu.row_fragments(echo[0],echo[1],echo[2],true):
			_put(list,atlas,Rect2(pair[0].position+Vector2(echo[3],0),pair[0].size),pair[1],echo[4]/128.0,FMHdList.Blend.ADD)
	for row in (FMRetailMainMenu.PROFILE_ACTIONS if profile else FMRetailMainMenu.ORDERED_ACTION_IDS).size():
		var away: int = moved[row] if row<moved.size() else 0
		if absi(away)<320:
			for pair in FMRetailMainMenu.row_fragments(profile,row,int(row!=selected)):
				_put(list,atlas,Rect2(pair[0].position+Vector2(away,0),pair[0].size),pair[1])
	return list


static func _glow(list: FMHdList, from: Vector2, to: Vector2, start: float, finish: float) -> void:
	list.line(from,to,Color(0,start/255.0,0),Color(0,finish/255.0,0))


## One card picture as an ordinary texture, for the library and Studio.
static func artwork(root: String, number: int, large: bool) -> Texture2D:
	if not active() or number<1 or number>722:
		return null
	var raster := FMDuelRaster.new()
	if not raster.open(root):
		return null
	var base := 0x169000+(number-1)*0x3800 if large else (number-1)*0x800
	var slot := FMHdPack.slot(Vector4i(1,base,base+(0x2640 if large else 0x500),102 if large else 40),raster.wa)
	return null if slot.file.is_empty() else slot.texture(0)
