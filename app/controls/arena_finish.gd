extends RefCounted

# USA motion, keyed by attacker against 009 or 1000+defender against
# 558. Never use the reference outcome to decide a live game. Both the
# pair and the losing side(s) must agree with the completed engine turn.
const Motion := preload("res://controls/arena_motion.gd")
const BANKS := [
	preload("res://controls/finish_bank0.gd").TABLE,
	preload("res://controls/finish_bank1.gd").TABLE,
	preload("res://controls/finish_bank2.gd").TABLE,
	preload("res://controls/finish_bank3.gd").TABLE,
	preload("res://controls/finish_bank4.gd").TABLE,
	preload("res://controls/finish_bank5.gd").TABLE,
	preload("res://controls/finish_bank6.gd").TABLE,
	preload("res://controls/finish_bank7.gd").TABLE,
]
const COUNT := 0
const WINNER := 1
const IMPACT := 2
const RETURN := 3
const RIPOSTE := 4
const FALL := 5
const LIGHT := 6
const VANISH := 7
const ORBIT := 8
const CHEER := 9
const FADE := 11
const DEFENDER_IDLE := 12
const TRACKS := 13
var meta: Array
var _measured_pair := 0
var poses := preload("res://controls/pose_clock.gd").new()
var camera := Motion.new()
var effects := preload("res://controls/strike_fx.gd").new()
var extended := false
const ProjectedFX := preload("res://controls/counter_fx.gd")
var counter := ProjectedFX.new()
var strike := ProjectedFX.new()
const Flare := preload("res://controls/arena_flare.gd")
const TIMING := preload("res://controls/flare_keys.gd").TABLE
var flare: Flare


static func steps(item: Array) -> PackedByteArray:
	var bits: PackedByteArray = item[4].hex_decode()
	var result := PackedByteArray()
	var step := 0
	for i in item[3]:
		step += (bits[i/8]>>(i%8))&1
		result.append(step)
	return result


static func lookup(id: int) -> Array:
	var bank := (id%1000-1)/100
	if id<=0 or bank>=BANKS.size():
		return []
	return BANKS[bank].get(id,[])


const GUARDED := 3
const GUARDS := preload("res://controls/guard_keys.gd").TABLE
const PAIRS := preload("res://controls/matchup_keys.gd").TABLE
var entrance := Motion.new()
var opening: Array = []


func prepare(attacker: int, defender: int, winner: int) -> bool:
	var id := attacker if defender==9 else (1000+defender if attacker==558 else 0)
	var table := GUARDS if winner==GUARDED else PAIRS
	var pair: Array = table.get(attacker*1000+defender,[])
	_measured_pair = 0 if winner==GUARDED else attacker*1000+defender
	fighters = Vector2i(attacker,defender)
	if winner==GUARDED and pair.is_empty():
		return false
	meta = lookup(id) if pair.is_empty() else pair[0]
	if meta.is_empty() or (winner>=0 and meta[WINNER]!=winner):
		return false
	var compressed: String = pair[1] if not pair.is_empty() else ""
	if not poses.decode(id,[meta[TRACKS],meta[TRACKS+1]],meta[COUNT],meta[VANISH],compressed):
		return false
	opening = []
	if not pair.is_empty():
		opening = pair[2]
		if not entrance.decode(pair[3],48+opening[0]+opening[1]+opening[2]):
			return false
	extended = pair.is_empty() and effects.prepare(id,true)
	# In the 558 survey, ribbon projections move with the defending
	# monster's camera. Reconstructed cuts below use the 009 camera.
	if attacker==558 and defender!=9:
		strike.load_ribbons(defender)
	else:
		strike.load_striker(attacker)
	if meta[RETURN]>=0 and not (extended and defender==9):
		counter.load_defender(defender)
	flare = null
	if winner==GUARDED:
		return camera.decode(meta[-1],meta[COUNT])
	if TIMING.has(id):
		var entry: Array = TIMING[id]
		flare = Flare.new()
		flare.load_halo(id)
		flare.prepare(entry[0],Vector3(entry[1],0,entry[2]),steps(entry))
	else:
		# Unmeasured flare: project the losing side's emitters in
		# world space; do not borrow another pair's screen-space halo.
		_make_flare(attacker,defender)
	return camera.decode(meta[-1],meta[COUNT])


func _make_flare(attacker: int, defender: int) -> void:
	var duration: int = maxi(96,meta[ORBIT]-meta[VANISH])
	var times := PackedByteArray()
	for t in duration:
		times.append(1+t*95/(duration-1))
	var center := Vector3(-28,0,-506) if meta[WINNER]==0 else Vector3(27,0,505)
	flare = Flare.new()
	flare.prepare(attacker*1000+defender,center,times)


var composed := false


# Use the attacker's own hit times, including interrupted multi-hit
# motions. The successful guard is clip 7, not the ordinary damage clip.
func _guard(rigs: Array, left: Array, attacker: Array) -> bool:
	var hit: int = left[TRACKS+1][0]
	var nodes: Array = left[TRACKS+1]
	var defender := []
	var hold: int = maxi(1,rigs[1].lengths[FMMonsterRig.GUARD])
	var stop := hit+hold
	for i in range(0,nodes.size(),3):
		if nodes[i+1]==FMMonsterRig.ATTACK:
			break
		if nodes[i+1] not in [FMMonsterRig.HIT,FMMonsterRig.DEFEAT]:
			continue
		var start: int = nodes[i]
		defender.append_array([start,FMMonsterRig.GUARD,0])
		stop = start+hold
		if i+3<nodes.size():
			stop = mini(stop,nodes[i+3])
		if stop>start:
			defender.append_array([stop,FMMonsterRig.IDLE,-1])
	var release := maxi(maxi(attacker[3],left[IMPACT]),stop)+1
	var guard: Array = GUARDS[3001 if rigs[1].model_id==1 else 3002][0]
	var tail := Motion.new()
	if not camera.decode(left[-1],left[COUNT]) or not tail.decode(guard[-1],guard[COUNT]):
		return false
	var duration: int = release+guard[COUNT]-guard[FALL]
	var out := camera.keys.slice(0,release*32)
	out.append_array(tail.keys.slice(guard[FALL]*32))
	camera.keys = out
	camera.frames = duration
	meta = [duration,GUARDED,hit,-1,-1,release,-1,-1,-1,-1,-1,duration-65,0,attacker,defender]
	return out.size()==duration*32


# Reuse the striker's local clock when the other monster or outcome
# changes. In particular a repeated attack jumps back within clip 2:
# clamping to the last key leaves it frozen through the later blows.
var strikes := [null,null]


func _strike_clock(slot: int, id: int, shot: Array, override_data := "") -> bool:
	var clock := preload("res://controls/pose_clock.gd").new()
	if not clock.decode(id,[shot[TRACKS],shot[TRACKS+1]],shot[COUNT],shot[VANISH],override_data):
		return false
	strikes[slot] = clock
	return true


# Only the first exchange in the reference belongs to this striker.
# Keep the times of the short rests between impacts. A survivor takes
# the last blow as a hit even when it killed the original target.
static func _reaction(shot: Array, offset: int, loses: bool, stop: int) -> Array:
	var source: Array = shot[TRACKS+1]
	var result := []
	var flurry: bool = source.size()>=9 and source[7]==FMMonsterRig.HIT and source[6]-source[3]<=2
	for i in range(0,source.size(),3):
		var start: int = offset+source[i]
		var clip: int = source[i+1]
		if clip==FMMonsterRig.ATTACK:
			break
		if clip==FMMonsterRig.IDLE:
			if i+3>=source.size() or source[i+4]==FMMonsterRig.ATTACK:
				break
		elif clip==FMMonsterRig.DEFEAT:
			if not loses:
				clip = FMMonsterRig.HIT
		elif clip!=FMMonsterRig.HIT:
			break
		if loses and flurry and clip==FMMonsterRig.HIT:
			clip = FMMonsterRig.DEFEAT
		result.append_array([start,clip,-1 if clip==FMMonsterRig.IDLE else 0])
	if loses and (result.is_empty() or result[-2]!=FMMonsterRig.DEFEAT):
		result.append_array([stop,FMMonsterRig.DEFEAT,-1])
	return result


func prepare_live(rigs: Array, winner: int) -> bool:
	# Arrange the two real attack tracks around the engine's decision.
	# Pair-specific timing has priority. The general cut is reconstructed.
	if winner<0 or winner>GUARDED or rigs.size()!=2:
		return false
	var a: int = rigs[0].model_id
	var b: int = rigs[1].model_id
	var left := lookup(a)
	var right := lookup(1000+b)
	if left.is_empty() or right.is_empty():
		return false
	_measured_pair = 0
	fighters = Vector2i(a,b)
	composed = true
	strike.load_striker(a)
	var answer := winner!=0
	var hit: int = left[TRACKS+1][0]
	var source: Array = left[TRACKS]
	if not _strike_clock(0,a,left):
		return false
	var attacker: Array = [source[0],FMMonsterRig.ATTACK,source[2],source[3],FMMonsterRig.IDLE,-1]
	if winner==GUARDED:
		return _guard(rigs,left,attacker)
	var defender: Array = []
	var turn := -1
	var riposte := -1
	var fall: int = maxi(hit+1,left[FALL] if left[WINNER]==0 else maxi(source[3],hit+rigs[1].lengths[4]))
	if answer:
		var settle: int = hit+maxi(1,rigs[1].lengths[FMMonsterRig.HIT])
		var impacts := _reaction(left,0,false,left[COUNT])
		if not impacts.is_empty():
			settle = maxi(settle,impacts[-3]+maxi(1,rigs[1].lengths[FMMonsterRig.HIT]))
		# Some low-attack defenders lost to 558 before they could move.
		# Their second survey against 072 captures the reverse-side clip.
		var override_data := ""
		if right[RETURN]<0:
			var alternate: Array = PAIRS.get(72000+b,[])
			if alternate.is_empty():
				return false
			right = alternate[0]
			override_data = alternate[1]
		counter.load_defender(b)
		var wait: int = right[RETURN]-right[TRACKS+1][3]
		turn = maxi(settle,source[3])+maxi(8,wait)
		defender = impacts
		# The command offsets are relative to the camera turn.
		var delta: int = turn-right[RETURN]
		if not _strike_clock(1,1000+b,right,override_data):
			return false
		var reply: Array = right[TRACKS+1]
		defender.append_array([settle,FMMonsterRig.IDLE,-1,delta+reply[6],FMMonsterRig.ATTACK,0,
				delta+reply[9],FMMonsterRig.IDLE,-1])
		var reactions: Array = right[TRACKS]
		for i in range(6,reactions.size(),3):
			attacker.append_array([delta+reactions[i],reactions[i+1],0])
		riposte = delta+reactions[6]
		fall = delta+right[FALL]

	else:
		defender = _reaction(left,0,true,fall)
	var final_blow: int = defender[-3] if winner==0 else attacker[-3]
	var light: int = maxi(fall+1,final_blow+maxi(1,rigs[1 if winner==0 else 0].lengths[FMMonsterRig.DEFEAT]))
	if winner==2:
		light = maxi(light,defender[-3]+1)
		defender.append_array([light,5,0])
	var vanish := light+10
	var orbit := vanish+120
	var cheer := orbit+52
	var fade := cheer+30
	if winner!=2:
		var track := attacker if winner==0 else defender
		cheer = maxi(cheer,track[-3]+1)
		track.append_array([cheer,6,0])
		var end: int = cheer+maxi(1,rigs[winner].lengths[6]-1)
		track.append_array([end,0,-1])
		fade = end+32
	meta = [fade+65,winner,hit,turn,riposte,fall,light,vanish,orbit,
			cheer if winner!=2 else -1,fade-30,fade,0,attacker,defender]
	_make_flare(a,b)
	return _camera_path(left,right)


func _camera_path(left: Array, right: Array) -> bool:
	var back := Motion.new()
	if not camera.decode(left[-1],left[COUNT]) or not back.decode(right[-1],right[COUNT]):
		return false
	# The first shot tracks the real attacker. Where available, cut to
	# the defender's own counter shot. Use a matching victory-side orbit.
	var winner: int = meta[WINNER]
	var closing := left if winner==0 else right
	if closing[WINNER]!=winner:
		closing = lookup([1,1001,9][winner])
	var end := Motion.new()
	if not end.decode(closing[-1],closing[COUNT]):
		return false
	var out := PackedByteArray()
	out.resize(meta[COUNT]*32)
	for t in meta[COUNT]:
		var basis := camera
		var frame: int = t
		if t>=meta[FALL]:
			basis = end
			var from := [FALL,VANISH,ORBIT,FADE,COUNT] if winner==2 else [FALL,VANISH,ORBIT,CHEER,FADE,COUNT]
			for n in range(1,from.size()):
				var start_index: int = from[n-1]
				var stop_index: int = from[n]
				if t<meta[stop_index]:
					frame = closing[start_index]+(t-meta[start_index])*(closing[stop_index]-closing[start_index])/maxi(1,meta[stop_index]-meta[start_index])
					break
		elif meta[RETURN]>=0 and t>=meta[RETURN] and right[RETURN]>=0:
			basis = back
			frame = right[RETURN]+t-meta[RETURN]
		elif meta[RETURN]>=0 and t>=left[IMPACT]:
			basis = back
			var final: int = right[RETURN] if right[RETURN]>=0 else right[FALL]
			frame = right[IMPACT]+(t-left[IMPACT])*(final-right[IMPACT])/maxi(1,meta[RETURN]-left[IMPACT])
		var index := clampi(frame,0,basis.frames-1)*32
		for byte in 32:
			out[t*32+byte] = basis.keys[index+byte]
	camera.keys = out
	camera.frames = meta[COUNT]
	return true


# Pose queue intervals relative to the first return command. The
# camera and the projected particles keep their own display clock.
const RETURN_LAG := {374:Vector2i(0,248),494:Vector2i(0,203),719:Vector2i(88,225)}

# USA phase 12; resolve the independently queued pose, not the camera,
# shadow-history index, particle age, sound or simulation clock. A missed
# table swap can hold a rig even while the other rig is still moving.
# These spans belong only to the measured pair, never a composed duel.
func _return_pose(slot: int, t: int) -> int:
	if t<meta[RETURN] or t>=meta[LIGHT]:
		return t
	match _measured_pair:
		558009:
			if t<441 or t in [443,446]:
				return t-1
		558494:
			if (slot==0 and t<524) or t in [527,530,533,536,537] or (slot==1 and t in [631,635,639,640]):
				return t-1
		558119:
			if slot==0:
				# The target stays frozen through the middle of this spell.
				if t>=584 and t<655:
					return 584
				if (t>=419 and t<432) or (t>=437 and t<441) or (t>=447 and t<455) or (t>=460 and t<477) or (t>=490 and t<584 and (t-490)%3==0):
					return t-1
		72366:
			if (t>=398 and t<460) or (t>=353 and t<398 and (t-353)%3==0 and (t!=368 or slot==1)):
				return t-1
			if (t>=462 and t<=492 and t%3==0) or (slot==1 and t==469):
				return t-1
			if t>=543 and t%3==0 and (t<=582 if slot==0 else t in [558,561,564,567,582,585,591]):
				return t-1
		72017:
			# The early stages of a held draw can expose temporary
			# transforms. Use the preceding complete pose, not the
			# transient multi-tick jumps in the live joint buffer.
			if t in [419,422,445,448,451,464,465,466,467,468,469,472,475,478,480,482,484,486,488]:
				return t-1
	return t


# Pot the Trick's spell fades the opposing model with the same colour
# level as the defeat dissolve (USA RAM 0xf3a00, one actor = 0xe20). At
# zero neither the model nor its shadow is submitted, which is also why
# the measured pose stops there. All six surveyed matchups do it at the
# same step of the spell and stay at zero for 140 fields. First tick
# from the start of the attack or of the return, tick when the model is
# back, level per tick (0..128).
const VEILER := 119
const VEIL_ATTACK := [94,228,"7e7c7a78767472706e6c6a68666462605e5c5a58565452504e4c4a48464442403f3d3b39373533312f2d2b29272523211f1d1b19171513110f0d0b0907050301"]
const VEIL_RETURN := [97,263,"7e7c7a7a78787674747270706e6c6a6a686666646462605e5e5c5c5a58585654545250504e4c4c4a48484644444240403f3d3d3b39393735353331312f2d2d2b29292725252321211f1d1d1b19191715151311110f0d0d0b090907050503010100"]
var fighters := Vector2i.ZERO


func veil(slot: int, t: int) -> int:
	var item: Array
	if slot==1 and fighters.x==VEILER and (meta[RETURN]<0 or t<meta[RETURN]):
		item = VEIL_ATTACK
	elif slot==0 and fighters.y==VEILER and meta[RETURN]>=0:
		item = VEIL_RETURN
		t -= meta[RETURN]
	if item.is_empty() or t<item[0] or t>=item[1]:
		return -1
	var levels: String = item[2]
	var at: int = 2*(t-item[0])
	return levels.substr(at,2).hex_to_int() if at<levels.length() else 0


# Each change consists of an absolute tick, a clip index and the idle
# age on entry. The same pose is reproducible after a seek or skipped frame.
# The last command before this one that reached the screen.
func _shown_before(slot: int, track: Array, j: int) -> int:
	j -= 3
	while j>=0 and (not poses.starts[slot].has(j) or (j>=3 and track[j+1]==FMMonsterRig.IDLE and track[j+3]-track[j]==1 and track[j-2]==FMMonsterRig.DEFEAT)):
		j -= 3
	return j


func sample(rig: FMMonsterRig, slot: int, t: int) -> void:
	if _measured_pair and meta[RETURN]>=0:
		t = _return_pose(slot,t)
	if slot==1 and meta[RETURN]>=0 and RETURN_LAG.has(rig.model_id):
		var delay: Vector2i = RETURN_LAG[rig.model_id]
		var offset := t-int(meta[RETURN])
		if offset>=delay.x and offset<delay.y:
			t -= 1
	var track: Array = meta[TRACKS+slot]
	var j := track.size()-3
	while j>=0 and track[j]>t:
		j -= 3
	var clip: int = track[j+1] if j>=0 else FMMonsterRig.IDLE
	if composed:
		var local: int = t-track[j] if j>=0 else t
		var previous := FMMonsterRig.IDLE
		var initial := -1
		if j>=3:
			previous = track[j-2]
			initial = mini(track[j]-track[j-3],maxi(0,rig.lengths[previous]-1))
		elif j==0:
			initial = maxi(0,track[2])
		if clip==FMMonsterRig.ATTACK and strikes[slot]!=null:
			var clock: float = strikes[slot].age(slot,slot*6,local)
			if slot==0:
				initial = int(strikes[0].age(0,0,-1))
			else:
				initial = posmod(track[j]-track[j-3]-1,maxi(1,rig.lengths[FMMonsterRig.IDLE]))
			rig.sample(clip,clock,initial,FMMonsterRig.IDLE,slot==1)
			return
		if clip==FMMonsterRig.IDLE:
			local = posmod(local,maxi(1,rig.lengths[clip]))
		elif clip in [FMMonsterRig.HIT,FMMonsterRig.GUARD] and local>=rig.lengths[clip]:
			local = posmod(local,maxi(1,rig.lengths[clip]))
		else:
			local = mini(local,maxi(0,rig.lengths[clip]-1))
		rig.sample(clip,local,initial,previous,slot==1)
		return
	# A delayed first command can leave the attacker idling for a
	# frame. Use its own entry pose, not the defender's idle age.
	if j<0 and slot==0:
		rig.sample(clip,maxi(0,track[2]+t-track[0]+1))
		return
	var age: int = t-track[j] if j>=0 else t
	var entry := poses.age(slot,j,-1)
	var position := poses.age(slot,j,age)
	# A rapid flurry keeps the idle pose latched before the first
	# impact, even across the tiny idle commands between swings.
	if slot==1 and track.size()>=9 and track[1]==FMMonsterRig.HIT and track[7]==FMMonsterRig.HIT:
		var rapid: bool = track[6]-track[3]<=2
		if rapid and clip==FMMonsterRig.HIT and poses.starts[slot].has(0):
			if position==0:
				rig.sample(FMMonsterRig.IDLE,entry if j==0 else 1.0,-1,FMMonsterRig.IDLE,true)
			else:
				rig.sample(clip,position,maxf(0,poses.age(slot,0,-1)-1),FMMonsterRig.IDLE,true)
			return
		if clip==FMMonsterRig.IDLE and j>=3 and j+3<track.size() and track[j-2]==FMMonsterRig.HIT and poses.starts[slot].has(j-3):
			var last := poses.last_pose(slot,j-3)
			if rapid and position==0 and track[j+3]-track[j]<=2:
				rig.sample(FMMonsterRig.HIT,last+1,track[2],FMMonsterRig.IDLE,true)
				return
			# Longer interruptions blend back from the outgoing hit.
			# Two ticks before the next command the idle keys take over.
			if not rapid and poses.age(slot,j,0)==1 and t<track[j+3]-2 and last<rig.lengths[FMMonsterRig.HIT]-2:
				rig.sample(clip,position,maxf(0,last-1),FMMonsterRig.HIT,true,{},-1,Transform3D.IDENTITY,true)
				return
	# At a command change the pending transform can still be the
	# last one computed by the outgoing clip. Do not shift the
	# interpolation origin of the incoming clip along with it.
	if age==0 and j<0:
		rig.sample(FMMonsterRig.IDLE,fposmod(position+1,maxi(1,rig.lengths[FMMonsterRig.IDLE])),-1,FMMonsterRig.IDLE,true)
		return
	if age==0 and position==0:
		if entry>=0 and clip in [FMMonsterRig.ATTACK,FMMonsterRig.VICTORY,FMMonsterRig.DEFEAT]:
			rig.sample(FMMonsterRig.IDLE,fposmod(entry+1,maxi(1,rig.lengths[FMMonsterRig.IDLE])),-1,FMMonsterRig.IDLE,slot==1)
			return
		# Repeated zero is the outgoing pose then the first idle frame.
		var exiting := clip==FMMonsterRig.IDLE and poses.age(slot,j,1)==0
		if j>=3 and poses.starts[slot].has(j-3) and (exiting or (clip==FMMonsterRig.DEFEAT and entry<0)):
			rig.sample(track[j-2],poses.last_pose(slot,j-3)+1,-1,FMMonsterRig.IDLE,slot==1)
			return
		if clip==FMMonsterRig.DEFEAT and entry<0 and j>=6 and not poses.starts[slot].has(j-3) and track[j-5]==clip and poses.starts[slot].has(j-6):
			# Struck again half way down. The empty idle command
			# between the two falls still shows its second pose.
			rig.sample(FMMonsterRig.IDLE,1.0,-1,FMMonsterRig.IDLE,slot==1)
			return
	var prior := FMMonsterRig.IDLE
	if clip==FMMonsterRig.DEFEAT:
		# On a cut to defeat the hit may not have reached its last
		# key. Skip commands too short to show between the two poses.
		var brief: bool = j>=6 and track[j-2]==FMMonsterRig.IDLE and track[j]-track[j-3]==1 and track[j-5]==FMMonsterRig.DEFEAT
		if (entry<0 or brief) and j>=3:
			var source := _shown_before(slot,track,j)
			var direct := source==j-3
			# A blow that lands during a fall starts it again from the
			# pose before the first one, not from half way down.
			while source>=0 and track[source+1]==FMMonsterRig.DEFEAT:
				direct = false
				if poses.age(slot,source,-1)>=0:
					break
				source = _shown_before(slot,track,source)
			if source>=0 and track[source+1]==FMMonsterRig.DEFEAT:
				entry = poses.age(slot,source,-1)
			elif source>=0:
				prior = track[source+1]
				entry = poses.last_pose(slot,source)
				# If defeat begins at age one, its source was latched
				# one tick before the prior channel's last sample.
				if direct and poses.age(slot,j,0)==1:
					entry = maxf(0,entry-1)
		position = minf(position,maxi(0,rig.lengths[clip]-1))
	# An impact exactly at the idle loop boundary backs up one half tick.
	if clip==FMMonsterRig.HIT and position==0 and entry>0 and entry==rig.lengths[FMMonsterRig.IDLE]:
		entry -= 0.5
	rig.sample(clip,position,entry,prior,slot==1)
