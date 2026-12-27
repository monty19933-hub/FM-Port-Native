class_name FMOpeningStory
extends TextureRect

## SLUS script pointers, not copied dialogue. A scene is a set of pages ending
## at a saved decision. Character pages and CLUTs are from the private WA file.
signal advance(id: String)
signal deck_requested
signal return_requested
signal save_requested
const SLUS_SHA := "84a54ed74f3d0edd6d81380839f7e4ef5bfb21ecea18be9a062bd6bfa5a45c88"
const ALPHABET := " etaoinsrhl.dumcgywfpbk!AvI'TSM,DOWHYER<>GLCNB?P-FzKjUxq0V2J#1QZ"
const SCENES := {
	"prologue":[0,0x1a1a8f,0x1a1a9d,0x1a1ab6,0x1a1af5,0x1a1b01],
	"simon":[1,0x1a1b2a,0x1a1b6a,0x1a1bb4,0x1a1bed],
	"listen1":[1,0x1a1c0f,0x1a1c5d],
	"listen2":[1,0x1a1c7f,0x1a1cda],
	"listen3":[1,0x1a1cfc,0x1a1d4f],
	"listen4":[1,0x1a1d71,0x1a1da9],
	"chamber":[10,0x1a4c75],
	"invasion":[11,0x1a4cba,0x1a4cff,0x1a4d24,0x1a4d5d,0x1a4da7,0x1a4db7,0x1a4e17,0x1a4e39,0x1a4e60],
	"hall":[8,0x1a4eae,0x1a4ec9,0x1a4efa,0x1a4f24,0x1a4f30,0x1a4f6c,0x1a4f80,0x1a4fb4,0x1a4fdf,0x1a5047,0x1a5068],
	"power":[12,0x1a50ad],
	"servant":[9,0x1a50f1,0x1a50f7,0x1a5103,0x1a5131],
	"guards":[13,0x1a5180,0x1a518c,0x1a51ce,0x1a51f7,0x1a5221,0x1a5238,0x1a524a],
	"seto":[6,0x1a5272,0x1a5288,0x1a52ba,0x1a52f8,0x1a530f,0x1a5367,0x1a538f,0x1a53c6,0x1a53ed],
	"refuse":[6,0x1a5419,0x1a5454,0x1a5468],
	"tell":[6,0x1a5403,0x1a5454,0x1a5468],
	"puzzle":[14,0x1a547f,0x1a54ad,0x1a54ce],
	"flight":[7,0x1a54f1,0x1a553c,0x1a5580,0x1a55cd,0x1a560a,0x1a5668,0x1a56b8,0x1a56eb,0x1a5709,0x1a571f],
	"stay":[7,0x1a573f,0x1a576a],
	"heishin":[8,0x1a578e,0x1a57a9,0x1a57d9,0x1a57ef,0x1a581a,0x1a584e,0x1a5888,0x1a58ac,0x1a5913],
	"pass":[8,0x1a5970,0x1a5997,0x1a59d7,0x1a59ff],
	"face":[8,0x1a592a],
	"escape":[1,0x1a1de1,0x1a1dfb],
	"city":[-1,0x1c9662,0x1c9694],
	"plaza":[15,0x1a3f86,0x1a3fb7],
	"plaza-live":[15,0x1a403e,0x1a405e],
	"plaza-over":[15,0x1a3fdb,0x1a4015],
	"shop":[16,0x1a4c24],
	"shrine":[17,0x1a4a74,0x1a4ac8],
	"shatter":[8,0x1a5a13,0x1a5a39,0x1a5ab1,0x1a5ada,0x1a5b06,0x1a5b3d,0x1a5b72,0x1a5b8a,0x1a5bb0],
	"plead":[7,0x1a5c0a,0x1a5c25,0x1a5c3b],
	"sleep":[18,0x1a5cb2,0x1a5cf5,0x1a5d2f,0x1a5d80,0x1a5dcd,0x1a5e22,0x1a5e79,0x1a5ea3,0x1a5ee8,0x1a5f3c],
	"wake":[18,0x1a5f82,0x1a5f8d,0x1a5fb8,0x1a5fd4,0x1a5fee,0x1a6031,0x1a604e,0x1a6083,0x1a60bf],
	"tournament":[18,0x1a60f7,0x1a6142,0x1a61ac,0x1a61df,0x1a6201,0x1a623a,0x1a6296,0x1a62d3,0x1a62e6,0x1a6305,0x1a6340,0x1a637c,0x1a63c5,0x1a63fc,0x1a641a,0x1a6455,0x1a649e],
	"round9":[18,0x1a657d,0x1a65ac,0x1a65c6],
	"round10":[18,0x1a66cd],"round11":[18,0x1a688b],"round12":[18,0x1a69dd],
	"round13":[18,0x1a76ce],"round14":[18,0x1a7979],"round15":[18,0x1a7c1d],
	"round16":[18,0x1a7dbd],"round17":[18,0x1a7fa3,0x1a7fca,0x1a8017,0x1a803e],
	"ruins":[18,0x1a860b],
	"labyrinth":[18,0x1ae948,0x1ac2c8],
	"epilogue":[18,0x1b01e4,0x1b02aa],
	"palace":[1,0x1a1e11,0x1a1e30,0x1a1e6a,0x1a1e9c,0x1a1ebe,0x1a1ee9,0x1a1f16],
	"challenge":[1,0x1a1f2a,0x1a1f5d,0x1a1f91],
	"simonwin":[1,0x1a2085,0x1a2090,0x1a20cc],
	"teana":[2,0x1a25a5,0x1a25c7,0x1a2602,0x1a2616],
	"goodbye":[2,0x1a2649],
	"return":[2,0x1a2679,0x1a268f],
	"v1":[3,0x1a2737,0x1a2777,0x1a27b1,0x1a27c3,0x1a27e4],
	"v2":[4,0x1a2913,0x1a293e,0x1a296b,0x1a2993,0x1a29ce],
	"v3":[5,0x1a2b11,0x1a2b44,0x1a2b69],
	"ready1":[2,0x1a2d7f], "ready2":[3,0x1a2ea0], "ready3":[4,0x1a2f34], "ready4":[5,0x1a2fe6],
	"won1":[2,0x1a2dbb,0x1a2ddf,0x1a2e14],
	"won2":[3,0x1a2ebe,0x1a2eee],
	"won3":[4,0x1a2f57,0x1a2f81],
	"won4":[5,0x1a3009,0x1a3022,0x1a304c],
	"festival":[2,0x1a2c5f,0x1a2ca5,0x1a2cc2]
}
const PORTRAITS := [
	[0x1dc0000,[[72,50,0,128,128,128],[64,18,0,0,80,32],[16,82,64,32,56,96],[56,50,104,0,16,32],[72,90,0,64,64,24]]],
	[0x1dc0000,[[72,50,128,128,128,128],[64,18,128,0,80,32],[16,82,192,32,56,96],[56,50,232,0,16,32],[72,90,128,64,64,24]]],
	[0x1df2000,[[48,50,128,0,128,128],[48,2,0,128,104,48],[32,90,104,168,16,88],[72,58,0,64,64,32],[96,90,64,48,16,16]]],
	[0x21da000,[[24,58,0,0,128,64],[72,122,0,64,128,64],[64,10,32,136,80,48],[0,114,48,184,72,72],[72,58,176,48,64,24],[80,82,128,64,48,32]]],
	[0x21f3000,[[16,122,64,200,48,56],[64,114,0,64,128,64],[56,10,32,128,96,48],[64,58,112,192,8,32],[136,58,112,224,8,32],[120,82,16,0,16,32],[72,82,0,0,16,32],[88,106,0,32,32,8],[72,58,0,224,64,24],[88,82,0,128,32,24]]],
	[0x220c000,[[8,106,48,176,64,80],[80,42,80,136,48,16],[136,106,64,48,64,80],[128,106,56,48,8,40],[72,106,0,48,56,8],[72,114,0,56,8,32],[72,146,0,88,64,40],[56,58,24,0,16,48],[136,58,104,0,24,48],[72,58,40,0,64,48],[80,114,0,128,48,32]]],
	[0x1e0b000,[[112,130,128,80,128,48],[48,10,8,80,120,40],[72,-6,0,176,72,16],[48,106,136,56,120,24],[112,90,216,40,40,16],[56,90,168,40,40,16],[48,50,136,0,120,16],[136,66,232,16,24,24],[56,66,208,16,16,24],[0,122,128,200,112,56],[72,66,0,48,64,24],[96,90,64,0,24,16]]],
	[0x1ea1000,[[72,98,0,176,128,80],[56,50,0,128,104,48],[64,18,48,0,80,32],[16,98,64,48,56,80],[80,90,0,0,48,32]]],
	[0x1e56000,[[-16,114,0,48,112,32],[128,42,112,104,16,8],[64,42,96,104,16,8],[216,58,96,96,32,8],[56,66,96,0,24,16],[40,-6,0,176,128,16],[48,10,0,192,128,16],[56,26,24,208,104,16],[-24,98,0,224,112,16],[-16,162,0,240,112,8],[128,66,88,144,40,32],[64,50,48,128,80,16],[40,82,48,144,40,16],[-24,82,96,80,32,16],[-16,146,128,0,112,16],[200,66,216,16,40,32],[112,98,136,48,120,32],[112,130,144,80,112,24],[96,154,128,104,128,16],[40,10,240,0,8,16],[80,42,0,128,48,16],[80,66,0,0,48,32],[88,98,0,32,32,16],[96,114,0,80,16,40]]],
	[0x1e88000,[[48,50,0,128,128,128],[32,82,104,32,16,96],[56,10,0,72,96,40],[72,66,0,48,64,24],[96,90,64,48,16,16]]],
]
const SCENERY := [[0,0,0,0,128,128],[128,0,128,0,128,128],[0,128,0,128,128,32],[128,128,128,128,128,32],[256,0,128,160,64,80],[256,80,192,160,64,80]]

var raster := FMDuelRaster.new()
const Prologue := preload("res://controls/story_prologue.gd")
var prologue: Prologue
const ChamberCut := preload("res://controls/story_chamber.gd")
var chamber_cut: ChamberCut
var pages: Array[String] = []
var page := 0
var choices: Array
var selected := 0
var scene_id := ""
var speaker_insets := {}
# Local FB choices jump within the introduction, never to engine nodes.
var page_routes := {}
var seal_before := -1
var seal_time := -1.0
var seal_tick := -1
var seal_layers := {}
var actor := 0
var elapsed := 0.0
var dialogue_tick := -1
var dialogue_age := -1
var outgoing := -1
var blink_due := 150
# Local copy of the 8008e590 sequence. The field loop consumes
# one entry, with one extra draw per completed blink (8003b3d4).
var face_seed := 1
var prompt_frame := 0
var shown := 0
var backdrop := PackedInt32Array()
var locked := false
var city: FMCityMap
var _city_from := -1
var _city_start := 0
var _arrow_start := 0
var _iris_city := false
var _palace := PackedInt32Array()
var _palace_tick := -1
var _city_quiet := false
var sound: FMDiscAudio
var settings: Array[Vector2i] = []
var temple_menu := false
var guest_menu := false
var result_rows: Array[String] = []
var result_y := 174
var _result := []
const Results := preload("res://controls/duel_results.gd")
const WonCards := preload("res://controls/won_cards.gd")
var report: Results
const ReportQueue := preload("res://controls/results_queue.gd")
var report_queue: ReportQueue
var shop_page := -1
var shop_rows := ""
var shop := preload("res://controls/story_shop.gd").new()
const BREAKS := {
	0x1a6504:0x1a6543, 0x1a667f:0x1a66a1, 0x1a683e:0x1a685f, 0x1a6994:0x1a69b1,
	0x1a6afd:0x1a6b34, 0x1a7926:0x1a794d, 0x1a7bc5:0x1a7bec, 0x1a7d5c:0x1a7d91, 0x1a7f32:0x1a7f63
}

var ruins_place := 1
var illustrations := {}
var return_to_ruins := false
# Indices into the existing story-v2 choices. Metropolis and Glory
# open local scenes and don't commit a new campaign checkpoint.
const WORLD_CHOICES := [-1,4,2,-1,0,7,3,1,5]
var local_action := ""
const WorldPan := preload("res://controls/world_pan.gd")
var travel: WorldPan
var world_place := 0
var parent_choices: Array = []

var world_open := false
var shrines_open := true
var refuge_resume := false
var exploration := false
var destinations := {}
var greeted_shop := false
var menu_time := 0.0
## The bar of every question follows one clock that never starts over.
static var pulse := 0.0
var pan_time := 0.0
var council_layers := {}
var chamber_light := preload("res://controls/story_light.gd").new()
var pan_tick := -1
var scene_code := PackedByteArray()
var map_profile := ""
## Play what the original shows between pages and places. Without it every
## change is immediate, which the tests that only follow the story rely on.
var staged := false
var stage: FMStoryStage
## The file offset of each page's text, or -1.
var sources: Array[int] = []
## Set while the picture goes dark at the end of a scene.
var parting := false
var _delay := -1
var _arriving := false
var _rest: Array[PackedInt32Array] = []
var _carried := []
var _carried_for := ""
# The next place's music waits until its picture appears.
var _hush := false
# [location, character] in the scenes up to the prince's escape. Their
# pictures were drawn with the character in them.
const EARLY := {1:[0,0],2:[1,2],3:[1,42],4:[1,43],5:[1,44],6:[5,3],7:[5,9],8:[5,6],9:[4,8],10:[4,0],
	11:[-12,-1],12:[-1,-1],13:[-1,-1],14:[-1,-1],15:[35,-1],16:[3,7],17:[2,5]}


## `cards` finds a card by its id and shows what was won. Without it the
## pages are the original's, with the rank and one prize.
func configure_report(cache: String, duel: Dictionary, cards := Callable()) -> bool:
	if not duel.get("result") is Dictionary or int(duel.result.get("winner",-1)) not in [0,1] or not duel.result.has("star_chips"):
		return false
	if not duel.state.players[0].has("statistics") or not raster.open(cache):
		return false
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scene_id = "result"
	pages = [""]
	choices = [{"id":"continue"}]
	report = WonCards.new() if cards.is_valid() else Results.new()
	report.setup(raster,duel)
	if cards.is_valid():
		report.collect(cards)
	_turn_report(0)
	return true


func _turn_report(direction: int) -> void:
	if direction!=0 and sound:
		sound.cue("move")
	report.turn(direction)
	_draw_report()


func _draw_report() -> void:
	report.draw()
	FMHdView.put(self,raster.image())


func configure_result(cache: String, campaign: Dictionary, lookup: Callable) -> bool:
	var file := cache.path_join("files/SLUS_014.11")
	if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=SLUS_SHA or not raster.open(cache):
		return false
	var code := FileAccess.get_file_as_bytes(file)
	choices = campaign.available_choices.duplicate()
	if choices.is_empty() or choices.size()>2:
		return false
	_result = [cache,campaign,lookup]
	var summary: Dictionary = campaign.last_duel_result
	scene_id = "result"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var won: bool = summary.winner==0
	var left := 158
	if won:
		raster._board(false)
		if raster.hd:
			raster.hd.dim(0.25)
		for i in raster.pixels.size():
			raster.pixels[i] = (raster.pixels[i]>>2)&0x1ce7
		if not summary.reward_card_id.is_empty():
			var card: Dictionary = lookup.call(summary.reward_card_id)
			if not card.is_empty():
				raster._full(card)
		raster.text(_decode(code,0x1a19ef,"").get_slice("\n",0),left,32)
		raster.text(_decode(code,0x1a10db,"")+"  "+str(campaign.profile_name),left,60,20)
		raster.text(_decode(code,0x1a0d6c,"")+"  "+str(int(summary.turns)),left,82)
		var prize := str(summary.reward_name)
		if summary.get("rewards",[]).size()>1:
			raster.text("CARDS WON  %d"%summary.rewards.size(),left,104)
		raster.text(prize.left(19),left,133)
		raster.text(prize.substr(19),left,146,19)
		result_y = 177
	else:
		# GAME OVER, split across three 128-pixel strips in the WA archive.
		raster.clear()
		if campaign.node.id!="native:story-v2:duel8":
			for i in 3:
				raster._sprite(0x10ab800+0x8000*i,0x10c3800,i*128,0,0,0,mini(128,320-i*128),240,true)
		else:
			raster._board(false)
			if raster.hd:
				raster.hd.dim(0.25)
			for i in raster.pixels.size():
				raster.pixels[i] = (raster.pixels[i]>>2)&0x1ce7
			raster.text(_decode(code,0x1a0976,""),144,106)
		if raster.hd:
			raster.hd.dim(0.25,Rect2(0,161,320,59))
		for i in range(161*320,220*320):
			raster.pixels[i] = (raster.pixels[i]>>2)&0x1ce7
	for choice in choices:
		var label: String = {"retry":"Retry","loaner":"Retry with loaner deck"}.get(choice.id,"Continue")
		if choices.size()>1 and won:
			label = str(choice.label).trim_prefix("Continue to ").left(17)
			if choice.target_node_id.ends_with(":festival"):
				label = "Go outside"
		result_rows.append(label)
	backdrop = raster.keep()
	pages = [""]
	_render()
	return true


# Resolve saved chapter-one state into presentation labels. The engine
# remains the sole owner of the available actions (also on resume).
func _evening_scene(id: String, campaign: Dictionary) -> String:
	var done: Array = campaign.get("completed_nodes",[])
	var late := "native:story-v2:match7" in done
	var options: Array = campaign.available_choices
	var first := str(options[0].id) if not options.is_empty() and options[0] is Dictionary else ""
	match id:
		"festival": return "procession"
		"shrine":
			if "native:story-v2:festival" in done and not campaign.get("council_seen",false):
				return "shrine-council"
		"plaza":
			if late: return "plaza-over"
			if "native:story-v2:festival" in done: return "plaza-live"
		"teana":
			if campaign.get("late_jono",false): return "later-jono"
			return {"jono-duel":"jono","play-again":"after-seto","rematch-jono":"quick-game" if options.size()==2 else "late-jono","next-friend":"after-jono"}.get(first,id)
		"palace":
			return {"disobey":"curfew","card-history":"simon-tale","bedtime":"bedtime"}.get(first,id)
		"return":
			if late: return "late-home" if campaign.get("late_home",false) else "late-teana"
			if first=="next-villager": return "wait-teana"
		"v1","v2","v3":
			if options.size()==2: return ("late-rest" if late else "rest")+id.right(1)
			if late: return "late-"+id
			if "native:story-v2:"+id in done: return "again"+id.right(1)
		"ready2","ready3","won2","won3":
			if late: return "late-"+id
	return id


func configure(cache: String, campaign: Dictionary) -> bool:
	var file := cache.path_join("files/SLUS_014.11")
	scene_id = str(campaign.node.id).get_slice(":",2)
	if str(campaign.node.id).begins_with("native:story-v2:"):
		scene_id = _evening_scene(scene_id,campaign)
	if campaign.get("phase","")=="reward":
		if scene_id in ["match21","match23","match25","match27","match29"]:
			scene_id = "gate"+scene_id.trim_prefix("match")
		elif scene_id=="match31" and int(campaign.get("junction",0))==-1:
			scene_id = "maze-win"+str(clampi(int(campaign.get("maze_wins",1)),1,5))
		elif scene_id=="match31" and int(campaign.get("junction",0))==3:
			scene_id = "reconsider" if campaign.get("offer",false) else "offer"
	if scene_id=="refuge" and campaign.available_choices.size()==1 and campaign.available_choices[0].id=="rescue":
		scene_id = "rescue"
	if scene_id=="refuge" and int(campaign.get("conversation",0))>0:
		scene_id = "friend"+str(int(campaign.conversation))
	if scene_id=="labyrinth" and campaign.get("rescued",false):
		scene_id = "vast"
	if scene_id=="temples" and int(campaign.get("valley",0))>0:
		scene_id = "valley"+str(int(campaign.valley))
	if not (SCENES.has(scene_id) or FMCampaignPages.GROUPS.has(scene_id) or scene_id in ["temples","match31"]):
		return false
	if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=SLUS_SHA or not raster.open(cache):
		return false
	var code := FileAccess.get_file_as_bytes(file)
	choices = campaign.available_choices.duplicate()
	parent_choices = choices
	exploration = campaign.get("exploration",false)
	greeted_shop = campaign.get("shop_met",false)
	for index in choices.size():
		if choices[index] is Dictionary:
			destinations[choices[index].id] = index
	scene_code = code
	map_profile = campaign.profile_name
	if scene_id=="match31":
		var junction := int(campaign.get("junction",0))
		if junction<0 or junction>2 or choices.size()!=2:
			return false
		actor = 18
		settings = [Vector2i(37,-1),Vector2i(37,-1)]
		speaker_insets[0] = 1
		sources.append([0x1ac5be,0x1ac607,0x1ac63d][junction])
		sources.append([0x1ac5e5,0x1ac61b,0x1ac673][junction])
		pages.append(_decode(code,sources[0],""))
		pages.append(_decode(code,sources[1],""))
	elif scene_id=="temples":
		if choices.size()<8:
			return false
		world_open = true
		shrines_open = campaign.get("shrines_open",true)
		world_place = clampi(int(campaign.get("world_cursor",0)),0,8)
		match int(campaign.get("arrival",0)):
			1: _room(true)
			2: _visit(FMCampaignPages.GROUPS.papyrus,"city")
			4:
				ruins_place = 4
				_visit([[19,7,0x1a9718]],"hide",true)
			5,6:
				ruins_place = 3 if int(campaign.arrival)==6 else 4
				_ruins()
			_: _show_world(world_place)
	elif FMCampaignPages.GROUPS.has(scene_id):
		actor = 18
		var groups: Array = FMCampaignPages.GROUPS[scene_id]
		# Each fifth shrine returns to its own inner chamber for
		# Seto's instructions (F7 05 nn 00, then FD 0F E1).
		if scene_id in ["won22","won24","won26","won28","won30"] and campaign.get("rescued",false):
			var complete := true
			for mage in range(22,31,2):
				if not ("native:story-v2:match"+str(mage)) in campaign.get("completed_nodes",[]):
					complete = false
			if complete:
				groups = groups + [[groups[0][0],3,0x1ae919,0x1ae948,0x1ae99b]]
		if scene_id=="labyrinth":
			# Only old saves can already be here without the rescue.
			groups = groups.slice(1)
		if scene_id in ["jono-pass","jono-victory"]:
			var arrival: Array = FMCampaignPages.GROUPS["seto-arrives"].duplicate()
			if scene_id=="jono-victory":
				arrival[0] = [1,47,0x1a342d]
			groups = groups + arrival
		if scene_id in ["ahead","passage"]:
			groups = groups + FMCampaignPages.GROUPS.darkguards
		if scene_id=="ruins":
			groups = groups.slice(0,5)
			if destinations.has("world-map"):
				local_action = "depart"
				choices = [{"id":"continue"}]
			else:
				return_to_ruins = true
		if scene_id=="valley1" and exploration:
			groups = [[16,22,0x1a90f6,0x1a910d]]
		if scene_id=="refuge":
			if choices.size()!=3:
				return false
			choices = [choices[1],choices[2],choices[0]]
			if exploration and int(campaign.get("arrival",0))==3:
				pass # Jono calls to the player at the old, abandoned ground.
			elif exploration or "native:story-v2:refuge" in campaign.get("completed_nodes",[]):
				groups = [[18,1,0x1a959f,0x1a95b2,0x1a95e9]]
			else:
				parent_choices = choices
				groups = [FMCampaignPages.GROUPS["guard-room"][0],[13,-1,0x1a87f6,0x1a882f,0x1a8850]]
				local_action = "search"
				choices = [{"id":"yes"},{"id":"no"}]
		for group in groups:
			for offset in group.slice(2):
				# F9 6e jumps to the alternate greeting if the prince
				# returned to bed before meeting Seto.
				if scene_id=="match32" and offset in [0x1ac9b7,0x1ac9fd]:
					if (offset==0x1ac9b7)!=("native:story-v2:match7" in campaign.get("completed_nodes",[])):
						continue
				var line := _decode(code,offset,campaign.profile_name)
				var art := FMCampaignPages.illustration(code,0x1a5aad if scene_id=="plead" else offset)
				var rows := line.split("\n")
				for start in range(0,rows.size(),4):
					# Both answers to "Destroy Items" meet. The following
					# demand branches to a refusal and returns to its menu.
					match offset:
						0x1af417: page_routes[pages.size()] = [1,1]
						0x1af65e: page_routes[pages.size()] = [2,1]
						0x1af683: page_routes[pages.size()] = [-1]
						0x1af7ee: seal_before = pages.size()
					if FMCampaignPages.SPEAKERS.has(offset):
						speaker_insets[pages.size()] = FMCampaignPages.SPEAKERS[offset]
					if scene_id=="shrine-council":
						# The city map selects WA illustration 39 directly.
						illustrations[pages.size()] = 38
					elif art>=0:
						illustrations[pages.size()] = art
					pages.append("\n".join(rows.slice(start,start+4)))
					sources.append(offset)
					settings.append(Vector2i(group[0],group[1]))
				if BREAKS.has(offset):
					sources.append(BREAKS[offset])
					pages.append(_decode(code,BREAKS[offset],""))
					settings.append(Vector2i(group[0],group[1]))
					shop_page = pages.size()
					pages.append("")
					sources.append(-1)
					settings.append(Vector2i(group[0],group[1]))
	else:
		var script_pages: Array = SCENES[scene_id]
		actor = script_pages[0]
		for offset in script_pages.slice(1):
			if scene_id=="guards" and offset==0x1a51ce and "native:story-v2:match7" in campaign.get("completed_nodes",[]):
				pages.append(_decode(code,0x1a51ba,campaign.profile_name))
				sources.append(0x1a51ba)
			pages.append(_decode(code,offset,campaign.profile_name))
			sources.append(offset)
		if staged and EARLY.has(actor):
			_set_early_scene()
	if scene_id=="shop":
		shop_page = pages.size()
		pages.append("")
		sources.append(-1)
		if not settings.is_empty():
			settings.append(settings[0])
	shop_rows = _decode(code,0x1a0a74,"")+"\n"+_decode(code,0x1a0a7c,"")+"\n"+_decode(code,0x1a0a9a,"")
	shop.configure(shop_rows,_decode(code,0x1a0ab4,""))
	shop.save_ok = shop.rows[0]+" "+_decode(code,0x1a15ec,"")
	shop.save_cancelled = _decode(code,0x1a1563,"")
	if shop_page>=0:
		pages[shop_page] = shop_rows
	if scene_id.begins_with("plaza") and choices.size()>1:
		guest_menu = true
		pages.append(_guest_rows())
		sources.append(-1)
		if not settings.is_empty():
			settings.append(settings[0])
	elif scene_id=="city" and choices.size()==5:
		city = FMCityMap.new()
		for offset in FMCityMap.NAMES:
			city.labels.append(_decode(code,offset,""))
		pages = [""]
		selected = clampi(int(campaign.get("city_cursor",1)),0,4)
	elif scene_id=="city":
		pages = ["<"+pages[0]+">\n<"+pages[1]+">"]
	if not city and not temple_menu and not guest_menu and choices.size()>1 and pages.back().split("\n").size()!=choices.size():
		return false
	for line in pages:
		if not city and line.is_empty():
			return false
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_arriving = staged and scene_id!="prologue"
	if _arriving:
		shown = 0
	_background()
	_render()
	return true


# The same pictures as a location with a character in front, who can then
# blink, speak and walk like everyone later in the story.
func _set_early_scene() -> void:
	for i in pages.size():
		var place := Vector2i(EARLY[actor][0],EARLY[actor][1])
		if scene_id=="hall":
			place = Vector2i(-13,-1 if i==0 else 6)
		elif scene_id=="servant" and i==0:
			place.y = -1
		settings.append(place)
		if actor in [12,13,14]:
			illustrations[i] = actor-10
		if INSETS.has(scene_id):
			var at := i
			if scene_id=="guards" and pages.size()>INSETS.guards.size() and i>=3:
				at -= 1
			if INSETS[scene_id][at]>=0:
				speaker_insets[i] = INSETS[scene_id][at]


func begin_chamber(previous: FMOpeningStory) -> void:
	if not previous or not previous._menu() or not previous.scene_id.begins_with("valley"):
		return
	if not ChamberCut.ENTER.has(scene_id) or previous.settings[previous.page].x!=17:
		return
	_arriving = false
	chamber_cut = ChamberCut.new()
	chamber_cut.enter(self,previous)


func begin_city(escaped := false, returned := false) -> void:
	if not city or (city.ruined and not (returned and temple_menu and city.world==3)):
		return
	_iris_city = true
	_arriving = false
	if city.ruined:
		# The last room of the time shift fades before the first view
		# of the Shrine of Glory. The cursor is already checkpointed.
		raster.clear()
		var base := 0x10fb000+11*0x10800
		_layer(base,base+0x10000,SCENERY)
		_dialogue_frame()
		_city_quiet = true
		_palace = raster.keep()
		_city_exit(0)
	elif escaped:
		# Already at the city checkpoint. Play the outgoing palace
		# once on a fresh transition, never on a save reload.
		raster.clear()
		_layer(0x10fb000,0x110b000,SCENERY)
		_layer(PORTRAITS[0][0],0x1dd8000,PORTRAITS[0][1],true,128,true)
		_dialogue_frame()
		_city_quiet = true
		_palace = raster.keep()
		_city_exit(0)
	else:
		_render()


func _city_exit(field: int) -> void:
	if field>=153 and _palace_tick<153 and sound:
		sound.score(-1)
	var start := 158 if city.ruined else 156
	if field>=start:
		_palace.clear()
		elapsed = maxf(field,elapsed)-start
		_city_tick(int(elapsed/2))
		return
	if city.ruined and field>=156:
		# Two visible fields of the 16×7 transfer at VRAM x=384
		# while the display is reading the right-hand buffer.
		_palace_tick = field
		raster.clear()
		for i in 112:
			raster.pixels[(i/16)*320+64+i%16] = raster.wa.decode_u16(0x101196c+i*2)&32767
		FMHdView.put(self,raster.image())
		return
	if field>=45 and _palace_tick>=45:
		_palace_tick = field
		return
	_palace_tick = field
	raster.bring(_palace)
	Prologue.iris(raster,field,8,false)
	FMHdView.put(self,raster.image())


func _skip_city_exit() -> void:
	_palace.clear()
	_city_quiet = false
	if sound:
		sound.score(11 if city.ruined else 10)
	_iris_city = false
	elapsed = 0
	_city_tick(0)


const DIRECTIONS := ["ui_left","ui_right","ui_up","ui_down"]


# One map tick = two fields. While moving, the old label stays up
# until tick 5. A held direction can bypass the arrows on arrival.
func _move_city(direction: int, start: int) -> void:
	var target: int = city.links[selected][direction]
	if target<0:
		return
	_city_from = selected
	_city_start = start
	selected = target
	_arrow_start = start+5
	if sound:
		sound.cue("move")


func _city_tick(tick: int) -> void:
	prompt_frame = tick
	if _city_quiet and tick>=(25 if city.ruined else 28):
		_city_quiet = false
		if sound:
			sound.score(11 if city.ruined else 10)
	while _city_from>=0 and tick>=_city_start+5:
		var next := _city_start+6
		var held := -1
		for i in 4:
			if Input.is_action_pressed(DIRECTIONS[i]) and city.links[selected][i]>=0:
				held = i
				break
		if held>=0 and tick==next-1:
			_arrow_start = next
			break
		_city_from = -1
		if held>=0:
			_move_city(held,next)
	_render()


func begin_prologue() -> void:
	if scene_id=="prologue" and not prologue:
		prologue = Prologue.new()
		prologue.present(self,0)


func _finish_prologue() -> void:
	if locked or choices.is_empty():
		return
	locked = true
	set_process(false)
	advance.emit(choices[0].id)


func _ready() -> void:
	if _arriving:
		_arriving = false
		_open_scene()


func _source(view: int) -> int:
	return sources[view] if view>=0 and view<sources.size() else -1


func _standing() -> FMStoryStage.View:
	var view := FMStoryStage.View.new()
	view.room = backdrop
	view.place = "%d:%d:%s" % [settings[page].x if not settings.is_empty() else actor,illustrations.get(page,-1),scene_id if settings.is_empty() else ""]
	view.cast = _cast(page)
	if speaker_insets.has(page) and _pan_limit()<=pan_time:
		view.inset = speaker_insets[page]
	return view


func _spoken() -> String:
	return "" if page==shop_page or city else _guest_rows() if guest_menu and _menu() else pages[page]


func _begin_stage(next: FMStoryStage) -> void:
	stage = next if next.length>0 else null
	# The first letter follows one field after the last command.
	_delay = next.length+int(next.length>0)
	outgoing = -1
	elapsed = 0
	dialogue_tick = -1
	dialogue_age = -1
	menu_time = 0
	var lights := false
	for beat in next.beats:
		lights = lights or beat.kind==FMStoryStage.Do.LIGHTEN
	if not lights and not next.after.is_valid():
		_unhush()
	if stage:
		_dialogue_at(0)
	else:
		_render()


func _unhush() -> void:
	if _hush:
		_hush = false
		if sound:
			sound.score(music_id())


# False if the scene is over and nothing of this page should be drawn again.
func _end_stage() -> bool:
	var then := stage.after
	stage = null
	_unhush()
	if then.is_valid():
		then.call()
		return false
	return true


## The first picture of a scene comes out of the dark.
func _open_scene() -> void:
	parting = false
	if city:
		FMPageCurtain.rise(self)
		_render()
		_unhush()
		return
	var now := _standing()
	var commands := FMStoryScript.opening(scene_code,_source(page))
	# The old place's way out has been shown already.
	for i in commands.size():
		if commands[i][0]==0xf8 and commands[i][1]==0x15:
			if commands[i][2]&1:
				commands = commands.slice(i+1)
			break
	var fades := false
	var first := FMStoryStage.View.new()
	first.room = now.room
	first.place = now.place
	first.cast = now.cast.duplicate(true)
	first.inset = now.inset
	for c in commands:
		if c[0]==0xf8 and c[1]==0x15 and c[2]&1==0:
			fades = true
		elif c[0]==0xf6 and c[1]>=FMStoryScript.FACES:
			if c[2]==0 and first.inset==c[1]-FMStoryScript.FACES:
				first.inset = -1
		elif c[0]==0xf6:
			var at := first.find(c[1]-1)
			if at>=0 and c[2] in [0,1,8,0x12,0x13]:
				first.cast.remove_at(at)
			elif at>=0 and c[2]>=0x40 and c[2]<0x50:
				first.cast[at][1] = 0
	var next := FMStoryStage.new()
	next.start(first,true)
	if not fades:
		next.light()
	next.play(_until_pan(commands),now)
	_begin_stage(next)


# What comes after a camera movement has to wait for it.
func _until_pan(commands: Array[PackedInt32Array]) -> Array[PackedInt32Array]:
	_rest = []
	if _pan_limit()<=pan_time:
		return commands
	for i in commands.size():
		if commands[i][0]==0xf7 and commands[i][1]==0x0b:
			_rest = commands.slice(i+1)
			return commands.slice(0,i)
	return commands


func _go_on_after_pan() -> bool:
	if _rest.is_empty() or _pan_limit()>pan_time:
		return false
	var now := _standing()
	var before := now.copy()
	for c in _rest:
		if c[0]==0xf6 and c[1]-FMStoryScript.FACES==before.inset and c[2]==0:
			before.inset = -1
	var next := FMStoryStage.new()
	next.start(before)
	next.play(_rest,now)
	_rest = []
	if next.length==0:
		return false
	_begin_stage(next)
	return true


## Go on from the last page of another scene without a break, if the script
## does so too.
func follow(previous: FMOpeningStory) -> bool:
	if staged and previous and previous.prologue:
		# The opening has already walked into this place.
		_arriving = false
		return true
	if not staged or not previous or not previous.staged or city or previous.city or chamber_cut or prologue:
		return false
	if previous.report or not previous.result_rows.is_empty() or FMPageCurtain.over(previous):
		return false
	var way := FMStoryScript.between(scene_code,previous._source(previous.page),_source(page),previous.selected)
	if not way.found:
		return false
	_arriving = false
	blink_due = previous.blink_due-maxi(0,previous.dialogue_tick)
	face_seed = previous.face_seed
	var next := FMStoryStage.new()
	next.start(previous._standing())
	next.leave_text(previous._spoken(),previous._menu())
	next.play(_until_pan(way.commands),_standing())
	var own := _own_cast(page)
	var stays := next.standing().cast
	if not own.is_empty() and not stays.is_empty() and str(stays)!=str(own):
		_carried = stays.duplicate(true)
		_carried_for = str(own)
	_begin_stage(next)
	return true


# The same between two pages of this scene. `was` is what stood there.
func _turn_page(was: FMStoryStage.View, text: String, menu: bool, from: int, answer: int) -> void:
	var next := FMStoryStage.new()
	next.start(was)
	if page==shop_page:
		next.menu(false)
	else:
		next.leave_text(text,menu)
		if from==_source(page) and from>=0 and was.place==_standing().place:
			pass # A long text that takes more than one page.
		else:
			var way := FMStoryScript.between(scene_code,from,_source(page),answer)
			if way.found and from!=_source(page):
				next.play(_until_pan(way.commands),_standing())
			else:
				next.change(_standing())
	_begin_stage(next)


## Leave this place. `then` opens the next one or ends the scene.
func _leave(then: Callable) -> void:
	if not staged or parting:
		then.call()
		return
	parting = true
	if city:
		_render()
		FMPageCurtain.fall(self,4,FMPageCurtain.Style.MAP).finished.connect(then,CONNECT_DEFERRED)
		return
	var way := FMStoryScript.between(scene_code,_source(page),-1,selected)
	var next := FMStoryStage.new()
	next.start(_standing())
	if page==shop_page:
		next.menu(true)
	else:
		if way.waited or _menu():
			next.leave_text(_spoken(),_menu())
		if way.next<0:
			next.play(way.commands,null)
	next.finish_dark()
	next.after = func():
		parting = false
		then.call()
	_begin_stage(next)


# Two parts of the campaign that the port shows as one scene.
func _breaks() -> bool:
	if page==shop_page:
		return true
	if page_routes.has(page) or _source(page)==_source(page+1) or page+1==shop_page:
		return false
	return not FMStoryScript.between(scene_code,_source(page),_source(page+1),selected).found and not _goes_on()


func _goes_on() -> bool:
	return page!=shop_page and FMStoryScript.between(scene_code,_source(page),-1,selected).next>=0


# Between two places of this scene.
func _move_on(change: Callable) -> void:
	if not staged:
		change.call()
		return
	if city or not _goes_on():
		_leave(func():
			_hush = true
			change.call()
			if not locked:
				_open_scene())
		return
	var was := _standing()
	var text := _spoken()
	var menu := _menu()
	var from := _source(page)
	var answer := selected
	_hush = true
	change.call()
	if locked:
		return
	if city:
		_open_scene()
	else:
		_turn_page(was,text,menu,from,answer)


## Hand over to whatever the campaign does next.
func _end_scene() -> void:
	locked = true
	var go := advance.emit.bind(choices[0 if page==shop_page else selected].id)
	# These draw their own way out: the walk from the palace to the city, the
	# end of the ruins and the doors of the valley.
	if not staged or scene_id in ["escape","ruins"] or (scene_id.begins_with("valley") and _menu() and settings[page].x==17):
		go.call()
	elif not city and _goes_on():
		go.call()
	else:
		_leave(go)


## Back from the deck: the shopkeeper greets the player again.
func resume() -> void:
	if not staged or page!=shop_page:
		return
	parting = false
	selected = 0
	if page>0:
		page -= 1
		_background()
	_open_scene()


func _exit_tree() -> void:
	if report_queue:
		report_queue.finish()
		report_queue = null
	if report:
		FMCardTurn.finish()
	_cancel_travel()


func _cancel_travel() -> void:
	if travel:
		travel.finish(true)
		travel = null


func _move_world(stop: int) -> void:
	if travel or stop<0 or stop not in city.links[selected]:
		return
	_start_travel(stop)


# At a junction, the USA map reads held directions again. A blocked
# direction does not suppress another valid link. Confirm is edge-only.
func _world_target(pressed := -1) -> int:
	for i in [1,2,0,3]:
		var stop: int = city.links[selected][i]
		if stop>=0 and (i==pressed or Input.is_action_pressed(DIRECTIONS[i])):
			return stop
	return -1


func _start_travel(stop: int, zoom := false) -> void:
	if travel:
		return
	if sound:
		sound.cue("ok" if zoom else "move")
	travel = WorldPan.new()
	if not travel.start(city,raster,stop,selected if zoom else -1):
		_cancel_travel()
		_arrive(stop)
		return
	# Hide arrows until the destination settles. Retain the old label.
	raster.bring(backdrop)
	raster.text(city.labels[selected],160-city.labels[selected].length()*4,26)
	FMHdView.put(self,raster.image())


func _arrive(stop: int, chain := false) -> void:
	if stop<0:
		# Entering Metropolis always selects Old Card Shop. Leaving
		# a building inside the city keeps the building's own cursor.
		ruins_place = 3
		_ruins()
		# One tick at the shop before a held direction moves the marker.
		if chain:
			for i in [1,2,0,3]:
				if Input.is_action_pressed(DIRECTIONS[i]) and city.links[selected][i]>=0:
					_move_city(i,1)
					_render()
					break
	else:
		_show_world(stop)
		if chain:
			_move_world(_world_target())


func _show_world(stop: int) -> void:
	_cancel_travel()
	speaker_insets.clear()
	city = FMCityMap.new()
	city.ruined = true
	city.links = FMCityMap.WORLD_LINKS if shrines_open else FMCityMap.EARLY_LINKS
	if city.links[stop].is_empty():
		stop = 0
	city.world = stop
	for offset in FMCityMap.WORLD_NAMES:
		city.labels.append(_decode(scene_code,offset,""))
	temple_menu = true
	world_place = stop
	selected = stop
	choices = parent_choices
	local_action = ""

	shop_page = -1
	pages.assign(city.labels)
	settings.clear()
	illustrations.clear()
	_restart_location()


func _ruins() -> void:
	guest_menu = false
	speaker_insets.clear()
	city = FMCityMap.new()
	city.ruined = true
	city.anchors = [Vector2i(66,138),Vector2i(108,60),Vector2i(160,104),Vector2i(260,148),Vector2i(244,92)]
	# The ruins omit the plaza. Keep its index for the transition frame
	# just after the time shift, but skip it in both directions.
	city.links = [[-1,3,1,-1],[-1,4,-1,0],[0,3,-1,-1],[0,-1,4,-1],[1,-1,-1,3]]
	for offset in FMCityMap.NAMES:
		city.labels.append(_decode(scene_code,offset,""))
	city.labels[0] = _decode(scene_code,0x1c9671,"")+" "+city.labels[0]
	city.labels[3] = _decode(scene_code,0x1c968d,"")+" "+city.labels[3]
	city.labels[4] = _decode(scene_code,0x1c96a5,"")+" "+_decode(scene_code,0x1c9680,"")
	selected = ruins_place
	pages = [""]
	local_action = ""

	temple_menu = false
	choices = parent_choices
	shop_page = -1
	settings.clear()
	illustrations.clear()
	_restart_location()


func _visit(groups: Array, next: String, menu := false) -> void:
	city = null
	speaker_insets.clear()
	selected = 0
	local_action = next
	choices = [{"id":"yes"},{"id":"no"}] if menu else [{"id":"continue"}]
	temple_menu = false
	shop_page = -1
	menu_time = 0
	pages.clear()
	sources.clear()
	settings.clear()
	illustrations.clear()
	return_to_ruins = next=="city"
	for group in groups:
		for offset in group.slice(2):
			var art := FMCampaignPages.illustration(scene_code,offset)
			if FMCampaignPages.SPEAKERS.has(offset):
				speaker_insets[pages.size()] = FMCampaignPages.SPEAKERS[offset]
			if art>=0:
				illustrations[pages.size()] = art
			pages.append(_decode(scene_code,offset,map_profile))
			sources.append(offset)
			settings.append(Vector2i(group[0],group[1]))
	if next=="shop":
		shop_page = pages.size()
		pages.append(shop_rows)
		settings.append(Vector2i(19,7))
	_restart_location()


func _room(guard: bool) -> void:
	var groups: Array = FMCampaignPages.GROUPS["guard-room"].duplicate() if guard else [[13,-1,0x1a87f6]]
	var can_search := destinations.has("search-room")
	groups.append([13,-1,0x1a8850 if can_search else 0x1a882f])
	_visit(groups,"search" if can_search else "city",can_search)


func _visit_ruins() -> void:
	ruins_place = selected
	match selected:
		0:
			if destinations.has("old-ground"):
				_commit_map(destinations["old-ground"])
			else:
				_visit([[15,-1,0x1a8b22]],"city")
		1: _visit([[12,-1,0x1a866d,0x1a8686]],"enter",true)
		2: _visit([[13,-1,0x1a8909,0x1a8923]],"city")
		3:
			_visit([[14,-1,0x1a8909,0x1a8923]],"city")
			for option in parent_choices:
				if option is Dictionary and str(option.id).begins_with("shop-guest"):
					choices.append(option)
			if choices.size()>1:
				guest_menu = true
				local_action = "shop-guests"
				pages.append(_guest_rows())
				settings.append(Vector2i(14,-1))
		4:
			if destinations.has("meet-shopkeeper"):
				_visit([[19,7,0x1a96d4,0x1a96ef]],"meet-shopkeeper")
			elif exploration and not greeted_shop:
				greeted_shop = true
				_visit([[19,7,0x1a96d4,0x1a96ef,0x1a9718]],"hide",true)
			elif world_open or destinations.has("visit-refuge"):
				_visit([[19,7,0x1a973c,0x1a9755]],"hide",true)
			else:
				_visit([[19,7,0x1a96d4,0x1a96ef]],"shop")


func _visit_world() -> void:
	if selected==0:
		_start_travel(-1,true)
	elif selected==3:
		_visit([[11,-1,0x1a8649]],"world")
	else:
		var index: int = WORLD_CHOICES[selected]
		var destination: Dictionary = parent_choices[index]
		if not destination.get("unlocked",false):
			_visit([[20,23,0x1abebf,0x1abeef]],"world")
		elif index<5 and destination.get("kind","")=="story":
			# An empty shrine has no transition. Keep this map's live
			# camera rather than reopening the last saved checkpoint.
			var mage := 22+2*index
			_visit(FMCampaignPages.GROUPS["empty"+str(mage)],"world")
		else:
			_commit_map(index)


func _commit_map(index: int) -> void:
	locked = true
	advance.emit(parent_choices[index].id)


func _finish_visit() -> void:
	match local_action:
		"depart": _commit_map(destinations["world-map"])
		"meet-shopkeeper": _commit_map(destinations["meet-shopkeeper"])
		"world": _show_world(world_place)
		"city","shop": _ruins()
		"shop-guests":
			if selected==0:
				_ruins()
			else:
				_commit_map(destinations[choices[selected].id])
		"hide":
			if selected==1:
				_commit_map(destinations.get("visit-refuge",6))
			else:
				_visit([],"shop")
		"enter":
			if selected==1:
				# FB 80 at 1a869c: the second target is F8 16 FF
				# at 1a8906, not the Old Card Shop dialogue after it.
				_ruins()
			elif refuge_resume:
				_visit([[13,-1,0x1a87f6,0x1a882f,0x1a8850]],"search",true)
			elif exploration and not destinations.has("palace-guard"):
				_room(false)
			elif world_open and not exploration:
				_visit([[13,-1,0x1a87f6,0x1a882f]],"city")
			else:
				_visit([[13,-1,0x1a86ab],[13,23,0x1a86cd,0x1a8702]],"duel",true)
		"duel":
			if selected==1:
				_visit([[13,23,0x1a87d9]],"city")
			else:
				_visit([[13,23,0x1a8716,0x1a872d]],"guard")
		"guard": _commit_map(destinations.get("palace-guard",0))
		"search":
			if selected==1:
				_visit([[13,-1,0x1a88ee]],"study")
			elif destinations.has("search-room"):
				_commit_map(destinations["search-room"])
			else:
				_visit(FMCampaignPages.GROUPS.papyrus,"meet")
		"study":
			_ruins()
			refuge_resume = not exploration
		"meet":
			_visit(FMCampaignPages.GROUPS.refuge,"")
			choices = parent_choices


func _restart_location() -> void:
	_city_from = -1
	_city_start = 0
	_arrow_start = 0
	_iris_city = false
	_palace.clear()
	_palace_tick = -1
	_city_quiet = false
	page = 0
	elapsed = 0
	prompt_frame = 0
	dialogue_tick = -1
	dialogue_age = -1
	outgoing = -1
	_delay = -1
	blink_due = 60+_face_roll()
	shown = 0
	_background()
	_render()


func _decode(code: PackedByteArray, offset: int, profile: String) -> String:
	var line := ""
	var pos := offset
	while pos<offset+160:
		var b := code[pos]
		pos += 1
		if b<ALPHABET.length():
			line += ALPHABET[b]
		elif b in [0x4b,0x4c]:
			line += "(" if b==0x4c else ")"
		elif b==0x40:
			line += "\""
		elif b==254:
			line += "\n"
		elif b==0x46:
			line += "X"
		elif b in [0x41,0x4a]:
			line += "3" if b==0x41 else "4"
		elif b==252 and code[pos]==0x5a and code[pos+1] in [0x12,0x10]:
			line += profile
			pos += 2
		else:
			break
	return line.strip_edges()


func _layer(base: int, palette: int, parts: Array, eight := true, shade := 128, add := false) -> void:
	for p in parts:
		raster._sprite(base,palette,p[0],p[1],p[2],p[3],p[4],p[5],eight,shade,false,false,128,add,add and not eight)


const INSETS := {
	"invasion":[0,18,18,18,0,18,0,18,0],
	"hall":[0,-1,0,-1,-1,0,-1,0,-1,0,-1],
	"guards":[6,3,3,3,4,6,4],
	"refuse":[-1,7,-1],"tell":[-1,7,-1],"puzzle":[7,7,-1],
	"flight":[-1,-1,-1,3,3,-1,-1,3,-1,-1],
	"heishin":[-1,-1,3,-1,-1,-1,7,7,-1],
	"pass":[7,7,7,-1]
}


# SLUS F7 05 <index> 82, not the 0x01 still illustrations. A
# 512x256 base, detail page and additive light bank share the pan.
func _sky_pan() -> void:
	# F7 05 07 82. After the 30-tick hold, scroll from (0,96) to (140,0).
	var base := 0x1c54000
	var t := clampi(int(pan_time)-30,0,130)
	var x := -roundi(140.0*t/130)
	var y := -96+roundi(96.0*t/130)
	for strip in 8:
		raster._sprite(base+0x10000*(strip/4),base+0x38000,x+64*strip,y,64*(strip%4),0,64,256,true)
	for p in SCENERY:
		raster._sprite(base+0x20000,base+0x38200,x+p[0],y+96+p[1],p[2],p[3],p[4],p[5],true)
	for p in SCENERY:
		raster._sprite(base+0x30000,base+0x38400,x+192+p[0],y+p[1],p[2],p[3],p[4],p[5],false,128,false,false,128,true,true)


# F7 05 08/09 82. The second painting has only a light map.
func _items_pan(chamber: bool) -> void:
	var base := 0x1cc5000 if chamber else 0x1c8c800
	var level := _ruins_light()
	var light := 64+(level>>1)
	# FB FF B4 00: travel 101 pixels in 180 fields. At the
	# midpoint the negative coordinate rounds toward the floor.
	var tick := clampi(int(pan_time)-26,0,180)
	var y := -96+(101*tick+89)/180 if chamber else 0
	for strip in 5:
		raster._sprite(base+0x10000*(strip/4),base+0x38000,64*strip,y,64*(strip%4),0,64,256,true,light)
	for p in SCENERY:
		if not chamber:
			raster._sprite(base+0x20000,base+0x38200,p[0],y+p[1],p[2],p[3],p[4],p[5],true,light)
		raster._sprite(base+0x30000,base+0x38400,p[0],y+p[1],p[2],p[3],p[4],p[5],false,level,false,false,128,true,true)


func _ending_pan(throne: bool, y: int, light: int, fire: int) -> void:
	var base := 0x1c1b800 if throne else 0x1b01000
	for strip in 5:
		raster._sprite(base+0x10000*(strip/4),base+0x38000,64*strip,y,64*(strip%4),0,64,256,true,light)
	for p in SCENERY:
		raster._sprite(base+0x20000,base+0x38200,p[0],p[1]+y,p[2],p[3],p[4],p[5],true,light)
		if throne:
			raster._sprite(base+0x30000,base+0x38400,p[0],p[1]+y,p[2],p[3],p[4],p[5],false,fire,false,false,128,true)


# F7 05 02/03 82: Simon's history scrolls across a wide page;
# Seto and his entourage are a vertical pan with a second layer.
func _evening_pan(kind: int) -> void:
	var base := 0x1b01000+0x38800*(2 if kind==-4 else 1)
	var x := 0 if kind==-4 else -192+mini(192,int(pan_time/3))
	var y := -96+mini(96,int(pan_time/3)) if kind==-4 else -50
	for strip in 8:
		raster._sprite(base+0x10000*(strip/4),base+0x38000,x+64*strip,y,64*(strip%4),0,64,256,true)
	if kind==-4:
		for p in SCENERY:
			raster._sprite(base+0x20000,base+0x38200,p[0],p[1]+y,p[2],p[3],p[4],p[5],true)


# GP0 modulation repeats every 128 refreshes for the map and wall.
# The two extrema and the zero crossing use asymmetric integer rounding.
const WALL_LIGHT := [153,153,154,155,156,157,158,160,161,162,163,164,165,166,167,168,
	168,169,170,171,171,172,173,173,174,174,174,175,175,175,175,175,175]


func _ruins_light() -> int:
	return _wall_phase(int(pan_time))


func _wall_phase(tick: int) -> int:
	var t := tick%128
	if t==96:
		return 128
	var level: int = WALL_LIGHT[32-absi(32-t%64)]
	return 304-level if t>64 else level


func _wall() -> void:
	chamber_light.paint(self,0x1ac8800,192,_ruins_light())


# Scene background IDs and F8 0E commands in SLUS_014.11. A single
# checkpoint can cross multiple locations (including a world-map visit).
func music_id() -> int:
	if prologue:
		return prologue.music_id()
	if city:
		if not _palace.is_empty():
			return (13 if city.ruined else 12) if _palace_tick<153 else -1
		if _city_quiet:
			return -1
		return 11 if city.ruined else 10
	if scene_id=="result":
		return -1
	if scene_id=="valley3":
		if chamber_cut and (chamber_cut.seto or chamber_cut.exchange):
			return chamber_cut.score()
		if page==22 and dialogue_tick<1:
			return -1
		return 24 if page>=7 and page<=21 else 25
	var scene := settings[page] if page<settings.size() else Vector2i(-99,-1)
	if scene_id=="epilogue":
		return 50 if page>=5 else 52
	if scene_id in ["procession","festival-pass","festival-duel"]:
		return 15 if scene.x==1 else 52
	if scene_id.begins_with("round"):
		var n := int(scene_id.trim_prefix("round"))
		if scene.x in [-1,6]:
			return 5
		if scene.x==9:
			return 3
		if scene.x in [7,10]:
			return 4 if scene.y!=21 else 3
		if n!=9 and page<shop_page and scene.y!=41:
			n -= 1
		return 8 if n==17 else (7 if n>=13 else 6)
	if scene_id=="tournament":
		return 3
	if scene_id=="wake":
		return -1 if page<3 else 4
	if scene_id=="ruins" and scene.x in [8,-1,-9,6]:
		return 8 if scene.x==8 else 2
	if scene_id=="shatter" and page<2:
		return 27
	if scene_id in ["shatter","plead","sleep"]:
		return 26
	if scene_id.begins_with("lost") and scene.x==8:
		var n := int(scene_id.trim_prefix("lost"))
		return 8 if n==17 else (7 if n>=13 else 6)
	if scene_id in ["heishin","face","pass","heishin-again"]:
		return 27
	if scene_id=="hall" or (scene_id=="invasion" and page>=4):
		return 27
	if scene_id=="match37":
		if seal_tick>=38:
			return 28 if seal_tick>=614 else -1
		return 28 if settings[page].y==36 else (27 if page>=5 else 24)
	if scene_id in ["match35","match36"]:
		return 23 if scene.x==32 else (24 if scene.x in [34,-11] else 27)
	if scene_id in ["lost35","lost36"]:
		return 27
	if scene_id in ["match38","lost37","lost38"]:
		return 28
	if scene_id.begins_with("won") and scene.x in [23,25,27,29,31]:
		# F8 0E 60 73 belongs to the Item, even when not the last
		# page. Seto enters the fifth chamber on F8 0E 80 71.
		if scene.y==-1: return 54
		if scene.y==3: return 24
	if scene_id in ["shrine","shrine-council","plaza-over"]:
		return 12
	if scene_id in ["plaza","plaza-live"]:
		return 52
	if scene_id=="city":
		return 10
	if scene_id=="shop":
		return 15
	if scene_id=="card-history":
		return 12
	if actor in [2,3,4,5] or scene.x in [1,18,-4]:
		return 15
	# Map visits supply their own location. The legacy actor index
	# also controls prompt phase, so do not change it to select music.
	if (settings.is_empty() and actor in [0,1,10]) or scene.x==0:
		return 12
	if actor in [6,7,8,9,11,12,13,14]:
		return 24
	match scene.x:
		11,12,13,14,15: return 13
		19: return 15
		16: return 16
		17: return 27 if scene_id in ["match35","match36"] else 25
		-6: return 25
		22,23,24,25,26,27,28,29,30,31: return 17
		32,33: return 23 if scene_id in ["match33","match34","match35","lost33","lost34","darkguards","ahead","passage"] else 22
		34: return 24
		20,21,37,38,40: return 22
	return -1


func _background() -> void:
	if sound and not _hush:
		sound.score(music_id())
	# The illustration and dialogue frame are shared across all seven
	# speeches. Cache one clean backdrop per distinct torch intensity.
	if scene_id=="shrine-council" and council_layers.has(_ruins_light()):
		backdrop = council_layers[_ruins_light()]
		return
	raster.clear()

	if city:
		backdrop = city.build(raster)
		return
	if illustrations.has(page):
		var base: int = 0x144c000+illustrations[page]*0x28800
		if illustrations[page]==24:
			chamber_light.paint(self,base,0,_ruins_light())
		elif illustrations[page] in [31,38]:
			var level := _ruins_light()
			_layer(base,base+0x28000,SCENERY,true,64+(level>>1))
			if illustrations[page]==31:
				_layer(base+0x10000,base+0x28200,SCENERY,true,64+(level>>1))
			_layer(base+0x20000,base+0x28400,SCENERY,false,level,true)
		else:
			_layer(base,base+0x28000,SCENERY)
			_layer(base+0x10000,base+0x28200,SCENERY)
			# F7 05 38 01: the brazier is an additive 4-bit plane.
			if illustrations[page]==37:
				_layer(base+0x20000,base+0x28400,SCENERY,false,128,true)
	elif not settings.is_empty():
		var scene := settings[page]
		if scene.x in [-10,-11]:
			_items_pan(scene.x==-11)
		elif scene.x==-9:
			_sky_pan()
		elif scene.x in [-7,-8]:
			var x := -162 if scene.x==-7 else 0
			var y := -mini(96,int(pan_time*0.8)) if scene.x==-7 else 0
			var base := 0x1be3000
			for strip in 8:
				raster._sprite(base+0x10000*(strip/4),base+0x38000,x+64*strip,y,64*(strip%4),0,64,256,true)
			for p in SCENERY:
				raster._sprite(base+0x20000,base+0x38200,p[0]+x,p[1]+y,p[2],p[3],p[4],p[5],true)
		elif scene.x==-6:
			_wall()
		elif scene.x in [-4,-5]:
			_evening_pan(scene.x)
		elif scene.x==-2:
			_ending_pan(false,mini(-15,-96+int(pan_time/4)),128,128)
		elif scene.x==-3:
			var intensity := roundi(12.0+11.0*sin(pan_time*0.076))
			_ending_pan(true,mini(0,-96+int(pan_time/6)),128+intensity,129+2*intensity)
		elif scene.x==-12:
			_invasion()
		elif scene.x==-13:
			_hall()
		elif scene.x>=0:
			var base := 0x10fb000+scene.x*0x10800
			_layer(base,base+0x10000,SCENERY)
	elif actor>=15:
		if actor!=18:
			var base: int = [0x133c800,0x112c800,0x111c000][actor-15]
			_layer(base,base+0x10000,SCENERY)
		if actor==16:
			_layer(0x1e6f000,0x1e87000,[[88,114,128,64,120,64],[160,18,128,0,120,32],[152,50,0,128,128,64],[208,114,0,192,128,64],[184,42,0,48,64,24],[192,66,64,0,48,32]],true,128,true)
		elif actor==17:
			_layer(0x1e3d000,0x1e55000,[[56,50,0,0,128,128],[64,2,40,144,88,48],[24,114,0,192,32,64],[88,74,0,144,32,24]],true,128,true)
	elif actor in [0,11]:
		_invasion()
	elif actor in [12,13,14]:
		var base: int = {12:0x149d000,13:0x14c5800,14:0x14ee000}[actor]
		_layer(base,base+0x28000,SCENERY)
		_layer(base+0x10000,base+0x28200,SCENERY)
	else:
		var base := 0x10fb000 if actor<=1 else 0x110b800
		if actor>=6:
			base = 0x113d000 if actor in [9,10] else 0x114d800
		if scene_id=="hall":
			_hall()
		else:
			_layer(base,base+0x10000,SCENERY)
		if actor>0 and not (scene_id in ["servant","hall"] and page==0):
			var idx := actor if actor>1 else int(scene_id=="escape" and page==0)
			if actor==10:
				idx = 0
			var portrait: Array = PORTRAITS[idx]
			_layer(portrait[0],portrait[0]+0x18000,portrait[1],true,128,true)
	if INSETS.has(scene_id) and settings.is_empty():
		var inset_page := page
		if scene_id=="guards" and pages.size()>INSETS.guards.size() and page>=3:
			inset_page -= 1
		var face: int = INSETS[scene_id][inset_page]
		if face>=0:
			var start := 0xf35000+face*0x980
			raster._sprite(start,start+0x900,240,96,0,0,48,48,true,128,false,false,48)
	if not _has_actor():
		_dialogue_frame()
	backdrop = raster.keep()
	if scene_id=="shrine-council":
		council_layers[_ruins_light()] = backdrop


func _invasion() -> void:
	var base := 0x144c000 if actor==0 else 0x1474800
	var light := 140 if actor==0 else 151
	_layer(base,base+0x28000,SCENERY,true,light)
	_layer(base+0x10000,base+0x28200,SCENERY,true,light)
	_layer(base+0x20000,base+0x28400,SCENERY,false,light*2-128,true)
	if actor==11 and page==8:
		raster.clear()


func _hall() -> void:
	for strip in 4:
		raster._sprite(0x1bbb000,0x1be2800,164+strip*64,0,strip*64,0,64,160,true)
	for p in SCENERY:
		raster._sprite(0x1bcb000,0x1be2a00,p[0]-92,p[1],p[2],p[3],p[4],p[5],true)


func _has_actor() -> bool:
	return not illustrations.has(page) and not settings.is_empty() and settings[page].y>=0


func _dialogue_frame() -> void:
	for slot in 2:
		var pieces := FMRetailStoryDialogue.FRAME_PALETTE_1 if slot else FMRetailStoryDialogue.FRAME_PALETTE_0
		for pair in pieces:
			var dst: Rect2 = pair[0]
			var src: Rect2 = pair[1]
			raster._sprite(0xf2b800,0xf33800+32*slot,int(dst.position.x),int(dst.position.y),int(src.position.x),int(src.position.y),int(src.size.x),int(src.size.y))


func _guest_rows() -> String:
	var lines := PackedStringArray()
	var start := selected - selected%4
	for i in range(start,mini(start+4,choices.size())):
		var line := "Return to city" if i==0 else "Duel " + str(choices[i].label).trim_prefix("Begin ")
		lines.append("<"+line.replace("\n"," ").left(34)+">")
	return "\n".join(lines)


func _option_count() -> int:
	if page_routes.has(page):
		return page_routes[page].size()
	return choices.size() if page==pages.size()-1 else 1


func _menu() -> bool:
	return page==shop_page or temple_menu or _option_count()>1


## Who stands in front of the picture on a page: [character, pose, dx].
func _cast(view: int) -> Array:
	var cast := _own_cast(view)
	# Whoever stood here in the scene before stays as they were.
	return _carried if not _carried.is_empty() and str(cast)==_carried_for else cast


func _own_cast(view: int) -> Array:
	if illustrations.has(view) or settings.is_empty() or settings[view].y<0:
		return []
	var scene := settings[view]
	# F6 02/03 44 keeps both friends in the refuge. Their origins
	# move from 120 to 104 and 216 when Teana joins Jono.
	var celebration := (scene_id=="after-seto" and view>=8) or scene_id=="finish-games"
	var paired := (scene_id=="refuge" and scene.x==18 and pages.size()>3 and view>=16) or scene_id in ["match19","match20","decline"]
	# F6 23/24 leave both guardians in the room for three
	# exchanges. Draw Neku last, over the near shoulder.
	if scene_id in ["match33","darkguards","ahead","passage"] and pages.size()-view in [2,3,4]:
		return [[34,0,-16],[35,0,96]]
	if paired or celebration:
		return [[1,int(celebration),-16],[2,int(celebration),96]]
	var dx := 0
	if scene.x in [9,19] or scene.y==35:
		dx = 96
	elif scene.x in [1,5,6,7,8,10,-8,-13,13,15,16,17,18] or (scene.x>=20 and scene.x<=37) or actor in [1,9,10]:
		dx = -16
	# The 1acaad sequence keeps Seto's record and uses its second pose.
	var pose := int(scene_id=="rescued" and scene.y==3)
	if scene_id in ["after-seto","quick-game","quick-bye","quick-ready"] and scene.y==1:
		pose = 1
	if scene_id=="lost37" and view>=4:
		pose = 1
	if (scene_id=="escape" and view==0) or scene_id in ["disobey","palace-leave"]:
		pose = 1
	if scene.y==19:
		# F6 14 41: Bakura transforms, then returns to normal after the Ring.
		pose = int((scene_id=="round14" and view>=pages.size()-2) or
			(scene_id=="round15" and view==0) or scene_id=="lost14")
	return [[scene.y,pose,dx]]


# The script checks the speech index of every newly printed glyph at
# 800398b0. A moving sequence takes 15 fields + one end marker; static
# shapes hold for six fields and return to neutral after six silent ones.
func _speech(tick: int) -> int:
	if tick<0 or scene_code.size()<0x1c9934 or speaker_insets.has(page):
		return -1
	var value := pages[page]
	var ready := 0
	var start := -1
	var shape := 0
	var last := 0
	for i in mini(value.length(),tick/2+1):
		var glyph := ALPHABET.find(value[i])
		if glyph<0:
			glyph = {"\"":0x40,"3":0x41,"4":0x4a,"X":0x46,"(":0x4c,")":0x4b}.get(value[i],-1)
		if glyph<0:
			continue
		var next := scene_code[0x1c9802+glyph*4]&7
		if next==4:
			next = last
		last = next
		var now := i*2
		if now<ready or (now==ready and next==0):
			continue
		shape = next
		start = now
		ready = now+(16 if shape==3 else 6)
	if start<0 or shape==0:
		return -1
	if shape==3:
		return tick-start if tick-start<15 else -1
	if tick>=ready+6:
		return -1
	# Negative sentinel values select the two static mouth frames.
	return -1-shape


func _face_roll() -> int:
	face_seed = (face_seed*0x41c64e6d+12345)&0xffffffff
	return (face_seed>>16)&255


func _line_delay() -> int:
	if _delay>=0:
		return _delay
	if outgoing<0:
		return 0
	if speaker_insets.get(outgoing,-1)!=speaker_insets.get(page,-1):
		return 60
	return 16


func _dialogue_at(tick: int, refresh := false) -> void:
	if tick==dialogue_tick:
		if refresh:
			_render()
		return
	# Only this presentation clock advances while waiting for input.
	# Never use the gameplay RNG for eye movements.
	var was_blinking := dialogue_tick>=blink_due and dialogue_tick<blink_due+16
	for field in range(dialogue_tick+1,tick+1):
		_face_roll()
		if field==blink_due+15:
			blink_due += 16+60+_face_roll()
	var age := tick-_line_delay()
	var length := pages[page].length()
	var frame := maxi(0,age-length*2-1)/9
	var idle := dialogue_tick>=0 and dialogue_age>=length*2+16
	dialogue_tick = tick
	if scene_id=="valley3" and page==22 and tick>=1 and dialogue_age<1 and sound:
		sound.score(music_id())
	dialogue_age = age
	if stage:
		if age<0:
			prompt_frame = -1
			shown = 0
			stage.draw(self,tick)
			FMHdView.put(self,raster.image())
			return
		if not _end_stage():
			return
	shown = mini(length,age/2+1) if age>=0 else 0
	if not refresh and idle and not was_blinking and prompt_frame==frame and (tick<blink_due or tick>=blink_due+16):
		return
	prompt_frame = frame
	_render()


func _print_lines(value: String) -> void:
	var lines := value.split("\n")
	var age := dialogue_age
	var top := 174
	if outgoing>=0 and dialogue_tick>=0 and dialogue_tick<16:
		if dialogue_tick<13:
			for line in pages[outgoing].split("\n").slice(0,4):
				raster.fading_line(line,16,top,dialogue_tick)
				top += 12
		return
	for line in lines:
		if top>222:
			break
		if dialogue_tick<0 or _menu() or age>=line.length()*2+13:
			raster.text(line,16,top,36)
		elif age>=0:
			raster.rising_line(line,16,top,age)
		age -= (line.length()+1)*2
		top += 12


func _draw_inset(face: int) -> void:
	var start := 0xf35000+face*0x980
	raster._sprite(start,start+0x900,240,96,0,0,48,48,true,128,false,false,48)


func _render() -> void:
	raster.bring(backdrop)
	if not result_rows.is_empty():
		var x := 158 if result_y==177 else 20
		for i in result_rows.size():
			raster.text(("> " if selected==i else "  ")+result_rows[i],x,result_y+i*18)
		FMHdView.put(self,raster.image())
		return
	if _has_actor():
		var speech := _speech(dialogue_age) if dialogue_tick>=0 else -1
		var blink := (int(elapsed/2)+page*27)%107
		if dialogue_tick>=0:
			blink = dialogue_tick-blink_due
		var cast := _cast(page)
		for i in cast.size():
			FMStoryActor.draw(raster,cast[i][0],cast[i][1],blink if i==0 else (blink+38)%107,
				speech if settings[page].y==cast[i][0] else -1,cast[i][2])
		_dialogue_frame()
	var panning := _pan_limit()>pan_time
	if speaker_insets.has(page) and not panning:
		var changing := _line_delay()==60
		var slot := outgoing if changing and dialogue_tick<37 else page
		var start: int = 0xf35000+speaker_insets[slot]*0x980
		if changing and dialogue_tick>=16 and dialogue_tick<=56:
			if dialogue_tick<35 or dialogue_tick>=38:
				raster.speaker_fold(start,mini(dialogue_tick-15,57-dialogue_tick))
				_dialogue_frame()
		else:
			_draw_inset(speaker_insets[slot])
	if page==shop_page:
		shop.draw(raster,selected,int(menu_time)%128,int(menu_time/16))
		FMHdView.put(self,raster.image())
		return
	var stairs := scene_id=="epilogue" and settings[page].x==-2
	var lines := "" if temple_menu or stairs or panning else pages[page]
	if guest_menu and _menu():
		lines = _guest_rows()
		if choices.size()>4:
			raster.text("%d/%d" % [selected+1,choices.size()],248,146,8)
	if not _menu() and dialogue_tick<0:
		lines = lines.left(shown)
	_print_lines(lines)
	if city:
		var moving := _city_from>=0 and prompt_frame-_city_start<5
		city.draw(raster,_city_from if moving else selected,prompt_frame*2,
			(prompt_frame-_arrow_start)*2,selected if moving else -1,prompt_frame-_city_start,parting)
		if _iris_city and prompt_frame<25:
			Prologue.iris(raster,2*prompt_frame-2,8,true)
	elif _menu() and stage==null and dialogue_age==0 and staged:
		pass # The answers stand alone for one field.
	elif _menu():
		var cycle := int(menu_time)%128
		var peak := 128+cycle*2 if cycle<64 else 254-(cycle-64)*2
		if raster.hd:
			raster.hd.glow_row(Rect2(16,174+12*(selected%4 if guest_menu else selected),288,12),(peak>>2)/255.0,peak/255.0)
		for j in 12:
			var y := 174+12*(selected%4 if guest_menu else selected)+j
			for x in range(16,304):
				var d := int(FMRetailTitleScreen.DITHER_MATRIX[(y&3)*4+(x&3)])
				var light := (roundi(peak-absf(j-8)*(peak-(peak>>2))/(8 if j<8 else 4))+d)>>3
				var c := raster.pixels[y*320+x]
				raster.pixels[y*320+x] = mini(31,(c&31)+light) | (mini(31,((c>>5)&31)+light)<<5) | (c&31744)
	elif shown>=pages[page].length() and not panning and (not stairs or pan_time>=324) and (
			dialogue_tick<0 or dialogue_age>=2*pages[page].length()+1):
		var start := 1 if actor in [0,3] else 0
		var cells := [[16,48],[32,48],[16,64],[32,48]]
		var cell: Array = cells[[2,0,1,0][prompt_frame%4] if dialogue_tick>=0 else (prompt_frame+start)%4]
		raster._sprite(FMDuelRaster.ICON,0xb60880,288,208,cell[0],cell[1],16,16)
	FMHdView.put(self,raster.image())


## Room changes and map travel repaint themselves on their next frame.
func refresh_graphics() -> void:
	if report or travel or chamber_cut or not _palace.is_empty():
		return
	if stage:
		if stage.after.is_valid():
			return
		stage = null
		FMPageCurtain.lift(self)
		_unhush()
	if prologue:
		if prologue.tick>=0:
			var field := prologue.tick
			prologue.tick = -1
			prologue.present(self,field)
	elif seal_time>=0:
		if seal_tick>=0:
			var field := seal_tick
			seal_tick = -1
			seal_layers.clear()
			_seal_frame(field)
	elif not _result.is_empty():
		result_rows.clear()
		callv("configure_result",_result)
	elif not pages.is_empty():
		council_layers.clear()
		_background()
		_render()


func _pan_limit() -> int:
	if not settings.is_empty():
		match settings[page].x:
			-7: return 120
			-9: return 160
			-11: return 227
	return 0


func _present_pan(frame: Image) -> void:
	FMHdView.put(self,frame)


func _process(delta: float) -> void:
	pulse = fmod(pulse+delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE,128)
	if report:
		if is_visible_in_tree() and not locked:
			var previous := int(elapsed)
			elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
			if not report_queue:
				report_queue = ReportQueue.new()
				report_queue.start(report)
			if previous!=int(elapsed):
				var moved: bool = report.tick(int(elapsed))
				if report_queue.advance(int(elapsed)) or moved:
					_draw_report()
		return
	if not result_rows.is_empty():
		return
	if city and is_visible_in_tree():
		if travel:
			var frame := travel.advance(delta)
			if frame:
				_present_pan(frame)
			if travel.complete():
				var target := travel.target
				var chain := not locked
				travel.finish()
				travel = null
				_arrive(target,chain)
			return
		elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
		if not _palace.is_empty():
			if int(elapsed)!=_palace_tick:
				_city_exit(int(elapsed))
		elif int(elapsed/2)!=prompt_frame:
			_city_tick(int(elapsed/2))
		return
	if not is_visible_in_tree():
		return
	if chamber_cut:
		chamber_cut.advance(self,delta)
		return
	if prologue:
		if prologue.advance(self,delta):
			_finish_prologue()
		return
	if stage:
		elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
		_dialogue_at(int(elapsed))
		return
	if seal_time>=0:
		seal_time += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
		if int(seal_time)!=seal_tick:
			_seal_frame(int(seal_time))
		return
	if _menu():
		var tick := int(menu_time)
		if page==shop_page:
			menu_time += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE*2
		else:
			menu_time = pulse
			if dialogue_age==0:
				dialogue_age = 1
		if tick!=int(menu_time):
			_render()
		return
	if _pan_limit()>pan_time:
		pan_time += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
		var step := int(pan_time)
		if settings[page].x==-9:
			step = clampi(step-30,0,130)
		elif settings[page].x==-7:
			step = mini(96,int(pan_time*0.8))
		if pan_tick!=step:
			pan_tick = step
			_background()
			_render()
		return
	if _go_on_after_pan():
		return
	var ruins_light: bool = illustrations.get(page,-1) in [24,31,38] or (not settings.is_empty() and settings[page].x in [-6,-10,-11])
	var refresh := false
	if ruins_light or (not settings.is_empty() and settings[page].x in [-2,-3,-4,-5]):
		pan_time += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
		var step := int(pan_time) if ruins_light else int(pan_time/5)
		if pan_tick!=step:
			pan_tick = step
			_background()
			refresh = true
	elapsed += delta*FMRetailTitleScreen.PRESENTATION_FRAME_RATE
	_dialogue_at(int(elapsed),refresh)


# F7 05 34 01, F8 15 91 / 90. Use the elapsed presentation
# clock, including the measured blank intervals. Only a completed
# or skipped cut releases the next page, never the campaign choice.
func _seal_frame(tick: int) -> void:
	if tick>=959:
		seal_time = -1
		seal_tick = -1
		seal_layers.clear()
		_next_page()
		return
	var previous := seal_tick
	seal_tick = tick
	if sound:
		sound.score(music_id())
	if (tick>=36 and tick<229) or (tick>=469 and tick<895):
		if (previous>=36 and previous<229 and tick<229) or (previous>=469 and previous<895 and tick>=469):
			return
		raster.clear(0 if tick<229 else 32767)
	else:
		var source := 6
		var blink := tick-9 if tick>=12 and tick<21 else -1
		var shade := -clampi((tick-15)*12,0,255)
		if tick>=895:
			source = 36
			shade = maxi(0,255-4*(tick-894))
		elif tick>=229:
			# First render uses neutral modulation before the pulse.
			source = 128 if tick==229 else _wall_phase(tick-229 if tick<255 else mini(176,tick-230))
			shade = 4*(tick-406) if tick>=407 else mini(0,12*(tick-228)-255)
		var layer := source if blink<0 else -blink/3
		if not seal_layers.has(layer):
			if source<128:
				raster.bring(backdrop)
				FMStoryActor.draw(raster,source,0,blink,-1,-16)
			else:
				var base := 0x144c000+33*0x28800
				raster.clear()
				_layer(base,base+0x28000,SCENERY,true,64+(source>>1))
				_layer(base+0x20000,base+0x28400,SCENERY,false,source,true)
			_dialogue_frame()
			seal_layers[layer] = raster.keep()
		# Packed arrays are shared by reference. Fades and blank
		# intervals must never mutate a cached unshaded layer.
		raster.bring(seal_layers[layer])
		if tick<13:
			var y := 174
			for line in pages[page].split("\n"):
				raster.fading_line(line,16,y,tick)
				y += 12
		# The rectangle commands add/subtract a uniform RGB555 value.
		var change := signi(shade)*(absi(shade)>>3)
		if change:
			if raster.hd:
				raster.hd.fill(FMHdList.SCREEN,FMDuelRaster.rgb(absi(change)*1057),FMHdList.Blend.ADD if change>0 else FMHdList.Blend.SUBTRACT)
			for j in raster.pixels.size():
				var c := raster.pixels[j]
				raster.pixels[j] = clampi((c&31)+change,0,31) | (clampi(((c>>5)&31)+change,0,31)<<5) | (clampi((c>>10)+change,0,31)<<10)
	FMHdView.put(self,raster.image())

## With `quiet` only the page changes: the picture is dark at that moment.
func _next_page(quiet := false) -> void:
	var last := page
	var was: FMStoryStage.View = _standing() if staged else null
	var said := _spoken()
	var asked := _menu()
	var answer := selected
	var chamber := ChamberCut.ENTER.has(scene_id)
	var leaving := chamber and page+1==pages.size()-1 and scene_id!="valley3"
	var phase := pan_time
	var fade := not _menu() and not settings.is_empty() and not illustrations.has(last) and not speaker_insets.has(last)
	if page_routes.has(page):
		page += int(page_routes[page][selected])
		selected = 0
		menu_time = 0
	else:
		page += 1
	if not settings.is_empty() and settings[page].x!=settings[last].x:
		pan_time = 0
		pan_tick = -1
	outgoing = -1
	_delay = -1
	if last==shop_page:
		selected = 0
	var turning: bool = staged and not quiet and not chamber and page!=seal_before and scene_id!="shrine-council"
	if turning:
		blink_due -= maxi(0,dialogue_tick)
	elif scene_id=="shrine-council" or (chamber and not leaving and speaker_insets.has(last) and
			speaker_insets.has(page) and settings[last]==settings[page] and illustrations.get(last,-1)==illustrations.get(page,-1)):
		outgoing = last
	elif fade and not _menu() and page!=seal_before and settings[last]==settings[page] and not illustrations.has(page) and not speaker_insets.has(page):
		outgoing = last
		blink_due -= maxi(0,dialogue_tick)
	else:
		blink_due = 60+_face_roll()
	elapsed = 0
	dialogue_tick = -1
	dialogue_age = -1
	prompt_frame = 0
	shown = 0
	if scene_id=="valley3" and ChamberCut.EXCHANGES.has(page):
		chamber_cut = ChamberCut.new()
		chamber_cut.exchange_speaker(self)
		return
	if scene_id=="valley3" and page==7:
		chamber_cut = ChamberCut.new()
		chamber_cut.enter_seto(self)
		return
	if scene_id in ["escape","servant"] or INSETS.has(scene_id) or not settings.is_empty():
		_background()
	if leaving:
		pan_time = phase
		chamber_cut = ChamberCut.new()
		chamber_cut.leave(self)
	elif turning:
		_turn_page(was,said,asked,_source(last),answer)
	elif outgoing>=0:
		_dialogue_at(0)
	else:
		_render()


func _accept() -> void:
	if locked or travel or _city_from>=0 or parting or (stage and not stage.plain()):
		return
	if not _palace.is_empty():
		_skip_city_exit()
		return
	if chamber_cut:
		chamber_cut.skip(self)
		return
	if report and report.confirm():
		if sound:
			sound.cue("page")
		_draw_report()
		return
	if prologue:
		if prologue.accept(self):
			_finish_prologue()
		return
	if seal_time>=0:
		_seal_frame(959)
		return
	if _pan_limit()>pan_time:
		pan_time = _pan_limit()
		_background()
		if not _go_on_after_pan():
			_render()
		return
	if scene_id=="epilogue" and settings[page].x==-2 and pan_time<324:
		pan_time = 324
		shown = pages[page].length()
		_background()
		_render()
		return
	# Completing the text is silent.
	var printing: bool = not _menu() and not city and shown<pages[page].length()
	if sound and not printing and not (temple_menu and selected==0):
		var leaves_shop: bool = page==shop_page and shop.panel==shop.Mode.MENU and selected==3
		sound.cue("page" if city and not temple_menu else "cancel" if leaves_shop else "ok" if _menu() else "flip")
	if page==shop_page:
		var order := shop.choose(selected)
		if staged and shop.panel==shop.Mode.SAVE:
			# The yellow box of the main menu asks.
			shop.panel = shop.Mode.MENU
			order = "save"
		match order:
			"save":
				save_requested.emit()
				return
			"deck":
				_close_shop(deck_requested.emit)
				return
			"title":
				_close_shop(return_requested.emit)
				return
			"leave":
				if not staged:
					selected = 0
			_:
				_render()
				return
	if temple_menu:
		if selected==0:
			_visit_world()
		else:
			_move_on(_visit_world)
	elif city and city.ruined:
		_move_on(_visit_ruins)
	elif not _menu() and shown<pages[page].length():
		# Finish the glyphs and speech immediately; a second press advances.
		elapsed = pages[page].length()*2+16+_line_delay()
		_dialogue_at(int(elapsed))
	elif not temple_menu and page+1<pages.size():
		if page+1==seal_before:
			seal_time = 0
			_seal_frame(0)
		elif staged and _breaks():
			_leave(func():
				_hush = true
				_next_page(true)
				_open_scene())
		else:
			_next_page()
	elif not local_action.is_empty():
		_move_on(_finish_visit)
	elif return_to_ruins:
		_move_on(_ruins)
	elif not locked and not choices.is_empty():
		_end_scene()


# The menu stays while the picture goes dark.
func _close_shop(then: Callable) -> void:
	if not staged:
		then.call()
		return
	parting = true
	FMPageCurtain.fall(self,3).finished.connect(func():
		parting = false
		then.call(),CONNECT_DEFERRED)


func _unhandled_input(event: InputEvent) -> void:
	if locked or parting or travel or _city_from>=0 or not event.is_pressed() or event.is_echo() or not is_visible_in_tree():
		return
	if chamber_cut:
		if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode==KEY_X):
			get_viewport().set_input_as_handled()
			_accept()
		return
	if report and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		get_viewport().set_input_as_handled()
		_turn_report(-1 if event.is_action_pressed("ui_left") else 1)
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode==KEY_X):
		get_viewport().set_input_as_handled()
		_accept()
	elif event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode==KEY_Z):
		if report:
			if report.skip():
				get_viewport().set_input_as_handled()
				if sound:
					sound.cue("page")
				_draw_report()
			return
		if world_open and city and not temple_menu:
			get_viewport().set_input_as_handled()
			_start_travel(0,true)
	elif city:
		for i in 4:
			if event.is_action_pressed(DIRECTIONS[i]):
				if not _palace.is_empty():
					_skip_city_exit()
				get_viewport().set_input_as_handled()
				if temple_menu:
					_move_world(_world_target(i))
				elif city.links[selected][i]>=0:
					_move_city(i,prompt_frame)
					_render()
				return
	elif _menu() and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
		get_viewport().set_input_as_handled()
		_move_choice(1 if event.is_action_pressed("ui_down") else -1)


# The lists end at both ends.
func _move_choice(step: int) -> void:
	if stage:
		return
	var before := Vector2i(selected,shop.option)
	selected = shop.move(selected,step) if page==shop_page else clampi(selected+step,0,_option_count()-1)
	if Vector2i(selected,shop.option)==before:
		return
	if sound:
		sound.cue("move")
	_render()


func _gui_input(event: InputEvent) -> void:
	if travel or locked or parting or _city_from>=0:
		return
	if not _palace.is_empty() and event is InputEventMouseButton and event.pressed:
		_skip_city_exit()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if chamber_cut:
			_accept()
			return
		if report:
			var click: Vector2 = event.position/size*Vector2(320,240)
			if click.y<46 and (click.x<55 or click.x>265):
				_turn_report(-1 if click.x<55 else 1)
			else:
				_accept()
			return
		if not result_rows.is_empty():
			var line := floori((event.position.y*240/size.y-result_y+3)/18)
			if line>=0 and line<result_rows.size():
				selected = line
				_accept()
			return
		if temple_menu:
			var p: Vector2 = event.position/size*Vector2(320,240)
			var direction := 0 if p.x<64 else (1 if p.x>256 else (2 if p.y<84 else (3 if p.y>168 else -1)))
			if direction<0:
				_accept()
			else:
				var target: int = city.links[selected][direction]
				if target>=0:
					_move_world(target)
			return
		if city:
			var pos: Vector2 = event.position/size*Vector2(320,240)
			for i in 5:
				if city.ruined and i==2:
					continue
				if pos.distance_to(Vector2(city.anchors[i]))<32:
					selected = i
					_accept()
					return
			return
		if page==shop_page:
			var choice := shop.click(event.position/size*Vector2(320,240),selected)
			if choice>=0:
				selected = choice
				_accept()
			return
		if _menu():
			var row := floori((event.position.y*240/size.y-174)/12)
			if guest_menu:
				if row<0 or row>=4:
					return
				row += selected-selected%4
			if row<0 or row>=_option_count():
				return
			selected = row
		_accept()
