extends SceneTree

# Chance in a combination: the rays and sparks of its light, and how a card
# that does not match is thrown away. The original was filmed with different
# random numbers and every corner of its shapes compared with what these
# functions make of the same number. The prints below stand for that result:
# four fusions (8,936 shapes), four equip cards (2,518 shapes) and 40 throws.
const LIGHTS := [
	[0,0x8228a16c,24,4926,"32da70d5a08edf47d17ece43f963177197329d965795ba61eda57ffd7e2e6582"],
	[1,0x78371fc4,17,933,"e05ec6292d0fed850086df30e3819917afbae6ed6de82a56c05a6da5c0c7b8cf"],
	[2,0x2265b1f5,17,1782,"fb443db4990fce8438a8a764d9f3c7d4ec3e930ef43a8e69ffd9f4d5c035256c"]]
## One filmed throw, and how many fields others take.
const MORE := 190
const PATH := [[60,80],[57,78],[53,77],[49,76],[46,75],[42,75],[39,75],[35,76],[32,76],[28,78],[25,79],[22,81],[18,84],[15,86],[12,90],
	[8,93],[5,97],[2,101],[-1,106],[-4,111],[-7,116],[-10,122],[-13,128],[-16,135],[-19,141],[-22,149],[-25,156],[-28,164],[-31,172],[-34,180],
	[-37,188],[-39,196],[-42,204],[-45,212],[-47,220],[-50,228],[-52,236]]
const TIMES := {0:37,64:37,128:37,190:37,230:34,255:33}

var failures := 0


class Recorder extends FMBattleRaster:
	var made := HashingContext.new()
	var count := 0

	func _triangle(t: Array, a: int, b: int, c: int, _page8 := -1, _stride := 128, _origin := -1, _map_page := -1) -> void:
		count += 1
		for i in [a,b,c]:
			made.update(PackedInt32Array([t[i],t[i+1],t[i+2],t[i+3],t[i+4]]).to_byte_array())


func _initialize() -> void:
	for light in LIGHTS:
		_shapes(light)
	var way: Array = FMMergeShow._thrown(MORE).map(func(at): return [at.x,at.y])
	expect(way==PATH,"a filmed throw")
	for more in TIMES:
		expect(FMMergeShow._thrown(more).size()==TIMES[more],"length of throw %d"%more)
	_chance()
	if failures==0:
		print("FM_MERGE_LIGHT_OK")
	quit(int(failures>0))


func expect(good: bool, what: String) -> void:
	if not good:
		failures += 1
		printerr("FAIL: ",what)


func _shapes(light: Array) -> void:
	var chance := FMMergeShow.IMPACT.Cursor.new()
	chance.seed = light[1]
	var kind: Array = FMMergeShow.CHANCE[light[0]]
	var ways := FMMergeShow._directions(chance,light[0])
	var to := Recorder.new()
	to.made.start(HashingContext.HASH_SHA256)
	to.additive = true
	for age in int(light[2]):
		FMMergeShow._rays(to,ways.rays,kind,age,kind[0]+FMMergeShow.PLACE.x,0x404040,0x202020)
	for age in int(kind[12]):
		FMMergeShow._sparks(to,ways,kind,age,kind[0]+FMMergeShow.PLACE.x,0x808080)
	var found := to.made.finish().hex_encode()
	print("light ",light[0],": ",to.count," triangles, ",found)
	expect(to.count==light[3] and found==light[4],"shapes of light %d"%light[0])


# The same moment of a duel always looks the same, another one does not. A
# throw that is over sooner lets the scene go on sooner.
func _chance() -> void:
	var monster := {"retail_id":2,"type":0,"attack":500,"defense":500}
	var looks := {}
	var lengths := {}
	for moment in 64:
		var steps: Array[Dictionary] = []
		for success in [false,true]:
			steps.append({"first":monster,"next":monster,"result":monster,"success":success})
		var length := FMMergeShow.plan(steps,FMMergeShow.Tail.NONE,moment)
		var again := steps.duplicate(true)
		expect(FMMergeShow.plan(again,FMMergeShow.Tail.NONE,moment)==length and again==steps,"the same moment twice")
		expect(steps[0].length==FMMergeShow.MISMATCH+steps[0].throw.size() and steps[1].begin==steps[0].begin+steps[0].length,"the scene goes on after the throw")
		looks[str(steps[1].light.rays[0])] = true
		lengths[steps[0].length] = true
	expect(looks.size()==64,"other rays at another moment")
	expect(lengths.size()>2,"throws of different lengths")
