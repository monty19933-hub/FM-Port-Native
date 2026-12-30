extends SceneTree

## Duels against the computer in the running game, played with buttons. The
## table must ask for exactly the chosen move, follow the computer from card
## to card, and end up with what the engine says. Starts them from the Studio
## with a sample pack, so that decks can be chosen. Isolated files only.
## -- --duels=12:3,7:4 --moves=40   (opponent:seed)
## With --calm the player holds the strongest monsters and never attacks, so
## that the computer's field fills up and it has to give up a monster.
const RATE := FMRetailTitleScreen.PRESENTATION_FRAME_RATE
const Player := preload("res://tests/table_player.gd")
## Kinds of cards a deck needs so that every part of the table comes up.
const SPECIAL := [301,302,657,657,658,330,334,336,337,340,345,348,681,683,684,686,672,690]
var app
var table: FMSoloScreen
var player := Player.new()
var rng := RandomNumberGenerator.new()
var failures := 0
var done := {}
var scenes := {}
var watched := Watch.new()
var calm := false
var given_up := 0
var shutters := 0


## Everything the engine or a script complains about.
class Watch extends Logger:
	var said := PackedStringArray()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		said.append("%s:%d %s %s"%[file,line,code,rationale])


func _initialize() -> void:
	call_deferred("_run")


class Calm extends "res://tests/table_player.gd":
	var pondered := 0

	func waits() -> bool:
		if table is FMSoloScreen and table._pondered:
			pondered += 1
		return super()

	func choices() -> Array:
		var list: Array = super()
		var calm := list.filter(func(id: String) -> bool: return not id.get_slice(":",0) in ["attack","activate","chain"])
		return calm if not calm.is_empty() else list


func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		printerr("SOLO: "+message)
	return ok


func watch(clip: Dictionary) -> void:
	var title := str(clip.get("scene",clip.kind))
	scenes[title] = scenes.get(title,0)+1
	if calm and title=="gather" and table.mover==1:
		var gives_up: bool = str(app.current_duel.opponent_actions[table.at].id).begins_with("cpu-replace")
		check(player.pondered==(FMSoloScreen.PONDERS if gives_up else 0),"%s fields before %s"%[player.pondered,table.moves[table.at].id])
		given_up += int(gives_up)
		player.pondered = 0
	if clip.has("shut"):
		shutter(clip)
	for part in [rng.randf(),rng.randf()]:
		var k := int(part*(int(clip.get("length",2))-1))
		match clip.kind:
			"table","battle": check(table.raster.clash(clip,k)!=null,"no picture of "+title)
			"merge": check(table.raster.merge(table.state,table.merge_order,table.merge_steps,maxi(38,k),table.merge_duration)!=null,"no picture of a merge")


# The way into a battle in 3D: the picture goes dark from its edges to the
# middle, and the music goes with it.
func shutter(clip: Dictionary) -> void:
	shutters += 1
	var start := int(clip.shut)
	check(table.clips.size()>1 and table.clips[1].kind=="model","no battle in 3D after the shutter")
	check(int(clip.length)==start+table.raster.SHUT,"the shutter takes %d fields"%(int(clip.length)-start))
	table.raster.clash(clip,start)
	var bright: PackedInt32Array = table.raster.pixels.duplicate()
	for step: int in [7,8,20,34,int(clip.length)-1-start]:
		table.raster.clash(clip,start+step)
		var wrong := 0
		for y in range(0,240,4):
			var level := clampi(step-7-mini(y/8,29-y/8),0,31)
			for x in range(0,320,8):
				var was := bright[320*y+x]
				var now := table.raster.pixels[320*y+x]
				for shift: int in [0,5,10]:
					wrong += int((now>>shift)&31!=maxi(0,((was>>shift)&31)-level))
		check(wrong==0,"%d wrong points at field %d of the shutter"%[wrong,step])
	var tick := table.tick
	for step: int in [0,table.raster.HUSHED-1,table.raster.HUSHED]:
		table.tick = start+step
		check(table.hushed()==(step==table.raster.HUSHED),"the music at field %d of the shutter"%step)
	table.tick = tick


func deck(custom: String) -> Array:
	if calm:
		var strong := []
		for number in range(1,723):
			var card: Dictionary = app.studio._lookup("retail:%04d"%number)
			if card.get("kind","")=="monster":
				strong.append([mini(int(card.attack),int(card.defense)),"retail:%04d"%number])
		strong.sort_custom(func(a: Array, b: Array) -> bool: return a[0]>b[0] or a[0]==b[0] and a[1]<b[1])
		return range(40).map(func(i: int) -> String: return strong[i/3][1])
	var ids := [custom]
	for number in SPECIAL:
		ids.append("retail:%04d"%number)
	var next := 20
	while ids.size()<40:
		next += 9
		if app.studio._lookup("retail:%04d"%next).get("kind","")=="monster":
			ids.append("retail:%04d"%next)
	return ids


# The table shows what the engine says, each monster on a space of its own.
func compare(id: String) -> void:
	var told: Dictionary = app.current_duel.state
	for side in 2:
		var seen: Dictionary = table.facts.players[side]
		var real: Dictionary = told.players[side]
		var names := func(cards: Array) -> Array: return cards.map(func(card: Variant) -> String: return "" if card==null else str(card.get("id","hidden")))
		check(names.call(seen.back_row)==names.call(real.back_row),"%s: another back row"%id)
		check(names.call(seen.field.map(func(item: Dictionary) -> Dictionary: return item.card))==names.call(real.field.map(func(item: Dictionary) -> Dictionary: return item.card)),"%s: other monsters"%id)
		check(int(seen.life_points)==int(real.life_points),"%s: other life points"%id)
		var row: Array = table.spaces[int(real.index)]
		var unique := {}
		for space in row:
			unique[space] = true
			check(space>=0 and space<5,"%s: space %s"%[id,space])
		check(row.size()==real.field.size() and unique.size()==row.size(),"%s: %d monsters on spaces %s"%[id,real.field.size(),row])


func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		table._input(event)
	player.settle()


func click(spot: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = spot/Vector2(320,240)*table.size
	table._gui_input(event)
	for n in 40:
		if table.keys.is_empty():
			break
		table._process(1.0/RATE)
	player.settle()


# Keys and the mouse, which the original does not have.
func controls() -> void:
	player.asked.clear()
	click(Vector2(14+2*60+20,170))
	check(table.selected==2,"a click did not choose the third card")
	click(Vector2(14+2*60+20,170),MOUSE_BUTTON_RIGHT)
	check(table.phase=="card","a right click did not show the card but "+table.phase)
	click(Vector2(100,100))
	check(table.phase=="hand","a click did not leave the card but "+table.phase)
	click(Vector2(14+2*60+20,170))
	check(table.phase=="turn","a click did not raise the card but "+table.phase)
	var front := table.face_up
	click(Vector2(30,100))
	check(table.phase=="turn" and table.face_up!=front,"a click did not turn the card")
	key(KEY_C)
	key(KEY_Z)
	check(table.phase=="hand","the card did not go back but "+table.phase)
	key(KEY_I)
	check(table.phase=="card","I did not show the card")
	key(KEY_Z)
	for index in table.facts.players[0].hand.size():
		if table.arena.prepare(app.cache_dir,[table._number(table.state.players[0].hand[index])]):
			player.to_card(index)
			table.handle(0,"r2",true)
			check(table.phase=="preview","no model of a monster but "+table.phase)
			for button in ["left","up","down","cross","circle"]:
				table.handle(0,button,true)
				table._process(1.0/RATE)
			check(table.phase=="hand","the model did not go away but "+table.phase)
			break
	key(KEY_TAB)
	check(not table.visible and app.command_panel.visible,"no list of commands")
	app._toggle_commands(false)
	check(table.visible and table.phase=="hand","the list of commands did not lead back")
	check(player.asked.is_empty(),"looking around played something")


func play(opponent: int, seed: int, moves: int, manifest: String, cards: Array) -> void:
	rng.seed = seed
	var session: String = app.studio.scratch.path_join("solo-%d-%d.fmtest"%[opponent,seed])
	app._start_test(manifest,session,"retail:duelist:%02d"%opponent,"free",seed,cards)
	table = app.native_table as FMSoloScreen
	if not check(table!=null and table.visible,"no duel table"):
		return
	table.set_process(false)
	player.sit(table)
	player.rng = rng
	player.watch = watch
	# Every other duel is played by someone in a hurry.
	player.quick = seed%2==0
	player.battles = 0 if calm else 1
	await process_frame
	await process_frame
	player.settle()
	controls()
	for move in moves:
		if app.current_duel.get("result")!=null or failures>8:
			break
		var list := player.choices()
		if list.is_empty():
			list = ["end"] if table.facts.played else []
		if not check(not list.is_empty(),"nothing to choose"):
			break
		var id: String = list[rng.randi()%list.size()]
		if id=="end" or move%5==0:
			await process_frame
		player.perform(id)
		done[id.get_slice(":",0)] = done.get(id.get_slice(":",0),0)+1
		for problem in player.problems:
			check(false,"%s: %s"%[id,problem])
		player.problems.clear()
		if not check(player.asked==[id],"opponent %d seed %d move %d: %s was asked as %s in %s"%[opponent,seed,move,id,player.asked,table.phase]):
			break
		compare(id)
		for action in app.current_duel.get("opponent_actions",[]):
			var kind := "computer "+str(action.id if action is Dictionary else action).get_slice(":",0)
			done[kind] = done.get(kind,0)+1
		table._refresh()
	if app.current_duel.get("result")!=null:
		check(table.phase=="over" and not table.locked(),"the duel did not end but "+table.phase)
		check(app.find_child("FreeDuelReport",true,false)!=null,"no results")
		done["result"] = done.get("result",0)+1
	print("opponent %d seed %d: turn %d, life points %s"%[opponent,seed,int(app.current_duel.state.turn),app.current_duel.state.players.map(func(p: Dictionary) -> int: return int(p.life_points))])
	app._show_studio()
	await process_frame


func _run() -> void:
	OS.add_logger(watched)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.sound.muted = true
	app._show_studio()
	var ready: bool = app.studio.open_pack(ProjectSettings.globalize_path("res://").path_join("../samples/Asterion-Wayfinder.fmpack").simplify_path()) and app.studio._prepare()
	if not check(ready,"no sample pack"):
		quit(1)
		return
	var manifest: String = app.studio._write_manifest(app.studio.pack)
	var duels := ["12:3","30:4"]
	var moves := 40
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--duels="):
			duels = Array(argument.trim_prefix("--duels=").split(","))
		elif argument.begins_with("--moves="):
			moves = int(argument.trim_prefix("--moves="))
		elif argument=="--calm":
			calm = true
			player = Calm.new()
			player.stride = 0
	var cards := deck(app.studio.pack.cards[0].id)
	for pair in duels:
		await play(int(str(pair).get_slice(":",0)),int(str(pair).get_slice(":",1)),moves,manifest,cards)
	if calm:
		check(given_up>0,"the computer gave up no monster")
		print("given up ",given_up)
	else:
		print("battles in 3D ",shutters)
		check(shutters>0,"no battle in 3D")
	print("moves ",done)
	print("scenes ",scenes)
	for complaint in watched.said:
		check(false,complaint)
	OS.remove_logger(watched)
	app.queue_free()
	await process_frame
	await process_frame
	if failures==0:
		print("FM_SOLO_OK")
	quit(0 if failures==0 else 1)
