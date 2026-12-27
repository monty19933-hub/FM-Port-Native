extends RefCounted

# Prepare only the moving table here. Page text and input stay on the
# main thread so a late frame can never restore the previous page.
const Report := preload("res://controls/duel_results.gd")
const AHEAD := 10
var jobs := {}
var next := 1
var pending := {}
var lock := Mutex.new()
var template: Report


func start(source: Report) -> void:
	template = source
	_schedule(0)


func _schedule(now: int) -> void:
	next = maxi(next,now)
	while jobs.size()<AHEAD and next<=now+AHEAD:
		var renderer: Report = template.get_script().new()
		renderer.r = FMDuelRaster.new()
		renderer.r.wa = template.r.wa
		renderer.r.pixels.resize(320*240)
		renderer.r.terrain = template.r.terrain
		renderer.players = template.players
		renderer.start_pose = template.start_pose
		renderer.keys = template.keys
		renderer.block = template.block
		jobs[next] = WorkerThreadPool.add_task(_render.bind(renderer,next))
		next += 1


func _render(renderer: Report, tick: int) -> void:
	renderer.project(tick)
	lock.lock()
	pending[tick] = renderer
	lock.unlock()

var last := 0


func advance(now: int) -> bool:
	var current: Report
	for tick in jobs.keys():
		if tick>now or not WorkerThreadPool.is_task_completed(jobs[tick]):
			continue
		WorkerThreadPool.wait_for_task_completion(jobs[tick])
		lock.lock()
		if tick>last:
			current = pending[tick]
			last = tick
		pending.erase(tick)
		lock.unlock()
		jobs.erase(tick)
	if current:
		template.background = current.background
		template.arrow_v = current.arrow_v
		template.current_pose = current.current_pose
		template.keys = current.keys
		template.block = current.block
	_schedule(now)
	return current!=null


func finish() -> void:
	for id in jobs.values():
		WorkerThreadPool.wait_for_task_completion(id)
	jobs.clear()
	pending.clear()
	template = null
