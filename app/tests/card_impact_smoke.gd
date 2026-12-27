extends SceneTree

# Selected USA VRAM fields, decoded RGB555 as little-endian 32-bit words.
const CASES := [
	[9,475,200,false,true,0x6745e39d,[30,31,62,71,78,92,93,119,120,140],"2578646f8b707dfcf50e86ca63a29ab843afc39eb52efd6ee68757e85ad6bd95"],
	[558,9,100,true,false,0x556074f4,[30,31,62,71,110,119,120,140],"761034affd1daffe4339801c8df544cb1ba0990b699e24a45fca436c07195223"],
	[9,0,500,false,false,3,[30,31,62,71,78],"2c5707919cbd4e48da0953fe0d69310a0225d3955640870e3b57d7148e2237ef"]
]

# Includes controlled ATK/DEF changes, LP and deck counter slide-in.
const RETURNS := [
	# Scanout, not the in-progress draw buffer: two held pairs per seed.
	["heavy",558,9,2500,false,true,0x556074f4,[41,42,43,44],"e4a25e1b7ddb1f3adcd48bd856d64bb3e14e60d77a31ea7d77be6774e656ec8a"],
	["heavy",558,9,2500,false,true,0xc0decafe,[41,42,43,44],"9c6703433ea7f5b0f589cfba7b335f39e6b9d8ac6ec043a6defa72c82bc3a40b"],
	# Different starting LCG states, same cards. Includes the second
	# burst on a counter and different 3D ray axes on a heavy strike.
	["small",9,475,200,false,true,0x12345678,[31,32,33,34,37,57,59,61,65,94],"a3b7f5137942ae999f3816152a1a7040f79400db1f6d2b1dd4cddfd26f25fb96"],
	["counter",558,9,100,true,false,0xabba,[32,40,48,57,63,74,78,82,102,104],"867d212866bac85e80b88a8e42d112ab3ee549bbe683e448a82afc262530377c"],
	["heavy",558,9,2500,false,true,0xc0decafe,[31,32,34,35,36,41,43,67,70,99],"d7c729871f6e5299e61e244d2a56e5b8aea013f4c7f3bb3198bb17434b3d031a"],
	["small",9,475,200,false,true,0x6745e39d,[0,3,17,21,30,31,78,120,156,157,158,159,160,161,162,163,167,174],"50835fe7cbdedb0bb566630554fd723a691852c4a045e6333b39b89200f398be"],
	["counter",558,9,100,true,false,0x556074f4,[0,3,21,30,31,110,120,200,202,206,207,213,222],"983ffb7d1789cf76caf600f0813d5ea10422bdfbdd5d6d257253dc8907e7b838"],
	["direct",9,0,500,false,false,0x2c89f012,[0,3,21,30,31,78,86,88,93,102,108],"b91cb4867a050ed7e35f1a45a3387b17750d357c0bc96fc9c53c6e0e95a70ed2"],
	["heavy",558,9,2500,false,true,0x556074f4,[0,3,21,30,70,85,134,135,163,169,174,178],"cf7d61b969a0be9cc2f30e043c2c78d471efdddeb9bb667b80a9321722a90ada"],
	["defeated",9,475,0,false,true,0x3dcce3e3,[0,3,21,30,70,74,118,141,147,148,160],"6afd7062ead5452e7a69e366d8ef1d7973bc33139f68e8ec6a33b67029ada8a4"],
	["blocked",9,475,100,false,false,0x3dcce3e3,[0,3,21,30,70,110,118,141,147,148,160],"5ae469f00a73ad067acbde3e8e690683d8df5e5a18123335fc708183b9ba9075"],
	["mutual",9,475,0,true,true,0x3dcce3e3,[0,3,21,30,70,74,110,118,120,134,135,136,170,180,244,245,246,247,248,249,250,251],"07bbc4b9345bd1a56b6c6a570a30c44ec5cb27f3150e8fa1a5c2bd0e2636e060"]
]

# Full displayed sequences; transient split-scanline observations use
# the completed RGB555 draw buffer for that field (VERIFY_V01253).
const FULL := [
	["heavy",558,9,2500,false,true,0x556074f4,191,"4c1d39f7b848221a448bf35bf4a05ba158ce5a10001ecc3ae2017fbdb504ff17"],
	["heavy",558,9,2500,false,true,0xc0decafe,191,"f436e7b54f819563b214bd0f4f4efcba4e7d3a0c3574e4e5545f3c345fcd6947"],
	["counter",558,9,100,true,false,0x556074f4,228,"54589b1ae8e87fe8e545696f8173ea348dfc6d0683be8766a1a67bdfa0cc15c3"],
	["counter",558,9,100,true,false,0xabba,228,"eace24d8898b1e08b6f6f33ab16b460a50ad9ed0a04a0128f94ec1c68b5a6924"],
	["small",9,475,200,false,true,0x12345678,184,"2f10b3447fbb5a703b7b945af79816bff614391de760daa35fba35526be1903b"],
	["direct",9,0,500,false,false,0x2c89f012,114,"6b4c522ced88074f200dc71956af0696ee15eb94ebdf5a71e9540ee8c801d9cd"],
	["defeated",9,475,0,false,true,0x3dcce3e3,169,"ab6315a4c02de26964a0d7817d46f74d81854b922c4d1e68c8a68b8443129d1f"],
	["blocked",9,475,100,false,false,0x3dcce3e3,169,"ae235f6f4c793cf667dd8ecaa059a24078a68939ae67246c15808d5ad374d26c"],
	["mutual",9,475,0,true,true,0x3dcce3e3,257,"b51f2196357889bfb973890782996bc1c959aaa9fa6f250b6019fbebc8ff8bc5"],
	["equal",9,475,0,false,false,0x3dcce3e3,110,"c1900ac3b2300d4e7558fadff64e50b860e263f30e38186f2ff19b46f77721b6"]
]

class Listener extends FMDiscAudio:
	var heard := []
	func cue(key: String) -> void:
		heard.append(key)


var failed := false
var completed := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	var cards: Array = JSON.parse_string(FileAccess.get_file_as_string(cache+"/catalog/cards.json")).cards
	var r := FMBattleRaster.new()
	if not r.open(cache):
		quit(1)
		return
	for row in CASES:
		var clip := {"cards":[cards[row[0]-1],cards[row[1]-1] if row[1] else {}],
			"lost":[row[3],row[4]],"damage":row[2],"seed":row[5],"returned":row[3]}
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		for t in row[6]:
			r.clash(clip,t)
			hash.update(r.pixels.to_byte_array())
		check(hash.finish().hex_encode()==row[7],"Changed USA card impact "+str(row[0]))
	var fields := 0
	for row in RETURNS+FULL:
		var clip := {"cards":[cards[row[1]-1],cards[row[2]-1] if row[2] else {}],"lost":[row[4],row[5]],"damage":row[3],"seed":row[6],"returned":row[4] and not row[5]}
		clip.actor = int(row[1]==9)
		clip.defending = row[0] in ["blocked","defeated","equal"]
		if row[0]=="blocked":clip.returned=true
		clip.hud = [{"life_points":{"small":7800,"counter":7700,"heavy":7800,"direct":7500}.get(row[0],8000),"deck_remaining":34 if not clip.actor else 35},{"life_points":{"heavy":5500,"blocked":7900}.get(row[0],8000),"deck_remaining":35}]
		clip.cards = clip.cards.duplicate(true)
		if row[0]=="heavy":clip.cards[0].attack=3000
		if row[0] in ["mutual","blocked","equal"]:
			clip.cards[1].attack=600 if row[0]=="blocked" else 500
			clip.cards[1].defense=clip.cards[1].attack
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		var whole := row[7] is int
		if whole:
			r.IMPACT.plan(clip)
			check(clip.length==row[7],"Duration: "+row[0])
			fields += row[7]
		for t in (range(row[7]) if whole else row[7]):
			r.clash(clip,t)
			hash.update(r.pixels.to_byte_array())
		check(hash.finish().hex_encode()==row[8],"Changed USA field return: "+row[0])
	var screen := FMDuelScreen.new()
	var spy := Listener.new()
	screen.add_child(spy)
	root.add_child(screen)
	screen.set_process(false)
	screen.sound = spy
	screen.raster = r
	screen.lookup = func(id):return cards[int(id.get_slice(":",1))-1]
	screen.state = {"players":[{"field":[{"card":cards[557]}]},{"field":[{"card":cards[8]}]}]}
	screen.play_events({"events":[
		{"actor":0,"type":"attack_declared","card_id":"retail:0558","battle_seed":0x556074f4},
		{"actor":0,"type":"monster_destroyed","detail":"battle","card_id":"retail:0558"},
		{"actor":0,"type":"life_points_changed","detail":"battle_damage","value":-100}
	]},"attack:0:0",func():completed+=1)
	var clip := screen.clips[0]
	check(clip.cards[0].retail_id==558 and clip.lost==[true,false],"Wrong side for player's return")
	check(clip.cues==[[29,"attack"],[74,"counter"],[134,"impact"]],"SPU return schedule")
	# Complete one real worker frame, then force an empty queue and an
	# out-of-order completion. Never consume audio for a late image.
	var q := screen.entrance_queue
	var start := Time.get_ticks_msec()
	var img: Image
	while not img and Time.get_ticks_msec()-start<5000:
		img = q.present(1)
		if not img:
			await process_frame
	check(img!=null,"No worker image")
	q.finish()
	q.frames[28] = img
	screen.tick = 30
	screen._queued(30)
	screen._present_audio()
	check(screen.tick==28 and spy.heard.is_empty(),"Cue preceded the displayed strike")
	screen.tick = 31
	screen._queued(31)
	screen._present_audio()
	check(spy.heard.is_empty(),"Missing image played a sound")
	# Even a long hitch crossing the end of the shot must present the
	# outstanding cue frames in order. q.finish() forces inline rendering.
	for mark in [29,74,134]:
		screen._process(5.0)
		screen._present_audio()
		check(screen._shown_tick==mark and screen.tick==mark and completed==0,"Skipped cue image "+str(mark))
	check(spy.heard==["attack","counter","impact"],"Missing or repeated cue")
	screen.clips[0].cues.append([screen.clips[0].length-1,"impact"])
	screen._process(5.0)
	check(spy.heard.size()==4 and completed==0,"Dropped last field before a cut")
	screen._accept()
	check(completed==1 and not screen.entrance_queue,"Skipped battle retained a worker or callback")
	screen.free()
	if not failed:
		print("FM_CARD_IMPACT_OK · 159 selected checks, ",fields," full-run fields, threaded card view, delayed cues and skip")
	quit(int(failed))
