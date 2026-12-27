extends SceneTree

# The calculated camera against what was measured: the shadow in every one of
# the 2048 positions of the results page, and the corners of all cards and
# shadows in the 226 positions of the duel table.
const Motion := preload("res://controls/results_motion.gd")
const POSITIONS := 226


func _initialize() -> void:
	var wrong := _results()
	print("corners that differ: ",wrong)
	var table := _table()
	print("table: ",table.positions," positions, ",table.corners," corners, cards that differ: ",table.wrong)
	if wrong==0 and table.wrong==0 and table.positions==POSITIONS:
		print("FM_TABLE_CAMERA_OK")
		quit(0)
		return
	printerr("FAIL: the camera differs from the measured positions")
	quit(1)


func _results() -> int:
	var measured := Marshalls.base64_to_raw(Motion.SHADOW).decompress(2048*17,FileAccess.COMPRESSION_DEFLATE)
	var wrong := 0
	for pose in 2048:
		var places := FMTableCamera.card(FMTableCamera.at(pose),0,0,0,false,false,0)
		for i in 4:
			var at := pose*17+4*i
			if measured.decode_s16(at)!=places[i].x or measured.decode_s16(at+2)!=places[i].y:
				wrong += 1
	return wrong


func _table() -> Dictionary:
	var out := {"positions":0,"corners":0,"wrong":0}
	if not FMTableViews.ready():
		printerr("FAIL: no table positions")
		return out
	for i in FMTableViews.count():
		var view: Dictionary = FMTableViews.frame(i)
		if view.cards.is_empty() or view.flat:
			continue
		var eye := FMTableEyes.rows(i)
		if eye.is_empty():
			out.wrong += 1
			continue
		out.positions += 1
		for place in 30:
			var defending := place%15>=5 and place%15<10
			for height in [-24,0]:
				var found := FMTableCamera.card(eye,place/15,int(place%15>=10),place%5,true,defending,height)
				var seen: PackedInt32Array = view.cards[place].shadow if height==0 else view.cards[place].corners
				var a := []
				var b := []
				for k in 4:
					a.append(Vector2i(found[k].x,found[k].y))
					b.append(Vector2i(seen[2*k],seen[2*k+1]))
				a.sort()
				b.sort()
				out.corners += 4
				out.wrong += int(a!=b)
	return out
