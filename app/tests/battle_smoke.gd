extends SceneTree

## Battles that are worked out from both cards, held against the ones
## recorded in the original; the shield, ties and the way into the dark;
## and effects seen through another camera.
const Finish := FMMonsterArena.Finish
const Motion := FMMonsterArena.Motion
const Aim := preload("res://controls/effect_aim.gd")
const Lags := preload("res://controls/battle_lags.gd")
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
		_check_recordings()
		_check_shields(cache)
		_check_ties(cache)
		_check_dark(cache)
		_check_routes(cache)
		_check_glass(cache)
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
	for table in [Lags.STRIKES,Lags.COUNTERS,Lags.USUAL_STRIKES,Lags.USUAL_COUNTERS]:
		var held := 0
		for id in table:
			check(id in FMMonsterRig._indices and not Lags.held(table,id,0),"Held before the launch")
			var first := Lags.first_ticks(table,id,1000)
			held += first[999]-999
		counts.append(held)
	print("FM_LAGS_OK · held ticks ",counts)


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
