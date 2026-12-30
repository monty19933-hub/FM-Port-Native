extends SceneTree

## Battles that are worked out from both cards, held against the ones
## recorded in the original; the shield, ties and the way into the dark;
## and effects seen through another camera.
const Finish := FMMonsterArena.Finish
const Motion := FMMonsterArena.Motion
const Aim := preload("res://controls/effect_aim.gd")
const Events := preload("res://controls/battle_events.gd")
const Lags := preload("res://controls/battle_lags.gd")
# Attacks and counterattacks with places, and percent of their lights.
const PLACED := [600,600,95]
# Dots of one or two pixels in every eleventh picture.
const DOTS := 40000
## Cards with lights that the original draws without shading, and their banks.
const BOLTS := [1,45,71,117,126,164,165,166,169,190,203,211,259,263,371,411,425,426,428,458,459,460,461,470,473,559,577,610,632,705]
const BOLT_BANKS := [6,35,116]
# Battles of the original: attacker, defender, who wins, and for the attack and
# for the counterattack how many steps it has and in how many ticks they were
# shown. None of them was used for the table of battle_loads.gd.
const PACE := [
	[527,203,1,142,146,249,356],[72,367,1,163,163,129,208],[10,357,1,311,311,139,215],[19,364,1,150,222,144,144],[571,360,1,60,68,170,232],
	[9,462,1,281,282,276,325],[558,69,1,198,198,253,299],[219,625,1,150,178,146,146],[558,375,1,198,198,91,115],[48,32,1,233,233,77,100],
	[179,281,1,301,301,122,143],[188,648,1,158,158,91,110],[272,484,0,197,215,0,0],[580,93,1,114,129,72,72],[149,97,1,241,254,293,296],
	[512,443,1,170,183,180,190],[159,39,1,197,207,206,208],[131,707,1,120,120,50,60],[646,45,1,130,140,215,215],[545,476,0,93,101,0,0],
	[255,230,1,80,88,59,66],[571,69,1,60,68,253,253],[27,499,0,110,117,0,0],[156,604,1,48,48,61,68],[201,22,1,93,93,178,184],
	[247,608,1,286,286,84,88],[177,523,1,124,127,57,58],[527,423,1,122,125,26,26],[287,161,0,27,30,0,0],[717,177,0,34,37,0,0],
	[592,606,1,256,256,66,68],[143,149,1,141,142,156,156],[294,444,0,52,53,0,0],[199,366,0,56,57,0,0],[471,438,0,60,60,0,0],
	[551,563,0,239,239,0,0],[485,222,1,150,150,32,32],[274,430,1,170,170,260,260],[132,31,1,229,229,46,46],[220,244,1,246,246,122,122],
]
# Not the opponent of the recordings.
const OTHER := 620
# The ticks below were counted before the loads of the original held an attack
# up in the right places, which moved some by up to this many. _check_pace is
# what holds the time against the original.
const APART := 5
# Lights of the original's own battles: tick, bank, corners on the screen. The
# cards were chosen because the port comes close on them and the old way did
# not; of those, any lights. This guards against mistakes and measures nothing.
const STRIKE_LIGHTS := {
	103: [[58,101,234,66,130,66,234,170,130,170],[232,101,33,24,125,24,33,115,125,115],[238,101,118,110,193,110,118,185,193,185],[58,101,225,43,70,43,225,198,70,198],[166,101,81,79,163,79,81,162,163,162],[250,101,230,70,144,70,230,156,144,156],[190,101,243,86,169,86,243,159,169,159],[154,101,76,78,168,78,76,170,168,170]],
	119: [[124,4,16,130,4,103,68,123,55,97],[84,4,219,65,239,89,215,62,234,85],[47,4,63,73,75,53,39,72,53,53],[65,4,137,90,154,68,112,86,128,64],[53,4,161,79,173,59,123,78,136,57],[90,5,181,82,228,53,220,58],[187,4,47,127,49,104,89,127,90,103],[115,5,222,82,168,76,148,59]],
	153: [[251,35,179,31,225,31,179,77,225,77],[71,116,254,43,286,43,254,107,286,107],[167,116,303,83,307,83,303,93,307,93],[179,35,180,94,236,94,180,150,236,150],[197,35,149,43,201,43,149,95,201,95],[245,35,147,78,195,78,147,126,195,126],[233,35,167,72,207,72,167,112,207,112],[197,35,130,98,178,98,130,145,178,145]],
	157: [[47,97,206,135,212,134,194,121],[35,97,78,120,100,120,90,109],[41,97,183,107,183,114,173,113],[47,97,191,119,198,118,181,107],[35,97,193,62,193,82,168,94],[35,97,83,131,83,111,116,116],[47,97,203,139,202,132,173,127],[47,97,218,115,217,121,195,111]],
	184: [[88,3,184,88,239,137,183,89,257,156],[46,3,292,83,260,44,216,83,196,43],[70,3,154,187,179,70,125,163,143,78],[88,3,105,144,149,59,65,174,130,47],[82,3,198,93,250,164,184,92,224,146],[64,3,80,130,104,74,103,137,131,69],[46,3,291,126,293,47,217,129,216,46],[70,3,162,110,173,163,176,111,188,170]],
	293: [[46,4,210,118,251,173,191,103,232,161],[46,4,205,123,174,79,225,137,192,93],[46,4,195,134,259,75,198,128,256,75],[46,3,169,81,247,82,169,159,247,159],[46,4,209,118,161,167,226,104,175,157],[46,98,166,135,177,134,156,138,158,137],[46,4,197,103,196,177,221,106,218,187],[46,4,225,122,188,63,207,143,175,85]],
	467: [[202,3,91,166,123,161,90,132,123,129],[34,3,209,79,214,79,209,86,214,87],[178,3,116,88,87,91,117,129,89,137],[40,3,205,116,220,122,206,89,221,93],[112,3,134,121,86,117,135,179,88,171],[40,3,217,159,194,145,219,108,195,101],[88,3,227,88,166,88,226,150,166,151],[28,3,175,79,186,79,175,93,186,94]],
	515: [[190,3,50,188,68,175,48,152,66,143],[202,3,155,138,133,148,155,98,132,102],[196,3,253,141,252,157,257,86,256,90],[76,4,315,146,272,108,261,140],[118,3,238,183,185,184,238,131,186,131],[166,3,32,230,31,211,29,190,28,176],[64,4,229,139,211,163,206,160],[154,3,79,202,100,217,78,163,99,173]],
	644: [[140,5,112,119,106,118,107,77,123,77],[104,5,46,199,27,201,27,184,31,187],[128,5,99,40,98,40,102,10,102,10],[116,5,121,123,136,123,135,100,124,100],[91,4,164,123,202,152,211,135],[46,4,132,136,272,134,262,79],[157,5,185,199,218,189,195,232,228,222],[157,3,190,45,219,69,166,73,195,98]],
}
const REPLY_LIGHTS := {
	22: [[536,43,79,156,90,142,82,158,93,144],[536,1,220,101,220,111,211,101,211,111],[433,1,164,173,107,173,164,115,107,115],[536,43,135,74,142,70,138,76,142,68],[505,43,191,122,203,117,193,125,203,120]],
	124: [[298,97,218,112,125,150,134,168],[289,4,105,103,88,104,147,97,131,98],[277,4,145,124,128,116,137,124,117,116],[289,4,142,101,126,98,176,99,158,97],[265,4,144,95,134,93,118,91,107,89]],
	132: [[406,98,189,141,192,147,102,45,102,46],[478,98,124,153,125,154,143,142,144,143],[484,97,190,130,210,80,167,79],[448,98,146,135,147,134,142,142,143,141],[436,98,122,156,122,155,141,142,141,141]],
	162: [[287,98,167,76,261,54,175,57,243,41],[293,98,168,78,258,58,164,66,244,42],[293,98,192,88,251,78,188,79,238,69],[293,98,165,112,301,123,170,107,295,112],[293,98,225,59,263,50,211,49,243,40]],
	434: [[261,4,169,99,161,116,160,97,160,116],[261,4,170,164,179,172,165,168,171,178],[261,3,150,141,140,135,99,223],[254,4,153,103,159,117,147,107,158,118],[261,4,158,158,165,168,154,160,158,171]],
	474: [[279,1,110,132,145,132,110,167,145,167],[279,98,96,156,60,151,98,154,69,149],[273,1,189,95,155,95,189,130,155,130],[267,98,140,120,111,114,145,117,122,111],[273,116,142,121,161,121,142,140,161,140]],
	535: [[326,4,134,143,122,182,123,124,108,165],[326,4,139,145,155,135,106,142,126,133],[326,4,116,158,150,140,124,133,156,115],[326,4,140,138,158,148,106,141,121,153],[326,4,117,132,104,124,141,155,127,144]],
	567: [[324,3,256,63,174,63,256,145,173,145],[330,3,207,75,99,75,206,183,98,183],[336,3,220,109,141,109,220,189,140,188],[330,3,236,19,126,19,236,129,126,129],[324,3,230,71,151,70,230,149,151,148]],
	637: [[354,105,108,44,196,44,108,132,196,132],[366,105,79,26,206,26,79,153,206,153],[516,105,93,83,167,83,93,158,167,158],[558,105,96,80,163,80,96,148,163,148],[552,105,123,94,186,94,123,157,186,157]],
	703: [[315,4,175,118,121,94,175,164,121,113],[303,4,225,142,186,36,193,138,144,38],[303,4,199,154,257,54,191,126,240,20],[303,3,248,79,157,79,248,171,156,170],[303,4,215,111,170,97,213,149,170,123]],
}
var failed := false


func check(good: bool, what: String) -> void:
	if not good:
		failed = true
		push_error(what)


func _init() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	if not FMMonsterRig.open_archive(cache):
		check(false,"No monster archive")
	else:
		_check_aim()
		_check_lags()
		_check_pace(cache)
		_check_recordings()
		_check_shields(cache)
		_check_ties(cache)
		_check_dark(cache)
		_check_routes(cache)
		_check_glass(cache)
		_check_places()
		_check_lights(cache)
		_check_lanes(cache)
	print("FM_BATTLE_",("FAILED" if failed else "OK"))
	quit(int(failed))


func _check_aim() -> void:
	# A corner at the depth of its packet has to land where the arena's own
	# projection puts the same point.
	var from := Transform3D(Basis(Vector3.UP,0.4)*Basis(Vector3.RIGHT,0.1),Vector3(40,60,1500))
	var to := Transform3D(Basis(Vector3.UP,-0.7)*Basis(Vector3.RIGHT,0.2),Vector3(-30,90,1300))
	var aim := Aim.new()
	check(not aim.prepare(from,from,Vector3.ZERO,Vector3.ZERO),"Moved a packet for nothing")
	check(aim.prepare(from,to,Vector3.ZERO,Vector3.ZERO),"No aim")
	var worst := 0.0
	for i in 200:
		var world := Vector3(sin(i*1.7)*300,cos(i*2.3)*300-250,sin(i*0.9)*500)
		var a := from*world
		var b := to*world
		if a.z<400 or b.z<400:
			continue
		var there := PackedInt32Array([roundi(160+a.x*300/a.z),roundi(120+a.y*300/a.z)])
		var seen := aim.corners(there,int(a.z/4))
		var expected := Vector2(160+b.x*300/b.z,120+b.y*300/b.z).clamp(Vector2(-1024,-1024),Vector2(1023,1023))
		worst = maxf(worst,Vector2(seen[0],seen[1]).distance_to(expected))
		check(absi(seen[2]-int(b.z/4))<=4,"Wrong depth")
	check(worst<4,"Aimed "+str(worst)+" pixels off")
	# The middle of a taller defender takes what is beside it along.
	check(aim.prepare(from,from,Vector3.ZERO,Vector3(0,-80,0)),"No lift")
	var foot := from*Vector3(0,-300,-506)
	var lifted := aim.corners(PackedInt32Array([roundi(160+foot.x*300/foot.z),roundi(120+foot.y*300/foot.z)]),int(foot.z/4))
	check(lifted[1]<120+foot.y*300/foot.z-8,"Effect stayed low")
	# An effect with a camera of its own, blades in the arena, breath that ends
	# at the opponent; and a reply of the first kind.
	var rules: GDScript = load("res://controls/aim_rules.gd")
	check(rules.STRIKES.length()==723 and rules.REPLIES.length()==723,"A card without a rule")
	check([rules.of(459,false),rules.of(716,false),rules.of(69,false),rules.of(529,true)]==[rules.SCREEN,rules.ARENA,rules.OPPONENT,rules.SCREEN],"Another rule for an effect")
	check(rules.of(0,false)==rules.ARENA and rules.of(9001,true)==rules.ARENA,"No rule for a new card")
	for rule in rules.STRIKES+rules.REPLIES:
		check(int(rule)<=rules.FACING_OPPONENT,"An unknown rule")
	print("FM_AIM_OK · worst corner %.2f pixels"%worst)


func _check_lags() -> void:
	var counts := []
	for table in [Lags.STRIKES,Lags.COUNTERS]:
		var held := 0
		for id in table:
			check(id in FMMonsterRig._indices and not Lags.held(table,id,0),"Held before the launch")
			var first := Lags.first_ticks(table,id,1000)
			held += first[999]-999
		counts.append(held)
	print("FM_LAGS_OK · held ticks ",counts)


# How long attacks and counterattacks last, against the original's own time.
func _check_pace(cache: String) -> void:
	var arena := FMMonsterArena.new()
	var off := []
	for item in PACE:
		check(arena.prepare(cache,item.slice(0,2)) and arena.prepare_live(item[2]),"Battle to time")
		var path: Object = arena.finale
		for reply in 2:
			var steps: int = item[3+2*reply]
			if steps==0:
				continue
			var from: int = maxi(path.meta[3],0) if reply else 0
			check(not reply or path.meta[3]>0,"No counterattack to time")
			var last: int = path.passes.bsearch(path.passes[from]+steps)
			off.append(absi(last-from-int(item[4+2*reply])))
	off.sort()
	var sum := 0.0
	for ticks in off:
		sum += ticks
	check(sum/off.size()<3 and off[off.size()*9/10]<=8 and off[-1]<=15,"The pace of an attack "+str(off))
	print("FM_PACE_OK · %d attacks and replies end %.2f ticks off on average, %d at most"%[off.size(),sum/off.size(),off[-1]])


func _run(pair: Array, winner: int, entries: Array) -> Finish:
	var rigs := []
	for card in pair:
		var rig := FMMonsterRig.new()
		rig.load_card(card)
		rigs.append(rig)
	var lead := Motion.new()
	lead.load_card(pair[0])
	var other := Motion.new()
	other.load_card(pair[1])
	var ages := Vector2i(maxi(lead.info[8],0),maxi(lead.info[10] if pair[1]==9 else other.info[9],0))
	if not entries.is_empty():
		ages = Vector2i(maxi(entries[3],0),maxi(entries[4],0)-entries[0]-entries[1])
	elif pair[1]==9:
		ages.y -= lead.info[3]+lead.info[4]
	else:
		ages.y -= lead.info[3]+other.info[6]
	var path := Finish.new()
	return path if path.prepare_live(rigs,winner,lead,ages) else null


# How many steps the camera is the recorded one, to the last unit and
# within five of them, until the loser has fallen.
func _compare(path: Finish, known: Finish) -> Vector3i:
	var result := Vector3i.ZERO
	for t in mini(known.meta[Finish.FALL],path.meta[Finish.FALL]):
		var worst := 0
		for i in 12:
			var d := absi(path.camera.keys.decode_s16(32*t+2*i)-known.camera.keys.decode_s16(32*t+2*i))
			worst = maxi(worst,d if i>8 else d/4)
		result += Vector3i(1,int(worst==0),int(worst<=5))
	return result


func _check_recordings() -> void:
	var jobs := []
	var ids := FMMonsterRig._indices.keys()
	ids.sort()
	for i in range(3,ids.size(),25):
		jobs.append([[ids[i],9],[]])
		jobs.append([[558,ids[i]],[]])
	var number := 0
	for key in Finish.PAIRS:
		if number%4==0:
			jobs.append([[key/1000,key%1000],Finish.PAIRS[key]])
		number += 1
	var same := PackedInt32Array([0,0,0,0,0])
	var rows := Vector3i.ZERO
	var battles := 0
	for job in jobs:
		var known := Finish.new()
		if not known.prepare(job[0][0],job[0][1],-1):
			continue
		var path := _run(job[0],known.meta[Finish.WINNER],job[1][2] if job[1] else [])
		if not path:
			check(false,"No battle "+str(job[0]))
			continue
		battles += 1
		var stages := [Finish.IMPACT,Finish.RETURN,Finish.FALL,Finish.VANISH,Finish.COUNT]
		for i in stages.size():
			same[i] += int(absi(path.meta[stages[i]]-known.meta[stages[i]])<=1)
		rows += _compare(path,known)
	check(battles==70 and same[0]>=68 and same[1]>=67 and same[2]>=66 and same[3]>=63,"Stages came at another time")
	check(rows.y>=6300 and rows.z>=10800,"The camera went elsewhere")
	print("FM_RECORDED_OK · ",battles," battles, stages on time ",same,", camera steps ",rows)


func _check_shields(cache: String) -> void:
	var arena := FMMonsterArena.new()
	for item in [[156,32,false],[156,128,true]]:
		check(arena.prepare(cache,item.slice(0,2)) and arena.prepare_live(3),"Held defense")
		var path := arena.finale
		check(path.shield.disc==item[2] and not path.flare and path.meta[Finish.VANISH]<0,"Wrong shield")
		var up := -1
		var down := -1
		for t in path.length():
			var ward := path.ward(t)
			if ward[0]>0 and up<0:
				up = t
			if ward[1]==0 and down<0:
				down = t
		check(up>=path.meta[Finish.IMPACT] and up<=path.meta[Finish.IMPACT]+2,"Shield came late")
		check(down>up and down<=path.meta[Finish.LIGHT],"Shield stayed")
		var t: int = path.meta[Finish.FALL]+1
		var lit := arena.contact(t)
		var kept := path.shield
		path.shield = null
		var bare := arena.contact(t)
		path.shield = kept
		check(arena.contact(t).get_data()==lit.get_data(),"Shield depends on the picture before")
		var changed := 0
		var darker := 0
		for y in 240:
			for x in 320:
				var a := lit.get_pixel(x,y)
				var b := bare.get_pixel(x,y)
				changed += int(a!=b)
				darker += int(a.r<b.r-0.05 or a.g<b.g-0.05 or a.b<b.b-0.05)
		check(changed>6000 and darker==0,"Shield covers %d pixels and takes light from %d"%[changed,darker])
		# The defender leaves first, then the attacker.
		check(path.meta[Finish.LIGHT]<path.meta[Finish.FADE] and path.meta[Finish.FADE]+64<path.meta[Finish.COUNT]+2,"Wrong order")
	print("FM_SHIELD_OK · crystal and disc")


func _check_ties(cache: String) -> void:
	var arena := FMMonsterArena.new()
	for pair in [[3,3],[558,558],[17,52]]:
		check(arena.prepare(cache,pair) and arena.prepare_live(2),"Tie "+str(pair))
		var path := arena.finale
		check(path.flare!=null and path.second!=null and path.meta[Finish.CHEER]<0,"Tie with a victor")
		check(path.flare.anchor.z>0 and path.second.anchor.z<0,"Lights at the wrong side")
		check(path.meta[Finish.FADE]>path.meta[Finish.VANISH]+90 and path.meta[Finish.COUNT]>path.meta[Finish.FADE]+90,"Both dissolved at once")
	print("FM_TIES_OK")


func _light(image: Image) -> float:
	var total := 0.0
	for y in range(0,240,8):
		for x in range(0,320,8):
			total += image.get_pixel(x,y).get_luminance()
	return total/1200


func _check_dark(cache: String) -> void:
	var arena := FMMonsterArena.new()
	for item in [[571,62,0],[35,37,1],[156,32,3]]:
		check(arena.prepare(cache,item.slice(0,2)) and arena.prepare_live(item[2]),"Battle")
		var path := arena.finale
		var last := _light(arena.contact(path.meta[Finish.COUNT]-1))
		var middle := _light(arena.contact(path.meta[Finish.COUNT]+14))
		var end := _light(arena.contact(path.length()-1))
		check(last>0.08 and middle<last*0.8 and end<0.02,"Arena darkens %.3f %.3f %.3f"%[last,middle,end])
		# No jump where the attack begins.
		var row: int = path.entrance.frames-1
		for i in 12:
			var step := absi(path.camera.keys.decode_s16(2*i)-path.entrance.keys.decode_s16(32*row+2*i))
			check(step<(400 if i<9 else 60),"Camera jumps by "+str(step))
	print("FM_DARK_OK")


# Some effects choose the way of the camera by chance. The seed of the battle
# decides, so that the same battle always looks the same.
func _check_routes(cache: String) -> void:
	var events: GDScript = load("res://controls/battle_events.gd")
	check(events.ROUTES.size()==29,"Another number of effects with a choice")
	for id in events.ROUTES:
		var ways: Array = events.ROUTES[id]
		check(ways.size() in [2,3,4] and events.STRIKES.has(id) and events.STRIKES[id][1] in ways,"The recorded way of %d is not among its ways"%id)
	var arena := FMMonsterArena.new()
	for id in [404,439,102]:
		var seen := {}
		var again := PackedByteArray()
		for seed in range(1,13):
			check(arena.prepare(cache,[id,620]) and arena.prepare_live(0,seed),"Battle with a seed")
			var path := arena.finale
			var keys := path.camera.keys.slice(0,32*mini(20,path.meta[Finish.FALL]))
			seen[keys] = seen.get(keys,0)+1
			if seed==1:
				again = keys
		var kinds := {}
		for way in events.ROUTES[id]:
			kinds[str(way)] = true
		check(seen.size()==kinds.size(),"%d ways of %d instead of %d"%[seen.size(),id,kinds.size()])
		check(arena.prepare(cache,[id,620]) and arena.prepare_live(0,1) and arena.finale.camera.keys.slice(0,again.size())==again,"The same seed took another way")
		check(arena.prepare_live(0) and arena.finale.camera.keys.slice(0,64).size()==64,"No battle without a seed")
	print("FM_ROUTES_OK · ",events.ROUTES.size()," effects with a choice")


# A flash over the whole screen stays where it is under any camera. What
# stands in the arena moves.
func _check_glass(cache: String) -> void:
	var arena := FMMonsterArena.new()
	check(arena.prepare(cache,[584,620]),"No battle for the flash")
	var track: Object = load("res://controls/counter_fx.gd").new()
	check(track.load_striker(584),"No effect for the flash")
	var aim := Aim.new()
	var from := Transform3D(Basis.IDENTITY,Vector3(0,0,1500))
	check(aim.prepare(from,Transform3D(Basis(Vector3.UP,0.4),Vector3(60,20,1400)),Vector3.ZERO,Vector3.ZERO),"No other camera")
	var still := 0
	var moved := 0
	for tick in range(0,track.ticks,3):
		arena._ordered.clear()
		track.enqueue(arena,tick,aim)
		for item in arena._ordered:
			var depth: int = track.data.decode_s16(int(item[2])+2)
			if depth in [0,1]:
				still += 1
				check(item.size()==3,"A flash was moved")
			elif item.size()==4:
				moved += 1
	check(still>10 and moved>500,"Too few pieces %d %d"%[still,moved])
	print("FM_GLASS_OK · ",still," pieces stay, ",moved," move")


# What stands in the arena keeps its corners under the recorded camera, turns
# with another one, and what faces the camera keeps its shape. A quarter of
# a glow turns around the middle of the whole.
func _check_placing() -> void:
	var from := Transform3D(Basis(Vector3.UP,0.3)*Basis(Vector3.RIGHT,0.1),Vector3(40,60,1500))
	var to := Transform3D(Basis(Vector3.UP,-0.6)*Basis(Vector3.RIGHT,0.2),Vector3(-30,90,1300))
	var aim := Aim.new()
	aim.prepare(from,from,Vector3.ZERO,Vector3.ZERO)
	var quad := PackedVector3Array([Vector3(-100,-80,900),Vector3(100,-80,980),Vector3(-100,80,900),Vector3(100,80,980)])
	var same: PackedInt32Array = aim.place(quad,235)
	check(same==PackedInt32Array([127,93,191,96,127,147,191,144,235]),"Another place under the same camera "+str(same))
	aim.prepare(from,to,Vector3.ZERO,Vector3.ZERO)
	var worst := 0.0
	var other: PackedInt32Array = aim.place(quad,235)
	for i in 4:
		var there := to*(from.affine_inverse()*quad[i])
		worst = maxf(worst,Vector2(other[2*i],other[2*i+1]).distance_to(Vector2(160+300*there.x/there.z,120+300*there.y/there.z)))
	check(worst<1,"A corner %.1f pixels off"%worst)
	var flat := PackedVector3Array([Vector3(-100,-80,900),Vector3(100,-80,900),Vector3(-100,80,900),Vector3(100,80,900)])
	var facing: PackedInt32Array = aim.place(flat,225,true)
	check(facing[1]==facing[3] and facing[0]==facing[4] and absi((facing[2]-facing[0])*4-(facing[5]-facing[1])*5)<=5,"A glow lost its shape")
	# Four quarters around one middle must still meet there.
	var hub := Vector3(20,-30,900)
	var meet := {}
	for sign in [Vector3(-1,-1,0),Vector3(1,-1,0),Vector3(-1,1,0),Vector3(1,1,0)]:
		var part: PackedInt32Array = aim.place(PackedVector3Array([hub,hub+Vector3(sign.x*150,0,0),hub+Vector3(0,sign.y*150,0),hub+sign*150]),225,true,PackedVector3Array(),hub)
		meet[Vector2i(part[0],part[1])] = true
	check(meet.size()==1,"A glow fell apart")
	# Up to the glass, no larger than the original can.
	aim.prepare(from,from,Vector3.ZERO,Vector3.ZERO)
	check(aim.place(PackedVector3Array([Vector3(-10,-10,60),Vector3(10,-10,60),Vector3(-10,10,60),Vector3(10,10,60)]),15)==PackedInt32Array([140,100,180,100,140,140,180,140,15]),"Enlarged more than twice")
	check(aim.place(PackedVector3Array([Vector3(0,0,2),Vector3(4,0,2),Vector3(0,4,2),Vector3(4,4,2)]),1).is_empty() and aim.place(PackedVector3Array([Vector3(-300,0,140),Vector3(300,0,140),Vector3(-300,9,140),Vector3(300,9,140)]),35).is_empty(),"Drew what the original leaves out")
	# A piece of a bolt of lightning is left out as soon as one end is too close.
	var piece := PackedVector3Array([Vector3(-10,-10,400),Vector3(-10,-10,150),Vector3(10,-10,400),Vector3(10,-10,150)])
	var bolt: PackedInt32Array = aim.place(piece,60,false,PackedVector3Array(),Vector3.INF,Aim.HALF)
	piece[1].z = 149
	piece[3].z = 149
	check(bolt.size()==9 and aim.place(piece,60,false,PackedVector3Array(),Vector3.INF,Aim.HALF).is_empty() and aim.place(piece,60).size()==9,"A bolt too close")
	aim.drifts = PackedVector3Array([Vector3(0,-90,0),Vector3(30,0,0)])
	check(aim.drift(0)==Vector3(0,-90,0) and aim.drift(9)==Vector3(30,0,0),"Another way of the opponent")


# Faces that shared a corner in the recording share it wherever they go, and
# others keep their own.
func _check_joints() -> void:
	var fx: Object = load("res://controls/counter_fx.gd").new()
	for x in [10,50,50]:
		var packet := PackedByteArray([35,1,0,0])
		packet.resize(40)
		for corner in 4:
			packet.encode_s16(7+9*corner,x+40*(corner%2))
			packet.encode_s16(9+9*corner,20+40*(corner/2))
		fx.data.append_array(packet)
	var met := {}
	var first := PackedInt32Array([10,20,51,19,10,60,50,60,30])
	var second := PackedInt32Array([48,21,90,20,53,61,90,60,30])
	var far := PackedInt32Array([80,20,120,20,80,60,120,60,30])
	fx._join(met,0,first)
	fx._join(met,40,second)
	fx._join(met,80,far)
	check(first==PackedInt32Array([10,20,51,19,10,60,50,60,30]) and second==PackedInt32Array([51,19,90,20,50,60,90,60,30]),"A crack between two faces "+str(second))
	check(far==PackedInt32Array([80,20,120,20,80,60,120,60,30]),"Another light pulled along "+str(far))


# The recording knew nothing of what the original draws without shading: the
# bolts of lightning and the discs of 426.
func _check_bolts() -> void:
	var fx: GDScript = load("res://controls/counter_fx.gd")
	var pieces := [0,0]
	for id in BOLTS:
		for reply in 2:
			var track: Object = fx.new()
			check((track.load_defender(id) if reply else track.load_striker(id)) and track.load_places(id),"No lights of %d"%id)
			var lit := 0
			for tick in track.ticks:
				var i: int = 4*(track.ticks+1)+track.data.decode_u32(4*tick)
				var end: int = 4*(track.ticks+1)+track.data.decode_u32(4*tick+4)
				while i<end:
					lit += int(int(track.data[i])&127 in BOLT_BANKS and track.data.decode_u32(i+4)&0xffffff==0x808080)
					i += 18 if track.data[i]==0 else 40
				i = track._beside+track.places.decode_u32(8+4*(track.ticks+1)+4*tick)
				end = track._beside+track.places.decode_u32(12+4*(track.ticks+1)+4*tick)
				while i<end:
					lit += int(int(track.data[i])&127 in BOLT_BANKS and track.data.decode_u32(i+4)&0xffffff==0x808080)
					i += 18 if track.data[i]==0 else 40
			check(lit>15,"No bolts in the %s of %d"%["reply" if reply else "attack",id])
			pieces[reply] += lit
	check(pieces[0]>300000 and pieces[1]>300000,"Fewer bolts: "+str(pieces))
	print("FM_BOLTS_OK · ",pieces[0]," pieces in attacks and ",pieces[1]," in replies of ",BOLTS.size()," cards")


# Every list of places fits its recording to the last byte.
func _check_places() -> void:
	_check_placing()
	_check_joints()
	_check_bolts()
	var fx: GDScript = load("res://controls/counter_fx.gd")
	var counts := []
	var dots := 0
	var lost := 0
	for reply in 2:
		var cards := 0
		var known := 0
		var all := 0
		for id in FMMonsterRig._indices:
			var track: Object = fx.new()
			if not (track.load_defender(id) if reply else track.load_striker(id)) or not track.load_places(id):
				continue
			cards += 1
			var places: PackedByteArray = track.places
			var row: int = 8+4*(track.ticks+1)
			for tick in range(cards%11,track.ticks,11):
				var i: int = 4*(track.ticks+1)+track.data.decode_u32(4*tick)
				var end: int = 4*(track.ticks+1)+track.data.decode_u32(4*tick+4)
				var at := places.decode_u32(8+4*tick)
				var stop := places.decode_u32(12+4*tick)
				if stop>at:
					while i<end:
						var code := places.decode_s16(at)
						var corners: int = track._count(i)
						at += 2
						if code!=fx.REPLACED:
							at += (4 if code&8 else 0)+(2*(corners-1) if code&3==fx.STANDING else 0)+(2*(corners if code&3==fx.STANDING else 1) if code&4 else 0)
						# Lights of the monsters and backdrops stay as they are.
						if not int(track.data[i])&127 in [95,96,117]:
							all += 1
							known += int(code!=fx.UNKNOWN)
							dots += int(track.data[i]==100)
							lost += int(track.data[i]==100 and code==fx.UNKNOWN)
						i += 18 if track.data[i]==0 else 40
				check(at==stop,"Places of %d end elsewhere at %d"%[id,tick])
				i = track._beside+places.decode_u32(row+4*tick)
				end = track._beside+places.decode_u32(row+4*tick+4)
				at = places.decode_u32(row+4*(track.ticks+1)+4*tick)
				stop = places.decode_u32(row+4*(track.ticks+1)+4*tick+4)
				while i<end:
					var code := places.decode_s16(at)
					var corners: int = track._count(i)
					at += 2+6*corners+(4 if code&8 else 0)+(2*(corners if code&3==fx.STANDING else 1) if code&4 else 0)
					i += 18 if track.data[i]==0 else 40
				check(at==stop and i==end,"Lights beside the picture of %d end elsewhere at %d"%[id,tick])
				check(track.step_of(tick)>=0 and track.step_of(tick)<int(places.decode_u32(0)),"A step of %d outside its recording"%id)
		counts.append_array([cards,100*known/maxi(1,all)])
	check(dots>DOTS and 50*lost<dots,"Dots without a place: "+str([lost,dots]))
	check(counts[0]>=PLACED[0] and counts[2]>=PLACED[1] and counts[1]>=PLACED[2] and counts[3]>=PLACED[2],"Fewer places: "+str(counts))
	print("FM_PLACES_OK · ",counts[0]," attacks with ",counts[1]," percent of their lights placed, ",counts[2]," replies with ",counts[3])


# Random numbers with which an effect takes the way of its recording.
func _route_seed(id: int) -> int:
	if not Events.ROUTES.has(id):
		return 0
	var ways: Array = Events.ROUTES[id]
	var seed := 1
	while ways[((((seed*0x41c64e6d+12345)&0xffffffff)>>16&0x7fff)>>8)%ways.size()]!=Events.STRIKES[id][1]:
		seed += 1
	return seed


# How far the closest light of a tick is from a reference.
func _light_off(arena: FMMonsterArena, track: Object, row: Array, t: int, reply: bool) -> float:
	var finale: Object = arena.finale
	var shown: Vector3i = finale.shown(t)
	arena._camera(finale.camera.keys,clampi(t,0,finale.camera.frames-1)*32)
	arena._ordered.clear()
	track.enqueue(arena,shown.y,finale.aim(shown.y,reply,arena.camera_space,t))
	var near := 99.0
	for item in arena._ordered:
		if int(track.data[item[2]])&127!=row[1]:
			continue
		var at: PackedInt32Array = item[3] if item.size()>3 else track._corners(item[2])
		if at.size()/2!=(row.size()-2)/2:
			continue
		var far := 0.0
		for i in at.size()/2:
			far = maxf(far,Vector2(at[2*i]-row[2+2*i],at[2*i+1]-row[3+2*i]).length())
		near = minf(near,far)
	return near


# Lights of the original's own battles against another opponent than the
# recorded one: where its corners were on the screen, and where ours are.
func _check_lights(cache: String) -> void:
	var arena := FMMonsterArena.new()
	var off: Array[float] = []
	var before: Array[float] = []
	var boxes := 0
	for reply in 2:
		var table: Dictionary = REPLY_LIGHTS if reply else STRIKE_LIGHTS
		for id in table:
			var seed := _route_seed(id) if not reply else 0
			if not arena.prepare(cache,[OTHER,id] if reply else [id,OTHER]) or not arena.prepare_live(reply,seed):
				check(false,"No battle of %d"%id)
				continue
			var finale: Object = arena.finale
			var track: Object = finale.counter if reply else finale.strike
			var places: PackedByteArray = track.places
			if track.box!=Vector3.ZERO:
				# It spreads over the opponent, who has another size here.
				var middle: int = table[id][0][0]
				arena._camera(finale.camera.keys,clampi(middle,0,finale.camera.frames-1)*32)
				boxes += int(finale.aim(finale.shown(middle).y,bool(reply),arena.camera_space,middle).room!=Vector3.ZERO)
			for row in table[id]:
				for placed in 2:
					track.places = places if placed else PackedByteArray()
					var near := 99.0
					for t in range(row[0]-APART,row[0]+APART+1):
						near = minf(near,_light_off(arena,track,row,t,bool(reply)))
					(off if placed else before).append(near)
				track.places = places
			arena._ordered.clear()
	off.sort()
	before.sort()
	check(off.size()>=120 and off[off.size()/2]<2 and off[off.size()*9/10]<8,"Lights off by %.1f, a tenth by %.1f"%[off[off.size()/2],off[off.size()*9/10]])
	check(before[before.size()/2]>3*off[off.size()/2],"As good without places: %.1f"%before[before.size()/2])
	check(boxes>=2,"No lights spread over the opponent")
	print("FM_LIGHTS_OK · ",off.size()," lights of the original, half within %.1f pixels, nine tenths within %.1f; without places %.1f"%[off[off.size()/2],off[off.size()*9/10],before[before.size()/2]])


# The game draws a battle in several lanes at once that share its lights.
# Each lane has to get what one alone gets.
func _check_lanes(cache: String) -> void:
	var pictures := 0
	for job in [[[153,OTHER],0],[[OTHER,720],1]]:
		var arena := FMMonsterArena.new()
		if not arena.prepare(cache,job[0]) or not arena.prepare_live(job[1]):
			check(false,"No battle "+str(job[0]))
			continue
		var reply := bool(job[1])
		var from: int = arena.finale.meta[Finish.RETURN] if reply else 0
		var ticks := range(from,mini(from+320,arena.finale.length()))
		var alone := _lane(arena,ticks,reply)
		pictures += ticks.size()
		var lanes: Array[Thread] = []
		for lane in 8:
			var worker := FMMonsterArena.new()
			worker.prepare(cache,job[0])
			worker.finale = arena.finale
			var thread := Thread.new()
			thread.start(_lane.bind(worker,ticks,reply))
			lanes.append(thread)
		var wrong := 0
		for thread in lanes:
			var other: PackedInt64Array = thread.wait_to_finish()
			for i in alone.size():
				wrong += int(other[i]!=alone[i])
		check(wrong==0,"%d pictures of %s differ between lanes"%[wrong,job[0]])
	check(pictures>=500,"Only %d pictures for the lanes"%pictures)
	print("FM_BATTLE_LANES_OK · ",pictures," pictures in 8 lanes at once")


func _lane(arena: FMMonsterArena, ticks: Array, reply: bool) -> PackedInt64Array:
	var result := PackedInt64Array()
	var finale: Finish = arena.finale
	for t in ticks:
		var shown: Vector3i = finale.shown(t)
		arena._camera(finale.camera.keys,clampi(t,0,finale.camera.frames-1)*32)
		arena._ordered.clear()
		(finale.counter if reply else finale.strike).enqueue(arena,shown.y,finale.aim(shown.y,reply,arena.camera_space,t))
		result.append(hash(arena._ordered))
	return result
