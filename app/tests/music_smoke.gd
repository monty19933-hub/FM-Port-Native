extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	var helper := OS.get_environment("FM_IMPORT_BIN")
	var output := OS.get_environment("FM_TEST_OUTPUT_DIR")
	var audio := FMDiscAudio.new()
	root.add_child(audio)
	audio.configure(cache,false,helper)
	check(audio.opponents.size()==38,"duel commands")
	check(audio.duel_score("retail:duelist:17")==31 and audio.duel_score("retail:duelist:38")==38,"boss themes")
	check(audio.duel_score("mod:pack:038")==32,"guest fallback")
	for key in [0,42,51,54]:
		var path := output.path_join("score-%d-%d.wav"%[OS.get_process_id(),key])
		var wav := FMDiscAudio._render_song(helper,cache,key,path)
		check(wav!=null and not FileAccess.file_exists(path),"score decode %d"%key)
		if not wav:
			continue
		check(wav.data.size()==4*{0:1844258,42:2343192,51:8166846,54:211956}[key],"frame count")
		check(wav.loop_begin=={0:409233,42:409621,51:0,54:0}[key],"loop start")
		check(wav.loop_mode==(AudioStreamWAV.LOOP_DISABLED if key in [51,54] else AudioStreamWAV.LOOP_FORWARD),"loop mode")
		check(wav.data.count(0)<wav.data.size()/2,"unexpected silence")
	if DisplayServer.get_name()!="headless":
		audio.score(10)
		audio.score(42)
		var deadline := Time.get_ticks_msec()+10000
		while audio.worker and Time.get_ticks_msec()<deadline:
			await process_frame
		check(audio.music.playing and audio.music.stream==audio.songs.get(42),"superseded song")
		audio.toggle()
		check(not audio.music.playing,"mute")
		audio.toggle()
		check(audio.music.playing,"resume")
		audio.score(17)
		audio.stop_all()
	audio.free()
	if failures==0:
		print("FM_MUSIC_OK · menu, battle, credits, item, 38 opponent commands")
	quit(int(failures>0))
