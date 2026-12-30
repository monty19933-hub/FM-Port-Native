extends RefCounted

## One job per lane, each with its own raster, skeletons and mutable poses.
## No scene tree, audio, game state or save access. Images are consumed once.
const LANES := 8
const MAX_DEFENDER := 200
var threads: Array[Thread] = []
var frames := {}
var lock := Mutex.new()
var stopped := false
var workers: Array[FMMonsterArena] = []
const Ritual := preload("res://controls/ritual_raster.gd")
var rituals: Array[Ritual] = []
var battles: Array[FMBattleRaster] = []
var battle := {}
var presented_index := -1
var ritual_args := []
var first_needed := 1
var measured := false
var directed := false
## Long scenes are only drawn so far ahead.
var limited := false
var contact_start := 0
var contact_count := 0
const LOOKAHEAD := 224
var next_frame := 1
var wake := Semaphore.new()


func begin(source: FMMonsterArena, cache: String, full := false, survey := false, from := 0) -> void:
	measured = full
	directed = survey
	if directed:
		first_needed = from+1
		next_frame = first_needed
		var lengths := source.directions()
		contact_start = FMMonsterArena.INTRO+source.opening_shift+lengths.x+lengths.y+lengths.z
		if source.rigs.size()>1:
			contact_count = source.finale.length() if source.finale else source.focus[0].info[2]
	var ids := source.rigs.map(func(r): return r.model_id)
	for i in mini(LANES,maxi(1,OS.get_processor_count()-1)):
		var worker := FMMonsterArena.new()
		worker.su = source.su
		worker.land = source.land
		worker.land_at = source.land_at
		worker.field = source.field
		if not worker.prepare(cache,ids,source.field):
			return
		worker.angle = source.angle
		worker.burn_like(source)
		if directed:
			worker.focus = source.focus
			worker.particles = source.particles
			worker.finale = source.finale
		workers.append(worker)
	for lane in workers.size():
		var thread := Thread.new()
		if thread.start(_render.bind(lane))==OK:
			threads.append(thread)


func begin_ritual(wa: PackedByteArray, view: Dictionary, card: Dictionary, monster: Dictionary) -> void:
	ritual_args = [view.duplicate(true),card.duplicate(true),monster.duplicate(true)]
	for lane in mini(LANES,maxi(1,OS.get_processor_count()-1)):
		var raster := Ritual.new()
		raster.wa = wa
		raster.pixels.resize(76800)
		rituals.append(raster)
	for lane in rituals.size():
		var thread := Thread.new()
		if thread.start(_render.bind(lane))==OK:
			threads.append(thread)


func begin_battle(source: FMBattleRaster, clip: Dictionary, shown := 0) -> void:
	# The main thread has already opened the immutable projection and
	# rendered the first frame, including the shared camera and card faces.
	first_needed = shown+1
	next_frame = first_needed
	battle = clip.duplicate(true)
	FMBattleRaster.IMPACT._load_motion()
	FMBattleRaster.IMPACT._load_return()
	for lane in mini(LANES,maxi(1,OS.get_processor_count()-1)):
		battles.append(source.twin())
	for lane in battles.size():
		var thread := Thread.new()
		if thread.start(_render.bind(lane))==OK:
			threads.append(thread)


## Cards that combine, from the field after `shown` on.
func begin_merge(source: FMBattleRaster, clip: Dictionary, shown: int) -> void:
	limited = true
	begin_battle(source,clip,shown)


func _render(lane: int) -> void:
	var arena: FMMonsterArena = workers[lane] if not workers.is_empty() else null
	var count := FMMonsterArena.INTRO
	if not battles.is_empty():
		count = battle.length
	elif not rituals.is_empty():
		count = Ritual.MOTION.FRAMES
	elif arena.rigs.size()==2:
		count += FMMonsterArena.PAN.size()+mini(MAX_DEFENDER,arena.rigs[1].lengths[FMMonsterRig.SUMMON])
	if measured:
		count = arena.shot_end
	elif directed:
		count = contact_start+contact_count
	while true:
		lock.lock()
		var frame := maxi(next_frame,first_needed)
		next_frame = frame+1
		while (limited or measured or directed or not rituals.is_empty()) and not stopped and frame>first_needed+LOOKAHEAD:
			lock.unlock()
			wake.wait()
			lock.lock()
		var abort := stopped or frame>=count
		var skip := frame<first_needed
		lock.unlock()
		if abort:
			return
		if skip:
			continue
		var t := frame-FMMonsterArena.INTRO
		var image: Image
		if not battles.is_empty():
			image = battles[lane].merging(battle,frame) if battle.kind=="merge" else battles[lane].clash(battle,frame)
		elif not rituals.is_empty():
			image = rituals[lane].render_ritual(ritual_args[0],ritual_args[1],ritual_args[2],frame)
		elif directed:
			image = arena.directed(frame) if frame<contact_start else arena.contact(frame-contact_start)
		elif measured and frame>=arena.shot_start:
			image = arena.shot(frame)
		elif t<0:
			image = arena.frame(0,FMMonsterRig.SUMMON,t)
		elif t<FMMonsterArena.PAN.size():
			image = arena.cross_arena(t)
		else:
			image = arena.frame(1,FMMonsterRig.SUMMON,t-FMMonsterArena.PAN.size())
		lock.lock()
		if frame>=first_needed:
			frames[frame] = image
		lock.unlock()


## During expensive particle effects return the newest completed frame at
## or before the playhead, and skip obsolete jobs. Never stall the game loop.
func present(index: int) -> Image:
	lock.lock()
	var img: Image
	for i in range(first_needed,index+1):
		if frames.has(i):
			img = frames[i]
			presented_index = i
			frames.erase(i)
	if img:
		first_needed = presented_index+1
	lock.unlock()
	if not threads.is_empty():
		wake.post(threads.size())
	return img


func take(index: int) -> Image:
	lock.lock()
	var img: Image = frames.get(index)
	for i in range(first_needed,index+1):
		frames.erase(i)
	first_needed = index+1
	lock.unlock()
	if (limited or measured or directed or not rituals.is_empty()) and not threads.is_empty():
		wake.post(threads.size())
	return img


func finish() -> void:
	lock.lock()
	stopped = true
	lock.unlock()
	if not threads.is_empty():
		wake.post(threads.size())
	for thread in threads:
		thread.wait_to_finish()
	threads.clear()
	frames.clear()
	workers.clear()
	rituals.clear()
	battles.clear()
	battle = {}
	ritual_args.clear()
