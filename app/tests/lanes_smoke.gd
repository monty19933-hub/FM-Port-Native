extends SceneTree

## The pictures of a clip are drawn by several lanes at once. Whatever they
## share is filled in on first use, so each round here starts empty and lets
## four lanes ask at the same moment. Without a lock this crashes the game or
## leaves an error in the log.
const Motion := preload("res://controls/arena_motion.gd")
const LANES := 4
const ROUNDS := 400

var gate := Semaphore.new()
var ask: Callable


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var wrong := 0
	var eyes := func() -> String: return str(range(0,713,23).map(func(i): return FMTableEyes.rows(i)))
	wrong += _race(eyes,func(): FMTableEyes._known = {})
	# The light along the path of a 3D battle.
	var path := [_path()]
	var light := func() -> String: return str(range(0,path[0].frames,7).map(func(i): return path[0]._dim(i)))
	wrong += _race(light,func(): path[0] = _path())
	# Boards that several lanes draw again, for example after F4.
	var saved := {}
	var kept := func() -> String:
		var own := PackedInt32Array([1,2,3])
		for key in 40:
			if FMDuelRaster._saved(saved,key).is_empty():
				FMDuelRaster._save(saved,key,own)
		return str(range(40).map(func(key): return FMDuelRaster._saved(saved,key)))
	wrong += _race(kept,func(): saved.clear())
	if wrong:
		printerr("FAIL: ",wrong," lanes saw something else")
		quit(1)
		return
	print("FM_LANES_OK · ",3*ROUNDS," rounds, ",LANES," lanes")
	quit()


func _path() -> Motion:
	var path := Motion.new()
	path.load_card(558)
	return path


# How many lanes got another answer than a single one.
func _race(question: Callable, empty: Callable) -> int:
	ask = question
	var expected: String = question.call()
	var wrong := 0
	for round in ROUNDS:
		empty.call()
		var lanes: Array[Thread] = []
		for lane in LANES:
			lanes.append(Thread.new())
			lanes[lane].start(_lane)
		gate.post(LANES)
		for lane in lanes:
			wrong += int(lane.wait_to_finish()!=expected)
	return wrong


func _lane() -> String:
	gate.wait()
	return ask.call()
