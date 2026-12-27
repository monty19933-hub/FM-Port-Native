extends SceneTree

# Raw RGB555 LE32, first 154 rows. Text prompts below the illustration
# advance independently of the map and drawing light cycle.
const CHECKS := [
	["valley3",1,"f8db3786d9d327c42c546561c8381fc50379c941a7b83e5c4998ff77fa438f2a"],
	["valley22",0,"e6feed0444bc0987d904dcf85bb222ef2163324787f76086992e14d54627b783"],
	["valley19",0,"38dba9da7bff309f5b561180f8a52aea4e884a4dcfaf4745f1663ee0e671f96d"],
	["valley5",0,"89833e2a8f66763e232a76443056d2ff6a7d0fd50e2ecf3013a098ed32523779"],
]

# Fresh choice, return to menu (-1), or next page (0). Captured
# starting torch phase, field count and full RGB555 LE32 digest.
const CUTS := [
	["drawing",4,2,0,189,"98145c707bb8f1fe6161343987d48d929cacbdc779791bf7333dbfb1097dc8a4"],
	["map",3,2,0,152,"5300ab778452bcceb84c9831e36518c9847c49ffa010b7d1745a58d21c81b62a"],
	["revisit-drawing",19,16,0,126,"db265f054b84c9559358954b9838a6174f3aa1f49b3c15af20529012cf60230e"],
	["from-drawing",4,-1,70,148,"5e94f4007f3a8d76516168125d83060d00907dadb3a09813f65433aaf862caa8"],
	["drawing-page",4,0,56,64,"e741252c576adfec754353b92a88dbf9ece3c7836a1ca740a4896ca418573c4d"],
	["map-page",3,0,61,64,"478732afcd048a4b69ad2446e1dcb243aed85481470ea62b62328f0ec6176111"],
	["reread-drawing",21,4,0,151,"5dab4e2118d80c4495244def21443b35a467598ede2ec292c98030bada63a818"],
	["map-then-drawing",22,3,0,191,"3cc5c7377b2cbe7fc48b4e92fd15bc699510fb657c8a2568bb32efc1c7e57a2a"],
	["reread-map",5,3,0,141,"5819500d5bb39f7fc8346e13efbaf3e8a44e91b3e9e0d3ce0395387708ee19e0"],
	["from-reread-map",5,-1,7,127,"7b9521ec76a838b31a324aad2fe9126a052cf37fba5553b7553913921e750b8c"],
	["from-reread-drawing",21,-1,65,127,"09572ba79f1a84955163cdfcc42563bcfeb34857e02ff9b7666b8f8e145c747f"],
	["revisit-map",18,19,0,111,"ad657a545ab26f681475861f9e1f00b4c8bfbff87e4dc2883b428f9e0e1ffb91"],
	["from-revisit-drawing",19,-1,12,82,"da1d7b1bbb9a73304903f2e4df50b5992786a746e5fc8ea8bc4c52f99efb9c38"],
	["from-revisit-map",18,-1,102,82,"53fa10eb8074eeed9b44253281ba4ebed995a87843eb5f126eb87a8960fdfbcd"],
]


func scene(idx: int) -> FMOpeningStory:
	var s := FMOpeningStory.new()
	var choices := [{"id":"map"},{"id":"drawing"}]
	if not idx in [2,4,21]: choices.append({"id":"return"})
	s.configure(OS.get_environment("FM_IMPORT_CACHE"),{"node":{"id":"native:story-v2:temples"},"profile_name":"A","valley":idx,"available_choices":choices})
	return s


func _cut(test: Array) -> bool:
	var s := scene(test[1])
	if test[2]>0:
		var p := scene(test[2])
		p.page = p.pages.size()-1
		p._background()
		s.begin_chamber(p)
		p.free()
	else:
		s.page = s.pages.size()-2 if test[2]==-1 else 0
		s.pan_time = test[3]
		s._next_page()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var count: int = test[4]
	if test[2]!=0 and (not s.chamber_cut or s.chamber_cut.times[2]!=count):
		s.free()
		return false
	for t in count:
		if s.chamber_cut:
			# Even with load stalls, show every field once in order.
			s.chamber_cut.advance(s,0.2)
			if not s.chamber_cut or s.chamber_cut.tick!=t:
				s.free()
				return false
		else:
			s.pan_time = test[3]+t
			s._background()
			s._dialogue_at(t,true)
		hash.update(s.raster.pixels.to_byte_array())
	var ok: bool = hash.finish().hex_encode()==test[5]
	if s.chamber_cut:
		s.chamber_cut.advance(s,0.2)
		ok = ok and not s.chamber_cut and not s.locked and s._menu()==(test[2]==-1)
		if test[2]>0: ok = ok and s.dialogue_tick==0 and s.shown==1
	s.free()
	return ok


const SETO := [
	[7,251,"dfbc166e2bfc7d6c0386df84abcad2d7bd74353ae60ad21a655c0a6994164645"],
	[12,40,"2ccfbe48601b252402b3932d98a26b97e192a4383c455e75c08caeee2a1abd4b"],
	[13,40,"1113fe22f1b76ccc94ece99e04d4df48a14e5d8e11a43a47bf89065bf3302852"],
	[18,40,"5e0d357f6bb7b515618d8cfcbd184b624a39d46f63e1066e0c2ab7c0a2da778e"],
	[19,40,"f4d627e6068558c1261b62e6aa26268bec6095fc3662782e2a2d8290696f9ee9"],
	[21,56,"69be84c4909e399d321e0c0cb9450df78594b21395b99978886576831dce26a8"],
	[22,58,"3716867689d408c8b0abdf6902a2f46b049dafa839da25a3c7c4c8c34ce4e1b9"]
]


func _exchange(test: Array) -> bool:
	var s := scene(3)
	s.page = test[0]-1
	s.pan_time = 111
	s._background()
	s._next_page()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var ok := s.chamber_cut!=null
	if ok:
		for i in test[1]:
			s.chamber_cut.present(s,i)
			var expected := 24
			if test[0]==7:
				expected = 25 if i<103 else -1 if i<225 else 24
			if test[0]==22 and i>=15: expected = -1
			ok = ok and s.music_id()==expected
			hash.update(s.raster.pixels.to_byte_array())
		s.chamber_cut.skip(s)
		ok = ok and not s.chamber_cut and s.shown==1 and s.dialogue_tick==0
		s._dialogue_at(1)
		ok = ok and s.music_id()==(25 if test[0]==22 else 24)
	s.free()
	return ok and hash.finish().hex_encode()==test[2]


func _initialize() -> void:
	for test in CHECKS:
		var story := FMOpeningStory.new()
		var state := {"node":{"id":"native:story-v2:temples"},"profile_name":"A",
				"valley":int(test[0].trim_prefix("valley")),"available_choices":[{"id":"map"},{"id":"drawing"},{"id":"return"}]}
		if not story.configure(OS.get_environment("FM_IMPORT_CACHE"),state):
			story.free()
			quit(1)
			return
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		story.page = test[1]
		story.shown = 999
		for tick in 128:
			story.pan_time = tick
			story._background()
			story._render()
			hash.update(story.raster.pixels.slice(0,320*154).to_byte_array())
		story.free()
		if hash.finish().hex_encode()!=test[2]:
			printerr("Chamber light mismatch: ",test[0])
			quit(1)
			return
	var fields := 0
	for test in SETO:
		if not _exchange(test):
			printerr("Chamber exchange mismatch: ",test[0])
			quit(1)
			return
		fields += int(test[1])
	for test in CUTS:
		if not _cut(test):
			printerr("Chamber transition mismatch: ",test[0])
			quit(1)
			return
		fields += int(test[4])
	print("FM_CHAMBER_OK · 512 light frames, ",fields," chamber fields")
	quit()
