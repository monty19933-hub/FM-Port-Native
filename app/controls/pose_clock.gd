extends RefCounted

## Two independent half-tick clocks, aligned to the camera survey. The
## first word in each command is the source idle age (-2 for none).
## Remaining words are absolute local ages, not elapsed video frames.
## No meshes, animations, pixels or sound samples are stored here.
const TABLE := preload("res://controls/pose_keys.gd").TABLE
var samples := PackedByteArray()
var starts := [{},{}]


func decode(key: int, tracks: Array, count: int, vanish: int, override_data := "") -> bool:
	if override_data.is_empty() and not TABLE.has(key):
		return false
	starts = [{},{}]
	var words := 0
	for slot in 2:
		var track: Array = tracks[slot]
		# The defender is already idling at the start of the recording.
		for i in range(-3*slot,track.size(),3):
			var begin: int = track[i] if i>=0 else 0
			var end: int = track[i+3] if i+3<track.size() else count
			if i>=0 and track[i+1]==FMMonsterRig.DEFEAT:
				end = mini(end,vanish+85)
			if end==begin:
				continue
			if end<begin or end>count:
				return false
			starts[slot][i] = Vector2i(words,end-begin)
			words += end-begin+1
	var encoded: String = TABLE[key] if override_data.is_empty() else override_data
	samples = Marshalls.base64_to_raw(encoded).decompress(words*2,FileAccess.COMPRESSION_DEFLATE)
	if samples.size()!=words*2:
		return false
	var value := 0
	for index in words:
		value += samples.decode_s16(2*index)
		if value < -2 or value>=4096:
			return false
		samples.encode_s16(2*index,value)
	return true


func age(slot: int, command: int, tick: int) -> float:
	var span: Vector2i = starts[slot][command]
	return samples.decode_s16(2*(span.x+mini(tick+1,span.y)))*0.5


func last_pose(slot: int, command: int) -> float:
	var span: Vector2i = starts[slot][command]
	return samples.decode_s16(2*(span.x+span.y))*0.5
