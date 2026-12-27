extends RefCounted

## One short, bounded travel job per input. Only the owner can change the
## story cursor. Workers do not access nodes, audio, files, or campaign state.
const Travel := preload("res://controls/world_travel.gd")
const MAX_LANES := 6
var target := -1
var origin := -1
var steps: Array[PackedByteArray] = []
var lock := Mutex.new()
var images := {}
var lanes: Array[Thread] = []
var stopped := false
var next_job := 0
# Hold the source label without arrows for one two-field map tick.
var age := -1.0
var shown := -1
var arrival := PackedInt32Array()


func start(city: FMCityMap, raster: FMDuelRaster, destination: int, source_label := -1) -> bool:
	if source_label>=0:
		if source_label>=city.labels.size() or not ((city.world==0 and destination==-1) or (city.world==-1 and destination==0)):
			return false
	elif city.world<0 or destination<0 or destination not in city.links[city.world]:
		return false
	target = destination
	origin = source_label
	steps = Travel.route(city.world,target)
	for lane in mini(MAX_LANES,maxi(1,OS.get_processor_count()-1)):
		var worker := FMDuelRaster.new()
		worker.wa = raster.wa
		worker.pixels.resize(FMDuelRaster.WIDTH*FMDuelRaster.HEIGHT)
		var thread := Thread.new()
		if thread.start(_render.bind(city,worker))==OK:
			lanes.append(thread)
	return not lanes.is_empty()


func _render(city: FMCityMap, worker: FMDuelRaster) -> void:
	while true:
		lock.lock()
		var i := next_job
		next_job += 1
		var done := stopped or i>steps.size()
		lock.unlock()
		if done:
			return
		if i==steps.size():
			# Render the resting view last, without modifying the shared cache.
			arrival = city.destination(worker,target)
			return
		city.paint_step(worker,steps[i],origin)
		var image := worker.image()
		lock.lock()
		images[i] = image
		lock.unlock()


func advance(delta: float) -> Image:
	# Pause the clock at a missing frame rather than silently dropping a
	# whole transition when the renderer falls behind.
	age += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE*0.5
	if age<0.0 or shown>=int(age) or shown+1>=steps.size():
		return null
	lock.lock()
	var frame: Image = images.get(shown+1)
	if frame:
		shown += 1
		images.erase(shown)
	lock.unlock()
	age = minf(age,shown+1)
	return frame


func complete() -> bool:
	return shown==steps.size()-1 and age>=steps.size()


func finish(cancel := false) -> void:
	if cancel:
		lock.lock()
		stopped = true
		lock.unlock()
	for thread in lanes:
		thread.wait_to_finish()
	lanes.clear()
	images.clear()
	if not cancel and not arrival.is_empty():
		FMCityMap._views[target] = arrival
