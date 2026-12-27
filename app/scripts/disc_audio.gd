class_name FMDiscAudio
extends Node

# Offsets and pitch registers traced on SPU channels 20–23, USA SLUS_014.11.
const SHA := "d6624c01be530b71a128342b89ad267e3e0463a8cabf27e644eb7b544af7e904"
const CUES := {
	"move":[0xe6a0,1024], "ok":[0xf610,1024], "inspect":[0x35240,1057],
	"mark":[0xc000,1057], "flip":[0x154b0,1057], "deal":[0x10860,1024],
	"summon":[0x154b0,839], "page":[0xc740,1057],
	"attack":[0x17cd0,1024], "counter":[0x15a90,1024], "impact":[0x31960,645],
	"circle":[0x1000,1024], "flames":[0x5060,1024], "vanish":[0x67f0,1024],
	"altar":[0x36200,1149], "materialize":[0x2bfa0,724],
	# From the disc's sound table: note 36 is pitch 1024.
	"cancel":[0x10860,1024], "error":[0x125a0,1825], "view":[0x10860,2580],
	"sort":[0xc000,1057], "confirm":[0xc740,1057],
	"approach":[0x13fe0,1534], "whirl":[0x29f40,1024], "fuse":[0x2bfa0,1024],
	"empower":[0x24120,1024], "reject":[0x2dd50,1024], "heal":[0x19ed0,1024],
	"land":[0x1cf30,1024], "blaze":[0x2fa50,813], "swords":[0x3b570,1024], "bind":[0x37870,1024],
	"reveal":[0x330f0,1024], "sweep":[0x2bfa0,1825], "gust":[0x3c9c0,1024], "glyph":[0x3a380,1722],
	"bolt":[0x219e0,1024], "snare":[0x26490,1024]
}
const PREDICT := [[0,0],[60,0],[115,-52],[98,-55],[122,-60]]
var samples := {}
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var pulse_voice := -1
var music := AudioStreamPlayer.new()
var folder := ""
const FALLBACK := {0:"menu",10:"city",12:"palace",15:"ground",24:"invasion",27:"heishin",32:"duel"}
var track := -1
var importer := ""
var source := ""
var opponents := {}
var songs := {}
var failed := {}
var worker: Thread
var rendering := -1
var muted := false


func _ready() -> void:
	add_child(music)
	set_process(false)
	music.volume_db = -9
	for i in 4:
		var output := AudioStreamPlayer.new()
		add_child(output)
		output.volume_db = -8
		voices.append(output)


func stop_all() -> void:
	pulse_voice = -1
	music.stop()
	music.stream = null
	for output in voices:
		output.stop()
		output.stream = null
	track = -1


func configure(cache: String, silent: bool, helper := "") -> void:
	_drain()
	songs.clear()
	failed.clear()
	opponents.clear()
	source = cache
	importer = helper
	muted = silent
	stop_all()
	samples.clear()
	folder = ""
	if cache.is_empty():
		return
	folder = cache.get_base_dir().path_join("music-v1")
	var script := cache.path_join("files/SLUS_014.11")
	if FileAccess.file_exists(script) and FileAccess.get_sha256(script)==FMOpeningStory.SLUS_SHA:
		opponents = duel_tracks(FileAccess.get_file_as_bytes(script))
	var file := cache.path_join("files/DATA/SD_SE.DAT")
	if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=SHA:
		return
	var bank := FileAccess.get_file_as_bytes(file)
	for key in CUES:
		samples[key] = decode(bank,CUES[key][0],CUES[key][1])


static func decode(bank: PackedByteArray, start: int, pitch: int) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var prev := 0
	var prev2 := 0
	for block in range(start,bank.size()-15,16):
		var shift := bank[block]&15
		var coef: Array = PREDICT[bank[block]>>4]
		for i in 28:
			var nibble := (bank[block+2+(i>>1)]>>((i&1)*4))&15
			var raw := ((nibble-16 if nibble>=8 else nibble)<<12)>>shift
			var sample := clampi(raw+((prev*coef[0]+prev2*coef[1]+32)>>6),-32768,32767)
			pcm.append(sample&255)
			pcm.append((sample>>8)&255)
			prev2 = prev
			prev = sample
		if bank[block+1]&1:
			break
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = roundi(44100.0*pitch/4096)
	sound.data = pcm
	return sound


func cue(key: String) -> void:
	play_sample(samples.get(key))


# The seal flames and defeat pillars retrigger one voice rather than
# layering many copies. Keep the other voices available for both models.
func pulse(key: String, first: bool) -> void:
	play_sample(samples.get(key),50 if key=="vanish" else 100,true,first)


func play_sample(sample: AudioStreamWAV, level := 100, repeating := false, first := false) -> void:
	if muted or not sample or level<=0 or DisplayServer.get_name()=="headless":
		return
	if repeating and (first or pulse_voice<0):
		pulse_voice = voice
		voice = (voice+1)%voices.size()
	if not repeating and voice==pulse_voice and voices[voice].playing:
		voice = (voice+1)%voices.size()
	var channel := pulse_voice if repeating else voice
	var output := voices[channel]
	# Unity relative to the menu mix. USA L/R sweep control = level*128-1.
	output.volume_db = -8.0+linear_to_db((clampi(level,1,127)*128-1)/12799.0)
	output.stream = sample
	output.play()
	if not repeating:
		voice = (voice+1)%voices.size()


# F8 0D in the supplied campaign script carries an opponent byte, two
# flags, terrain and a little-endian song command. Do not start a second
# copy of that song every time the bridge refreshes the duel.
static func duel_tracks(code: PackedByteArray) -> Dictionary:
	var result := {}
	for p in range(0x1a1a00,0x1b00df):
		if code[p]!=0xf8 or code[p+1]!=13:
			continue
		var command := code.decode_u16(p+6)
		if (command&0xfc0f)==0x7000 and code[p+2] in range(1,39):
			result[code[p+2]] = (command-0x7000)>>4
	return result


func duel_score(id: String) -> int:
	if not id.begins_with("retail:duelist:"):
		return 32
	return opponents.get(int(id.get_slice(":",2)),32)


func _exit_tree() -> void:
	_drain()


func _drain() -> void:
	if worker:
		worker.wait_to_finish()
		worker = null
	set_process(false)


static func _render_song(helper: String, cache: String, key: int, path: String) -> AudioStreamWAV:
	var output := []
	var status := OS.execute(helper,["music",cache,str(key),path],output,false)
	if status!=0:
		return null
	var data := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	var meta: Variant = JSON.parse_string("".join(output))
	if not meta is Dictionary or not meta.get("ok",false):
		return null
	var frames := int(meta.get("frames",0))
	var end := int(meta.get("loop_end",0))
	var start := int(meta.get("loop_begin",0))
	if frames<1 or data.size()!=44+frames*4 or (end and (start<0 or start>=end or end!=frames)):
		return null
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 44100
	wav.stereo = true
	wav.data = data.slice(44)
	if end>0:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = start
		wav.loop_end = end
	return wav


func _process(_delta: float) -> void:
	if not worker or worker.is_alive():
		return
	var wav: AudioStreamWAV = worker.wait_to_finish()
	worker = null
	set_process(false)
	if wav:
		if songs.size()>=3:
			songs.erase(songs.keys()[0])
		songs[rendering] = wav
	else:
		failed[rendering] = true
	_play_requested()


func score(key: int) -> void:
	if key==track:
		return
	music.stop()
	music.stream = null
	track = key
	_play_requested()


func _play_requested() -> void:
	if track<0 or track>56 or muted or music.playing or folder.is_empty() or DisplayServer.get_name()=="headless":
		return
	if songs.has(track):
		music.stream = songs[track]
		music.play()
		return
	if not importer.is_empty() and not failed.has(track):
		if worker:
			return
		rendering = track
		worker = Thread.new()
		var path := OS.get_cache_dir().path_join("fm-score-%s-%d-%d.wav"%[OS.get_process_id(),get_instance_id(),Time.get_ticks_usec()])
		if worker.start(_render_song.bind(importer,source,track,path))==OK:
			set_process(true)
			return
		worker = null
		failed[track] = true
	if not FALLBACK.has(track):
		return
	var path := folder.path_join(str(FALLBACK[track])+".wav")
	if not FileAccess.file_exists(path):
		return
	var wav := AudioStreamWAV.load_from_file(path)
	if wav and wav.stereo and wav.mix_rate==44100 and wav.format==AudioStreamWAV.FORMAT_16_BITS:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = wav.data.size()/4
		music.stream = wav
		music.play()


func toggle() -> void:
	muted = not muted
	for output in voices:
		output.stop()
	var resume := track
	track = -2
	score(resume)
	cue("ok")
