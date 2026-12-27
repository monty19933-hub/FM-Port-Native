class_name FMTableViews
extends RefCounted

## The duel table as the original draws it in 2P DUEL: for every camera
## position the corners, light and texture corners of the board, and where
## the twenty cards and their shadows lie. Only positions, no pictures.
const FILE := "res://controls/table_views.fmfx"
const CARDS := 1
const FLAT := 2
const HIDDEN := -999

static var moves := {}
static var rise := []
static var fall := []
static var shade := []
static var _data := PackedByteArray()
static var _base := 0


static func ready() -> bool:
	if not _data.is_empty():
		return true
	var raw := FileAccess.get_file_as_bytes(FILE)
	if raw.size()<8 or raw.slice(0,4).get_string_from_ascii()!="FMTV":
		return false
	var data := raw.slice(8).decompress(raw.decode_u32(4),FileAccess.COMPRESSION_DEFLATE)
	if data.size()<6:
		return false
	var count := data.decode_u16(0)
	_base = 2+4*(count+1)
	var extra: Variant = JSON.parse_string(data.slice(_base+data.decode_u32(2+4*count)).get_string_from_utf8())
	if not extra is Dictionary:
		return false
	for key in extra.moves:
		moves[key] = PackedInt32Array(extra.moves[key])
	rise = extra.rise
	fall = extra.fall
	shade = extra.shade
	_data = data
	return true


static func count() -> int:
	return _data.decode_u16(0)


## One camera position. `faces` are ready for _triangle. A card is found at
## player*15 + space, with 5 added when it defends and 10 in the back row.
static func frame(index: int) -> Dictionary:
	var at := _base+_data.decode_u32(2+4*index)
	var count := _data[at]
	var kind := _data[at+1]
	at += 2
	var faces := []
	for i in count:
		var clut := _data.decode_u16(at)
		var t := [clut&0x7fff]
		at += 2
		for k in (4 if clut&0x8000 else 3):
			t.append_array([_data.decode_s16(at),_data.decode_s16(at+2),_data[at+4],_data[at+5],_data[at+6]])
			at += 7
		faces.append(t)
	var cards := []
	if kind:
		for i in 30:
			var card := {}
			if kind==FLAT:
				card.at = Vector2i(_data.decode_s16(at),_data.decode_s16(at+2))
				at += 4
			else:
				card.corners = _corners(at)
				card.light = [_data[at+16],_data[at+17],_data[at+18],_data[at+19]]
				card.shadow = _corners(at+20)
				at += 36
			cards.append(card)
	return {"faces":faces,"cards":cards,"flat":kind==FLAT}


static func _corners(at: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	for i in 8:
		list.append(_data.decode_s16(at+2*i))
	return list
