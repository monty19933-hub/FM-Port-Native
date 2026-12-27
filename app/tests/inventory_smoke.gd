extends SceneTree

# SHA-256 of original RGB555 framebuffers, little-endian word per pixel.
var failures := 0

func verify(digest: HashingContext, expected: String, group: String) -> void:
	if digest.finish().hex_encode()!=expected:
		printerr("Unexpected framebuffer: ",group)
		failures += 1


func _initialize() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	var story := FMOpeningStory.new()
	var ready := story.configure(cache,{"node":{"id":"native:story-v2:temples"},
		"available_choices":range(8),"profile_name":"A"})
	if not ready:
		quit(1)
		return
	story._visit([],"shop")
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for i in 9:
		story.selected = [0,1,2,3,2,2,0,0,0][i]
		story.shop.panel = [0,0,0,0,2,2,1,1,4][i]
		story.shop.option = int(i==5 or i==7)
		story.menu_time = ([172,144,206,226,160,232,180,134,248][i]-128)/2
		story._render()
		digest.update(story.raster.pixels.to_byte_array())
	verify(digest,"159d85234d919ad54af7e257b205ecc03537f22b9dc5253a384aa8e819efc1fe","shop")
	story.free()

	var cards: Array = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("catalog/cards.json"))).cards
	# Includes non-monsters deliberately, for rendering only.
	var ids := [8,9,9,50,157,158,161,174,197,198,200,202,227,237,237,238,240,243,261,271,
		289,298,298,314,333,336,410,411,422,436,475,527,540,546,549,558,558,573,604,635]
	var deck := ids.map(func(i):return cards[i-1].id)
	var list := preload("res://controls/story_deck.gd").new()
	if not list.configure({"starting_deck":deck,"equipped_deck":deck,"rewards":[]},cache,cards,Callable(),Callable()):
		quit(1)
		return
	list.mode = list.Screen.LIST
	digest.start(HashingContext.HASH_SHA256)
	for i in 14:
		list.side = int(i>=9 and i!=13)
		list.deck = deck.slice(int(i in [8,10,11]))
		list.trunk = [deck[0]] if list.deck.size()<40 else []
		list.start[list.side] = [0,0,1,6,12,19,28,32,0,0,0,0,0,0][i]
		list.cursor[list.side] = [0,1,8,13,19,26,35,39,0,0,0,7,7,0][i]
		list.beat = ([118,104,98,68,122,72,112,66,68,122,70,106,106,82][i]-64)/2
		list._rebuild()
		list.bar = list.cursor.duplicate()
		if i==13:
			list._inspect()
			list.since = 400
		list._draw([0,0,0,2,0,0,0,1,2,2,1,1,2,1][i])
		digest.update(list.raster.pixels.to_byte_array())
	verify(digest,"890906c04bbf0e4e92352cd318a3cafd312c5bec1f78fb1ae2f7c451efdbb385","inventory")

	list.mode = list.Screen.LIST
	list.since = 0
	digest.start(HashingContext.HASH_SHA256)
	for j in 7:
		list.beat = ([112,106,100,94,88,64,116][j]-64)/2
		list.side = int(j==5)
		list.cursor[list.side] = 0
		list.bar = list.cursor.duplicate()
		list._sort(0 if j==6 else j%5+1)
		if j==6:
			list._transfer(list._current())
			list._exit()
			list.shade = list.DARK
			list.box = true
		list._draw([2,0,1,0,0,1,0][j])
		digest.update(list.raster.pixels.to_byte_array())
	verify(digest,"e29c5eb8ce710561f8a03e538bd25a77f913c31ebf40dbe6fd65a66023925786","sorting and incomplete deck")
	list.free()
	if not failures:
		print("FM_INVENTORY_OK · 30 original frames")
	quit(int(failures>0))
