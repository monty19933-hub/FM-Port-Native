extends SceneTree

## The two signs, the opening movie and the title that waits for START. Needs
## FM_CACHE, the fm-import helper and a writable FM_TEST_OUTPUT_DIR.
var app
var failures := 0
var cache := OS.get_environment("FM_CACHE")
var ended := []


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
	return ok


func until(ready: Callable, label: String, limit := 20.0) -> bool:
	var end := Time.get_ticks_msec()+int(limit*1000)
	while not ready.call():
		if Time.get_ticks_msec()>end:
			return check(false,label)
		await process_frame
	return true


func press(index: int) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func title() -> FMRetailTitleScreen:
	return app.find_child("NativeExactRetailTitle",true,false)


func movie() -> FMOpeningMovie:
	return app.find_child("OpeningMovie",true,false)


## Mean level of a picture, 0 to 255.
static func level(image: Image) -> float:
	var small: Image = image.duplicate()
	small.convert(Image.FORMAT_RGB8)
	var sum := 0
	for byte in small.get_data():
		sum += byte
	return sum/float(small.get_width()*small.get_height()*3)


func _signs(page: FMOpeningMovie) -> void:
	# What each field shows.
	var order := []
	for field in FMOpeningMovie.LEAVES+FMOpeningMovie.DARK+5:
		var now := FMOpeningMovie.scene(field)
		if order.is_empty() or order[-1]!=now:
			order.append(now)
	check(order.size()==58 and order[0]==[] and order[1]==["in",1] and order[20]==["in",20] and order[21]==["mix",1]
			and order[36]==["mix",16] and order[37]==["out",1] and order[56]==["out",20] and order[57]==[],"sign order %d"%order.size())
	await until(func(): return WorkerThreadPool.is_task_completed(page.tasks[0]),"the signs are never drawn")
	var missing := order.filter(func(scene): return scene and not page.frames.has(scene))
	check(missing.is_empty(),"sign pictures missing: %s"%str(missing))
	check(level(page.frames[["in",1]])==0 and level(page.frames[["out",20]])<9,"the signs start or end lit")
	var last := -1.0
	for n in range(1,21):
		var now := level(page.frames[["in",n]])
		check(now>=last,"the first sign does not light up steadily")
		last = now
	check(level(page.frames[["in",20]])>150 and level(page.frames[["mix",16]])>150,"a sign is dark")
	check(page.frames[["in",20]].get_data()!=page.frames[["mix",16]].get_data(),"both signs are the same")


func _run() -> void:
	root.size = Vector2i(960,720)
	AudioServer.set_bus_mute(0,true)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(title()!=null and movie()==null,"a scene in another tree must start at the title")
	check(FMOpeningMovie.picture_at(0.0)<0 and FMOpeningMovie.picture_at(1/15.0+0.001)==0 and FMOpeningMovie.picture_at(20.0)==299,"picture clock")

	# Signs, movie, white flash and title.
	app.opens_with_movie = true
	check(app._show_opening(true),"no opening for this import")
	var page := movie()
	page.finished.connect(func(skipped: bool): ended.append(skipped))
	await _signs(page)
	await until(func(): return page.part==FMOpeningMovie.Part.SIGNS and page.display.visible,"the first sign does not appear")
	await press(JOY_BUTTON_A)
	check(page.part==FMOpeningMovie.Part.SIGNS,"Cross must not leave the signs")
	page.clock = FMOpeningMovie.LEAVES+FMOpeningMovie.DARK-3
	await until(func(): return page.part==FMOpeningMovie.Part.MOVIE,"the movie does not begin")
	var size := FMOpeningMovie.PICTURE
	check(page.pictures.size()==303*size,"movie pictures")
	check(page.track and absf(page.track.get_length()-20.12)<0.01 and page.player.playing,"movie sound")
	await until(func(): return page.shown>=2,"the movie stands still")
	check(absf(page.player.get_playback_position()-page.clock)<0.2,"sound and picture run apart")
	check(level(page._developed(2))<2,"the movie starts dark")
	check(level(page._developed(302))>250,"the movie ends white")
	var busy := level(page._developed(150))
	check(busy>5 and busy<250,"an empty picture in the middle")
	page.clock = FMOpeningMovie.LENGTH-0.05
	await until(func(): return title()!=null,"no title after the movie")
	check(ended==[false],"the movie did not end by itself")
	check(title().find_child("Flash",true,false)!=null and not FMPageCurtain.over(title()),"the title must come out of the white")
	await until(func(): return title().find_child("Flash",true,false)==null,"the white stays")

	# Nobody presses START: the title goes dark and the movie returns alone.
	title()._prompt_elapsed = (FMRetailTitleScreen.PATIENCE-10)/FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	check(FMPageCurtain.over(title())==null,"the title leaves too early")
	await until(func(): return title()==null or FMPageCurtain.over(title()),"the title never goes dark")
	await press(JOY_BUTTON_START)
	await until(func(): return movie()!=null,"the movie does not come back")
	page = movie()
	page.finished.connect(func(skipped: bool): ended.append(skipped))
	check(not page.signs,"the signs came back too")
	await until(func(): return page.part==FMOpeningMovie.Part.MOVIE and page.shown>=0,"the second movie does not begin")

	# START leaves the movie. The title then opens like a page of the menu.
	await press(JOY_BUTTON_START)
	await until(func(): return title()!=null,"START does not leave the movie")
	check(ended==[false,true],"START did not count as a skip")
	check(FMPageCurtain.over(title())!=null and not title()._start_requested,"the title must open in bands and wait for START")
	await until(func(): return FMPageCurtain.over(title())==null,"the bands stay")
	await press(JOY_BUTTON_START)
	await until(func(): return app.find_child("NativeRetailMainMenuScreen",true,false)!=null,"START does not open the menu")

	# Nothing of the movie stays behind, and an import without it is no error.
	var folder := cache.get_base_dir().path_join("music-v1")
	for file in DirAccess.get_files_at(folder):
		check(not file.begins_with("opening-%d-"%OS.get_process_id()),"left behind: "+file)
	var empty := FMOpeningMovie.new()
	check(not empty.configure(OS.get_environment("FM_TEST_OUTPUT_DIR"),app._find_importer()),"an empty import has a movie")
	empty.free()
	var broken := FMOpeningMovie.new()
	broken.configure(cache,OS.get_environment("FM_TEST_OUTPUT_DIR").path_join("no-such-helper"),false)
	broken.finished.connect(func(skipped: bool): ended.append(skipped))
	root.add_child(broken)
	await until(func(): return ended.size()==3,"without a helper the opening must end")
	broken.queue_free()
	await process_frame
	app.queue_free()
	await process_frame
	await process_frame
	if failures==0:
		print("FM_OPENING_OK · both signs · 303 pictures · title loop")
	quit(0 if failures==0 else 1)
