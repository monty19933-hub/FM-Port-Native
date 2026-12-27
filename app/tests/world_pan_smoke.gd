extends SceneTree

# ImageTexture.get_image() can return the initial texture in headless
# mode. Capture the exact image submitted to the renderer instead.
class MapProbe extends FMOpeningStory:
	var rendered: Image
	func _present_pan(frame: Image) -> void:
		rendered = frame
		super._present_pan(frame)


var committed := false
const EARLY := [
	"237bac9ff50e262c09d3029e0450de4a06cbd5be0bc528007f8dc1877b2ff3c0",
	"8eb759c50d49836e19bd4e02b9dadfb5d2f8947c4250d29da108b73692beaca8",
	"6214ad14c2d0840707ad4b717b9db11b835a58a2d38bc3c6f3c2c27e96e779fa",
	"f589bacf3c1b0d8f1ea49961af0571c65d45de836a52c4ef6a071b55bde6d1fd",
]


const STEPS := [
	[1,0,3,36],[0,1,2,6],[0,2,1,6],[2,0,0,24],[2,3,1,24],
	[3,2,0,42],[3,4,2,42],[4,3,3,6],[4,1,0,6],[1,4,1,36],
	[3,0,0,7],[0,3,1,25],[0,1,2,25],[1,0,3,43],
	[1,4,1,43],[4,1,0,25],[4,3,3,25],[3,4,2,7],
]


func verify_cursor(story: FMOpeningStory) -> bool:
	story.begin_city(true)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for j in 156:
		story._city_exit(j)
		if story.music_id()!=(12 if j<153 else -1):
			return false
		digest.update(story.raster.pixels.to_byte_array())
	if digest.finish().hex_encode()!="74ec0338446089f3314887e40fb04a66969a8e36c647e4bdf91350a4472a134b":
		push_error("Palace fade")
		return false
	story._city_exit(156)
	digest.start(HashingContext.HASH_SHA256)
	for j in 266:
		story._city_tick(j)
		if story.music_id()!=(-1 if j<28 else 10):
			return false
		digest.update(story.raster.pixels.to_byte_array())
	if digest.finish().hex_encode()!="d349789139a4446ad67c3aead1c621d9b4719122b09a58fe85817a27033e2936":
		push_error("City entrance")
		return false
	story._restart_location()
	story.selected = 0
	story._city_tick(38)
	Input.action_press("ui_right")
	story._move_city(1,38)
	digest.start(HashingContext.HASH_SHA256)
	for j in 40:
		story._city_tick(38+j)
		digest.update(story.raster.pixels.to_byte_array())
	Input.action_release("ui_right")
	if story.selected!=3 or digest.finish().hex_encode()!="5aca904a72136848b80b76e674edf58535fe1a0f7b087755d15e2fa0e40fe36f":
		push_error("Held right over the Plaza")
		return false
	digest.start(HashingContext.HASH_SHA256)
	for i in STEPS.size():
		if i==10:
			story._ruins()
		var step: Array = STEPS[i]
		story.selected = step[0]
		story._city_tick(step[3])
		var event := InputEventAction.new()
		event.pressed = true
		event.action = FMOpeningStory.DIRECTIONS[step[2]]
		story._unhandled_input(event)
		if story.selected!=step[1]:
			return false
		story._accept()
		if story.locked or story.travel or not story.city:
			return false
		for j in 40:
			story._city_tick(step[3]+j)
			digest.update(story.raster.pixels.to_byte_array())
	return digest.finish().hex_encode()=="72deda27861630fd7e7c60f109e8bb073eec1bb1bdd507f8f8a504de9798a2c4"


func verify_glory(story: FMOpeningStory) -> bool:
	# A distinct campaign scene: music_id also depends on scene_id.
	var state := {"node":{"id":"native:story-v2:temples"},"profile_name":"A",
		"world_cursor":3,"shrines_open":false,"exploration":true,"available_choices":range(8)}
	if not story.configure(OS.get_environment("FM_IMPORT_CACHE"),state):
		return false
	story.begin_city(false,true)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for field in 158:
		story._city_exit(field)
		if story.music_id()!=(13 if field<153 else -1):
			return false
		digest.update(story.raster.pixels.to_byte_array())
	story._city_exit(158)
	for tick in 81:
		story._city_tick(tick)
		if story.music_id()!=(-1 if tick<25 else 11):
			return false
		digest.update(story.raster.pixels.to_byte_array())
	if digest.finish().hex_encode()!="61da56d0d2f97122c54758cfdb3a20c1ec528e7dbc3db0e82d8b252d34e3d9ef":
		return false
	if story._world_target(0)!=5 or story._world_target(1)!=0:
		return false
	story._accept()
	if story.local_action!="world" or story.music_id()!=13:
		return false
	story.shown=999
	story._accept()
	if not story.temple_menu or story.selected!=3:
		return false
	return true


# Original US GPURAM, alternating buffers every two refreshes. Hash
# the 8 ring links and the Vast Shrine spur, both ways, in that order.
const OPEN_MAP := "887d6221fd40fc4414b3b4ce50f221806e7bf705ade1e956d417b5750c40f911"


func verify_open_map(story: FMOpeningStory) -> bool:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var frames := 0
	for k in 9:
		var a := k%8
		var b := (k+1)%8 if k!=8 else 8
		for reverse in [false,true]:
			story._show_world(b if reverse else a)
			var dest := a if reverse else b
			if dest not in story.city.links[story.selected]:
				return false
			for step in FMOpeningStory.WorldPan.Travel.route(story.selected,dest):
				story.city.paint_step(story.raster,step)
				digest.update(story.raster.pixels.to_byte_array())
				frames += 1
	return frames==374 and digest.finish().hex_encode()==OPEN_MAP


# Compare the projection rasters, then track every live step through arrival.
const METROPOLIS := [
	"f3c10aff89d2627ee17740139baa46894237b2d178a1f4b28d0441095c397213",
	"d67a6e88be7246e448c62837d86be9ab597917e4e39d8d2b38a68e154ec35cad",
]


func verify_metropolis(story: FMOpeningStory) -> bool:
	story.world_open = true
	story._show_world(0)
	for leg in 2:
		if leg==0:
			story._accept()
		else:
			var back := InputEventKey.new()
			back.keycode = KEY_Z
			back.pressed = true
			story._unhandled_input(back)
		if not story.travel:
			return false
		story._accept()
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		for step in story.travel.steps:
			story.city.paint_step(story.raster,step,story.selected)
			digest.update(story.raster.pixels.to_byte_array())
		if digest.finish().hex_encode()!=METROPOLIS[leg]:
			return false
		var last := -1
		var start := Time.get_ticks_msec()
		while story.travel:
			if committed or Time.get_ticks_msec()-start>15000:
				return false
			if last!=story.travel.shown:
				if last+1!=story.travel.shown:
					return false
				last += 1
			await process_frame
		if last!=22 or story.selected!=[3,0][leg] or story.temple_menu!=(leg==1):
			return false
	return true


# Reference: full viewport, one completed buffer per two display fields.
# Includes the junction ticks with the new label but no arrows.
# Start, input, ticks, final cursor, RGBA hash, shrines open.
const HELD := [
	[0,"ui_left",181,0,"7b4fcb3c3669a8860036b101eb7ca97528c335fa5f4e27389a2a7cb5e0d0c0f3",true],
	[0,"ui_right",181,0,"f1beb58914697978cc2c5797ad9193279df3b718692ff945c403fd1f3a5b68bc",true],
	[0,"vertical",33,0,"0e2f964fa25e59ebef89c99e4ff074e9b55f20ad2d6c98c58cf506c7f427d720",true],
	[0,"ui_left",116,5,"1f31bc5ed9a30ce39e3668d3b391f182c8b82721f050ae38700298eac5c824c3",false],
	[5,"ui_right",116,0,"e5b3fa7f1e70b4f9c318a05d2602fe768af52333101f5884320d9bf12111c64e",false],
	[0,"tap",56,1,"9e948d83cc6cf3e357f37c3fa691e46203bae2ffbcb45d5f159512bf90eb8a90",true],
	[-1,"ui_left",60,1,"8a0618dd60ab6c880ef0b04fb21912459b403a67f691d875905a1f5342c6d926",true],
	[0,"enter",60,3,"f34417e26d611ae8f7c60b50b1c5243d413f37bf06aa04330de44323b3344466",true],
	[0,"enter_left",60,0,"a1660685243aa5a31133932751befb9e5e8741e0f84638e5d4c61fa856b11618",true],
	[0,"enter_up",60,4,"819579abd642147edf47074a006e6388327d99c0e57abdc524522f09f286f7d6",true],
]


func verify_held(story: MapProbe) -> bool:
	story.set_process(false)
	story.world_open = true
	for row in HELD:
		story.shrines_open = row[5]
		if row[0]<0:
			story.ruins_place = 3
			story._ruins()
			story._start_travel(0,true)
		else:
			story._show_world(row[0])
			if row[1].begins_with("enter"):
				story._accept()
			else:
				var input := InputEventAction.new()
				input.pressed = true
				input.action = "ui_up" if row[1]=="vertical" else ("ui_left" if row[1]=="tap" else row[1])
				story._unhandled_input(input)
		if not story.travel:
			return false
		var keys: Array = {"enter":[],"enter_left":["ui_left"],"enter_up":["ui_up"],
			"tap":["ui_accept"],"vertical":["ui_up","ui_down"]}.get(row[1],[row[1]])
		for key in keys:
			Input.action_press(key)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		for tick in row[2]:
			story.rendered = null
			if tick>0:
				var pending := story.travel
				var previous := pending.shown if pending else -1
				var deadline := Time.get_ticks_msec()+15000
				story._process(2.0/FMRetailTitleScreen.PRESENTATION_FRAME_RATE)
				while pending and story.travel==pending and pending.shown==previous:
					if Time.get_ticks_msec()>deadline:
						for key in keys:
							Input.action_release(key)
						return false
					await process_frame
					story._process(0.0)
			var screen := story.rendered if story.rendered else story.raster.image()
			digest.update(screen.get_data())
		for key in keys:
			Input.action_release(key)
		var result := digest.finish().hex_encode()
		if story.selected!=row[3] or row[4]!=result:
			print("Held route ",row.slice(0,4)," ended at ",story.selected," hash ",result)
			return false
		story._cancel_travel()
	story._show_world(0)
	Input.action_press("ui_left")
	Input.action_press("ui_up")
	var to_spur := story._world_target()
	Input.action_press("ui_right")
	var to_ring := story._world_target()
	Input.action_release("ui_right")
	Input.action_release("ui_up")
	Input.action_release("ui_left")
	story.set_process(true)
	return to_spur==8 and to_ring==7


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var story := MapProbe.new()
	root.add_child(story)
	story.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not story.configure(OS.get_environment("FM_IMPORT_CACHE"),{"node":{"id":"native:story-v2:city"},"available_choices":range(5),"profile_name":"A"}):
		quit(1)
		return
	if not verify_cursor(story):
		push_error("City cursor mismatch")
		story.free()
		quit(10)
		return
	var arrival := FMOpeningStory.new()
	var correct := verify_glory(arrival)
	arrival.free()
	if not correct:
		push_error("Shrine of Glory return mismatch")
		story.free()
		quit(11)
		return
	if not verify_open_map(story):
		push_error("Open world travel mismatch")
		story.free()
		quit(8)
		return
	story.advance.connect(func(_id): committed = true)
	story._show_world(0)
	await process_frame
	var seen := 0
	var directions := ["left","right","up","down","right","left","left","left","right","right"]
	for index in directions.size():
		var direction: String = directions[index]
		if index==6:
			story.shrines_open = false
			story._show_world(0)
			story._move_world(7)
			if story.travel or story.city.links[0][1]!=-1:
				quit(6)
				return
		var from := story.selected
		var target: int = story.city.links[from][["left","right","up","down"].find(direction)]
		var input := InputEventAction.new()
		input.action = "ui_"+direction
		input.pressed = true
		var start := Time.get_ticks_msec()
		story._unhandled_input(input)
		if not story.travel or story.travel.target!=target:
			quit(2)
			return
		if index>=6:
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			for step in story.travel.steps:
				story.city.paint_step(story.raster,step)
				digest.update(story.raster.pixels.to_byte_array())
			if digest.finish().hex_encode()!=EARLY[index-6]:
				push_error("Early travel mismatch: %d to %d"%[from,target])
				story._cancel_travel()
				quit(7)
				return
			start = Time.get_ticks_msec()
		story._accept()
		var last := -1
		while story.travel:
			if Time.get_ticks_msec()-start>15000 or committed or story.selected!=from:
				quit(3)
				return
			if story.travel.shown!=last:
				seen += 1
				last = story.travel.shown
			await process_frame
		if story.selected!=target or story.world_place!=target or not story.temple_menu:
			quit(4)
			return
		print("Move ",from," to ",target," in ",Time.get_ticks_msec()-start,"ms; last: ",last)
	if not await verify_metropolis(story):
		push_error("Metropolis zoom or arrival mismatch")
		story.free()
		quit(9)
		return
	if not await verify_held(story):
		push_error("Held world travel mismatch")
		story.free()
		quit(11)
		return
	story._move_world(1)
	story.free()
	if seen==278 and not committed:
		print("FM_WORLD_PAN_OK · ",seen," steps + 46 zoom steps, 608 frame comparisons, 1182 city frames, 239 Glory frames, 923 held travel frames, locked confirmation, cancel on exit")
		quit()
	else:
		quit(5)
