extends SceneTree

## The staged story: page turns against the captured fields of the original,
## then every scene, every hand-over and the ways in and out of a place.
const Frames = preload("res://tests/story_frames_smoke.gd")
var failures := 0
var fields := 0
var turns := 0
var links := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures<30:
			push_error("STORY STAGE: "+message)


func make(id: String, wanted := 0, more := {}) -> FMOpeningStory:
	for n in ([wanted] if wanted else [1,2,3,4,5]):
		var story := FMOpeningStory.new()
		story.staged = true
		var choices := []
		for i in n:
			choices.append({"id":"c%d" % i})
		var place := {"node":{"id":"native:story-v2:"+id},"profile_name":"A","available_choices":choices,"completed_nodes":[]}
		place.merge(more)
		if story.configure(OS.get_environment("FM_IMPORT_CACHE"),place) and not story.pages.is_empty():
			return story
		story.free()
	return null


# The same captures as in the frame test, but through the script's stage.
func captured() -> void:
	for id: String in Frames.TRANSITIONS:
		var data: Array = Frames.TRANSITIONS[id]
		var story := make(id,Frames.FRAMES[id][0])
		check(story!=null and data.size()==story.pages.size(),id+" does not open")
		if not story:
			continue
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		story.page = 0
		story._background()
		for p in data.size()-1:
			var trace: Array = data[p+1]
			story.blink_due = trace[1]-4+maxi(0,story.dialogue_tick)
			story.face_seed = trace[2]
			for press in 4:
				story._face_roll()
			story.shown = story.pages[p].length()
			story._accept()
			check(story.page==p+1 and story.stage!=null,"%s does not turn page %d" % [id,p])
			for tick in trace[0]:
				story._dialogue_at(tick)
				digest.update(story.raster.pixels.to_byte_array())
				fields += 1
		check(digest.finish().hex_encode()==data[0],id+" differs from the captured fields")
		story.free()


func finish(story: FMOpeningStory, label: String) -> void:
	for guard in 4:
		if not story.stage:
			break
		var stage := story.stage
		var end := stage.length
		check(end>0 and end<900,"%s takes %d fields" % [label,end])
		for tick in [0,1,2,3,int(end*.25),end>>1,int(end*.75),end-2,end-1]:
			if tick>=0 and tick<end and story.stage==stage:
				story._dialogue_at(tick)
				fields += 1
		if story.stage==stage:
			story._dialogue_at(end+1)
	check(story.stage==null,label+" does not end")


func agrees(story: FMOpeningStory, view: FMStoryStage.View, label: String) -> void:
	var rest := story._standing()
	check(view.place==rest.place and str(view.cast)==str(rest.cast) and (view.inset==rest.inset or story._pan_limit()>story.pan_time),
		"%s: the script leaves %s %s %d, the page shows %s %s %d" % [label,view.place,view.cast,view.inset,rest.place,rest.cast,rest.inset])


func scenes(ids: Array) -> Dictionary:
	var starts := {}
	for id: String in ids:
		var story := make(id)
		check(story!=null,id+" does not open")
		if not story:
			continue
		check(story.sources.size()==story.pages.size() and story.settings.size()==story.pages.size(),id+" loses count of its pages")
		if not starts.has(story._source(0)):
			starts[story._source(0)] = []
		starts[story._source(0)].append(id)
		story._arriving = false
		story._open_scene()
		if story.stage:
			var from := story.stage.standing()
			agrees(story,from,id+" opening")
		finish(story,id+" opening")
		for guard in 120:
			if story.page+1>=story.pages.size() or story.locked:
				break
			var last := story.page
			var label := "%s page %d" % [id,last]
			story.pan_time = maxi(story.pan_time,story._pan_limit())
			if story.page+1==story.seal_before:
				story._next_page(true)
				continue
			story.shown = 999
			if story._breaks():
				story.selected = 3 if story.page==story.shop_page else 0
				story._leave(func():
					story._next_page(true)
					story._open_scene())
			else:
				story._next_page()
			turns += 1
			if story.chamber_cut:
				# The valley walks; covered by its own test.
				story.chamber_cut = null
				continue
			if story.stage and not story.stage.after.is_valid():
				agrees(story,story.stage.standing(),label)
			finish(story,label)
			check(story.page==last+1 or story.page_routes.has(last),label+" does not turn")
		story.free()
	return starts


func hand_overs(ids: Array, starts: Dictionary) -> void:
	for id: String in ids:
		var story := make(id)
		if not story:
			continue
		story._arriving = false
		story.page = story.pages.size()-1
		story._background()
		for answer in maxi(1,story.choices.size()):
			var way := FMStoryScript.between(story.scene_code,story._source(story.page),-1,answer)
			for other: String in starts.get(way.next,[]):
				var next := make(other)
				next._background()
				story.selected = answer
				var label := "%s to %s" % [id,other]
				check(next.follow(story),label+" breaks off")
				links += 1
				if next.stage:
					agrees(next,next.stage.standing(),label)
				finish(next,label)
				next.free()
		story.free()


func plan(story: FMOpeningStory) -> Array:
	return story.stage.beats.map(func(b): return [b.kind,b.start]) if story.stage else []


# Changes filmed in the original: every step on its field, counted from the
# first change of the old text.
func filmed() -> void:
	var do := FMStoryStage.Do
	var story := make("chamber")
	story._arriving = false
	story._open_scene()
	check(plan(story)==[[do.LIGHTEN,0],[do.WALK_IN,48]] and story._delay==67,"the chamber opens with %s, %d" % [plan(story),story._delay])
	story.free()
	for film: Array in [
			# Simon leaves, the picture changes, he comes in.
			["listen4",-1,"chamber",[[do.DISSOLVE,0],[do.WALK_OUT,15],[do.WAIT,33],[do.DARKEN,36],[do.LIGHTEN,62],[do.WALK_IN,89]],108],
			# A startled face.
			["simon",-1,"escape",[[do.DISSOLVE,0],[do.POSE,15]],34],
			# Somebody else speaks from a small picture.
			["round13",56,"",[[do.DISSOLVE,0],[do.WAIT,15],[do.UNFOLD,17]],40],
			# A pause of twenty fields before the pose.
			["round14",11,"",[[do.DISSOLVE,0],[do.WAIT,15],[do.POSE,38]],57],
			# Years go by.
			["round15",1,"",[[do.DISSOLVE,0],[do.DARKEN,15],[do.LIGHTEN,83]],149],
			["festival",4,"",[[do.DISSOLVE,0],[do.DARKEN,15],[do.LIGHTEN,41],[do.UNFOLD,67]],90],
			# One small picture goes, another comes.
			["guards",4,"",[[do.DISSOLVE,0],[do.FOLD,15],[do.UNFOLD,37]],60],
			# Another place, without a fade of its own.
			["round15",2,"",[[do.DISSOLVE,0],[do.FOLD,15],[do.WAIT,37],[do.DARKEN,40],[do.LIGHTEN,66],[do.WALK_IN,93]],112],
			# Somebody melts away, somebody melts in.
			["round13",53,"",[[do.DISSOLVE,0],[do.MELT_OUT,15]],35],
			["round13",42,"",[[do.DISSOLVE,0],[do.FOLD,15],[do.MELT_IN,37],[do.WAIT,55],[do.UNFOLD,57]],80]]:
		story = make(film[0])
		story._arriving = false
		story.page = film[1] if film[1]>=0 else story.pages.size()-1
		story._background()
		var next := story
		if film[2]:
			next = make(film[2])
			check(next.follow(story),film[2]+" breaks off")
		else:
			story._next_page()
		check(plan(next)==film[3] and next._delay==film[4],"%s %d goes on with %s, %d" % [film[0],film[1],plan(next),next._delay])
		if next!=story:
			next.free()
		story.free()
	# At the old duel ground a friend comes in from the right.
	story = make("refuge",3,{"exploration":true,"arrival":3})
	story._arriving = false
	story.page = story.sources.find(0x1a9404)
	story._background()
	story._next_page()
	check(plan(story)==[[do.DISSOLVE,0],[do.FOLD,15],[do.WALK_IN,37],[do.WAIT,55],[do.WAIT,57]] and story._delay==60
		and story.stage.beats[2].from==160,"the friend comes with %s, %d" % [plan(story),story._delay])
	story.free()
	# Menus end at both ends.
	story = make("disobey")
	check(story._cast(0)[0][1]==1,"Simon is not startled")
	story.free()
	story = make("quick-game",2)
	story._arriving = false
	story.page = story.pages.size()-1
	story._background()
	story.shown = 999
	check(story._menu(),"no question")
	for step in [[-1,0],[1,1],[1,1],[-1,0]]:
		story._move_choice(step[0])
		check(story.selected==step[1],"moving %d leads to %d" % [step[0],story.selected])
	story.free()


func _init() -> void:
	var ids: Array = (FMOpeningStory.SCENES.keys()+FMCampaignPages.GROUPS.keys()).filter(func(id): return not id in ["prologue","city","temples"])
	captured()
	hand_overs(ids,scenes(ids))
	filmed()
	if failures:
		push_error("STORY STAGE FAILURES: %d" % failures)
	else:
		print("FM_STORY_STAGE_OK · %d scenes, %d page turns, %d hand-overs, %d fields" % [ids.size(),turns,links,fields])
	quit(1 if failures else 0)
