extends SceneTree

# Graphical verification, --audio-driver Dummy. The renderer must submit
# the matching tick before an entrance, attack or pillar sound is started.
class Listener extends FMDiscAudio:
	var starts := []
	var missing := false
	func play_sample(sample: AudioStreamWAV, level: int, number: int, claim := 0, group := 16) -> void:
		var screen := get_parent() as FMDuelScreen
		starts.append(screen.clips[0].survey+screen._shown_tick)
		missing = missing or not sample or sample.data.is_empty()
		super.play_sample(sample,level,number,claim,group)

var ended := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	# With --remastered the same schedule must hold while the display lists
	# and the textures of FM_HD_PACK are being drawn on top.
	if OS.get_cmdline_user_args().has("--remastered"):
		FMDuelRaster.remaster = FMHdPack.open()
		if not FMDuelRaster.remaster:
			printerr("No texture pack")
			quit(1)
			return
	var table := FMDuelScreen.new()
	var audio := Listener.new()
	root.add_child(table)
	table.size = Vector2(960,720)
	table.add_child(audio)
	table.sound = audio
	audio.configure(cache,false)
	table.close_model.connect(func(): ended = true)
	if DisplayServer.get_name()=="headless" or not table.show_matchup(cache,[72,17],-1):
		quit(1)
		return
	var expected := []
	var length := 0
	for clip in table.clips:
		for cue in clip.cues:
			expected.append(clip.survey+cue[0])
		length += clip.length
	var start := Time.get_ticks_msec()
	# The way into the battle counts up to its first tick.
	var last: int = table.clips[0].survey-1
	var shown := 0
	var reversed := false
	while not ended and Time.get_ticks_msec()-start < 120000:
		await RenderingServer.frame_post_draw
		if not ended and table._shown_tick>=0:
			var visible_tick: int = table.clips[0].survey+table._shown_tick
			if visible_tick!=last:
				reversed = reversed or visible_tick<last
				last = visible_tick
				shown += 1
	var elapsed := Time.get_ticks_msec()-start
	var ok := ended and not reversed and not audio.missing and expected.size()>40 and audio.starts==expected and not table.entrance_queue
	print("FM_ARENA_CLOCK ",shown,"/",length," ",elapsed,"ms ",audio.starts.size(),"/",expected.size()," cues")
	if not ok:
		printerr("Expected ",expected," got ",audio.starts," missing sample: ",audio.missing," reversed: ",reversed)
	else:
		print("FM_ARENA_CLOCK_OK")
	audio.stop_all()
	table.set_process(false)
	await create_timer(0.4).timeout
	table.queue_free()
	await process_frame
	quit(0 if ok else 1)
