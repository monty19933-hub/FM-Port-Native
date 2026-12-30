class_name FMMonsterRig
extends RefCounted

## USA MODEL.MRG. The section pointers are word offsets inside a single
## model, not file offsets. No code or overlays from the disc are executed.
const STRIDE := 0x8a000
const WORDS := 0x30000/4
const SHA := "6a738960cfae167d6612f190c07cf0147f3bcc8c2dd97814e154fecc283e1d4b"
const IDLE := 0
const SUMMON := 1
const ATTACK := 2
const HIT := 4
const DEFEAT := 5
const VICTORY := 6
const GUARD := 7
static var _indices := {}
static var _path := ""
var data := PackedByteArray()
var parents := PackedInt32Array()
var rest: Array[Transform3D] = []
var bones: Array[Transform3D] = []
var tracks := []
var has_scale := PackedByteArray()
var lengths := PackedInt32Array()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var owners := PackedInt32Array()
var faces := []
var node_count := 0
var casters := PackedInt32Array()
var anim := 0
var keys := 0
var model_id := 0
var failure := ""
var sounds := []
var _pcm := {}
var _indices_by_part := {}
var _skin := PackedInt32Array()
var _order := PackedInt32Array()


static func open_archive(cache: String) -> bool:
	var path := cache.path_join("files/DATA/MODEL.MRG")
	if path==_path and not _indices.is_empty():
		return true
	_path = ""
	_indices.clear()
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=SHA:
		return false
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("catalog/cards.json")))
	if not (json is Dictionary and json.get("cards") is Array and json.cards.size()==722):
		return false
	for card in json.cards:
		if int(card.type.id)<20:
			_indices[int(card.retail_id)] = _indices.size()
	if _indices.size()!=621:
		_indices.clear()
		return false
	_path = path
	return true


func _u(word: int) -> int:
	if word<0 or word>=WORDS:
		failure = "word outside model"
		return 0
	return data.decode_u32(word*4)


func _ptr(word: int) -> int:
	return _u(word)&0x7fffffff


func _vec(offset: int) -> Vector3:
	return Vector3(data.decode_s16(offset),data.decode_s16(offset+2),data.decode_s16(offset+4))


# Y-X-Z rotation as evaluated on the console. Intermediate negative
# products shift arithmetically; combining the terms before shifting
# drifts by several pixels by the end of a wing or tail.
static func _rotation(v: Vector3) -> Basis:
	var x := v.x*TAU/4096.0
	var y := v.y*TAU/4096.0
	var z := v.z*TAU/4096.0
	var sx := roundi(sin(x)*4096)
	var sy := roundi(sin(y)*4096)
	var sz := roundi(sin(z)*4096)
	var cx := roundi(cos(x)*4096)
	var cy := roundi(cos(y)*4096)
	var cz := roundi(cos(z)*4096)
	var ss := sx*sy >> 12
	var cs := sx*cy >> 12
	return Basis(
		Vector3((cy*cz >> 12)+(ss*sz >> 12),cx*sz >> 12,(cs*sz >> 12)-(sy*cz >> 12)),
		Vector3((ss*cz >> 12)-(cy*sz >> 12),cx*cz >> 12,(sy*sz >> 12)+(cs*cz >> 12)),
		Vector3(sy*cx >> 12,-sx,cy*cx >> 12)
	)*(1.0/4096.0)


static func _compose(parent: Transform3D, local: Transform3D) -> Transform3D:
	# A scaled Q12 product can exceed float32's 24 significant bits.
	# Rounding a dot product just below a multiple of 4096 shifts the
	# joint by a unit. Accumulate the three terms before the shift.
	# The console keeps each term in 16 bits, so a limb grows at most
	# eightfold (card 235).
	var m := Basis()
	var rows := parent.basis.transposed()
	for row in 3:
		var a := Vector3i(rows[row]*4096.0)
		for c in 3:
			var b := Vector3i(local.basis[c]*4096.0)
			m[c][row] = clampi((a.x*b.x+a.y*b.y+a.z*b.z)>>12,-32768,32767)/4096.0
	return Transform3D(m,(parent*local.origin).floor())


# The interpolator truncates toward zero, unlike the matrix multiply.
static func _interpolate(a: Vector3, b: Vector3, n: float, d: int) -> Vector3:
	return Vector3(Vector3i((a*(d-n)+b*n)/d))


static func _scaled(rotation: Basis, scale: Vector3) -> Basis:
	if scale==Vector3.ONE:
		return rotation
	# Keep scaled components in Q12: rounding a float32 product before
	# shifting moves the children of a large joint (e.g. card 235).
	var m := rotation
	for c in 3:
		var column := Vector3i(rotation[c]*4096.0)
		var factor := roundi(scale[c]*4096.0)
		m[c] = Vector3((column.x*factor)>>12,(column.y*factor)>>12,(column.z*factor)>>12)/4096.0
	return m


func _pose(offset: int, scaled: bool) -> Transform3D:
	var rot := _rotation(_vec(offset+6))
	return Transform3D(_scaled(rot,_vec(offset+12)/4096.0) if scaled else rot,_vec(offset))


func _hierarchy(base: int) -> bool:
	node_count = _u(base)
	if node_count<1 or node_count>128 or base+1+node_count*20>=WORDS:
		return false
	for i in node_count:
		var p := base+1+20*i
		var parent := _u(p+19)
		var index := -1 if not parent else (parent-base-1)/20
		if index>=node_count or index==i:
			return false
		parents.append(index)
		var translation := Vector3(data.decode_s32(p*4+24),data.decode_s32(p*4+28),data.decode_s32(p*4+32))
		# Unanimated bones retain their stored Q12 basis, which need not
		# equal a fresh rotation calculated from the rest angles.
		var rows := Basis(_vec(p*4+4),_vec(p*4+10),_vec(p*4+16))
		rest.append(Transform3D(rows.transposed().scaled(Vector3.ONE/4096.0),translation))
		bones.append(Transform3D.IDENTITY)
		tracks.append([])
	for attempt in node_count:
		for i in node_count:
			if not _order.has(i) and (parents[i]<0 or _order.has(parents[i])):
				_order.append(i)
		if _order.size()==node_count:
			return true
	return false


func _track(start: int, width: int) -> Array:
	var entries := []
	var tick := 0
	for pos in range(start,mini(start+512,keys-anim)):
		var code := _u(anim+pos)
		if code&0x80000000:
			break
		var index := keys+(code&65535)
		if index+width>WORDS:
			failure = "key outside model"
			break
		tick += (code>>16)&255
		entries.append([tick,index*4])
	return entries


func _sequences(command: int, formats: int) -> bool:
	lengths.resize(8)
	var count := (_u(command+4)>>16)&32767
	has_scale.resize(node_count)
	if count>node_count or _ptr(formats)!=count or anim!=formats+1+count:
		return false
	for i in count:
		var p := command+5+i*7
		var bone := (_u(p)&65535)/20
		if bone>=node_count:
			return false
		var start := _u(p+6)
		# Bit 8 of each motion descriptor selects a 5-word key.
		# A 3-word key has only translation and rotation; the next
		# translation is not a scale (mixed layout on card 154).
		has_scale[bone] = (_u(formats+1+i)>>8)&1
		var width := 5 if has_scale[bone] else 3
		var first := _track(start,width)
		var clips := [first,[],[],[],[],[],[],[]]
		for b in 7:
			var jump := _u(anim+start+first.size()+b)
			var slot := (jump>>16)-0x8001
			# An unconditional branch ends the table. Scanning past it
			# steals the next bone's commands (e.g. card 053).
			if slot<1 or slot>7:
				break
			clips[slot] = _track(jump&65535,width)
		for slot in 8:
			if not clips[slot].is_empty():
				lengths[slot] = maxi(lengths[slot],clips[slot].back()[0])
		tracks[bone] = clips
	return failure.is_empty()


# A new clip starts on the preceding pose, not necessarily its first
# disc key. Resolve it from time so skipped/parallel frames agree.
func _entry_value(clip: int, i: int, tick: float, offset: int, fallback: Vector3) -> Vector3:
	var seq: Array = tracks[i][clip]
	if seq.is_empty():
		return fallback
	var duration: int = seq[-1][0]
	if duration>0 and duration<lengths[clip] and tick>=duration:
		tick = fposmod(tick,duration)
	elif clip==IDLE and tick==lengths[IDLE]:
		# As when it is drawn: the end of idling is its first key again,
		# whose angles may be whole turns away from those of the last.
		tick = 0
	for j in range(1,seq.size()):
		if tick<=seq[j][0]:
			return _interpolate(_vec(seq[j-1][1]+offset),_vec(seq[j][1]+offset),
				tick-seq[j-1][0],maxi(1,seq[j][0]-seq[j-1][0]))
	return _vec(seq[-1][1]+offset)


func sample(clip: int, time: float, entry_tick := -1.0, entry_clip := IDLE, opposite := false, offsets := {}, stage_parent := -1, stage := Transform3D.IDENTITY, restart_idle := false, before_summon := false) -> void:
	for i in _order:
		var tick := time+float(offsets.get(i,0.0))
		var local := rest[i]
		if not tracks[i].is_empty():
			var seq: Array = tracks[i][clip]
			# A channel without commands for this clip goes on with idling.
			var continuing := seq.is_empty() and (clip==SUMMON or (clip!=IDLE and entry_clip==IDLE))
			if seq.is_empty():
				seq = tracks[i][IDLE]
			# A stationary channel retains its loaded transform until
			# the first animated command. Short channels may loop many
			# times during a single long command on another bone.
			var moving: bool = seq.size()>1 or tracks[i][IDLE].size()>1 or (not before_summon and tracks[i][SUMMON].size()>1)
			if moving and not seq.is_empty():
				var duration: int = seq[-1][0]
				if continuing and duration>0:
					tick = fposmod(tick+entry_tick+1,duration)
				elif duration>0 and duration<lengths[clip] and tick>=duration:
					tick = fposmod(tick,duration)
				elif clip==IDLE and tick==lengths[IDLE]:
					tick = 0
				var j := 1
				while j<seq.size() and tick>seq[j][0]:
					j += 1
				var prev: Array = seq[j-1]
				if j==seq.size():
					local = _pose(prev[1],has_scale[i]!=0)
				else:
					var nxt: Array = seq[j]
					var span := maxi(1,nxt[0]-prev[0])
					var age := clampf(tick-prev[0],0,span)
					var a: int = prev[1]
					var b: int = nxt[1]
					var translation := _vec(a)
					var angles := _vec(a+6)
					var size := _vec(a+12) if has_scale[i] else Vector3.ZERO
					if not continuing and entry_tick>=0 and j==1 and (clip!=IDLE or restart_idle):
						translation = _entry_value(entry_clip,i,entry_tick,0,translation)
						angles = _entry_value(entry_clip,i,entry_tick,6,angles)
						if has_scale[i]:
							size = _entry_value(entry_clip,i,entry_tick,12,size)
					var rotation := _rotation(_interpolate(angles,_vec(b+6),age,span))
					var scale := _interpolate(size,_vec(b+12),age,span)/4096.0 if has_scale[i] else Vector3.ONE
					local = Transform3D(_scaled(rotation,scale),_interpolate(translation,_vec(b),age,span))
		# Mirror before parent multiplication: negation and arithmetic
		# truncation don't commute on the opposing side of the board.
		if i==stage_parent:
			bones[i] = stage
		elif parents[i]>=0:
			bones[i] = _compose(bones[parents[i]],local)
		elif opposite:
			bones[i] = Transform3D(Basis.from_scale(Vector3(-1,1,-1)),Vector3.ZERO)*local
		else:
			bones[i] = local

func _geometry(table: int, part: int, bone: int, shared: bool) -> bool:
	var verts := _ptr(table+2)
	var norms := _ptr(table+(4 if shared else 3))
	var nverts := (_ptr(table+3)-verts)/2
	var nnorms := ((_ptr(table+5) if shared else _ptr(table+1))-norms)/2
	var groups := _ptr(part+2)
	if groups>128 or verts+nverts*2>WORDS or norms+nnorms*2>WORDS:
		return false
	for g in groups:
		var cmd := part+3+3*g
		var kind := _u(cmd)
		var count := (_u(cmd+1)>>16)&32767
		var pos := _ptr(table+1)+_u(cmd+2)
		var n := 4 if kind&16 else 3
		var smooth := bool(kind&4)
		var textured := bool(kind&1)
		# HMD driver bit: hair, capes, wings and other single sheets are
		# submitted from both sides. Closed surfaces leave it clear.
		var both_sides := bool(kind&0x100000)
		# These four-cornered faces stay while either half faces the
		# camera. All others go by their first three corners alone.
		var halves := bool(kind&0x1000000) and n==4
		# Glass, water, veils and flames let the arena show through, in the
		# way their texture page says.
		var clear := bool(kind&0x200000)
		# A small piece of the texture repeats over the whole face. The word
		# for the hardware that says which comes ahead of the face.
		var repeats := bool(kind&512)
		var step := (3 if smooth else 2)+(n if textured else 1+int(smooth and n==4))+int(repeats)
		if count>4096 or pos+count*step>WORDS:
			return false
		for f in count:
			var src := 4*(pos+step*f+int(repeats))
			var vs := PackedInt32Array()
			var uv := PackedVector2Array()
			var clut := data.decode_u16(src+2) if textured else -1
			var page := data.decode_u16(src+6) if textured else 0
			var indices := src+4*(n if textured else 1)
			for corner in n:
				var u := data[src+4*corner] if textured else 0
				var v := data[src+4*corner+1] if textured else 0
				uv.append(Vector2(u,v))
				var vi: int
				var ni: int
				if smooth and n==4 and textured:
					ni = data.decode_u16(indices+[-6,0,4,8][corner])
					vi = data.decode_u16(indices-2+corner*4)
				elif smooth:
					ni = data.decode_u16(indices+corner*4)
					vi = data.decode_u16(indices+2+corner*4)
				else:
					var offset := indices-(2 if n==4 else 0)
					ni = data.decode_u16(offset)
					vi = data.decode_u16(offset+2+corner*2)
				if vi>=nverts or ni>=nnorms or (shared and vi>=_skin.size()):
					failure = "vertex or normal outside section"
					return false
				var owner := _skin[vi] if shared else bone
				var id := (owner<<40)|(int(shared)<<32)|(vi<<16)|ni
				if not _indices_by_part.has(id):
					_indices_by_part[id] = vertices.size()
					owners.append(owner)
					vertices.append(_vec(verts*4+8*vi))
					normals.append(_vec(norms*4+8*ni)/4096.0)
				vs.append(_indices_by_part[id])
			faces.append([vs,uv,clut,page,data.decode_u32(src)&0xffffff,both_sides,halves,(page>>5)&3 if clear else -1,
				_u(pos+step*f)&0xfffff if repeats else 0])
	return true


## Where a model lies on the disc, counted in models.
static func place(id: int) -> int:
	return _indices.get(id,0)


## Cards 149, 351 and 379 ask for light that follows each movement.
func lit_anew() -> bool:
	return bool(data[0x8990a]&0x20)


func load_card(id: int) -> bool:
	if not _indices.has(id) or _path.is_empty() or not data.is_empty():
		return false
	var archive := FileAccess.open(_path,FileAccess.READ)
	if not archive:
		return false
	model_id = id
	archive.seek(STRIDE*_indices[id])
	data = archive.get_buffer(STRIDE)
	if data.size()!=STRIDE or _u(0)>0x30000 or _u(0)!=4*_u(4)+12:
		return false
	var directory := _u(2)
	var table := directory+1
	var skin_table := table+1+_u(table)
	var motion := skin_table if _u(directory)==3 else skin_table+1+_u(skin_table)
	anim = _ptr(motion+3)
	keys = _ptr(motion+4)
	if not _hierarchy(_ptr(motion+5)) or node_count!=_u(3)-2 or anim>=keys or keys>=WORDS:
		return false
	if not _sequences(_u(_u(4)),_ptr(motion+2)):
		return false
	for i in node_count:
		var part := _u(5+i)
		if part==0:
			continue
		var link := _u(part)
		# Bit 31 is a relocation flag. A zero-group helper (0x80000000)
		# has no rigid faces but can still contribute through a skin link.
		if link!=0xffffffff or _ptr(part+2)!=0:
			casters.append(i)
		if link!=0xffffffff:
			var count := _u(link+5)
			if count>4096 or _u(link+6)!=_skin.size():
				failure = "skin range"
				return false
			for j in count:
				_skin.append(i)
		if not _geometry(table,part,i,false):
			return false
	var join := _u(5+node_count)
	if join and not _geometry(skin_table,join,0,true):
		return false
	_indices_by_part.clear()
	for offset in range(0x89800,0x89900,4):
		var slot := data[offset]-1
		if slot<0:
			break
		var stamp := data.decode_u16(offset+2)
		if slot<8 and stamp<32768 and data[offset+1]<32:
			sounds.append([slot,stamp/16.0,data[offset+1]])
	return failure.is_empty() and not faces.is_empty()


## The 32 slots are not ordinal samples: gaps are legal and several
## notes can point at the same recording. Return [begin, end, SPU pitch].
func _sample_info(index: int) -> Vector3i:
	if index<0 or index>=32 or data.size()!=STRIDE:
		return Vector3i.ZERO
	var entry := 0x701a0+8*index
	if data.decode_u16(0x70008+index*2)==0xffff or data[entry]==0:
		return Vector3i.ZERO
	var start := 0x70800+16*data.decode_u16(entry+6)
	var fine := data[entry+4]
	var note := data[entry+5]
	if start>=0x89800 or fine>=128 or note>=128:
		return Vector3i.ZERO
	# Never read through the following motion script. Require an ADPCM
	# terminator even if the decoder stops on an earlier end flag.
	for offset in range(start,0x89800,16):
		if data[offset]>>4>4 or data[offset+1]>7:
			break
		if data[offset+1]==7 and data[offset+2]==119:
			return Vector3i(start,offset+16,FMDiscAudio.pitch(note,fine))
	return Vector3i.ZERO


func sample_level(index: int) -> int:
	if index<0 or index>=32 or data.size()!=STRIDE:
		return 0
	return data[0x701a0+8*index]


func sample_audio(index: int) -> AudioStreamWAV:
	if index<0 or index>=32 or data.size()!=STRIDE:
		return null
	if not _pcm.has(index):
		var info := _sample_info(index)
		_pcm[index] = FMDiscAudio.decode(data.slice(info.x,info.y),0,info.z,4*data[0x701a1+8*index]) if info.z else null
	return _pcm[index]


## Its claim on a voice, then its group and limit.
func sample_rule(index: int) -> Vector2i:
	return Vector2i(data[0x701a2+8*index],data[0x701a3+8*index])
