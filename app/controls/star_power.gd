extends RefCounted
# Before the blow, the symbols of the stronger guardian star and a swarm of
# sparks fly to the middle of its card. It glows, and its strength climbs by
# 500. The card stream decides where they start, as it does for the blow.
# Positions count from the middle of the card.

const SYMBOLS := 32
const SPARKS := 48
const RAYS := 16
const RINGS := [90,96,100]
# The console works out sine and cosine in six steps, so its circle of 32
# points is not quite even.
const CIRCLE := [Vector2i(4095,-56),Vector2i(4033,710),Vector2i(3757,1627),Vector2i(3387,2300),
	Vector2i(2892,2898),Vector2i(2300,3387),Vector2i(1627,3757),Vector2i(709,4033)]
## The corners of the card, and of the band of light around it.
const CARD := [Vector2i(69,97),Vector2i(-69,97),Vector2i(-69,-97),Vector2i(69,-97)]
const EDGE := [Vector2i(75,104),Vector2i(-75,103),Vector2i(-75,-104),Vector2i(75,-103)]
## The first field of the two-card view that shows it.
const STARTS := 26
const BONUS := 500
const NEAR := 16

const ICONS := [0x2e,4,true,false,0xb60500,FMDuelRaster.ICON,false,1]


## cursor: the card stream, which the blow continues.
static func plan(cursor, star: String, side: int) -> Dictionary:
	var symbols := _scatter(cursor,SYMBOLS)
	var sparks := _scatter(cursor,SPARKS)
	var rays := []
	for i in RAYS:
		rays.append(Vector3i(cursor.delta(),cursor.delta(),cursor.delta()))
	var steps := []
	var glow := Vector3i.ONE
	var ends := false
	while symbols[-1].light.x or glow!=Vector3i.ZERO:
		var k := steps.size()
		var step := {"symbols":[],"sparks":[],"glow":glow,"size":mini(28672,4096+2048*k)}
		for i in mini(SYMBOLS,2*k+2):
			var mote: Dictionary = symbols[i]
			if mote.light.x==0:
				continue
			step.symbols.append([mote.at,24-mote.age,mote.light.x])
			if not _fly(mote) and i==SYMBOLS-1:
				ends = true
			if mote.full:
				mote.light = _dim(mote.light)
			else:
				mote.light = _grow(mote.light,Vector3i.ONE*255,47)
				mote.full = mote.light.x==255
			mote.age += 1
		for i in mini(SPARKS,3*k+3):
			var mote: Dictionary = sparks[i]
			if mote.light==Vector3i.ZERO:
				continue
			var u: int = cursor.roll()&1
			step.sparks.append([mote.at,mote.light,u,cursor.roll()&1])
			mote.light = _grow(mote.light,Vector3i(176,176,255),15) if _fly(mote) else _dim(mote.light)
		glow = _dim(glow) if ends else _grow(glow,Vector3i(176,176,255),15)
		steps.append(step)
	return {"star":star,"side":side,"rays":rays,"steps":steps}


static func _scatter(cursor, count: int) -> Array:
	var motes := []
	for i in count:
		var x: int = 160*cursor.delta()/4096
		var at := Vector2i(x,160*cursor.delta()/4096)
		motes.append({"at":at,"way":-at/16,"light":Vector3i.ONE,"full":false,"age":0})
	return motes


static func _fly(mote: Dictionary) -> bool:
	if absi(mote.at.x)<=NEAR and absi(mote.at.y)<=NEAR:
		return false
	mote.at += mote.way
	return true


static func _grow(light: Vector3i, goal: Vector3i, by: int) -> Vector3i:
	return Vector3i(mini(goal.x,light.x+by),mini(goal.y,light.y+by),mini(goal.z,light.z+by))


static func _dim(light: Vector3i) -> Vector3i:
	return Vector3i(light.x-15 if light.x>16 else 0,light.y-15 if light.y>16 else 0,light.z-15 if light.z>16 else 0)


## By how many fields it delays the blow.
static func length(power: Dictionary) -> int:
	return power.steps.size()-1


# The step a field shows, or -1.
static func _step(power: Dictionary, frame: int) -> int:
	var k := frame-STARTS
	return k if k<power.steps.size() else -1


## What the card's strength has gained by a field.
static func gained(power: Dictionary, frame: int) -> int:
	return clampi(16*(frame-STARTS+2),0,BONUS)


static func _ink(light: Vector3i, part := 1) -> int:
	return light.x/part|(light.y/part)<<8|(light.z/part)<<16


static func _square(r, m: Array, at: Vector2i, half: int, uv: Vector2i, size: int, ink: int) -> void:
	var t := [m[4]]
	for j in 4:
		t.append_array([at.x+(half if j&1 else -half),at.y+(half if j>1 else -half),uv.x+size*(j&1),uv.y+size*(j>>1),ink])
	FMSpellShow._shape(r,m,t)


# A band whose first edge is dark.
static func _band(r, a: Vector2i, b: Vector2i, c: Vector2i, d: Vector2i, ink: int) -> void:
	FMSpellShow._shape(r,FMSpellShow._material(0x3a,0,0x20),[0,a.x,a.y,0,0,0,b.x,b.y,0,0,0,c.x,c.y,0,0,ink,d.x,d.y,0,0,ink])


static func draw(r, power: Dictionary, frame: int, turned: Callable) -> void:
	var k := _step(power,frame)
	if frame<STARTS or k<0:
		return
	var middle := Vector2i(80+160*int(power.side),120)
	var step: Dictionary = power.steps[k]
	var glow: Vector3i = step.glow
	var star := FMDuelRaster.STARS.find(str(power.star).to_lower())-1
	var halo := FMSpellShow._material(0x2e,0x3c00,0xb8)
	var spark := FMSpellShow._material(0x2e,0x3c41,0x38)
	if glow!=Vector3i.ZERO:
		var half := _ink(glow,2)
		# The edge of the card and a small light on each corner.
		for i in 4:
			var j := (i+1)%4
			_band(r,middle+EDGE[i],middle+EDGE[j],middle+CARD[i],middle+CARD[j],half)
		for i in [1,0,3,2]:
			_square(r,halo,middle+CARD[i],8,Vector2i.ZERO,63,_ink(glow))
		# A ring that widens around it.
		var size: int = int(step.size)>>3
		for i in 32:
			var edge := []
			for radius in RINGS:
				for j in 2:
					var at := _round(i+j)
					edge.append(middle+Vector2i(radius*at.x/4096*size>>12,radius*at.y/4096*size>>12))
			_band(r,edge[0],edge[1],edge[2],edge[3],half)
			_band(r,edge[4],edge[5],edge[2],edge[3],half)
		for part in [2,1]:
			_square(r,halo,middle,10*part*int(step.size)>>12,Vector2i.ZERO,63,_ink(glow,part))
		for angles in power.rays:
			_ray(r,middle,turned.call(angles+Vector3i.ONE*128*k),step.size,glow)
	for i in range(step.sparks.size()-1,-1,-1):
		var mote: Array = step.sparks[i]
		_square(r,spark,middle+mote[0],4,Vector2i(160+32*mote[2],32*mote[3]),31,_ink(mote[1]))
	for i in range(step.symbols.size()-1,-1,-1):
		var mote: Array = step.symbols[i]
		_square(r,ICONS,middle+mote[0],mote[1],Vector2i(128+16*(star%8),48+16*(star/8)),15,mote[2]*0x10101)
	FMSpellShow._plain(r)


static func _round(i: int) -> Vector2i:
	var at: Vector2i = CIRCLE[i&7]
	for quarter in (i>>3)&3:
		at = Vector2i(-at.y,at.x)
	return at


# A long thin blade that turns in space, and the same twice as large.
static func _ray(r, middle: Vector2i, axes: Array, size: int, glow: Vector3i) -> void:
	var m := FMSpellShow._material(0x3e,0x3c40,0x38)
	var a: Vector3i = axes[0]
	var b := Vector3i(axes[1].x*size>>12,axes[1].y*size>>12,axes[1].z*size>>12)
	for part in [2,1]:
		var ink := _ink(glow,2*part)
		var t := [m[4]]
		for corner in [Vector2i(-1,-24),Vector2i(1,-24),Vector2i(-3,0),Vector2i(3,0)]:
			var v: Vector3i = (a*corner.x+b*corner.y)*part
			var depth := 300+(v.z>>12)
			if depth<=150:
				break
			var factor := FMMonsterArena._perspective(depth)
			var j := (t.size()-1)/5
			t.append_array([middle.x+(((v.x>>12)*factor)>>16),middle.y+(((v.y>>12)*factor)>>16),
				128+31*(j&1),63*(j>>1),ink if j>1 else 0])
		if t.size()==21:
			FMSpellShow._shape(r,m,t)
