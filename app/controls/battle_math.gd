extends RefCounted

# The original's own function tables, rebuilt from their formulas.
static var _sines := PackedInt32Array()
static var _roots := PackedInt32Array()
static var _angles := PackedInt32Array()


static func _static_init() -> void:
	for i in 4096:
		_sines.append(floori(4096*sin(i*PI/2048)+0.5))
	for i in 192:
		_roots.append(int(sqrt((i+64)/64.0)*4096))
	for i in 1025:
		_angles.append(floori(atan((i+0.375)/1024)*2048/PI+0.5))


static func sine(angle: int) -> int:
	return _sines[angle&4095] if angle>=0 else -_sines[(-angle)&4095]


static func cosine(angle: int) -> int:
	return _sines[(absi(angle)+1024)&4095]


static func root(value: int) -> int:
	if value<=0:
		return 0
	var bits := 0
	while value>>bits:
		bits += 1
	var lead := (32-bits)&~1
	var index := (value<<(lead-24) if lead>=24 else value>>(24-lead))-64
	return (_roots[index]<<((31-lead)>>1))>>12


static func bearing(y: int, x: int) -> int:
	var a := absi(x)
	var b := absi(y)
	if a==0 and b==0:
		return 0
	var angle := _angles[(b<<10)/a] if b<a else 1024-_angles[(a<<10)/b]
	if x<0:
		angle = 2048-angle
	return -angle if y<0 else angle


static func circle(angle: int) -> int:
	return (angle+4096)%4096
