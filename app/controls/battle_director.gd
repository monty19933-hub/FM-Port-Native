extends RefCounted

## The USA battle director: which clip each monster plays, when it takes
## a blow and where the camera stands. One pass is two fields. The hits
## of the attack effects come from a table of measured times; everything
## else follows from the two models.
const Maths := preload("res://controls/battle_math.gd")
const Fighter := preload("res://controls/battle_fighter.gd")
const View := preload("res://controls/battle_camera.gd")
const Effects := preload("res://controls/battle_events.gd")
var fighters: Array[Fighter] = [Fighter.new(),Fighter.new()]
var camera := View.new()
var phase := 5
# 0 the attacker wins, 1 the defender, 2 both fall, 3 a held defence.
var winner := 0
var wait := 0
# Zero when the camera waits for the end of an attack effect before it
# turns to the monster that was struck.
var lock := 1
# Passes for which a dissolving loser and a held shield are shown.
const Shield := preload("res://controls/arena_shield.gd")
const FLARE := 95
var _flare := 0
# The shield takes its size from the defender as the attack is launched.
var shield := Shield.new()
# Steps for which it has been up, and those left once it goes out.
var shield_step := -1
var shield_left := Shield.STAYS
var entered := {}


# Some effects draw one of several ways for the camera, or none. Without a
# seed it is the way that the recordings show.
func prepare(rigs: Array, outcome: int, seed := 0) -> void:
	winner = outcome
	camera.fighters = fighters
	if seed:
		camera.noise = seed&0xffffffff
	for slot in 2:
		var model := fighters[slot]
		model.setup(rigs[slot],slot)
		var id: int = rigs[slot].model_id
		var known: Array = Effects.COUNTERS.get(id,Effects.STRIKES.get(id,[])) if slot==1 else Effects.STRIKES.get(id,[])
		if known.is_empty():
			# Without an effect the blow lands halfway through the clip.
			var half := model.length(Fighter.STRIKE)/32
			known = [[half,1,half+1,2],[]]
		model.events = [1,0]+known[0]
		model.moves = known[1]
		if seed and Effects.ROUTES.has(id):
			var ways: Array = Effects.ROUTES[id]
			var way := (camera._random()>>8)%ways.size()
			model.moves = ways[way]
			if Effects.BLOWS.has(Vector2i(id,way)):
				model.events = [1,0]+Effects.BLOWS[Vector2i(id,way)]
		model.hold = Effects.HOLDS.get(id,[])
		model.bind = Effects.BINDS.get(id,[])
		model.dim = Effects.DIMS.get(id,[])
		model.rewinds = Effects.REWINDS.get(id,[])
	shield.disc = rigs[1].model_id in Shield.CASTERS


# Bring both monsters on. The camera stands before the first one as it
# was measured on arrival, and is tied to it long before it can be seen: a
# monster is not measured again until it begins to show. The ages are those
# of the two idle motions, in ticks, when the first one starts its entrance.
const LEAD := 48


func open(ages: Vector2i) -> void:
	for slot in 2:
		var model := fighters[slot]
		model.loaded = true
		model.measure()
	camera.place(0,0)
	camera.measure()
	camera.queue(true,Vector4i(0,0,0,View.TRAIL),Vector4i(0,0,0,View.TRAIL),View.FOREVER)
	for slot in 2:
		var model := fighters[slot]
		var period := model.length()/16
		model.time = (posmod(ages[slot]-LEAD-1,period)+1)*16
		model.level = 0
	camera.step()
	for i in LEAD:
		_pass()
		fighters[0].level = mini(4*i+4,128)


func _enter(which: int) -> void:
	phase = which
	entered[which] = tick
var tick := -1


# Commands to the camera take their pace from the way it has to go.
func _pace(slot: int, least: int) -> int:
	var d := camera.target-fighters[slot].center
	return maxi(least,Maths.root(d.x*d.x+d.y*d.y+d.z*d.z)*30/1000)


func _launch(slot: int) -> void:
	var striker := fighters[slot]
	striker.start(Fighter.STRIKE)
	striker.state = 8
	striker.clock = -1
	camera.swing(1-slot,striker.speed if striker.speed else maxi(60,striker.length(Fighter.STRIKE)/8/3))
	lock = 0 if striker.preset&192==128 else 1
	if winner==3:
		shield.prepare(shield.disc,fighters[1].bulk())


# The yaw at which a striker is seen from the front.
func _facing(slot: int) -> bool:
	return absi(camera.yaw-_front(slot))<=(View.ELAPSED+2)*8


func _front(slot: int) -> int:
	return (View.PLACES[fighters[slot].preset&31][1]+(5120 if slot>0 else 7168))%4096


func _quiet() -> bool:
	for model in fighters:
		if model.state!=2 or model.next:
			return false
	return camera.done() and camera.idle()


func _reaction(slot: int) -> bool:
	var target := fighters[1-slot]
	if fighters[slot].state==2 and fighters[slot].next==0 and target.next==0:
		return true
	return target.next in [Fighter.HIT,Fighter.DEFEAT,Fighter.GUARD] and (fighters[slot].state==2 or lock!=0)


func _protect() -> void:
	if fighters[1].next==Fighter.GUARD and shield_step<0:
		shield_step = 0
	if shield_step>=0:
		shield_step += 1


func _dissolving(slot: int) -> bool:
	_flare += 1
	fighters[slot].level = 130-2*_flare if _flare<64 else 0
	return _flare<FLARE


func _direct() -> void:
	var left := fighters[0]
	var right := fighters[1]
	match phase:
		5:
			left.start(Fighter.SUMMON)
			right.level = 128
			wait = 0
			_enter(6)
		6:
			if left.next==0:
				wait += View.ELAPSED
				if wait>=60 and right.loaded:
					camera.chain = 0
					camera.glide(1,0,-10)
					camera.follow(1,1)
					_enter(7)
		7:
			if camera.at>=0 and not camera.moves.is_empty() and camera.moves[camera.at].ends[0].w==View.TRAIL:
				camera.place(1,0)
				_enter(8)
		8:
			if right.level<128:
				right.level += 2
			else:
				right.start(Fighter.SUMMON)
				wait = 0
				_enter(9)
		9:
			if right.next==0:
				wait += View.ELAPSED
				if wait>=60:
					var place: int = {1:0,2:1,3:2}.get(left.preset&31,3)
					camera.glide(0,place,-10 if place<2 else -20)
					_enter(10)
		10:
			if camera.idle():
				camera.swing(0,-30)
				_enter(11)
		11:
			if camera.done() and _facing(0):
				_launch(0)
				_enter(12)
		12,16:
			var slot := 0 if phase==12 else 1
			_protect()
			if _reaction(slot):
				var speed := _pace(1-slot,10)
				camera.cancel()
				camera.swing(1-slot,speed)
				_enter(phase+1)
		13:
			_protect()
			if right.next==Fighter.DEFEAT:
				_enter(20)
			elif _quiet():
				if winner==3:
					camera.limit = 240
					shield_left = Shield.DISC if shield.disc else Shield.CRYSTAL
				_enter(30 if winner==3 else 14)
		14:
			if camera.idle():
				camera.swing(1,-30)
				_enter(15)
		15:
			if camera.done() and _facing(1):
				_launch(1)
				_enter(16)
		17:
			if left.next==Fighter.DEFEAT:
				_enter(20)
		20:
			var loser := 0 if left.next==Fighter.DEFEAT else 1
			var other := fighters[1-loser]
			if other.state==2 and other.next==0 and fighters[loser].stopped:
				if winner==2:
					if right.fade==255:
						right.fade = 128
					right.start(Fighter.DEFEAT)
				camera.cancel()
				if camera.done():
					camera.swing(loser,-_pace(loser,10))
				_enter(21)
		21:
			var loser := 0 if left.next==Fighter.DEFEAT else 1
			if fighters[loser].fade==0 and camera.done():
				_flare = 0
				_enter(22)
		22:
			var loser := 0 if left.next==Fighter.DEFEAT else 1
			if _dissolving(loser):
				return
			var side := (camera.yaw+(3072 if loser else 1024))%4096-513
			if side>=0 and side<3071:
				camera.swing(1-loser,-_pace(1-loser,30))
				_enter(23)
		23:
			var stays := 1 if left.next==Fighter.DEFEAT else 0
			if camera.idle() and camera.distance<=camera.reach(stays,700)+10 and camera.done():
				if winner==2:
					_flare = 0
					wait = 0
					_enter(25)
				else:
					camera.follow(-1,stays)
					camera.ties[1] = -1
					camera.ties[2] = stays
					fighters[stays].start(Fighter.CHEER)
					_enter(24)
		24:
			var stays := 1 if left.next==Fighter.DEFEAT else 0
			if fighters[stays].next!=Fighter.CHEER:
				camera.cancel()
				camera.swing(stays,-30)
				wait = 60
				_enter(25)
		25:
			var stays := 1 if left.next==Fighter.DEFEAT else 0
			if fighters[stays].fade==0 and camera.done():
				wait += View.ELAPSED
				if wait>=60:
					_enter(26)
		26:
			var stays := 1 if left.next==Fighter.DEFEAT else 0
			if winner==2 and _dissolving(stays):
				pass
			elif fighters[stays].level>0:
				fighters[stays].level -= 2
			else:
				_enter(27)
		27:
			if camera.done():
				_enter(40)
		30:
			if shield_left>0:
				shield_left -= 1
				shield_step += 1
			elif camera.done():
				_enter(31)
		31:
			if right.level>0:
				right.level -= 2
			else:
				var side := (camera.yaw+3072)%4096-513
				if side>=0 and side<3071:
					camera.swing(0,-_pace(0,30))
					_enter(32)
		32:
			if camera.idle() and camera.done():
				_enter(33)
		33:
			if left.level>0:
				left.level -= 2
			else:
				_enter(40)


# An effect can call for the camera: to its striker, to the monster that
# it strikes, to the middle of the arena, or for a shake; or it ends the
# move, or the slow circle.
func _steer(slot: int, move: Array) -> void:
	if move[2]==3:
		camera.shake(move[9],move[8])
		return
	if move[2]==4:
		camera.cancel()
		return
	if move[2]==5:
		camera.orbiting = false
		return
	var who: int = [slot,1-slot,View.MIDDLE][move[2]%6]
	if move[2]>5:
		camera.cut(who,who,[move[9],move[3],move[4]],Vector3i(move[5],move[6],move[7]))
		return
	camera.aim(slot if who==View.MIDDLE else who,who,[move[9],move[3],move[4]],move[8],Vector3i(move[5],move[6],move[7]))


func _strike(slot: int) -> void:
	var striker := fighters[slot]
	if striker.state==2:
		return
	striker.clock += 1
	var target := fighters[1-slot]
	if phase==(12 if slot==0 else 16):
		for move in striker.moves:
			if striker.clock>=move[0] and striker.clock<=move[1]:
				_steer(slot,move)
	striker.held = striker.hold and striker.clock>=striker.hold[0] and striker.clock<=striker.hold[1]
	if striker.bind:
		target.held = striker.clock>=striker.bind[0] and striker.clock<=striker.bind[1]
	if striker.clock in striker.rewinds:
		striker.time = striker.rewinds[0]
		striker.span = 0
		target.flinch()
	if striker.dim:
		var age: int = striker.clock-striker.dim[0]
		if age>=0 and age<=64:
			target.level = maxi(0,(126 if age<32 else 127)-2*age)
		elif striker.clock==striker.dim[1]:
			target.level = 128
	for i in range(0,striker.events.size(),2):
		if striker.events[i]==striker.clock:
			striker.state = striker.events[i+1]
	if striker.state in [0,2,8]:
		return
	if striker.state==5:
		if target.next==Fighter.HIT and target.time>=96:
			target.start(Fighter.IDLE)
		return
	var falls := slot==1 or winner==0
	var which := Fighter.DEFEAT if falls else (Fighter.GUARD if winner==3 else Fighter.HIT)
	if striker.state==3 and (falls or winner==2):
		target.fade = 128 if falls else 255
		target.start(which)
		return
	if striker.state==4 and which==Fighter.DEFEAT and target.next!=Fighter.DEFEAT:
		which = Fighter.HIT
	if target.next!=which:
		target.start(which)
	elif not target.stopped and target.time>=160 and (camera._random()>>8)&3:
		target.time -= 8*(View.ELAPSED+1)


func advance() -> void:
	tick += 1
	_direct()
	_pass()


func _pass() -> void:
	for model in fighters:
		model.update()
	for slot in 2:
		_strike(slot)
	for model in fighters:
		model.advance()
	camera.step()
	camera.drift()
