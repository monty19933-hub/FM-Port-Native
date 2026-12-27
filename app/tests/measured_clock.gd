extends SceneTree

# 558 vs 009 in real time. It is the most expensive battle to draw, so it
# shows first when drawing falls behind: 0.12.55 needed 88 s instead of 58.
const ALLOWED_SECONDS := 2.0
var ended := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_cmdline_user_args().has("--remastered"):
		FMDuelRaster.remaster = FMHdPack.open()
		if not FMDuelRaster.remaster:
			printerr("No texture pack")
			quit(1)
			return
	var table := FMDuelScreen.new()
	root.add_child(table)
	table.size = Vector2(960,720)
	table.close_model.connect(func() -> void:
		ended = true
		table.set_process(false))
	# Loading after a slow frame must not make the battle skip its opening.
	await process_frame
	OS.delay_msec(120)
	await process_frame
	if DisplayServer.get_name()=="headless" or not table.show_matchup(OS.get_environment("FM_IMPORT_CACHE"),[558,9],-1):
		quit(1)
		return
	var length := 0
	for clip in table.clips:
		length += clip.length
	var total := table.clips.size()
	var expected := length/(FMRetailTitleScreen.PRESENTATION_FRAME_RATE*0.5)
	var start := Time.get_ticks_msec()
	var ahead := [0.0]
	var lead := func() -> void:
		if table.clips.size()==total and table._shown_tick<20:
			ahead[0] = maxf(ahead[0],table.elapsed-(Time.get_ticks_msec()-start)*FMRetailTitleScreen.PRESENTATION_FRAME_RATE*0.0005)
	process_frame.connect(lead)
	var changed := start
	var pause := 0
	var shown := 0
	var last := -1
	var reversed := false
	while not ended and Time.get_ticks_msec()-start<150000:
		await RenderingServer.frame_post_draw
		if ended or table._shown_tick<0 or table.clips.is_empty():
			continue
		var at: int = (total-table.clips.size())*10000+table._shown_tick
		if at==last:
			continue
		reversed = reversed or at<last
		last = at
		shown += 1
		var now := Time.get_ticks_msec()
		pause = maxi(pause,now-changed)
		changed = now
	var seconds := (Time.get_ticks_msec()-start)/1000.0
	print("FM_MEASURED_CLOCK %d/%d %.3f s, expected %.3f s, longest pause %d ms, opening %.1f frames ahead" % [shown,length,seconds,expected,pause,ahead[0]])
	var ok: bool = ended and not reversed and shown==length and ahead[0]<1.0 and absf(seconds-expected)<ALLOWED_SECONDS
	if ok:
		print("FM_MEASURED_CLOCK_OK")
	else:
		printerr("The battle did not keep its pace")
	process_frame.disconnect(lead)
	table.queue_free()
	await process_frame
	quit(0 if ok else 1)
