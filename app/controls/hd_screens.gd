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


static func menu(assets: FMPrivateRetailAssets, profile: bool, selected: int) -> FMHdList:
	var list := title(assets,0,16)
	var atlas := page(assets,FMRetailMainMenu.ATLAS_ASSET_ID)
	if profile:
		for i in FMRetailMainMenu.PROFILE_FRAGMENTS.size():
			for f in FMRetailMainMenu.PROFILE_FRAGMENTS[i][int(i!=selected)]:
				_put(list,atlas,Rect2(f[0],f[1],f[4],f[5]),Rect2(f[2],f[3],f[4],f[5]))
		return list
	for i in FMRetailMainMenu.ORDERED_ACTION_IDS.size():
		var id: String = FMRetailMainMenu.ORDERED_ACTION_IDS[i]
		var rows: Array = FMRetailMainMenu.RAW_SELECTED_FRAGMENTS[id]
		if i!=selected:
			rows = FMRetailMainMenu.RAW_UNSELECTED_PANEL_FRAGMENTS[id]+FMRetailMainMenu.RAW_UNSELECTED_TEXT_FRAGMENTS.get(id,[])
		for pair in rows:
			_put(list,atlas,pair[0],pair[1])
	return list


static func _glow(list: FMHdList, from: Vector2, to: Vector2, start: float, finish: float) -> void:
	list.line(from,to,Color(0,start/255.0,0),Color(0,finish/255.0,0))


static func name_entry(assets: FMPrivateRetailAssets, screen: FMRetailNameEntry) -> FMHdList:
	var list := FMHdList.new()
	_put(list,page(assets,"name-entry-background-left"),Rect2(0,0,256,240),Rect2(0,0,256,240),0.5)
	_put(list,page(assets,"name-entry-background-right"),Rect2(256,0,64,240),Rect2(0,0,64,240),0.5)
	var font := page(assets,"retail-font-page")
	for row in FMRetailNameEntry.ROWS.size():
		for column in FMRetailNameEntry.ROWS[row].length():
			var glyph := Rect2(FMRetailNameEntry.large_glyph(FMRetailNameEntry.ROWS[row][column]))
			if glyph.has_area():
				_put(list,font,Rect2(Vector2(22+20*column,24+18*row),glyph.size),glyph)
	var orange := page(assets,"retail-font-orange")
	for at in [[176,262,96],[192,282,96],[224,264,132],[240,280,132]]:
		_put(list,orange,Rect2(at[1],at[2],16,16),Rect2(at[0],120,16,16))
	for i in FMRetailNameEntry.MAX_NAME_LENGTH:
		var glyph := Rect2(FMRetailNameEntry.large_glyph(screen._slots[i]))
		if glyph.has_area():
			_put(list,font,Rect2(Vector2(112+i*16,204),glyph.size),glyph)
	_put(list,page(assets,"name-entry-cursor"),Rect2(107+screen._caret*16,199,32,32),Rect2(144,128,32,32),1.0,FMHdList.Blend.AVERAGE)
	var center := Vector2(30+screen._selection.x*20,32+screen._selection.y*18)
	var half := 9
	if screen._selection.x>=12:
		center = Vector2(280,140) if screen._selection.y==6 else Vector2(270+(screen._selection.x-12)*20,104)
		if screen._selection.y==6:
			half = 19
	_glow(list,center+Vector2(half-3,0),Vector2(320,center.y),255,0)
	_glow(list,center-Vector2(half-3,0),Vector2(0,center.y),255,0)
	_glow(list,center+Vector2(0,6),Vector2(center.x,192),255,0)
	_glow(list,center-Vector2(0,6),Vector2(center.x,0),255,0)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var corner := center+Vector2(sx*half,sy*9)
			_glow(list,center+Vector2(sx*half,sy*5),corner,255,255)
			_glow(list,corner,corner-Vector2(sx*4,0),255,255)
	if screen._prompt:
		for pair in FMRetailStoryDialogue.FRAME_PALETTE_0:
			_put(list,page(assets,"story-panel-page-palette-0"),Rect2(pair[0].position,pair[1].size),pair[1])
		for pair in FMRetailStoryDialogue.FRAME_PALETTE_1:
			_put(list,page(assets,"story-panel-page-palette-1"),Rect2(pair[0].position,pair[1].size),pair[1])
		var text := "Input your NAME!"
		for i in text.length():
			var glyph := FMRetailBitmapFont.glyph_source(text[i])
			if glyph.has_area():
				_put(list,font,Rect2(Vector2(56+i*8,186),glyph.size),glyph)
		_put(list,page(assets,"general-ui-icon-page"),Rect2(288,208,16,16),Rect2(16,48,16,16))
	return list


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
