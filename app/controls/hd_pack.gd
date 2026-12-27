class_name FMHdPack
extends RefCounted

## Remastered textures, generated on this computer from the player's own
## disc by tools/hd/build_pack.py. The pack is private data beside the
## import cache; nothing from it belongs in the source or in a package.
## A texture missing from the pack is decoded from the cache at 1x.
const SCHEMA := "fm.hd-pack.v1"
const FOLDER := "hd-pack-v1"
const BUDGET := 1200*1024*1024


class Slot extends RefCounted:
	var key := Vector4i.ZERO
	## Texels covered by the image, in page coordinates.
	var region := Rect2(0,0,256,256)
	var window := 0
	## Blend flag of the texels: 0 none, 1 all, 2 both kinds.
	var stp := 0
	var file := ""
	var solid := ""
	var glass := ""
	var bytes := PackedByteArray()
	var task := -1
	var images: Array[Image] = []
	var textures := [null,null,null]
	var used := 0
	var size := 0
	var _whole: Slot


	func covers(x0: float, y0: float, x1: float, y1: float) -> bool:
		return x0>=region.position.x and y0>=region.position.y and x1<=region.end.x and y1<=region.end.y


	func unit(texel: Vector2) -> Vector2:
		return (texel-region.position)/region.size


	## The complete page at 1x, for a cell the pack does not include.
	func whole() -> Slot:
		if file.is_empty():
			return self
		if not _whole:
			var other := Slot.new()
			other.key = key
			other.bytes = bytes
			other.setup()
			_whole = other
			FMHdPack.miss(key,"region")
		return _whole


	func setup() -> void:
		var stride := key.w&4095
		window = key.w>>12
		region = Rect2(0,0,256,256)
		if stride not in [128,2048]:
			region.size.x = stride if key.x&1 else stride*2
		if window:
			region.size = Vector2(256-(window&31)*8,256-((window>>5)&31)*8)
		var flags := FMHdPack.flags(key,bytes)
		stp = flags


	func request() -> void:
		if task<0 and images.is_empty() and textures[0]==null and not FMHdPack.survey:
			used = FMHdPack.clock
			task = WorkerThreadPool.add_task(_load,true)


	func _load() -> void:
		var out: Array[Image] = []
		if not file.is_empty():
			for part in ([file,solid,glass] if stp==2 and not solid.is_empty() else [file]):
				var picture := Image.new()
				if picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(FMHdPack.folder.path_join(part)))!=OK:
					out.clear()
					break
				out.append(picture)
		if out.is_empty():
			out = FMHdPack.decode(key,bytes,region,stp==2)
		for image in out:
			image.convert(Image.FORMAT_RGBA8)
			image.premultiply_alpha()
			image.generate_mipmaps()
		images = out


	func texture(layer: int) -> Texture2D:
		used = FMHdPack.clock
		if textures[0]==null:
			request()
			if task>=0:
				WorkerThreadPool.wait_for_task_completion(task)
				task = -1
			size = 0
			for i in images.size():
				textures[i] = ImageTexture.create_from_image(images[i])
				size += images[i].get_data_size()
			images.clear()
			FMHdPack.loaded(self)
		return textures[layer] if textures[layer] else textures[0]


	func release() -> void:
		if task>=0:
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1
		images.clear()
		textures = [null,null,null]
		size = 0


static var folder := ""
static var index := {}
static var slots := {}
static var missing := {}
static var clock := 0
## Set while listing the textures to remaster; nothing is loaded then.
static var survey := false
static var _live: Array[Slot] = []
static var _bytes := 0
static var _lock := Mutex.new()


static func default_folder() -> String:
	var override := OS.get_environment("FM_HD_PACK")
	if not override.is_empty():
		return override
	return OS.get_user_data_dir().path_join(FOLDER)


## Reads the catalogue only. Pictures load when they are first needed.
static func open(path := "") -> bool:
	var at := path if not path.is_empty() else default_folder()
	if not index.is_empty() and folder==at:
		return true
	var text := FileAccess.get_file_as_string(at.path_join("index.json")) if FileAccess.file_exists(at.path_join("index.json")) else ""
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not data is Dictionary or data.get("schema")!=SCHEMA or not data.get("textures") is Dictionary:
		return false
	folder = at
	index.clear()
	for key in data.textures:
		var n: PackedStringArray = key.split(",")
		index[Vector4i(int(n[0]),int(n[1]),int(n[2]),int(n[3]))] = data.textures[key]
	slots.clear()
	return true


static func ready() -> bool:
	return not index.is_empty()


## Free the loaded pictures. The catalogue stays open.
static func rest() -> void:
	for entry: Slot in _all():
		entry.release()
	_live.clear()
	_bytes = 0


static func slot(key: Vector4i, source: PackedByteArray) -> Slot:
	_lock.lock()
	var out: Slot = slots.get(key)
	if not out:
		out = Slot.new()
		out.key = key
		out.bytes = source
		var entry: Array = index.get(key,[])
		if entry.size()>=6:
			out.file = entry[0]
			out.region = Rect2(entry[1],entry[2],entry[3],entry[4])
			out.stp = int(entry[5])
			out.window = key.w>>12
			if entry.size()>7:
				out.solid = entry[6]
				out.glass = entry[7]
		else:
			out.setup()
			missing[key] = "texture"
		slots[key] = out
	_lock.unlock()
	out.request()
	return out


static func miss(key: Vector4i, why: String) -> void:
	_lock.lock()
	missing[key] = why
	_lock.unlock()


## Battle frames are prepared on other threads, which add slots too.
static func _all() -> Array:
	_lock.lock()
	var all := slots.values()
	_lock.unlock()
	return all


static func loaded(entry: Slot) -> void:
	_live.append(entry)
	_bytes += entry.size
	if _bytes<=BUDGET:
		return
	_live.sort_custom(func(a,b): return a.used<b.used)
	# Pictures that were prepared for a frame nobody saw.
	for other: Slot in _all():
		if other.textures[0]==null and other.used<clock-600 and (other.task<0 or WorkerThreadPool.is_task_completed(other.task)):
			other.release()
	while _bytes>BUDGET*3/4 and _live.size()>1 and _live[0].used<clock-60:
		var old: Slot = _live.pop_front()
		_bytes -= old.size
		old.release()


## Which kinds of texels a palette can produce.
static func flags(key: Vector4i, source: PackedByteArray) -> int:
	if (key.w&4095)==2048:
		return 1
	var marked := false
	var plain := false
	for i in (256 if key.x&1 else 16):
		if key.z+i*2+2>source.size():
			break
		var color := source.decode_u16(key.z+i*2)
		if color:
			if color&32768: marked = true
			else: plain = true
	return 2 if marked and plain else int(marked)


## The whole page, then its opaque and its blended texels when it has both.
static func decode(key: Vector4i, source: PackedByteArray, region: Rect2, split := false) -> Array[Image]:
	var w := int(region.size.x)
	var h := int(region.size.y)
	var eight := bool(key.x&1)
	var stride := key.w&4095
	var window := key.w>>12
	var shift := Vector2i(((window>>10)&31)*8,((window>>15)&31)*8)+Vector2i(region.position)
	var inks: Array[PackedInt32Array] = [PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
	for i in (256 if eight else 16):
		var c := source.decode_u16(key.z+i*2) if key.z+i*2+2<=source.size() else 0
		if stride==2048 and i:
			c |= 32768
		var rgb := (c&31)<<3 | (c&992)<<6 | (c&31744)<<9
		var ink := (rgb|((rgb>>5)&0x070707)|-16777216) if c else 0
		inks[0].append(ink)
		inks[1].append(0 if c&32768 else ink)
		inks[2].append(ink if c&32768 else 0)
	var cells := PackedByteArray()
	cells.resize(w*h)
	var limit := source.size()
	for y in h:
		var row := key.y+(y+shift.y)*stride
		for x in w:
			var u := x+shift.x
			var at := row+((u&127)+(u>>7)*32768 if stride!=2048 else u) if eight else row+(u>>1)
			if at>=0 and at<limit:
				cells[y*w+x] = source[at] if eight else (source[at]>>((u&1)*4))&15
	var out: Array[Image] = []
	for part in (3 if split else 1):
		var ink := inks[part]
		var pixels := PackedInt32Array()
		pixels.resize(w*h)
		for i in pixels.size():
			pixels[i] = ink[cells[i]]
		out.append(Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,pixels.to_byte_array()))
	return out
