extends SceneTree

# The calculated camera against the shadow that was measured in every one of
# the 2048 positions of the results page.
const Motion := preload("res://controls/results_motion.gd")


func _initialize() -> void:
	var measured := Marshalls.base64_to_raw(Motion.SHADOW).decompress(2048*17,FileAccess.COMPRESSION_DEFLATE)
	var wrong := 0
	for pose in 2048:
		var places := FMTableCamera.card(FMTableCamera.at(pose),0,0,0,false,false,0)
		for i in 4:
			var at := pose*17+4*i
			if measured.decode_s16(at)!=places[i].x or measured.decode_s16(at+2)!=places[i].y:
				wrong += 1
	print("corners that differ: ",wrong)
	if wrong==0:
		print("FM_TABLE_CAMERA_OK")
	else:
		printerr("FAIL: the camera differs from the measured shadow")
	quit(int(wrong>0))
