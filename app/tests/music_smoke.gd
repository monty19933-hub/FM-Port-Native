extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1


func _initialize() -> void:
	call_deferred("_run")


## The disc's own levels, tunings and running times, then the rule by which
## its driver gives one of four voices to an effect.
func _check_effects(audio: FMDiscAudio) -> void:
	check(audio.rules.size()==FMDiscAudio.CUES.size(),"effect table")
	for e in [["move",1024,36,80,0x64,16],["ok",1024,40,90,0x78,16],["mark",1057,16,60,0x78,17],["flip",1057,12,110,0,16],
			["altar",1149,44,127,0,16],["vanish",1024,120,50,0x78,16],["fuse",1024,68,120,0,21]]:
		var rule: PackedInt32Array = audio.rules[e[0]]
		check(rule[1]==e[1] and rule[2]==e[2] and rule[3]==e[3] and rule[4]==e[4] and rule[5]==e[5],"effect "+e[0])
		var length: float = audio.samples[e[0]].get_length()
		check(length>0.2 and length<=e[2]/FMDiscAudio.FIELDS+0.001,"effect length "+e[0])
	var free := audio.held.duplicate(true)
	check(range(5).map(func(_i): return audio._choose(7,0x78,16))==[0,1,2,3,0],"voices in turn")
	audio.held = [[47,0x78,17],[7,0x78,16],[24,0,21],[48,0x78,17]]
	audio.voice = 3
	check(audio._choose(30,0x78,17)==0 and audio._choose(25,0,21)==2 and audio._choose(6,0x64,16)==2,"one voice for a family")
	audio.held = free
	audio.voice = 0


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
		check(wav.data.size()==4*{0:3288320,42:4264960,51:8151211,54:229376}[key],"frame count")
		check(wav.loop_begin=={0:1849344,42:2336768,51:0,54:0}[key],"loop start")
		check(wav.loop_mode==(AudioStreamWAV.LOOP_DISABLED if key in [51,54] else AudioStreamWAV.LOOP_FORWARD),"loop mode")
		check(wav.data.count(0)<wav.data.size()/2,"unexpected silence")
		# The remastered one is as long, turns at the same place, is about as
		# loud and never overdriven.
		var better := FMDiscAudio._render_song(helper,cache,key+FMDiscAudio.REMASTERED,path)
		check(better!=null and not FileAccess.file_exists(path),"remastered score %d"%key)
		if not better:
			continue
		check(better.data.size()==wav.data.size() and better.loop_begin==wav.loop_begin and better.loop_end==wav.loop_end and better.loop_mode==wav.loop_mode,"remastered length %d"%key)
		var loud := Vector2.ZERO
		var peak := 0
		var first := wav.data
		var second := better.data
		for i in range(0,first.size()-1,14):
			var a := first.decode_s16(i)
			var b := second.decode_s16(i)
			loud += Vector2(a*a,b*b)
			peak = maxi(peak,absi(b))
		check(better.data!=wav.data and absf(linear_to_db(sqrt(loud.y/loud.x)))<2.0 and peak<=32100,"remastered loudness %d"%key)
	_check_effects(audio)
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
		audio.score(-1)
		check(audio.music.playing and audio.fade>0,"a song leaves gradually")
		while audio.fade>0 and Time.get_ticks_msec()<deadline:
			await process_frame
		check(not audio.music.playing and audio.music.volume_db==FMDiscAudio.MIX,"faded")
		# Switched in the middle of a song, it goes on at the same place.
		audio.score(54)
		deadline = Time.get_ticks_msec()+10000
		while not audio.music.playing and Time.get_ticks_msec()<deadline:
			await process_frame
		audio.score(46)
		while not (audio.music.playing and audio.music.stream==audio.songs.get(46)) and Time.get_ticks_msec()<deadline:
			await process_frame
		await create_timer(0.5).timeout
		var place := audio.music.get_playback_position()
		var since := Time.get_ticks_msec()
		audio.set_remastered(true)
		while (audio.turn>0 or audio.music.stream!=audio.songs.get(46+FMDiscAudio.REMASTERED)) and Time.get_ticks_msec()<deadline:
			await process_frame
		check(audio.music.playing and not audio.other.playing and audio.music.stream==audio.songs.get(46+FMDiscAudio.REMASTERED),"remastered song")
		check(absf(audio.music.get_playback_position()-place-(Time.get_ticks_msec()-since)/1000.0)<0.12,"the same place")
		check(is_equal_approx(audio.music.volume_db,FMDiscAudio.MIX),"full level")
		audio.expect(54)
		while not audio.songs.has(54+FMDiscAudio.REMASTERED) and Time.get_ticks_msec()<deadline:
			await process_frame
		check(audio.songs.has(54+FMDiscAudio.REMASTERED),"a song made ready")
		audio.set_remastered(false)
		check(audio.turn>0 and audio.music.stream==audio.songs.get(46),"back to the original")
		audio.score(17)
		audio.stop_all()
		check(not audio.music.playing and not audio.other.playing,"all quiet")
	audio.free()
	if failures==0:
		print("FM_MUSIC_OK · menu, battle, credits, item, original and remastered, 38 opponent commands")
	quit(int(failures>0))
