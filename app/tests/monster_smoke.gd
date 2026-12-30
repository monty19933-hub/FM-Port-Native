extends SceneTree

var failures := 0
var completed := 0
var submitted := 0

class CueSpy extends FMDiscAudio:
	var heard: Array = []
	func cue(key: String) -> void:
		heard.append(key)
	func play_sample(sample: AudioStreamWAV, level: int, _number: int, _claim := 0, _group := 16) -> void:
		heard.append([sample.mix_rate if sample else -1,level])


# 009 burns somewhere else in every battle. These are the random numbers that
# the recordings began with, found by trying all of them against 16 recorded
# flames, and the picture they showed at the start. In two recordings the
# reference playback idles one step ahead of the flames.
const EARLY_FIRE := 0x556074f4
const LATE_FIRE := 0x547d8954

class Burning extends FMMonsterArena:
	var behind := 0
	var lit := []
	# A new fire starts the history of the shadows again: not without need.
	func light(fire: Array) -> void:
		var now := [rigs[0],rigs[1],fire]
		if now==lit:
			return
		lit = now
		behind = fire[2] if fire.size()>2 else 0
		if fire.is_empty():
			flames = [PackedInt32Array(),PackedInt32Array()]
		else:
			ignite(fire[0],fire[1])
	func _pose_shadow(slot: int, index: int, lengths: Vector3i, opacity := -1) -> void:
		super(slot,index,lengths,opacity)
		if behind and rigs[slot].model_id==FLAMING:
			_pose(slot,index-behind,lengths)
			_flame_base[slot] = rigs[slot].bones[1].origin
			_pose(slot,index,lengths)


func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1


# Order: MODEL index, attacker then defender. Compare tick, SPU
# sample address and pitch in both entrance clips, before contact.
func _check_opening_audio(cache: String, ids: Array) -> void:
	var stream := PackedInt32Array()
	var screen := FMDuelScreen.new()
	for id in ids:
		for slot in 2:
			var pair := [id,9] if slot==0 else [558,id]
			if not screen.arena.prepare(cache,pair) or not screen.arena.prepare_finish(-1):
				check(false,"Missing sound camera "+str(pair))
				continue
			var seq: Array[Dictionary] = [{},{},{}]
			screen._survey(seq)
			var events := []
			for part in 2:
				for cue in seq[part].cues:
					if cue[1]!=slot:
						continue
					check(cue[0]>=0 and cue[0]<seq[part].length,"Opening audio boundary")
					var info := screen.arena.rigs[slot]._sample_info(cue[2])
					if info.z:
						events.append([cue[0]+seq[part].survey-screen.arena.opening_shift,info.x-0x70800+0xd810+slot*0x19000,info.z])
			events.sort()
			for e in events:
				stream.append_array(PackedInt32Array([id+slot*1000,e[0],e[1],e[2]]))
	screen.free()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(stream.to_byte_array())
	check(ids.size()==108 and stream.size()==2717*4 and digest.finish().hex_encode()=="d0e595529feadc3651b7b45ad0db42548813cdf60b3dd24b1b2753faec09e78b","Idle and summon timing")
	print("FM_OPENING_AUDIO · ",stream.size()/4," timed starts")


# Audit the generated parameters, then pin selected native renderings
# compared with the private capture in VERIFY_V01243. The second
# digest is a regression guard, not a claim of identical disc pixels.
func _check_summons(cache: String) -> void:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var tracks := FMMonsterArena.Summon.Tracks.CARDS
	var ticks := 0
	for id in tracks:
		var sweep := FMMonsterArena.Summon.new()
		if not sweep.prepare(id):
			check(false,"Missing opening %s"%id)
			continue
		var row: Array = tracks[id]
		digest.update(PackedInt32Array([id,row[0],row[1],row[2]]).to_byte_array())
		digest.update(sweep.params)
		digest.update(sweep.seeds)
		ticks += sweep.approach+48
	check(ticks==167810 and tracks.size()==621 and digest.finish().hex_encode()=="4b5728d97ec665672f172c8d37a6448567e68f6a31060c9c66fe28d41bc7ede8","Opening clocks and geometry")
	var a := FMMonsterArena.new()
	digest.start(HashingContext.HASH_SHA256)
	for sample in [[558,[19,124,251]],[3,[73,128,158,235,267]],[1,[79,128,220,250,253]],[102,[119,190,255]],[701,[218,235,265]]]:
		var id: int = sample[0]
		check(a.prepare(cache,[id,9]) and a.prepare_finish(-1),"Summon setup")
		for t in sample[1]:
			a.directed(t+(a.opening_shift if t>=190 else 0))
			digest.update(a.pixels.to_byte_array())
	# RGB tie rule changes only 003 at tick 128 here: differences to
	# the independent 320x240 reference decreased from 49 to 39.
	# The two-sided and half-tested faces change 17 pixels in four
	# frames; three have a matching recording and all 7 there agree.
	# 0.12.61: the tie rule of the triangles changes 22 pixels in seven
	# frames. Five have a matching recording and all 9 there agree; 001
	# at 250 and 253 (13 pixels) has none. See VERIFY_V01261.
	check(digest.finish().hex_encode()=="246ed1d5d75e27db87a6c444fc6c108e197510ed6c99e7783df3eeed3d4b2a56","Summon render")
	var still := a.directed(236).get_data()
	a.directed(264)
	check(still==a.directed(237).get_data(),"Held summon after seeking")
	print("FM_SUMMON_OK · ",ticks," camera and effect ticks, 19 native frames")


func _check_sound_clock(cache: String) -> void:
	for pair in [[558,9],[1,9],[3,9],[558,1]]:
		var screen := FMDuelScreen.new()
		var spy := CueSpy.new()
		screen.add_child(spy)
		spy.add_child(spy.music)
		screen.sound = spy
		check(screen.show_matchup(cache,pair,-1),"Sound setup")
		screen._stop_entrance()
		spy.heard.clear()
		var pillars := []
		var effect_start := -1
		var played := []
		var opening := []
		var flames := []
		for clip in screen.clips:
			if not clip.has("cues"):
				continue
			for e in clip.cues:
				if e[1]==-2:
					# On the arena's own clock, which the way in comes before.
					flames.append(int(clip.get("survey",0))+e[0])
				elif e[1]==-1:
					if effect_start<0:
						effect_start = e[0]
					pillars.append(e[0]-effect_start)
				elif e[1]>=0:
					if clip.has("survey") and not clip.has("finish"):
						opening.append([clip.survey+e[0],e[1],e[2]])
					else:
						played.append(e[0])
			var old := -1
			while old<clip.length:
				screen.tick = old+7
				screen._model_sound(clip,old)
				old = screen.tick
		check(pillars.size()==32 and spy.heard.count("vanish")==32,"Pillar pulse count "+str(pair))
		check(spy.heard.count("flames")==10 and spy.heard.count("circle")==1,"Flame resets")
		var flame := 135 if pair[0]==1 else (137 if pair[0]==3 else 133)
		check(flames==range(flame,flame+90,9),"Flame timing "+str(pair))
		if pair==[3,9]:
			check(opening==[[301,0,1],[486,1,1]],"003 or 009 summon")
			check(played==[53,322,426,652] and pillars[-1]==84 and spy.heard.has([12769,80]) and spy.heard.has([12769,90]),"003 hit, defeat or tuning")
		elif pair==[558,1]:
			check(opening.size()==12 and opening.slice(0,4)==[[277,0,0],[299,1,4],[307,0,0],[359,1,4]],"Defender idle at pan")
			check(played.size()==33 and played.has(17) and played.has(744) and pillars[-1]==74 and spy.heard.has([5200,120]),"001 idle, recoil or counter")
		else:
			check(played.size()==(9 if pair[0]==558 else 41) and spy.heard.has([12769,80]),"Dedicated voice map")
		screen.free()


func _check_flares() -> void:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for id in [3,1001,9,1,2,558]:
		var sample: Array = FMMonsterArena.Finish.TIMING[id]
		var effect := FMMonsterArena.Finish.Flare.new()
		effect.prepare(sample[0],Vector3(sample[1],0,sample[2]),FMMonsterArena.Finish.steps(sample))
		var stream := PackedInt32Array()
		for group in effect.frames:
			for kind in group:
				for spark in kind:
					for value in spark:
						if value is Vector3i:
							stream.append(value.x)
							stream.append(value.y)
							stream.append(value.z)
						else:
							stream.append(value)
		check(stream.size()==34240,"Defeat particle count "+str(id))
		digest.update(stream.to_byte_array())
	check(digest.finish().hex_encode()=="1dea81c995e1d115c3a4c3bc004ef6e2fc9d502cc9ccf4dac387d2f550ca1648",
		"Defeat positions, velocities, dimensions, atlas frames or tint")
	print("FM_FLARE_OK · 205440 state values, 6 reference effects")


# USA matrices at phase 6 (attacker) or 9 (defender), plus two
# fields. Skip unused nodes whose matrix bank never became active.
func _check_entrances(cache: String) -> void:
	var total := 0
	var record := PackedByteArray()
	record.resize(30)
	for item in [
		[4,-48,133,29,[],"704589b674bd9e31b2b1b322e42d524402e1a999a45396b3b3b5f9f8bb80ff56"],
		[8,-48,67,23,[],"440bfd44edad614abd4cf276e91172ea8ca63010008e3c47fb8627c014ac4409"],
		[11,-48,133,33,[30,31],"a175309ad57744bd47ebc8ba6bace40c8d48dff98bccc7d84bfe90b670faf3e9"],
		[52,-48,97,33,[],"6689aaff3e305c299c911a766492eb80939a5e31d222a0dc514c6dafb6bf0956"],
		[53,-48,156,33,[],"e2b1adb8a409e47ba409d97a6d4495fc0f6ebb9cc7be54255ccaac2995a4b7cc"],
		[59,-48,157,24,[18,20,21],"53377add7c92087c4adb4f45f8713d596abe92c57560ece54c1f1b2efe26135d"],
		[73,-48,182,39,[34,36,37],"77bd1bc0328f9a543ae7663f0a78e9cd92cfc0507182de2c3ea228e2be687869"],
		[76,-48,124,33,[29,30,31],"dbf35c93d334f5ff7b69e868d135c4526bd3daa740db14e484f4ed02c01f2cd8"],
		[77,-48,101,34,[31,32],"42c4f8db9d71fdbddaf2e40f4be6b4ac9780e79ae310811d831f16291b379822"],
		[128,-48,107,32,[29,30],"f8b907d4071c75342520c4283f3089603bad273d9acadb024914f5a36397ad53"],
		[169,-48,197,21,[],"71758cbd39e0ec3c08e4bdd8aab9459209ca6199b31349509dce2c483343320e"],
		[235,-48,101,25,[21,22,23],"be67230bd123d72503221464012b13a9efbfac5baaf299f8a06b36e6fb10cbf8"],
		[397,-48,117,18,[],"587a9ecab70ac22a631d215da41b1d15b6eacbdf29da70fbc9a71145e2f0a16e"],
		[582,-48,107,32,[29,30],"03d4122b19514d4d9e98766c716b99b25d31ba24fbc60730e02850a791f29aa7"],
		[630,-48,97,25,[],"6b6df7f1006c3d67dab734a4fcdd2251066d1d24aaa9035995623a5746a8cf31"],
		[701,-48,133,39,[33,36],"481290445a5f5dc4917080bcaea96892204dd173f725f96ff936d652f9d1f98f"],
		[1004,0,133,29,[],"77a1345bed005de63052e94d6e20533833f5131080e378925f749568c8a84416"],
		[1052,0,97,33,[],"ff08080d537549b6f059f569d8e8039d7b724a41853ff78d00772f3101948d34"],
		[1077,0,101,34,[31,32],"14270e02f911c0476f22f274b369d6df07e0b9a51a5c1bb0ff195716947549f3"],
		[1235,0,101,25,[21,22,23],"452906c709ed67d3322bb39c0b119a0e55ed3b863ef2c8a82967ff3ab812cc2f"],
		[1630,0,97,25,[],"b688d187dbe91b56bcc7991b3f1476c706f86de0dcbad06b19ce36ccbb053aa2"],
		[1582,0,107,32,[29,30],"5d36995653e14e11c5b96ffcaa0ef1d222095e3ed1e27b1bd16a768daff762bf"],
		[154,-48,117,18,[],"0b418b044bba206511dcba0719a68131af0264102b662d781fe11122b86b5d76"],
		[1154,0,117,18,[],"669254a36e39296b2aa19520d2452b7fa9657ef042e25e431873f4331b43ad15"],
		[240,-48,107,22,[],"1f66872ca6d1984009a666a8a52ddfdc8ac040faf8bda38e9dcbca8552552d7e"],
		[1240,0,107,22,[],"e578c2251721b37915fb2ed0e5409136b8fe34f218537805ba74fc82fbc19f56"],
	]:
		var key: int = item[0]
		var slot := int(key>1000)
		var pair := [558,key-1000] if slot else [key,9]
		var arena := FMMonsterArena.new()
		if not arena.prepare(cache,pair) or not arena._director():
			check(false,"Summon setup "+str(key))
			continue
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var rig := arena.rigs[slot]
		var entry: int = arena.focus[slot].info[8+slot]
		for tick in range(item[1],item[2]):
			arena._summoning(slot,tick,entry)
			for i in item[3]:
				if i in item[4]:
					continue
				_hash_joint(rig.bones[i],record,digest)
				total += 1
		check(digest.finish().hex_encode()==item[5],"Summon poses "+str(key))
	check(total==107537,"Missing summon samples")
	print("FM_ENTRANCE_OK · ",total," world transforms")


func _hash_joint(pose: Transform3D, record: PackedByteArray, digest: HashingContext) -> void:
	for row in 3:
		for col in 3:
			record.encode_s16((row*3+col)*2,roundi(pose.basis[col][row]*4096))
		record.encode_s32(18+row*4,roundi(pose.origin[row]))
	digest.update(record)


# Independent USA world matrices over continuous spans of impact,
# interruption, return strike, idle and defeat. Same layout as below.
func _check_pose_clocks(cache: String) -> void:
	var record := PackedByteArray()
	record.resize(30)
	var total := 0
	for item in [
		[72366,1,8,331,606,"52453fe23b51c7997ceaaaf6a15b286ad1fb0605ec2848ee05b9e6e076ec7164"],
		[72366,0,18,369,499,"82328d976c97abfa3c231af3a29b07def1f0b403794ca183eaa62ebebb0a1d55"],
		[72366,0,18,500,606,"33dd1c6dd95b571082ab0039d61b5d05b2c5629a321d4ec079c46658efbc0133"],
		[558009,0,17,326,562,"ee588456c6b1d7394da14ad324681373b066bfa472fac475102267fa1b0a5b3c"],
		[558009,1,4,326,654,"843e3e8c795527c520c33cc24e57b63ba314612aed2a5f6d8a23b71ae13de877"],
		[558494,0,17,322,534,"b1481d9fd422db3609429831f3f0189302376715554a5f5547f49f66160abb5f"],
		[558494,1,22,322,657,"d661d227b28aadbef59d19e5cd97ebcc5b790d7d864eb8b8ffd4a10b1d57c81d"],
		[558119,0,17,393,784,"0e3771f7a73d6452c33104f959d123a2cb14fe70e7aba8413990059936d590f9"],
		[1374,1,21,458,705,"550367cc6214e4b6ec7812c72fec8161c761c1ba2df28d5d5b4ec4449275e845"],
		[17,1,4,0,992,"2b67651f59825b623089a1fa7b596220704f3306cbae9d7ad0d7abdc7fa34acf"],
		[18,1,4,0,996,"ed10e8e5743b618e5f8462940050a54e66e01ebd483346ca924aa1abe73e2a75"],
		[19,1,4,0,1064,"1c210146b39fc4cef90caea784d65a88090289cb9a2f08c68fa4e752e25e7dd4"],
		[20,1,4,0,1045,"fb512ab8391f1bbf6bcc99bfffb5e080be39e56e7b1df2c635a8ac5a8cf9e036"],
		[52,1,4,70,88,"880412cd6dbe7f91ed836e094ea46019ad1a0f821cf07ec0fc7746c9c5e9e80c"],
		[52,1,4,99,117,"880412cd6dbe7f91ed836e094ea46019ad1a0f821cf07ec0fc7746c9c5e9e80c"],
		[1,0,22,0,826,"3d61aa722a7f3dc6b60559fc9eaa09bfedbd2ed812a9ff6c001b0693cfaf3794"],
		[4,0,29,0,598,"62bb59f034a454c85104d38621ee57c3a2bb9e3d95dd2811d111de2010b60b0c"],
		[24,0,20,494,630,"d012243b70bb9a28a3ca56fed9600a369ccac5418b31d2e60ec1db29c4f32d44"],
		[1001,0,17,540,716,"dd5d15cf52396ceca08c444169286189e3ae07621ebc6e2b0acf86fe1592c07f"],
		[9,1,4,351,1078,"4845bfe06484db95100806ac35535e55a6938041ecb3a564b7ff1ea60f36a20b"],
		[18,0,13,609,755,"8c41c008940cd03351713ac18c481c38d917b3da8abcdf94cd1ed218d998ae74"],
		[20,0,23,616,802,"e2189bc3cbf59415aeb9e02fccbf6b3bb9ea0c605d1369c3a250bcde553f5d74"],
		[3,1,4,54,271,"4611a209f02f2b5b20564a57e2a1bde28ec585f65784bc64abede21d12c2515d"],
		[3,1,4,273,518,"11c8407a4f16dc2678ff45d3aed6f767ac1ef0470af160e8d55eb37b23aeb2dc"],
		[1001,0,17,427,539,"3738b89fb4230c92d4c3d1f3a8156906d2444d05f6e78bba4c89d9545ebb308e"],
		[1001,0,17,541,716,"9584f4129b08f493460706c53a4921d54ec9ead75f09401a51f095a3b03a7ed3"],
		[1001,1,22,66,204,"aebcaa2082a159a98378873a4772c1611cf8e065d5bdd8d93b08aeb87d998900"],
		[1001,1,22,262,531,"0e907ca68fd656bcf8c272dc8f8220b1dce2652d89f389cec5263fbc4ebfc2d4"],
		[1001,1,22,531,680,"4cccd6f5b998a674d95f30526b3e74a20cd2f8cd8a26607f4de833903965b1e6"],
		[9,0,4,675,832,"867011d39e823c43942b5a3889d9441a4c9d373e7e368ebda9190d4c149ee307"],
		[52,0,33,1,135,"553e11ce974543ae6baa7ba32ea41132842887f5becc01a22cd2c2a6262630a6"],
		[1004,1,29,757,852,"40310a7afc64fb4c4aa72495f1faaad27a3027d259512fcc422308bc52fbd268"],
		[9,1,4,82,351,"c237b9aa4d3a51ae726094c4e18fe5d0f6223561f4935d67392747593f5d8455"],
		[9,0,4,681,832,"bad4ffb1e77fdf6346110461e8d115728d4a93bcca47591dcc9ad3b012e5dfda"],
		[24,0,19,340,494,"05ef6b77f85d7621f5d441333007605cf95e1cb50fedf744d2232c3c9273266c"],
		[69,1,4,80,293,"2a4252d048c594ae61c3126a17de17bac085262a131f3662bfc3e8abc475c7fe"],
		[17,0,12,451,603,"c802a906bd0a3a543d51560d12d549270c957cb8a4012b256bdaf21312e49219"],
		[52,1,4,117,363,"6410307fe56e1d9999e70b8af61410906d294c76e093d00e0211ae9e55c740c8"],
	]:
		var arena := FMMonsterArena.new()
		var key: int = item[0]
		var pair := [key/1000,key%1000] if key>2000 else ([558,key-1000] if key>1000 else [key,9])
		if not arena.prepare(cache,pair) or not arena.prepare_finish(-1):
			check(false,"Pose setup failed "+str(key))
			continue
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var rig := arena.rigs[item[1]]
		for tick in range(item[3],item[4]):
			arena.finale.sample(rig,item[1],tick)
			for bone in item[2]:
				_hash_joint(rig.bones[bone],record,digest)
				total += 1
		check(digest.finish().hex_encode()==item[5],"World poses "+str(item.slice(0,5)))
	check(total==136452,"Missing joint samples")
	print("FM_POSE_OK · ",total," world transforms")


func _check_guards(cache: String) -> void:
	var digest := HashingContext.new()
	var clock := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	clock.start(HashingContext.HASH_SHA256)
	var count := 0
	for key in FMMonsterArena.Finish.GUARDS:
		var path := FMMonsterArena.Finish.new()
		check(path.prepare(key/1000,key%1000,3),"Defense survey "+str(key))
		digest.update(path.camera.keys)
		digest.update(path.entrance.keys)
		clock.update(path.poses.samples)
		count += path.camera.frames+path.entrance.frames
		check(path.meta[14][1]==FMMonsterRig.GUARD and path.meta[7]<0,"Missing guard")
	check(count==5178 and digest.finish().hex_encode()=="1b8c24096c8fc0253f8ff75dd9f94616faa90c80b07a12ef438fd4a56e36e068","Guard camera keys")
	check(clock.finish().hex_encode()=="6c56acbc6b8b497d90329071608f9ee63939fdba8094cc15b076572af97fcbc8","Guard clocks")
	var arena := FMMonsterArena.new()
	for pair in [[558,1],[27,1],[17,3],[558,9],[24,72]]:
		check(arena.prepare(cache,pair) and arena.prepare_live(3),"Guard pair")
		var path := arena.finale
		check(not path.flare and path.meta[9]<0 and path.meta[3]<0 and path.meta[1]==3,"Guard played a finish")
		var hit := arena.contact(path.meta[14][0]+6).get_data()
		check(arena.contact(path.meta[11]).get_data()!=hit and arena.contact(path.meta[14][0]+6).get_data()==hit,"Guard seek")
	print("FM_GUARDS_OK · ",count," keys")


func _check_repeated(cache: String) -> void:
	# Repeated hits in both roles, held defenses and ties, among them pairs
	# that were recorded and others that were not.
	for example in [[17,1,1],[17,72,0],[17,19,2],[52,52,2],[19,52,1],[17,5,1],[19,6,0],[52,6,1],
			[17,52,2],[225,1,1],[359,72,0],[1,269,1],[52,72,3],[710,1,3],[1,19,1],[72,17,1],[72,72,2]]:
		var arena := FMMonsterArena.new()
		var pair: Array = example.slice(0,2)
		var outcome: int = example[2]
		if not arena.prepare(cache,pair) or not arena.prepare_live(outcome):
			check(false,"Multi-hit setup "+str(pair))
			continue
		var path := arena.finale
		check(path.composed and path.meta[1]==outcome,"Lost result "+str(pair))
		for slot in 2:
			var track: Array = path.meta[13+slot]
			var calls := 0
			for i in range(0,track.size(),3):
				if i>0:
					check(track[i]>=track[i-3],"Out of order "+str(pair))
				if track[i+1] in [FMMonsterRig.HIT,FMMonsterRig.GUARD,FMMonsterRig.DEFEAT]:
					calls += 1
				for step in [track[i],track[i]+1,track[i]+7]:
					path.sample(arena.rigs[slot],slot,step)
			if (slot==1 and pair[0] not in [1,72]) or (slot==0 and pair[1] in [17,19,52,269]):
				check(calls>=3,"Lost repeated hit "+str(pair))
		var hit: int = path.meta[14][0]
		var shot := arena.contact(hit+7).get_data()
		check(arena.contact(0).get_data()!=shot and arena.contact(hit+7).get_data()==shot,"Repeat seek "+str(pair))
	print("FM_REPEATED_OK · repeated hits, defense and counterattacks")


func _check_matchups(cache: String) -> void:
	_check_guards(cache)
	_check_repeated(cache)
	var digest := HashingContext.new()
	var clock := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	clock.start(HashingContext.HASH_SHA256)
	var count := 0
	var outcomes := [0,0,0]
	for key in FMMonsterArena.Finish.PAIRS:
		var path := FMMonsterArena.Finish.new()
		if not path.prepare(key/1000,key%1000,-1):
			check(false,"Missing pair data "+str(key))
			continue
		digest.update(path.camera.keys)
		digest.update(path.entrance.keys)
		clock.update(path.poses.samples)
		count += path.camera.frames+path.entrance.frames
		outcomes[path.meta[1]] += 1
		var other := FMMonsterArena.Finish.new()
		check(not other.prepare(key/1000,key%1000,(path.meta[1]+1)%3),"Result mismatch")
	check(count==97697 and outcomes==[14,53,10] and digest.finish().hex_encode()=="1d7a47b5b43be6160024bdc33d135cf27acd5295d657d0b28817d0ef727f7f0c","Two-variable camera keys")
	check(clock.finish().hex_encode()=="bbe82cfb2e5f89649921dd133b15ba79c48d1f0edb6b5c390aa5b3828209ae17","Two-variable clocks")
	for sample in [[1,2,0],[1,1,2],[2,1,1],[3,2,0],[3,3,2],[10,1,1]]:
		var arena := FMMonsterArena.new()
		check(arena.prepare(cache,sample.slice(0,2)) and arena.prepare_live(sample[2]),"Matchup setup")
		var path := arena.finale
		check(path.composed and path.meta[1]==sample[2],"Outcome changed")
		check((path.meta[3]>0)==(sample[2]!=0),"Counter lost")
		var shot := arena.contact(path.meta[7]+26).get_data()
		check(arena.contact(0).get_data()!=shot and arena.contact(path.meta[7]+26).get_data()==shot,"Unstable seek")
	print("FM_PAIRS_OK · ",count," keys, outcomes ",outcomes)


func _check_finishes(cache: String) -> void:
	_check_matchups(cache)
	_check_pose_clocks(cache)
	_check_flares()
	var pose_hash := HashingContext.new()
	pose_hash.start(HashingContext.HASH_SHA256)
	var counters := 0
	var pose_words := 0
	var timing := HashingContext.new()
	timing.start(HashingContext.HASH_SHA256)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var count := 0
	var outcomes := [0,0,0]
	var path := FMMonsterArena.Finish.new()
	for id in FMMonsterRig._indices:
		for key in [id,1000+id]:
			var info := FMMonsterArena.Finish.lookup(key)
			var motion: Array = FMMonsterArena.Finish.TIMING.get(key,[])
			if motion.is_empty():
				check(false,"No defeat state "+str(key))
				continue
			var raw := PackedByteArray()
			raw.resize(8)
			raw.encode_u32(0,motion[0])
			raw.encode_s16(4,motion[1])
			raw.encode_s16(6,motion[2])
			timing.update(raw)
			timing.update(FMMonsterArena.Finish.steps(motion))
			if info.is_empty() or not path.camera.decode(info[-1],info[0]):
				check(false,"Missing battle ending "+str(key))
				continue
			check(info[5]<info[6] and info[6]<info[7] and info[7]<info[8] and info[8]<info[11] and info[11]<info[0],"Invalid ending markers "+str(key))
			if not path.poses.decode(key,[info[13],info[14]],info[0],info[7]):
				check(false,"Missing pose clock "+str(key))
				continue
			if key>1000:
				var reply := info
				var ages := path.poses
				if info[3]<0:
					var pair: Array = FMMonsterArena.Finish.PAIRS.get(72000+id,[])
					check(not pair.is_empty(),"Missing reply "+str(key))
					if pair.is_empty():
						continue
					reply = pair[0]
					ages = preload("res://controls/pose_clock.gd").new()
					check(ages.decode(key,[reply[13],reply[14]],reply[0],reply[7],pair[1]),"Alternate reply")
				check(reply[3]>0 and reply[14][7]==FMMonsterRig.ATTACK and reply[14][9]>reply[14][6] and ages.starts[1].has(6),"Invalid reply "+str(key))
				check(reply[13][6]>=reply[3] and reply[13][-2]==FMMonsterRig.DEFEAT,"Missing retaliation "+str(key))
				counters += 1
			pose_hash.update(path.poses.samples)
			pose_words += path.poses.samples.size()/2
			for track in [info[13],info[14]]:
				check(track.size()%3==0 and track.size()>0,"Empty command track "+str(key))
				for k in range(0,track.size(),3):
					check(track[k]>=0 and track[k]<info[0] and (not k or track[k]>=track[k-3]),"Bad clip time "+str(key))
			count += info[0]
			outcomes[info[1]] += 1
			digest.update(path.camera.keys)
	check(counters==621,"Missing counterattacks")
	check(pose_words==1655216 and pose_hash.finish().hex_encode()=="2b32901778317abc58d4fbb283ec0e7275178a04104faa3ab51c555e8489542a","USA actor timing deltas")
	check(timing.finish().hex_encode()=="af0e1586e9402f67399edc81cb6fcc2e08a4333107db2a010c74edaa29e5e16b","USA effect seeds, anchors and timing")
	check(count==999111 and digest.finish().hex_encode()=="f992f12b2c88e3ccd74d500a3fed2a39596e888855f967acba21da3f61c690a9" and outcomes==[587,625,30],"USA reference camera/lighting samples")
	var arena := FMMonsterArena.new()
	check(arena.prepare(cache,[3,9]) and not arena.prepare_finish(1) and arena.finale==null,"Reference overrode live result")
	check(arena.prepare_finish(0),"Valid result ignored")
	var first := arena.contact(65).get_data()
	var shine := arena.contact(462).get_data()
	check(arena.contact(520).get_data()!=shine and arena.contact(462).get_data()==shine,"Defeat effect seek")
	check(arena.contact(634).get_data()!=first and arena.contact(65).get_data()==first,"Battle seek changed a pose")
	check(arena.prepare(cache,[3,1]) and not arena.prepare_finish(0) and arena.finale==null,"Reused an unrelated recording")
	print("FM_FINISH_OK · ",count," keys, outcomes ",outcomes)


# VRAM band hashes are independent; complete frame hashes additionally
# guard native output, including the still-unmatched pixels.
# Eight of those were renewed in 0.12.61 with the tie rule of the triangles,
# after comparing old and new with recordings (VERIFY_V01261).
func _check_arena_light(cache: String) -> void:
	var digest := HashingContext.new()
	var a := Burning.new()
	for item in [
		# 072/366: the ambient light is finer than a displayed level; the
		# spell backdrop lies under the shadows.
		[[72,366],[
			[336,0,90,"180798268f0335eb546440708f9882cf8b9ebaafd08451336952e62c13c4af36","b243329422a3713bc7948c53bcb92a2e15f233ea6736b37553f25c9364db5982"],
			[352,0,105,"6b2d3eddc9833a884873e029d8353007590323a55117b23e57647c8375d76851","ac7a1e15261845247779d262a98d624a507423e2de43d59f542c54191916a142"],
			[416,113,127,"f76605e9013d0be343e94b54795c16d2acec316714b72498e6ba91cee07e5ec0","20e83aa50526243c840d3a81d08991ad84e1932358fad77347cd7147855be167"],
			[512,0,240,"fbf3ff21abd88dfd7ab37f273dcbe1bcb014b6f44f77b11847a8ed35c0c047f2","fbf3ff21abd88dfd7ab37f273dcbe1bcb014b6f44f77b11847a8ed35c0c047f2"],
			[560,0,138,"1023b8ae3847cfb35417fffac9a30fbfb5cd059282aaf31c0b684f296dc8bc4f","9afdf272d5efe83139b66b9d528adf4f3ac7257c48444f5db5ce1a88fbc1b4ef"],
		],[]],
		# 072/017: 072 is struck twice more while it is still falling.
		[[72,17],[
			[448,0,134,"b5d3d72d99f6ae8eece2544b5c8735b3c39e05325124d9c6d6e4742110323a10","38473540a3fe850d8f6e2ded9e38fae8d86754e4a00bdaf27886a3c98e0cde91"],
			[464,0,146,"efb6967b13cf32e842e57e7e58195d0ad30079c2b2f75477fa592084324f19a3","032d60cb8eed562417e58cffd28de91728613fde54f1ec8ca46b5e9ac91b4b19"],
			[496,0,143,"f016e63bd1056455c0c5bb54fe56ce28fb54bbea36e13cdda17a8bd75e31ed74","d78d3e3f8a6eb329ad3d27d32421d1b4767b7c0c65ceb8230eda2bba6e234326"],
		],[]],
		# 072/058: single sheets of a shell keep their inner side.
		# Below the compared rows, 366 and 058 now throw their needles at every
		# opponent, as in the original. They were left out before.
		[[72,58],[
			[400,0,109,"57262e5baa858bce6c0b6c7b506388745e285a1633bec612fd60b03226571634","aaf4581cc7016c00b4a42d86aa5929a5d085a214b8cdbff15548178bab936690"],
			[448,0,154,"6e79b229f794d9f464caac419db7fede1cd4f42cf7ef64fe04e9b580a3425c9b","2c6de30a97e79c0411cdf9e4d293016f6670553b751d03ffe0ea9867186f290c"],
		],[]],
		# 119 dissolves its target in mid-spell: fade, absence, no shadow.
		[[558,119],[
			[576,0,104,"b461e342bd46b7911975d615e193f184f1681225be9aa0719bdda6171e8e372a","ce50bfaed2f0d83e9f8b9610c1b162eaf4c311a61f6f06c2d91753a37d090d4a"],
			[592,0,147,"0a83def20d637927050829df82c16d7dfde2bfb3c716bb7a19cc6431cabafd5e","687ebe780e48b0d62b4c88fa3e5d548911cd7d595ee01f85caef6413449ae103"],
			[608,0,139,"370acaa1f346b41e326aa98fe366e4409d3755c028065bf008d96ca4848a194b","16bf569ee3fea3c63c1f5913308bdf19d9ec73dce8edd8b5bc80e10b9646f23a"],
			[624,155,85,"b863f844403d9c5715c1914cc21af7c08cc5e957370360716f74ddb3b42a2bb0","ace3db6000815b750af290aa842e7f49e948cc83eb8f0205cfe193c6ceacd8ee"],
		],[]],
		# 009's refraction reads through the texture cache. 448 is drawn in
		# the second buffer, the others in the first, beside the last picture.
		[[558,9],[
			[433,0,169,"2456ae9fbe5c0a9fc9ac9e4e8d4db545a890c9071a3ac016f1cdcc206e0de13d","6bdba564ca6d023cc786a8a61feae1d2861c0ec073ed481370f99862d1ada7b7",[LATE_FIRE,6]],
			[448,20,148,"cdc762f1006b3b42dceb5ade4f9bba3d26c4409bd57c85b621cc2b909eef9f13","ef0ab9d86fd73c25c6ec7331f4302890c98c3a2aff4bee2ebe67ebcef5adec02",[LATE_FIRE,4]],
			[455,2,168,"6cdc851d83b0af1104fbb93953405b3196bd0e2d80bf0d8c9c4138da3f318a45","330ce95d8bce79cc7698928d6d9dac4f62316b1da3b0bd774a798cd333492900",[LATE_FIRE,4]],
			[489,0,157,"e4cbe96acfd8ee7d6707bed6cdb1fdb8c3f7f75391d15dd74e4708712cbf064a","234d4bf017427cf1bedeeeef151f84da05fc137d5a1cf9a7ac4a86abf435f06e",[LATE_FIRE,4]],
			[517,0,148,"2d13a297a338e18b87ad4b0463d07c1dcc707eb28127aec50d3c4318efda8aaf","60acf4e767a97fe00113b609d144cc6886a1f2887eb58049ea22cc55434cfd56",[LATE_FIRE,4]],
		],[]],
		# No flame reaches these rows at 462. That recording had another fire.
		[[3,9],[
			[64,160,80,"c8d20452d162c908257907e010960809b83449828c0bdda21e2ba9b862e1baf8","9989d9f0f9128816d5130a9b2c9457e91299fde3e380cafd60962c4d69e919fa",[EARLY_FIRE,6]],
			[301,0,100,"72881918347fd307cf63537cc6445dac184b3a94c3d038264459203baab676dc","a264b2a7426c29d2278227392b5f139adb6f236f42e5042d62e6088f0ff1f812",[EARLY_FIRE,6]],
			[462,132,108,"fabd1edd91ccb5d1176ee8dcc5dba1289ef86204798469d7b5e148f9fb38071d","47e10e127137bc9fb49966ed1b559f5581256cac5c4fd8db517c4189f3c5de98",[]],
			[568,96,144,"884f84eb3f49abc2cc27ed3b485933720e044bbb7eb6df95b525286fa8fc65e8","4ca48957a4664e96310c932b2f427cf9c0369f544a6e13d5cecc42dde60dd6d6",[EARLY_FIRE,6]],
			[633,0,160,"c38dad358e3e634f107f026f06797b6068712848cf6ce0b9703522ba3072ca01","e8c51ccdef7bd16a7ff343779340d8ebb20fe60eac4028fe8d93ad3786a54734",[EARLY_FIRE,6]],
			[764,0,144,"0b8a651e517fa47cb336fe6e3dbfedc587ec379a36e482ffa8c184d0b4fd08e4","49cd6bad2a29defd801b460e1b69244639516ccbbf7e4d2d09e2df4fe94d627b",[EARLY_FIRE,6]],
		],[
			[0,0,469,"dd2afe2086d0d374963d451de1bbcf680f763fa1e8ee2e6407d09e1cb2361b8d"],
			[0,469,997,"8b6c2b1994b31a1b39eb536ea682b1dbac2f5f65c9996aaa8a320b07026e194a"],
		]],
		[[558,1],[
			[75,0,107,"8ecba51b09b7531e1da8543a71e72d380a9a7654764618282edf9b2b1631f71d","d938860bdef062ceca366203e8d3b22daa713b77c3aa10163cdcaa0733e97e59"],
			[289,0,134,"9d55433f38ad5be6828961adcbdc6e0d262f3be6da5e7d83cf898e800a2850b5","a0013711c10f0103ce8c96dad52877b625ea64776f72dea10da4d0034f2153f9"],
			[568,172,68,"09bb6bf6173932b982abaccd92056c73ea2587354fb7154f42fbd383d6b0d16e","b7387f9512d8cf7ec5de7771f78e0d9529cff453cc848b1911c2b58f5628dedc"],
			[659,182,58,"f68e15a7153787f44f65246063d0dd33e3b511b7a98234481fba99b008b672dd","8af88d807e9b2e704dfd7836ec4daf1512418cb34c8f666a3f33b5282f687728"],
			[760,0,140,"b4ece52d47586fd14b0de693f29370cabc7e92d0cb84ff5f9f5565f902d885a7","e57afea542809d80daa7a9abb1b3b237e9388de78e50e33011ea063556e28025"],
			[837,0,126,"f758b2b53ac6fa711124ff589f2efbc88cb28c6cb82c4c9a1865fd6c7fc7226f","99628b75403bdd667f682837da82bcf199e66f75cbb392033a92c09cfbfea64b"],
			[957,0,158,"6a0b4c2b414e8f500cacc63ea6fe113ee23c01503e8859c908a8d0d9abcda130","656ba8200b6c598fcc77cf63a7e4c3d734a557766d5007b2fc466117a70e6d5c"],
		],[
			[0,0,428,"5f84650521ea8d14cc5f2aaa979725e088a4966e0bde41eb3eda3dd10086e662"],
			[1,0,290,"9e9a735124ed9d45e9f3687a099141d1dac67c5469c8e383798b7ed0db661427"],
			[1,378,1004,"28b36be84583f7fa0f276bec450cbd59c6bc0f388ab6270dcc1355ca488ac036"],
		]],
	]:
		check(a.prepare(cache,item[0]) and a.prepare_finish(-1),"Arena probe setup")
		for shot in item[1]:
			a.light(shot[5] if shot.size()>5 else [LATE_FIRE,6])
			a.contact(shot[0])
			var raster := a.pixels.duplicate()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(raster.to_byte_array())
			check(digest.finish().hex_encode()==shot[4],"Native battle shot "+str([item[0],shot[0]]))
			var band := raster.slice(320*shot[1],320*(shot[1]+shot[2]))
			for i in band.size():
				band[i] &= 0x7fff
			digest.start(HashingContext.HASH_SHA256)
			digest.update(band.to_byte_array())
			check(digest.finish().hex_encode()==shot[3],"USA battle rows "+str([item[0],shot[0]]))
		for span in item[2]:
			var widths := PackedInt32Array()
			for v in a._shadow_history[span[0]].slice(span[1],span[2]):
				widths.append(v.x)
				widths.append(v.y)
			digest.start(HashingContext.HASH_SHA256)
			digest.update(widths.to_byte_array())
			check(digest.finish().hex_encode()==span[3],"USA shadow extents "+str([item[0],span[0],span[1]]))
	check(a.directions()==Vector3i(90,32,259),"Defender return timing")
	var seek := a.directed(601).get_data()
	check(a.prepare(cache,[558,1]) and a.prepare_finish(-1) and a.directed(601).get_data()==seek,"Cold return seek")
	print("FM_LIGHT_OK · 32 frames, 1336960 reference pixels, 2341 shadow extents")


# The surveys of all packets changed with 0.12.65: spikes, sparks and dots were
# added, and the see-through parts of the monsters left the packets and are
# drawn with the bodies (research/arena_shards.py, research/arena_bodies.py).
# After that only the unshaded lightning of the cards in battle_smoke.gd's BOLTS
# was added; no packet went and no other track changed.
func _check_strikes(cache: String) -> void:
	var digest := HashingContext.new()
	var keys := preload("res://controls/counter_fx.gd")
	digest.start(HashingContext.HASH_SHA256)
	var count := 0
	for id in FMMonsterRig._indices:
		var effect = keys.new()
		if effect.load_striker(id):
			count += 1
			digest.update(effect.data)
			var previous := 0
			for t in effect.ticks:
				var shown: int = effect.display_tick(t)
				check(previous<=shown and shown<=t,"Reversed strike clock "+str(id))
				previous = shown
	check(count==621 and digest.finish().hex_encode()=="e024f6fef196b4b81b1a3c1f340c4dcfbbde8c3ffab4a20979b15acbbb4ada16","Strike timing/packet survey")
	digest.start(HashingContext.HASH_SHA256)
	for id in FMMonsterRig._indices:
		var effect = keys.new()
		if id==9:
			check(not effect.load_ribbons(id),"Unexpected duplicate ribbon timeline")
			continue
		check(effect.load_ribbons(id),"Missing 558 ribbon camera "+str(id))
		digest.update(effect.data)
	check(digest.finish().hex_encode()=="614532473cd37188822156164bdb605f1e27260d88364dd353609be0a58127fd","558 defender-specific effects")
	var arena := Burning.new()
	for shot in [
		[1,320,0,240,"84865553ce0ae1b10e59aa0c1a91a9f97e513d24198547c03a024ff26838128f",[EARLY_FIRE,0]],
		[4,64,0,107,"641b2629a11bfaea17df8791f7e0c3a053491b58c3949cf81d71d543c138afdf",[EARLY_FIRE,4]],
		[16,416,0,240,"3da060e53144bc44c3f346182eaaa4edbe51e2a81a32b99faadd25dfc75a5eeb",[EARLY_FIRE,5]],
		[42,96,0,84,"edde57eea3677e2f249c2905c817bb7d6b1ed42ed32c6da66395877775ac812d",[EARLY_FIRE,6,1]],
		[73,224,0,107,"53c950d791dff857cbf7848d5986c3ab11242eac4778a68315fde02481870704",[EARLY_FIRE,2]],
		[223,176,33,167,"6c9d309c4fdb2fc53742e7201824d7bb0885951560efe19e6e0935cb1b48bb7f",[LATE_FIRE,1]],
		[37,208,0,144,"32ccea56960fb13e77da8149c8a0a6e35f0ba67f2809db39f264fc214fca5ff6",[EARLY_FIRE,0,1]],
	]:
		check(arena.prepare(cache,[shot[0],9]) and arena.prepare_finish(-1),"First strike stage")
		arena.light(shot[5])
		arena.contact(shot[1])
		var band := arena.pixels.slice(320*shot[2],320*shot[3])
		for i in band.size():
			band[i] &= 0x7fff
		digest.start(HashingContext.HASH_SHA256)
		digest.update(band.to_byte_array())
		check(digest.finish().hex_encode()==shot[4],"Impact pixels "+str(shot[0]))
	arena.behind = 0
	check(arena.finale.strike.display_tick(144)==143,"Busy frame skipped")
	check(arena.prepare(cache,[37,62]) and arena.prepare_live(0),"Live strike")
	var image := arena.contact(144).get_data()
	arena.contact(45)
	check(arena.contact(144).get_data()==image,"Strike depends on previous frame")
	arena.finale.strike = keys.new()
	check(arena.contact(144).get_data()!=image,"Missing composed effect")
	check(arena.prepare(cache,[4,62]) and arena.prepare_live(0),"Ambient effect setup")
	check(not arena.finale.strike.enqueue(arena,0),"Defender inherited 009 lights")
	print("FM_STRIKE_OK · ",count," attack tracks, 620 ribbon cameras, 337920 reference pixels, held and composed cuts")


func _check_counter(cache: String) -> void:
	var digest := HashingContext.new()
	var count := 0
	var keys := preload("res://controls/counter_fx.gd")
	digest.start(HashingContext.HASH_SHA256)
	for id in FMMonsterRig._indices:
		var effect = keys.new()
		if effect.load_defender(id):
			count += 1
			digest.update(effect.data)
			check(effect.data.decode_u32(4*effect.ticks)+4*(effect.ticks+1)+effect.ticks==effect.data.size(),"Broken counter track "+str(id))
	check(count==621 and digest.finish().hex_encode()=="f4475ed11a07ecea00ec681f2372ae51ead8fee53093bf07ae52e49eb5ff0571","Counter effect survey")
	var arena := Burning.new()
	for shot in [
		# Complete RGB555 fields covering the lit counter and recoil.
		[374,560,0,240,"ac1423945e40cd0e02a20251b37e1f02d7c305d98c5b766d910644d9dbd22914"],
		[374,624,0,240,"f2620ea7ff6be800290248634df572999d89e61761da085e340e2e2b40174680"],
		[374,656,0,240,"06469f020ecc112c5db709626a820bcd91e390825029a00341c248d96f3d3785"],
		[374,672,0,240,"04459bc1baa9a157d837b81be50804792bffba4b98d28858dee0401cf674106e"],
		[374,736,0,240,"363189cf18844fe3dfc53ceaac824e55f2f8c026415164c3a4bc4e569df367e5"],
		[494,544,0,240,"69b877919bc351a3ce93151ff31bf30dc1f0e6ba7770b9a89878006735d60fc0"],
		[494,448,141,164,"7c56423ee2caef31e9763b18e62d82111007cceedc43ff061bab5678588ebb3e"],
		[719,608,61,80,"6595676ea280d8fae622a5a17f37594a548309b135eefb3895cb0509ec2950fd"],
		[494,464,92,139,"3170f534584d9f429f2481f4996d364e3e0aee8e437ff42f5a616680fdab0b1d"],
		[119,448,93,142,"da011fcb9cb59118e154e1f53eeda0a9559964acc926ace064765ef19bd13c08"],
		[9,336,0,126,"af928221537edafd69fc605cc33ab23534b20400c8ff9e8f3e859a7e96bf91e4"],
		[366,544,0,103,"5d23b02c7ae42c2bb44961920caa8ecf3631c6a5e3d9e0fbeba1a30853df8ab9",72],
		[17,464,165,240,"3f7f1a8ff10896ee4832ec31f93cf7fe0c0757e3fb3fe39400a1347e2e40a02c",72],
		[58,480,146,170,"165a895e32628950d44b74538fa3f6abe9065861c19e53d6a24d06dde0561494",72],
		# Field 1064 (529) is the first display of camera pose 528.
		[5,320,91,134,"a6fa535f8270ee1a430d6bcdaa51669792a823a1745e717fd030f78bd571af20"],
		[42,560,0,74,"cdbe03ae5c4c867d17b41b88a2a30fe294185f4ec470dd2ba98d9e1595c06061"],
		[73,800,0,109,"1233cc960d97c7905b8ca22e845fc768ad4770de86aca17415f4c04d1ba9a4ea"],
		[264,400,0,166,"ff5687412bcbf56308fe43e5a31197f86c4dacacdc91915a34cc12e9d58cc41d"],
		[37,529,0,132,"df42f5d85744be4fc8f06f99f924764e8ccf6b14f0be65bdc497ef5382aa22c4"],
		[4,512,0,117,"faac2e03b45e4a56b32b87502d07298fb520826f24e1ec34a8c0026c221c1c17"],
		[37,432,0,154,"5a6ec3b964758e69a39b5c0ed245c11b7e85844a58f3b2e8ef3aa1827005dd44"],
	]:
		var attacker: int = shot[5] if shot.size()>5 else 558
		check(arena.prepare(cache,[attacker,shot[0]]) and arena.prepare_finish(-1),"Counter stage")
		arena.light([LATE_FIRE,6])
		arena.contact(shot[1])
		var band := arena.pixels.slice(320*shot[2],320*shot[3])
		for i in band.size():
			band[i] &= 0x7fff
		digest.start(HashingContext.HASH_SHA256)
		digest.update(band.to_byte_array())
		check(digest.finish().hex_encode()==shot[4],"Counter pixels "+str(shot[1]))
	for pair in [[35,37],[35,9],[35,4]]:
		check(arena.prepare(cache,pair) and arena.prepare_live(1),"Counter composition")
		var t: int = arena.finale.meta[3]+({37:203,9:122,4:60}[pair[1]])
		var full := arena.contact(t).get_data()
		arena.contact(0)
		check(arena.contact(t).get_data()==full,"Counter seek "+str(pair))
		arena.finale.counter = keys.new()
		check(arena.contact(t).get_data()!=full,"Missing reversed effect "+str(pair))
		check(arena.prepare_live(3) and arena.finale.counter.ticks==0,"Guard inherited a counter")
	print("FM_COUNTER_OK · ",count," effects, 864320 reference pixels, guard and reverse cuts")


func _check_camera(cache: String) -> void:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var count := 0
	var fx_hash := HashingContext.new()
	fx_hash.start(HashingContext.HASH_SHA256)
	var spells := 0
	var returns := HashingContext.new()
	returns.start(HashingContext.HASH_SHA256)
	var front := FMMonsterArena.Motion.new()
	check(front.load_card(558),"Missing return lead")
	var openings := 0
	for id in FMMonsterRig._indices:
		var fx := FMMonsterArena.StrikeFX.new()
		if fx.prepare(id):
			spells += 1
			fx_hash.update(fx.data)
			check(fx.data.decode_u32(4*fx.ticks)+4*(fx.ticks+1)==fx.data.size(),"Broken particle table")
		var motion := FMMonsterArena.Motion.new()
		if not motion.load_card(id):
			check(false,"Missing camera path %d"%id)
			continue
		var info := motion.info
		var times: Vector3i = FMDuelScreen.TIMING.FIRST[id]
		check(info[3]+info[4]==times.x and info[0]==48+times.x+140+times.y,"Summon timing %d"%id)
		check(info[2]==absi(times.z)+1 and info[1]==info[6]+info[7],"Missing contact or reverse pan %d"%id)
		count += motion.frames
		digest.update(motion.keys)
		if id==9:
			returns.update(front.keys.slice(0,front.info[0]*32))
			openings += front.info[0]
		else:
			var back: Array = FMMonsterArena.RETURN_PATHS[id]
			var turn := FMMonsterArena.Motion.new()
			check(turn.decode(back[1],back[0]),"Missing return "+str(id))
			returns.update(front.keys.slice(0,138*32))
			returns.update(motion.keys.slice(info[0]*32,(info[0]+info[1])*32))
			returns.update(turn.keys)
			openings += 138+info[1]+turn.frames
	check(openings==219494 and returns.finish().hex_encode()=="4ea9a0599f48373415859c1e75203a8505b904ef2b0f174fa4c189963f245c98","USA defender openings")
	check(count==394628 and digest.finish().hex_encode()=="5340b6006d37a40aecb77669ac967774a1b695cc3abc6915d0f77581d746ea66","USA camera samples")
	check(spells==462 and fx_hash.finish().hex_encode()=="be8efa855bcc07367cf33be39f271d6b19017a7de6a1755cc09beceaf7e23c0e","USA first strike effects")
	var a := FMMonsterArena.new()
	for pair in [[35,82,63],[37,62,108]]:
		check(a.prepare(cache,pair.slice(0,2)) and a.directions().x>0,"Projectile setup")
		var full := a.contact(pair[2]).get_data()
		a.particles = FMMonsterArena.StrikeFX.new()
		check(full!=a.contact(pair[2]).get_data(),"Missing projectile")
	check(a.prepare(cache,[3,1]) and a.directions()==Vector3i(150,26,248),"Unseen pairing")
	var baseline := a.directed(318).get_data()
	check(a.stage_mesh.faces.size()==352 and a.stage_mesh.horizon.size()==64,"Missing stage mesh")
	check(a.directed(453).get_data()!=baseline and a.contact(14).get_data()!=baseline,"Stationary camera")
	check(a.directed(318).get_data()==baseline,"Camera state leaked across seeks")
	check(a.prepare(cache,[2,9]) and a.directions()==Vector3i(90,20,253),"Attacker timing")
	var screen := FMDuelScreen.new()
	screen.arena = a
	var chain: Array[Dictionary] = [screen._model_clip(0,1),screen._model_clip(1,1),screen._strike(0)]
	screen._survey(chain)
	check(chain[1].lead==20 and chain[2].survey==636,"Wrong attack start")
	screen.free()
	var queue := preload("res://controls/arena_queue.gd").new()
	queue.begin(a,cache,false,true)
	queue.present(632)
	queue.finish()
	check(queue.threads.is_empty() and queue.frames.is_empty(),"Camera workers retained after skip")
	print("FM_CAMERA_OK · %d samples, 621 attackers and 621 defenders"%count)


# Digests of the console's world transforms, not reference images or
# hashes generated by the native renderer. 9 signed 16-bit Q12 values
# in row order followed by the 3 signed 32-bit translation components.
func _check_world_transforms(cache: String, dragon := true) -> void:
	var arena := FMMonsterArena.new()
	if not arena.prepare(cache,[1 if dragon else 558,9]) or not arena.measured_pair:
		check(false,"Missing measured pair")
		return
	var expected := [
		"13be56991e409b85a14c6962e4c31b8d5f45612653cc5091fdcd6659a2df4dbb",
		"4349faff8fb6c3a0ffbef8f62917c7da5911ae790c0d8c6952ade474738062e2"
	] if dragon else [
		"ced6cb0e9e214b1f983ff150dd8c35943b184603c5874cc29ead9c2d25331df8",
		"75cdba5eced106f76ccd237f1278d664c7c5676197c9de5b69ce689ed5e61bf8"
	]
	if not dragon:
		expected.append("10fc6e6e57fc1317f5cb7b0f571fb0a0d0733666fa33e96b74b9dde1a5ebe572")
	for part in expected.size():
		var slot := mini(part,1)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var record := PackedByteArray()
		record.resize(30)
		var ticks := range(224 if not slot else 453,1552 if not slot else 1254) if dragon else range(220,1370)
		if part==2:
			ticks = range(1370,1742)
		for tick in ticks:
			if dragon:
				arena._sample_dragon(slot,tick)
			else:
				arena._sample_pot(slot,tick)
			for j in (4 if slot else (22 if dragon else 17)):
				_hash_joint(arena.rigs[slot].bones[j],record,digest)
		check(digest.finish().hex_encode()==expected[part],"Unexpected battle transforms, part %d"%part)
	if not dragon:
		# Native RGBA8 regression hashes. Seek across both lens banks,
		# the light ring, target aura and defeat to catch leaked state.
		var expected_frames := {
			229:"12d0bae22404662886824bf915ee9d498ea33c7a5c901ba7985cbc7befd439d6",
			# Renewed in 0.12.61 with the tie rule of the triangles: it changed
			# 511 pixels in 541 recorded frames, and 508 became the console's.
			669:"7c5f3c1ef5000f25efda83a5c356053d9e926f574ff2f72659bb1aba1aa8551d",
			1090:"3c7afe882c9862e1d6dd0cc734b74e06daad214fbe808bb2db8e832be5bd76c2",
			1137:"2ba1740df53c79a13374633e3653fb1387ac6779e7dda44e68a9fb4f793d5575",
			1349:"a3b8f6dfaaa78a4fe858ee9fb187cffcb189879730804e5f48c330ea0e001734",
			1370:"aed709f80722f83e918fb69e61e808f3a021e41245199bbeec555d6d4036c6d5",
			1521:"79ae247a2325d11b13a62a9f2fd9365d8c2ea9a6e6170f1c02a0157a0151db2f",
			1680:"d6a111d95b4d31e8335afa9b948c92b430156b38a6ee9865a0f29e0a23b6e856",
			1739:"4d856b7a9008759aff68a0d1cde95b895fb952761719549f339d00d6eda9f543",
		}
		for tick in [1090,1349,1739,229,1370,1137,1521,669,1680,1090]:
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(arena.shot(tick).get_data())
			check(digest.finish().hex_encode()==expected_frames[tick],"Changed 558/009 shot %d"%tick)
			check(arena._ordered.is_empty() and not arena.framebuffer_texture,"Lens state leaked")
		return
	var beam := arena.shot(913).get_data()
	check(beam!=arena.shot(1413).get_data(),"Dragon effect / victory frames missing")
	arena.shot(1512)
	arena.shot(1212)
	check(beam==arena.shot(913).get_data(),"Light or shadow state leaked after seeking")
	# Full vertex lists, including hidden faces. Visible vertices were
	# independently checked against unambiguous GT3/GT4 packet UVs.
	for slot in 2:
		var rig := arena.rigs[slot]
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var frames := [277,300,363,413,713,813,1013,1413] if slot==0 else [513,913,1013,1113]
		for k in frames:
			arena._sample_dragon(slot,k)
			var lights: Array[Basis] = arena._idle_lights[slot] if slot or k>=464 else arena._lighting(rig.bones)
			var levels := PackedByteArray()
			for v in rig.vertices.size():
				levels.append(arena._model_light(lights[rig.owners[v]],rig.normals[v]))
			digest.update(levels)
		var hash := "30c849fb091a91c41ad4b95d5b05cf2666751b4a24bc88a38cbad40bc020ec3d" if slot==0 else "aa8acb5d784cf64c5ec173d257a3661e8bfc5c2f713a88cdfdc4909c49a0153e"
		check(digest.finish().hex_encode()==hash,"Changed vertex lights, slot %d"%slot)


# Reference digest from 75 original RGB555 framebuffers, in display
# order, using a zero-extended little-endian word per pixel.
func _check_credits(cache: String) -> void:
	var ending := preload("res://controls/ending_credits.gd").new()
	if not ending.configure(cache) or ending.rigs.size()!=13:
		check(false,"Missing credits models or text")
		ending.free()
		return
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var frames := [
		4,14,42,50,58,65,100,166,235,254,310,323,419,452,470,
		498,550,584,625,712,790,818,905,938,992,1140,1150,1250,1290,1400,
		1495,1566,1615,1670,1690,1780,1885,1960,2022,2175,2191,2250,2270,2388,2560,
		2681,2750,2820,2910,3019,3176,3220,3300,3320,3486,3643,3700,3820,4011,4058,
		4300,4511,4539,4710,4820,4900,5010,5194,5288,5375,5376,5421,5491,5507,5508,
	]
	var expected := "da6b873bd78f687874dce6cde108c1a7f84283ddbc4e86e3eff8aaf74c762b1a"
	if OS.get_environment("FM_FULL_CREDITS")=="1":
		frames = range(ending.LENGTH)
		expected = "37c21540b101d0cb15ff16832bdf6110d29c267f6d69af3dd9aa777995a0317b"
	for frame in frames:
		ending._present(frame)
		digest.update(ending.raster.pixels.to_byte_array())
	check(digest.finish().hex_encode()==expected,"Credits frames changed (%d)"%frames.size())
	ending.free()


func _check_items(story: FMOpeningStory) -> void:
	root.add_child(story)
	story.size = Vector2(320,240)
	var dispatched := []
	story.advance.connect(func(id: String): dispatched.append(id))
	var down := InputEventAction.new()
	down.action = "ui_down"
	down.pressed = true
	var press := InputEventKey.new()
	press.keycode = KEY_X
	press.pressed = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(120,192)
	for answer in 2:
		story.page = 3
		check(story._option_count()==2,"Destroy menu")
		if answer:
			story._unhandled_input(down)
		check(story.selected==answer,"Destroy selection")
		story._unhandled_input(press)
		check(story.page==4 and not story._menu() and story.selected==0,"Heishin interruption")
	story.page = 12
	for attempt in 2:
		if attempt==0:
			story._gui_input(click)
		else:
			story._unhandled_input(down)
			story._unhandled_input(press)
		check(story.page==13 and not story._menu(),"Refusal response")
		story.shown = 999
		story._accept()
		check(story.page==12 and story._menu() and story.selected==0,"Refusal cursor")
	click.position.y = 178
	story._gui_input(click)
	check(story.page==14 and not story._menu() and dispatched.is_empty(),"Hand over Items")
	story.page = story.pages.size()-1
	story.shown = 999
	story._accept()
	story._accept()
	check(dispatched==["0"],"Duel did not dispatch exactly once")
	root.remove_child(story)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	if not FMMonsterRig.open_archive(cache):
		quit(1)
		return
	# Each part stands alone: -- --part=motion and so on.
	var parts := {
		"motion":func():
			_check_sound_clock(cache)
			_check_summons(cache)
			_check_camera(cache),
		"strikes":_check_strikes.bind(cache),
		"counter":_check_counter.bind(cache),
		"finishes":func():
			_check_entrances(cache)
			_check_finishes(cache),
		"light":_check_arena_light.bind(cache),
		"world":func():
			_check_world_transforms(cache)
			_check_world_transforms(cache,false)
			_check_credits(cache),
		"records":_check_records.bind(cache),
	}
	var part := "all"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			part = argument.get_slice("=",1)
	check(part=="all" or parts.has(part),"no part called "+part)
	for name in parts:
		if part in ["all",name]:
			parts[name].call()
	if not failures:
		print("FM_MONSTER_OK · "+part)
	quit(int(failures>0))


func _check_records(cache: String) -> void:
	var faces := 0
	var direct := 0
	var samples := 0
	var banks := PackedInt32Array()
	var voiced := []
	var timing := FMDuelScreen.TIMING.FIRST
	check(timing.size()==621 and timing[1].z==165 and timing[2].z==63 and timing[37].z==126 and timing[9].z==81,"First contact timing")
	for id in FMMonsterRig._indices:
		var rig := FMMonsterRig.new()
		if not rig.load_card(id):
			check(false,"model %d: %s"%[id,rig.failure])
			continue
		faces += rig.faces.size()
		if rig.sounds.any(func(c):return c[0]==FMMonsterRig.IDLE):
			voiced.append(id)
		for index in 32:
			var info := rig._sample_info(index)
			banks.append(info.x)
			banks.append(info.y)
			banks.append(info.z)
			samples += int(info.z!=0)
		if id==1:
			var high := rig.sample_audio(8)
			var low := rig.sample_audio(9)
			var both := mini(high.data.size(),low.data.size()) if high and low else 0
			check(both>0 and high.data.slice(0,both)==low.data.slice(0,both) and high.mix_rate==12371 and low.mix_rate==5200,"Shared recording lost its second tuning")
		if id==3:
			var late := rig.sample_audio(30)
			check(rig.sample_audio(3)==null and late!=null and late.mix_rate==9033,"Sparse sample directory")
		if id==9:
			var bright := rig.sample_audio(29)
			check(bright!=null and bright.mix_rate==17044,"Fractional pitch rounding")
		check(rig.lengths[FMMonsterRig.GUARD]>0,"Missing defense motion "+str(id))
		var observed: Vector3i = timing.get(id,Vector3i.ZERO)
		check(observed.z!=0 and observed.y>0 and observed.x>=rig.lengths[FMMonsterRig.SUMMON]+20,"Missing attack %d"%id)
		direct += int(observed.z<0)
		for track in 8:
			rig.sample(track,rig.lengths[track]/2.0)
			check(rig.bones.all(func(b:Transform3D):return b.is_finite()),"invalid pose")
	_check_opening_audio(cache,voiced)
	var audio_hash := HashingContext.new()
	audio_hash.start(HashingContext.HASH_SHA256)
	audio_hash.update(banks.to_byte_array())
	check(samples==5316 and audio_hash.finish().hex_encode()=="9672f303151a3a0ca3acde06fb3100645d598665c09b3f5564515b02e83348fd","USA sound ranges and voice pitch")
	print("FM_MONSTER_AUDIO · %d samples audited"%samples)
	check(direct==200,"Unexpected number of immediate defeats")
	check(faces==421287 and FMMonsterRig._indices.size()==621,"archive layout changed")
	var arena := FMMonsterArena.new()
	check(not arena.prepare(cache,[0]),"NO CARD should not resolve")
	check(arena.prepare(cache,[558,9,1]),"missing reference rigs")
	# Native RGBA8 regression frames, not claims of console equality.
	var frames := {
		0:"d100f36f72f6f5ad12fefbcc09b876fc169423a1bd568ae6103a909fcca32aab",
		30:"9b56c85cb9789e2032fb7514e2a026e2f624fd7f6695c31178afec7a69b241dc",
		110:"5e67cafb43e5667817d3cbbbb22446608a30726ff6ed8b5f851f94dda8457318",
		160:"9967f553ef4c5cb85d4d48edc71e78ee805437059fa3015a3890ad6f4e2117f4",
		210:"75057b543dbf7976daa5dab663138d4cbfb6b8629a16b42a0d10899e346eca4e"
	}
	for age in frames:
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(arena.frame(0,1,age-arena.INTRO).get_data())
		check(hash.finish().hex_encode()==frames[age],"changed entrance %d"%age)
	check(arena.cross_arena(0).get_data()!=arena.cross_arena(19).get_data(),"stationary pan")
	var pose := arena.frame(0,1,17,true).get_data()
	check(arena.rigs[0].bones[0].origin.distance_to(Vector3(0,-286,547))<2,"summon root")
	check(arena.rigs[0].sample_audio(0)!=null,"missing monster audio")
	check(arena.frame(1,2,35).get_data()!=pose,"attack frame")
	check(arena.frame(0,1,17,true).get_data()==pose,"arena buffer alias")
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("catalog/cards.json"))).cards
	var screen := FMDuelScreen.new()
	root.add_child(screen)
	screen.cache_dir = cache
	check(screen.arena.prepare(cache,[4,9]),"Direct hit pair")
	var sudden := screen._strike(0,true)
	check(sudden.length==47 and not sudden.has("reaction") and screen._strike(0).reaction.lead==47,"Reaction gating")
	screen.raster.open(cache)
	screen.lookup = func(id):return catalog[int(id.get_slice(":",1))-1]
	screen.state = {"field_stats":{"retail:0001":[3500,3000]}}
	var boosted := screen._battle_definition("retail:0001")
	check(boosted.attack==3500 and boosted.defense==3000 and boosted.printed_attack==3000 and catalog[0].attack==3000,"terrain animation leaked to catalog")
	screen.state = {}
	var attacker := {"slot":0,"card":catalog[557],"guardian":"moon"}
	var defender := {"slot":0,"card":catalog[8],"guardian":"moon"}
	var players := [{"hand":[catalog[0]],"field":[attacker],"life_points":8000},{"hand":[],"field":[defender],"life_points":8000}]
	defender.face_down = true
	var concealed := screen.raster.render({"players":players},0,"target",0).get_data()
	defender.card = catalog[0]
	defender.guardian = "sun"
	check(screen.raster.render({"players":players},0,"target",0).get_data()==concealed,"target leaks hidden card")
	defender.card = catalog[8]
	defender.guardian = "moon"
	defender.face_down = false
	check(screen.raster.render({"players":players},0,"target",0).get_data()!=concealed,"target not revealed")
	screen.sync({"turn":2,"players":players},[{"type":"attack","source":0,"target":0,"id":"attack:0:0"}],0)
	screen.settle()
	screen._preview()
	check(screen.phase=="preview","preview not opened")
	screen._process(1.0)
	check(screen.tick==29,"model clock should advance at half vblank speed")
	screen._direction(1,0)
	screen._accept()
	screen._back()
	check(screen.phase=="hand","preview did not return to hand")
	screen.submit.connect(func(id):
		submitted+=1
		screen.play_events({"events":[{"actor":0,"type":"attack_declared","card_id":"retail:0558"},{"actor":0,"type":"monster_destroyed","card_id":"retail:0558"}]},id,func():completed+=1))
	screen._back()
	screen._accept()
	screen._inspect()
	check(screen.phase=="animation" and screen.clips.size()==3 and screen.clips.all(func(c):return c.kind=="model"),"Square must replace the card cut")
	# The arena is in view for 83 ticks before the clock of the recordings.
	var way: int = -screen.clips[0].survey
	check(way==83 and screen.clips[0].lead==267+way and screen.clips[1].lead==21 and screen.clips[1].pan,"repeated entrance")
	var cues := CueSpy.new()
	screen.add_child(cues)
	screen.sound = cues
	screen.tick = 136+way
	screen._model_sound(screen.clips[0],10+way)
	screen._model_sound(screen.clips[1],10)
	screen.tick = 0
	screen.sound = null
	check(cues.heard==["circle","flames",[12769,110]],"missing or duplicate entrance cues")
	# Strike, reply and end are one clip. It ends on the tick of the recording.
	var turned := screen.arena.finale.meta
	check(turned[1]==1 and turned[14][1]==FMMonsterRig.HIT and turned[14][0]==67,"wrong defender reaction")
	check(turned[14][7]==FMMonsterRig.ATTACK and turned[3]>0,"counterattack")
	check(turned[13][-2]==FMMonsterRig.DEFEAT and turned[14][-5]==FMMonsterRig.VICTORY,"defeat")
	check(screen.clips[2].survey+screen.clips[2].length==1742,"defender victory")
	for i in screen.clips.size():
		screen._process(0.05)
		screen._accept()
	check(submitted==1 and completed==1,"skipping resubmitted action")
	check(screen.entrance_queue==null,"skipping left an active renderer")
	for mutual in [false,true]:
		var events := [{"actor":0,"type":"attack_declared","card_id":"retail:0558"},
				{"actor":1,"type":"monster_destroyed","card_id":"retail:0009"}]
		if mutual:
			events.append({"actor":0,"type":"monster_destroyed","card_id":"retail:0558"})
		screen.square_attack = "attack:0:0"
		screen.play_events({"events":events},screen.square_attack,func():completed+=1)
		check(screen.clips.size()==3 and screen.clips[2].has("finish"),"Missing combined resolution")
		var meta := screen.arena.finale.meta
		check(screen.arena.finale.composed and meta[1]==(2 if mutual else 0),"Used wrong outcome")
		check(meta[14].has(FMMonsterRig.DEFEAT) and meta[7]>meta[5],"No defender defeat")
		if mutual:
			check(meta[3]>0 and meta[13][-2]==FMMonsterRig.DEFEAT and meta[14][-2]==FMMonsterRig.DEFEAT and meta[9]<0,"Tie must include retaliation and both defeats")
		else:
			check(meta[3]<0 and meta[13][-5]==FMMonsterRig.VICTORY,"Missing attacker victory")
		for i in screen.clips.size():
			screen._process((screen.clips[0].length+1.0)/29.0)
	check(submitted==1 and completed==3,"automatic completion altered a result")
	screen.square_attack = "attack:0:0"
	screen.play_events({"events":[{"actor":0,"type":"attack_declared","card_id":"retail:0558"}]},
			screen.square_attack,func():completed+=1)
	var defended := screen.arena.finale.meta
	check(defended[1]==3 and defended[14][1]==FMMonsterRig.GUARD,"Lost guard in event bridge")
	check(screen.clips[2].cues.all(func(c):return c[1]>=0),"Vanishing audio on successful guard")
	for i in screen.clips.size():
		screen._accept()
	check(completed==4 and submitted==1 and screen.entrance_queue==null,"Guard replayed a move")
	var city := FMCityMap.new()
	city.ruined = true
	check(city.build(screen.raster).size()==76800,"ruined city")
	screen.free()
	var prefix := "native:story-v2:match"
	for n in [21,23,25,27,29]:
		var other := 24 if n==21 else 22
		check(FMCampaignPages.shrine_intro(n,[prefix+str(other-1)])=="match"+str(n),"guard-only visit")
		check(FMCampaignPages.shrine_intro(n,[prefix+str(other)])=="warned"+str(n),"missing shrine warning")
		check(FMCampaignPages.shrine_intro(n,[prefix+str(other),prefix+str(n)])=="return"+str(n),"missing retreat")
		check(FMCampaignPages.shrine_intro(n,[prefix+str(n),prefix+str(n+1)])=="empty"+str(n+1),"cleared shrine")
	var page_count := 0
	for key in FMCampaignPages.GROUPS.keys()+["temples","match31"]:
		var story := FMOpeningStory.new()
		var choices := []
		var menus := {"temples":8,"refuge":3,"match31":2,"shatter":2,"plead":2,"valley1":2,"valley2":2,"valley3":3,"valley4":2,"valley5":3,"valley6":3}
		for index in [8,9,10,16,18,19,22]:
			menus["valley"+str(index)] = 3
		for index in [12,13,15,21]:
			menus["valley"+str(index)] = 2
		if key.begins_with("friend") and not key.begins_with("friend-ready"):
			var number := int(key.trim_prefix("friend"))
			menus[key] = 2 if number in [5,10,15,19] or number>=20 else 3
		if key in ["late-jono","later-jono","late-v1","late-v2","again1","again2","again3"]:
			menus[key]=3
		if key.begins_with("gate") or key.begins_with("maze-win") or key in ["vast","offer","reconsider","procession","jono","after-seto","after-jono","quick-game","curfew","simon-tale","wait-teana","rest1","rest2","rest3","late-teana","late-home","late-rest1","late-rest2","late-rest3","late-won2","late-won3","won1","won2","won3","won4"]:
			menus[key]=2
		for i in int(menus.get(key,1)):
			choices.append({"id":str(i),"target_node_id":str(i),"unlocked":i<5})
		var valley: int = int(key.trim_prefix("valley")) if key.begins_with("valley") else 0
		check(story.configure(cache,{"node":{"id":"native:story-v2:"+("temples" if valley else key)},"valley":valley,"profile_name":"TEST","available_choices":choices}),key)
		check(story.scene_id==key,"wrong saved page: "+key)
		if (key.begins_with("round") and key!="round9") or key=="tournament":
			check(story.shop_page>0 and story.shop_rows.split("\n").size()==4,"Missing tournament shop "+key)
			story.page = story.shop_page
			story.selected = 3
			story._accept()
			check(story.page==story.shop_page+1 and story.selected==0,"Cannot leave shop "+key)
			story.page = 0
		page_count+=story.pages.size()
		if key=="refuge":
			story.page = story.pages.size()-1
			story.selected = 1
			story._accept()
			story.shown = 999
			story._accept()
			check(story.city!=null and story.refuge_resume,"Declining search trapped player")
			story.selected = 1
			story._accept()
			story.page = story.pages.size()-1
			story._accept()
			check(story.local_action=="search","Cannot revisit Simon's room")
			story.page = story.pages.size()-1
			story._accept()
			check(story.pages[0]=="!" and not story.illustrations.has(0),"Missing room discovery")
			check(story.illustrations.get(1,-1)==23 and story.pages[1].begins_with("TEST"),"Missing papyrus")
			page_count+=story.pages.size()
			story.page = story.pages.size()-1
			story.shown = 999
			story._accept()
			check(story.choices.size()==3 and story.local_action.is_empty() and story.pages.back().split("\n").size()==3,"Refuge menu")
			page_count+=story.pages.size()
		if key=="temples":
			story._show_world(8)
			story._accept()
			check(story.local_action=="world" and not story.locked,"Locked shrine")
			story.page = story.pages.size()-1
			story.shown = 999
			story._accept()
			check(story.temple_menu and story.selected==8,"Return from Vast Shrine")
			for index in 5:
				var stop := FMOpeningStory.WORLD_CHOICES.find(index)
				var number := 22+2*index
				story.parent_choices[index].kind = "story"
				story._show_world(stop)
				story._accept()
				check(story.local_action=="world" and not story.locked and story.pages.size()==1,"Empty shrine")
				check(story.settings[0]==Vector2i(number,-1) and story.music_id()==17,"Vacant shrine room")
				story.shown = 999
				story._accept()
				check(story.temple_menu and story.selected==stop and story.city.world==stop,"Cleared shrine return")
				story.parent_choices[index].erase("kind")
			story._show_world(0)
			story._accept()
			check(story.travel and story.travel.target==-1,"Missing city zoom")
			story._cancel_travel()
			story._arrive(-1)
			check(story.selected==3 and not story.temple_menu,"Metropolis entry cursor")
			story.selected = 4
			story._accept()
			check(story.local_action=="hide","Hiding shop missing")
			story.page = story.pages.size()-1
			story._accept()
			check(story.shop_page==0 and story.shop_rows.split("\n").size()==4,"Hiding shop menu")
			story.selected = 3
			story._accept()
			check(story.city!=null and story.selected==4,"Shop did not exit to city")
			story._show_world(0)
		if key in ["won22","won24","won26","won28","won30"]:
			story.page = story.pages.size()-1
			check(story.illustrations.get(story.page,-1)=={"won22":16,"won24":26,"won26":12,"won28":27,"won30":14}[key],"wrong item image")
			check(story.pages.back().begins_with("TEST gets"),"name missing from item scene")
			story._background()
			story._render()
		if key=="match37":
			_check_items(story)
		if key=="round9":
			story.page = 1
			story._background()
			# Rex: first visible glyph at captured field 104; mouth
			# opens on the third field and is widest by field six.
			for frame in [0,6,47]:
				story._dialogue_at(frame)
				var face := HashingContext.new()
				face.start(HashingContext.HASH_SHA256)
				face.update(story.raster.pixels.slice(0,320*150).to_byte_array())
				var expected := "74e320a0639b85978c1f6f8effdaf5d14a321c15755f37c6b07ee11827ff1e3a" if frame==6 else "7e1b8f2ed928587bdb3a6283e533e4eb8c164c9fe2dc944569d30db3bc83256c"
				check(face.finish().hex_encode()==expected,"round 9 speech field "+str(frame))
		if key=="ruins":
			story.page = story.pages.size()-1
			story.shown = 999
			story._accept()
			check(story.city!=null and story.city.ruined,"missing return map")
			story.selected = 3
			story._accept()
			story.page = story.pages.size()-1
			story.shown = 999
			story._accept()
			check(story.selected==3 and story.city!=null,"shop did not return to city")
			story.selected = 1
			story._accept()
			check(story.city==null and not story.return_to_ruins,"palace gate")
			page_count+=story.pages.size()
		for line in story.pages:
			check(line.split("\n").size()<=4 and not line.is_empty(),key+": bad page")
		story.free()
	for met in [false,true]:
		var variant := {"phase":"story","profile_name":"TEST","available_choices":[{"id":"continue"}],
			"completed_nodes":[prefix+"7"] if met else []}
		for id in ["guards","match32"]:
			var story := FMOpeningStory.new()
			variant.node = {"id":"native:story-v2:"+id}
			check(story.configure(cache,variant),"Seto greeting "+id)
			if id=="guards":
				check(story.pages.size()==(8 if met else 7),"palace memory")
			else:
				for offset in [0x1ac9b7,0x1ac9fd]:
					var line := story._decode(story.scene_code,offset,"TEST")
					check((line in story.pages)==((offset==0x1ac9b7)==met),"Seto greeting variant")
			story.free()
	check(page_count>=516,"missing later pages")
	print("FM_MONSTER_RECORDS · 621 records, %d faces, Square, preview, %d story pages and labels"%[faces,page_count])
