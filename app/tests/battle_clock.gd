extends SceneTree

# Run graphically with --audio-driver Dummy. Measure game submission,
# not physical output latency. Compare after actual rendering, not a seek.
class Listener extends FMDiscAudio:
	var events := []
	var origin := 0
	func cue(key: String) -> void:
		var sample: AudioStreamWAV = samples.get(key)
		super.cue(key)
		events.append([key,(get_parent() as FMDuelScreen)._shown_tick,
			Time.get_ticks_msec()-origin, sample!=null and sample.data.size()>0])

var done := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	var cards: Array = JSON.parse_string(FileAccess.get_file_as_string(cache+"/catalog/cards.json")).cards
	var screen := FMDuelScreen.new()
	var spy := Listener.new()
	screen.add_child(spy)
	root.add_child(screen)
	screen.size = Vector2(960,720)
	screen.sound = spy
	spy.configure(cache,false)
	if not screen.raster.open(cache) or DisplayServer.get_name()=="headless":
		quit(1)
		return
	screen.lookup = func(id):return cards[int(id.get_slice(":",1))-1]
	screen.set_process(false)
	screen.state = {"players":[{"field":[{"card":cards[557]}],"life_points":7800,"deck_remaining":34},
		{"field":[{"card":cards[8]}],"life_points":8000,"deck_remaining":35}]}
	var payload := {"events":[
		{"actor":0,"type":"attack_declared","card_id":"retail:0558","battle_seed":0x556074f4},
		{"actor":0,"type":"monster_destroyed","detail":"battle","card_id":"retail:0558"},
		{"actor":0,"type":"life_points_changed","detail":"battle_damage","value":-100}
	]}
	for i in 12:
		await process_frame
	var failed := false
	for run in 4:
		var heavy := run>=2
		if run==2:
			cards[557].attack = 3000
			payload.events[1].actor = 1
			payload.events[1].card_id = "retail:0009"
			payload.events[2].actor = 1
			payload.events[2].value = -2500
		done = false
		spy.events.clear()
		spy.origin = Time.get_ticks_msec()
		screen.play_events(payload,"attack:0:0",func():
			done = true
			screen.set_process(false))
		screen.set_process(true)
		var last := -1
		var shown := 0
		var count: int = screen.clips[0].length
		while not done and Time.get_ticks_msec()-spy.origin<15000:
			await RenderingServer.frame_post_draw
			if not done and screen._shown_tick!=last:
				last = screen._shown_tick
				shown += 1
		var duration := Time.get_ticks_msec()-spy.origin
		print("FM_CLOCK ",run," ",shown,"/",count," ",duration,"ms ",spy.events)
		var clocks := [29,96] if heavy else [29,74,134]
		var names := ["attack","impact"] if heavy else ["attack","counter","impact"]
		if not done or spy.events.size()!=clocks.size() or screen.entrance_queue:
			failed = true
			break
		for j in clocks.size():
			var mark: Array = spy.events[j]
			var at: int = clocks[j]
			if not mark[3] or mark[0]!=names[j] or mark[1]!=at:
				failed = true
	if not failed:
		print("FM_BATTLE_CLOCK_OK")
	spy.stop_all()
	for i in 10:
		await process_frame
	screen.queue_free()
	await process_frame
	quit(int(failed))
