class_name FMDiscAudio
extends Node

const SHA := "d6624c01be530b71a128342b89ad267e3e0463a8cabf27e644eb7b544af7e904"
# Numbers in the disc's own table, which also holds each effect's level,
# tuning, longest run and claim on the four effect voices.
const CUES := {
	"move":6, "ok":7, "cancel":8, "error":9, "view":30, "sort":47, "mark":47, "page":48, "confirm":48,
	"inspect":52, "lift":50, "turn":49, "settle":51, "step":53, "flip":11, "summon":12, "deal":8, "type":41, "leave":45, "approach":10, "attack":16, "counter":13, "impact":27,
	"circle":0, "flames":1, "vanish":2, "altar":31, "materialize":38, "whirl":24, "fuse":25,
	"empower":22, "reject":26, "heal":20, "land":19, "blaze":28, "swords":35, "bind":33,
	"reveal":29, "sweep":32, "gust":36, "glyph":34, "bolt":21, "snare":23
}
const PREDICT := [[0,0],[60,0],[115,-52],[98,-55],[122,-60]]
# Fields per second, and the level that music and effects share: the sound
# chip's full scale, turned down for a computer's speakers.
const FIELDS := 59.826
const MIX := -6.0
var samples := {}
var rules := {}
var voices: Array[AudioStreamPlayer] = []
# What each voice played last: [effect, claim, group and limit].
var held := [[-1,0,0],[-1,0,0],[-1,0,0],[-1,0,0]]
var voice := 0
var fade := 0.0
var leaving := 16
var music := AudioStreamPlayer.new()
# The soundtrack from the same notes, played with better means. Its songs are
# kept under their number and this, and take over from the original at the
# same place, since they are equally long.
const REMASTERED := 100
const TURN := 24.0
var remastered := false
var other := AudioStreamPlayer.new()
var turn := 0.0
# A song that will be needed soon.
var ahead := -1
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
	add_child(other)
	set_process(false)
	music.volume_db = MIX
	for i in 4:
		var output := AudioStreamPlayer.new()
		add_child(output)
		voices.append(output)


func stop_all() -> void:
	_silence()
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
	var table := effects(bank)
	for key in CUES:
		var e: PackedInt32Array = table[CUES[key]]
		rules[key] = e
		samples[key] = decode(bank,e[0],e[1],e[2])


## The Library, story, menu and duel groups of the effect bank: number -> [start,
## pitch, fields, level, claim, group and limit].
static func effects(bank: PackedByteArray) -> Dictionary:
	var result := {}
	for group in [3,2,0,1]:
		var start := 0x1000+2048*bank.decode_u16(0x800+8*group)
		var head := start+2048*ceili(bank.decode_u32(0x804+8*group)/2048.0)
		for i in bank.decode_u32(head):
			var number := bank.decode_u16(head+8+2*i)
			if number==0xffff:
				continue
			var e := head+416+8*i
			result[number] = PackedInt32Array([start+16*bank.decode_u16(e+6),pitch(bank[e+5],bank[e+4]),
				4*bank[e+1],bank[e],bank[e+2],bank[e+3]])
	return result


static func pitch(note: int, fine: int) -> int:
	# Only one of the USA tunings differs from nearest rounding.
	return 1583 if note==43 and fine==70 else roundi(1024.0*pow(2.0,(note-36+fine/128.0)/12.0))


## One recording as the sound chip plays it, for at most the given fields.
## The chip's interpolation softens every sample with its neighbours; doing
## that here leaves only the straight line between them to the mixer.
static func decode(bank: PackedByteArray, start: int, tuning: int, fields := 0) -> AudioStreamWAV:
	var rate := 44100.0*tuning/4096
	var most := bank.size() if fields<=0 else ceili(rate*fields/FIELDS)
	var pcm := PackedByteArray()
	var prev := 0
	var prev2 := 0
	for block in range(start,bank.size()-15,16):
		var shift := bank[block]&15
		var coef: Array = PREDICT[bank[block]>>4]
		for i in 28:
			var nibble := (bank[block+2+(i>>1)]>>((i&1)*4))&15
			var raw := ((nibble-16 if nibble>=8 else nibble)<<12)>>shift
			var sample := clampi(raw+((prev*coef[0])>>6)+((prev2*coef[1])>>6),-32768,32767)
			var soft := (prev2*4808+prev*22964+sample*4872)>>15
			pcm.append(soft&255)
			pcm.append((soft>>8)&255)
			prev2 = prev
			prev = sample
		if bank[block+1]&1 or pcm.size()>=2*most:
			break
	if pcm.size()>2*most:
		pcm.resize(2*most)
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = roundi(rate)
	sound.data = pcm
	return sound


func cue(key: String) -> void:
	if samples.has(key):
		var e: PackedInt32Array = rules[key]
		play_sample(samples[key],e[3],CUES[key],e[4],e[5])


func play_sample(sample: AudioStreamWAV, level: int, number: int, claim := 0, group := 16) -> void:
	if muted or not sample or level<=0 or DisplayServer.get_name()=="headless":
		return
	var channel := _choose(number,claim,group)
	if channel<0:
		return
	held[channel] = [number,claim,group]
	var output := voices[channel]
	# Voice volume register = level*128-1, of 16384.
	output.volume_db = MIX+linear_to_db((clampi(level,1,127)*128-1)/16384.0)
	output.stream = sample
	output.play()


## The supplied driver's order: the voice of the same family, then the voice
## still playing this effect as often as allowed, then the next free voice,
## then the next one with no stronger claim. Otherwise nothing is played.
func _choose(number: int, claim: int, group: int) -> int:
	if group&15:
		for i in 4:
			if held[i][2]&15==group&15:
				voice = i
				return i
	if group>>4:
		var count := 0
		for i in 4:
			count += int(voices[i].playing and held[i][0]==number)
			if count==group>>4:
				voice = i
				return i
	for busy in 2:
		for i in 4:
			var at := (voice+i)&3
			if (held[at][1]<=claim) if busy else not voices[at].playing:
				voice = (at+1)&3
				return at
	return -1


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
	var job := ["music",cache,str(key%REMASTERED),path]
	if key>=REMASTERED:
		job.append("remastered")
	var status := OS.execute(helper,job,output,false)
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


func _silence() -> void:
	fade = 0.0
	_end_turn()
	music.stop()
	music.stream = null
	music.volume_db = MIX


func _process(delta: float) -> void:
	if fade>0:
		fade -= delta*FIELDS/leaving
		if fade>0:
			music.volume_db = MIX+linear_to_db(fade)
		else:
			_silence()
			_play_requested()
	if turn>0:
		turn -= delta*FIELDS/TURN
		if turn>0:
			# Parts of the same music, so the sum stays as loud.
			var level := fade if fade>0 else 1.0
			music.volume_db = MIX+linear_to_db(maxf((1-turn)*level,0.0001))
			other.volume_db = MIX+linear_to_db(maxf(turn*level,0.0001))
		else:
			_end_turn()
	if not worker:
		set_process(fade>0 or turn>0)
		return
	if worker.is_alive():
		return
	var wav: AudioStreamWAV = worker.wait_to_finish()
	worker = null
	set_process(fade>0 or turn>0)
	if wav:
		for key in songs.keys():
			if songs.size()>=4 and not key in [_wanted(),_version(ahead)]:
				songs.erase(key)
		songs[rendering] = wav
	else:
		failed[rendering] = true
	_play_requested()


# Before a battle in 3D the song leaves with the picture, over 33 fields.
const HUSH := 33

func score(key: int, fields := 16) -> void:
	if key==track:
		return
	track = key
	# A song leaves over 16 fields before the next one is started.
	if music.playing and fade<=0:
		fade = 1.0
		leaving = fields
		set_process(true)
	_play_requested()


func _version(key: int) -> int:
	return key+REMASTERED if remastered and key>=0 and not failed.has(key+REMASTERED) else key


func _wanted() -> int:
	return _version(track)


func set_remastered(on: bool) -> void:
	if remastered==on:
		return
	remastered = on
	_play_requested()


# Have a song ready before it is asked for.
func expect(key: int) -> void:
	ahead = key
	_play_requested()


func _prepare() -> void:
	if ahead>=0 and ahead<=56 and not songs.has(_version(ahead)):
		_render(_version(ahead))


func _render(key: int) -> bool:
	if worker:
		return true
	if importer.is_empty() or failed.has(key):
		return false
	rendering = key
	worker = Thread.new()
	var path := OS.get_cache_dir().path_join("fm-score-%s-%d-%d.wav"%[OS.get_process_id(),get_instance_id(),Time.get_ticks_usec()])
	if worker.start(_render_song.bind(importer,source,key,path))==OK:
		set_process(true)
		return true
	worker = null
	failed[key] = true
	return false


func _play_requested() -> void:
	if muted or folder.is_empty() or DisplayServer.get_name()=="headless":
		return
	if track<0 or track>56:
		_prepare()
		return
	var key := _wanted()
	if music.playing and fade>0:
		# It has to be quiet first, but what follows can be made ready.
		if not songs.has(key) and not songs.has(track):
			_render(track)
		return
	if songs.has(key):
		if not music.playing:
			music.stream = songs[key]
			music.play()
		elif music.stream!=songs[key]:
			_turn_to(songs[key])
		_prepare()
		return
	# The original is made much sooner and plays until the other is there.
	if key!=track and not music.playing:
		if songs.has(track):
			music.stream = songs[track]
			music.play()
		elif _render(track):
			return
	if _render(key):
		return
	if music.playing or not FALLBACK.has(track):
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


# Both versions play side by side for a moment.
func _turn_to(wav: AudioStreamWAV) -> void:
	_end_turn()
	var place := music.get_playback_position()+AudioServer.get_time_since_last_mix()
	var length := float(wav.data.size()/4)/wav.mix_rate
	if wav.loop_mode==AudioStreamWAV.LOOP_DISABLED and place>=length:
		return
	var last := other
	other = music
	music = last
	music.stream = wav
	music.volume_db = MIX+linear_to_db(0.0001)
	music.play(fposmod(place,length))
	turn = 1.0
	set_process(true)


func _end_turn() -> void:
	turn = 0.0
	other.stop()
	other.stream = null
	if fade<=0:
		music.volume_db = MIX


func toggle() -> void:
	muted = not muted
	_silence()
	for output in voices:
		output.stop()
	var resume := track
	track = -2
	score(resume)
	cue("ok")
