extends SceneTree

## USA story frames. One RGB8 SHA-256 per sequence, in page order.
## '-' skips an unmeasured page. 0..2 select a prompt at elapsed=40;
## 3..5 use elapsed=64. M is the pulsing selection bar, no text prompt.
const FRAMES := {
	"refuge":[3,"0120020002201012005122312M","42e6ee772587396f0717ed640f1f55ead2d5338d6394d7b19836a78c2c0feffe"],
	"teana-next":[1,"0","2b0904a0444a1a33a3c49ab91be78caed6bf32cd3b8955170407227b8e76261f"],
	"procession":[2,"0100201101011100102220000010121M","d8fb245c9872a5588ee73215cd66dd811e68ddd293567b0e5b3839d550215c6c"],
	"festival-duel":[1,"211012200110","ce8f3dfb4919b4d1d5fc74ce4530172e9d69ee28efa6ef6e29e9912160889a34"],
	"festival-pass":[1,"020211221001201","769173bb827cb7de0ac4cd55ae2edca324a6ffdb4a77c3813a18e63be4067e8d"],
	"shrine":[1,"10","d02773088120a3bb600f3f19df1a5687f4517f034608b76bbf940efc26dafe7c"],
	"shrine-council":[1,"0200021","58fa6ac73c1edc53f38bc029091452541309d8c1ad5d164c6867ad38ac2f79e9"],
	"match21":[1,"1020","a7086a3f6f064401e008f25a494b113e3242fc56e6066359d4167ef575aa2044"],
	"warned21":[1,"00011","058c99e29ed4c737c029e22257a2f916f0e555b3e576488739d84ab273159f4c"],
	"return21":[1,"00","dad5a7a843ddbe205b699e0470f497c1ca1c45b758a6b15fd33ffff6263c0aeb"],
	"lost21":[1,"00","5c0e5f639092216f82360281aa0e37a1eab6468bcc041919536a3c9d91673a3e"],
	"gate21":[2,"022M","35f806faf87aee6766b1e31700c295a3d9de8314287037017687f444577663b2"],
	"match22":[1,"22000","1369743e80b11b7a87e4ebb53c965b781d1b56dbf4e87cf9e0f8f3461e1fdc79"],
	"won22":[1,"100000","b4df9302c946df4ad0aad61eb8cf30ddd48aa6eb92e2066734e0e27be59107f5"],
	"lost22":[1,"22","850dd09eab05f844ae5c22e055184d0a3b8a6492f1acfc02a537565380d20086"],
	"match23":[1,"0005","10600ea9d5fb551130cf2b1e5edaaf68b6d2be13aa38288c6a3b7ae509b323c3"],
	"warned23":[1,"0012","85bebbeb33d61d89282bb34f09449dfcde32e0ce956baa51725f04bbb5c47235"],
	"return23":[1,"22","db689947d36a4ed10a72dca3e477a6f338b6eaa18dc5fc26bdff0fbd1263b51f"],
	"lost23":[1,"20","af454ffdbc3c18f382ed825a72a4ceb44bb772ca19a0bfabefb244f0e2d950a7"],
	"gate23":[2,"20M","2d237fe583169d12d78eb1e4cc503b36b2716865a38c5512c583b4163128aeaa"],
	"match24":[1,"222212","4d11b540eaee36cfbeb96698a40d837c008eb29f3f3c0477253bca9954d2ff5c"],
	"won24":[1,"0111000","c4cfa6be62f4d35e727aba0fe4e28c165c2ffea984de515d8ffedc41f1d5328e"],
	"lost24":[1,"20","20c4e809dccc7ff07c9c73208fbd1b4087f40c75b9ab912e81c1d7186e5751ef"],
	"match25":[1,"0005","f0ae5d528c2b5ae47d6a74bec64fcaa19ac965f6f432b070c5de1e2526118e4f"],
	"warned25":[1,"0020","e5e5d6e1104f7e99ca74612976a55d29f483bc083f5e1f01b620a08f517bb7ef"],
	"return25":[1,"10","c641a1b75e1e815f6a70cc481fb37f969798e6fd7deabc4bc605008dd2d3e1a1"],
	"lost25":[1,"00","1ace99519ab64df92dfaf8699b3e13ebcfa4369ad0ff7a163edd177ae5c02fca"],
	"gate25":[2,"00M","e6182e9e4feae0a0ee54d5e9f865a35552c0951c71b70a01e7d1d22af3e7ce6f"],
	"match26":[1,"2100","6708d4f6adb973a967984460e24a8d811bb262a618da0f56bcd7041d1dd07b49"],
	"won26":[1,"000100","7750a397dc9e050d69b3c879adb09a00f74ddea9d9a8347d2ee618a7e8224c97"],
	"lost26":[1,"10","6109bc06e0a260f69ee8c7a617d2442bf8efc19fcf073f047a3e679ade5a6f39"],
	"match27":[1,"0002","47d3cb030ff74b870bf7a84e18fc75cad23c99754ef219beec9767ef419e5723"],
	"warned27":[1,"2200","ffedf1814b2a37257996e2c9eaae24b2c5aa15d1e9c6091db02b9083f3430e3a"],
	"return27":[1,"10","e8ab5bb00bbf218dcac1b6b10e3d78f349fb2d29143bcd1bc7639bc92c5d6090"],
	"lost27":[1,"20","a54be8ff3576aab99937aeb3ee3312d55c3a87654315b2f55aa7cd2c7bcafa42"],
	"gate27":[2,"11M","d570c61ac67903706d1c006d60c809a82fa38e130e02a36177056053de0548c7"],
	"match28":[1,"00010","e7a94c1731a7aa002b32e5764007f467520606cf28171fe804ac7337dbc92104"],
	"won28":[1,"01000","b61c4640e4b5fb4564e38872f73272494f0a7fc2f6ed444cf9a83f08aacb011f"],
	"lost28":[1,"01","2ff6b226e44f6f5c23fe78f5c2d520f4c10fe10a33c9436a792a0b07ed0ad3f8"],
	"match29":[1,"0022","aa6b398e6f923e5c3d90e53de172e5f3a0089e1b227652fab273accac3bcc54a"],
	"warned29":[1,"200","77bced09c1da6271a470eefa87645a5e860a459d94a5960057404ccfb8a4ed0b"],
	"return29":[1,"02","f2b79ace9ff0e7eb38ae29696c0cdfb5b17bb11cab4ad03bef40419e1438b2a6"],
	"lost29":[1,"00","7813ad551c498d9c42f1906d554768d194ebb7eb08937d8c452c191f18e1006d"],
	"gate29":[2,"20M","932d4347ea861f659ca18bcb6760e594c73f0cd51ab4e1ea9d8dae16b71108c6"],
	"match30":[1,"010000","17ce177cdf5e50e596b3a0ad43a10e985dec98b9d77053e609b818cbfca02c67"],
	"won30":[1,"021100","5732a03ec7740adb5f4e573b5b06d85f79ed762535adbf266894f8fbfb9672d6"],
	"lost30":[1,"11","186ffd4ee5e1da95ff158c722ba2eddbc1f5b5cf544ec78263f37d88867c42b0"],
	"empty22":[1,"1","02a7bde3ce9a67f01e33622b490b68fa3f0fa2a51999281b7cc6be63ef2a130a"],
	"empty24":[1,"1","c435488d23248529d363612081ccc5f5fa1804cdae79eed7bf3af7dfc1609db5"],
	"empty26":[1,"1","bae964f856608ce4dd3cda50ef900a62c600d5ec25c36a8bd35e63b6a8351a41"],
	"empty28":[1,"1","e59b5770277daf4f8dd3fe654bc81beb78d1b15b57d9fa2ca33721e29db0425c"],
	"empty30":[1,"1","32f4d9741bc0872a0c2462db45285f0de7cb5bd1f82fb6a7b73ca6aa72762ae5"],
	"darkguards":[1,"00002","3b5425c2e39e3718b4515e284366ab12eeeb0d752ba8397ec5d7afbee2ad3d65"],
	"match34":[1,"1002","73964537046d087895fb817727b94039478e39f00993af69a5c403106e689748"],
	"match35":[1,"100100","884cb1713ca96da926863116899a3dc692ba1ed589b5e37a0194e840c2f8f729"],
	"match36":[1,"102002000010001101121102","b46af2059275a9421d7f33743a010598c7af15c0e9739aea716b899c7840de22"],
	"match37":[1,"202M02210220M010000101101020000002120010020200110000","f96bbf13ef4e7de15ff8eb99c0e54fce8a2124d7520baf25c8b6e45373fdf020"],
	"match38":[1,"0202","87fcf451560eb3bd9c99fc9bdf73280f2d73b90e946dc96638eaa4dd8e57b745"],
	"epilogue":[1,"1000-------","0ed0101efa6a6e222a75a84e283a7a334265d5e644defc23e796bae9fbd1dbfe"],
	"lost33":[1,"20","80d38f5cd4a26cd3175de8e729e15897f031c2e42276d0f2a30be63f8d3ed1e1"],
	"lost34":[1,"10","0443c841f85e0c10c6bf3c4a63a752094e0bca40453c4640a2d5e012299cf187"],
	"lost35":[1,"02","44b99012990b4ef582614919e5bee8328dcc7c3239598f33bc251c84fa0b378b"],
	"lost36":[1,"102","4fbad5dcf15190e2062f790cc3dd025fc815a1a14d9d91f74a2178f96ce88121"],
	"lost37":[1,"012000","b3988126213a20c9c9e88fbb103a916aab25a23d8808b57e021adec85b2ce8db"],
	"lost38":[1,"010","eae20139ba62cd9474e9a9bd6559dc50e595ca64fe7ba9e407413b27982cbcba"],
	"late-rest1":[2,"0M","cc75881f7bbccc1fe51d511192815fd3d50a03a08ce3a320e4b8d8d3160119d2"],
	"late-rest2":[2,"00M","db1a1a7bf1963f4a537fa2ca58ac982ee5223fe33441cc0d1c5bfe633682f489"],
	"plaza-live":[1,"12","5817fb7426f156bf509d44c3e400cb1fef409a38c88467b44b3a9ed24a19fb64"],
	"plaza-over":[1,"01","534b0ef65352076435d0c95f9afeee4071a1bbae3acdca26fee96642ea3b3e87"],
	"finish-games":[1,"02","06c1ae368242ed5123bab59db44990f46676475a574c09bd8891b46d09ddab2d"],
	"quick-game":[2,"0M","8b345a150fa068e2cab3d61e6913fc98847ce7be35aa82c965db8a8b038081d2"],
	"quick-ready":[1,"0","135f3e0bc61b8438eca6cf0dad7df4bf3431d9a2a153a11d08459b7e0cea6ecf"],
	"quick-bye":[1,"0","9ba0bd0a92a379632b90baa2b259579e9b5a0073d7d1d8b6182b5e05d659f4d1"],
	"late-teana":[2,"00M","c2b8e7304e2ad182e0993d7517994577458902f4987974e2bda958a572dcd916"],
	"late-teana-bye":[1,"0","820e1ccf943b6cfa0225e63fbf41c58165a1de9332b0889cc06b07f5748eae40"],
	"late-jono":[3,"0M","b347aa18345af9dc1cbd93d56a2564ec947779d10aedf488e11a1525f3988b80"],
	"rematch-jono":[1,"1","c4970cbb4b935d0f324cad7da4336d5bb6e15b5357d2a2e889ccdb9f1d76d7da"],
	"late-jono-next":[1,"1","4b681dece2a8e56fddb074a4fc5ad61cdd37dcce71b6dd805d7f69ec03490150"],
	"late-jono-bye":[1,"2","53e1225e1fe982f16eb0574c56d928b198f0ea1f825c7fa528dbdb9e5a1a7ef1"],
	"late-home":[2,"01M","75ad755242f52f48e2611d0d31d63aa34beb785de5798eefccbd0b3668959830"],
	"late-v1":[3,"012M","a8db1210de940b90069ca015e6eb9c60160241065df58a46ff9f1d9cae2f78f2"],
	"late-v2":[3,"00M","1f44ffe2fdf3696f406a2a4e23eb7ac7305668084d2986c1463b0f2f24c98fe1"],
	"late-rest3":[2,"010M","91fab27081017adb42c7960c497dd25e3563ed3a2ef620d7a00392dfbc3cca8b"],
	"late-ready2":[1,"0","1d64e0a35e497b150039a8b1ac2b1c90469dcb2d2df9467756cf4e03956239ce"],
	"late-ready3":[1,"0","2c2dbb46c560bfae9d21437833c20842f6556ff7d20320283afb44da8766168a"],
	"late-bye1":[1,"2","a1502e172be74c732553d6895b429ac068857215840c4196ceb250dc66742204"],
	"late-bye2":[1,"0","1b4b2386577b1635eb1f465974f215ff29852cc8e0764290ba0ef30f9e179cb4"],
	"late-bye3":[1,"0","656685754d4f6b80949ce18ba3fa7c1610679f9af30e967c71bf305d7981a132"],
	"later-jono":[3,"12M","ce28c79c5007acdb119cccad5593ddfc825bdbdf401494777c1cd22deeea8992"],
	"after-jono":[2,"00M","b3071eceb3bef5c0cc967a476e3567a530fce7772e273c93de0ed7bad3671d34"],
	"late-won2":[2,"01M","f0a2a41893d6140d6b173388cf94309a5564c43428ae107b89c08f1e29460926"],
	"late-won3":[2,"20M","b95f4c226f7af04701140eca9a92b30ffc08bb20c17b54f01ece5b55c477381f"],
	"won1":[2,"10M","be80a1f0199ddb183fcfeae7e91ed5d349bd46f1bdb3fb2fc2074395d59fff6b"],
	"teana-farewell":[1,"1","80ef0bf14b4d17b9b6008015db0802bf1a3be5b9cf59b60314981f8bc78cb866"],
	"won2":[2,"5M","fe844d390228cbe92489129debff441f84ecbfae71af2e23c87c0cf3930cefd7"],
	"won3":[2,"0M","a6d5f38f96ad3d66156f5b6a8296457b380723619d8d7d8c4e29d69ac0d1d0b2"],
	"won4":[2,"22M","3d68672f5bfd5f36f505985efb0395dbb6f0b9f0ec5e948f4fba52db0e519b34"],
	"jono-victory":[1,"120----013","5e3e5f76deb64dea3eb7e0ae55f5ad7d5bf9ab208a0cd80653fb5f30adb6bc78"],
	"after-seto":[2,"120200200030M","cce0a355102bd44223546d96957e44769a6a369673e51854c400353f5c97305e"],
	"round9":[1,"105","8e59ebb3be2a7b7469abb6a7ffba158f02493a2e7a5fb08764e818506c64c735"],
	"round10":[1,"2302-020","4357460bcc47bfc880340cbe4cc523e223344cd9af55bb970b965d666e8a52c6"],
	"round11":[1,"0010-100","8f14144e3f9ef5883f789a70e8430c7687724d53b21a27bed6fc1df7f6100029"],
	"round12":[1,"0100-010","018dd8b083c6d857e74ee713b0f0baa9101a07eaef6be44ec41d68b9f1d3c56c"],
	"round13":[1,"0002-0000001014241000100000101200010102312232223000500100003000302201003002202","c028e01fbe39ea7a45271f3f552744532f30f466f51f9bc92a89986e57b4a647"],
	"round14":[1,"0000000-100012","4484a684011718de0f3516b6cb886fa4864afa601fcba80ca73bd0afc86b3a8b"],
	"round15":[1,"0100220-12","d7d8b2147173a7f90aeb821a94aa324aea02b0625abd96f26215a52b2f0961dc"],
	"round16":[1,"22110-215","9b28c47bb4365f79677efe01c66bdd1276723b82f3f05e3fa3c112d914c851a3"],
	"round17":[1,"00002-1014410","7daecf4e71a6bf7a6bcdd8025b0d019007282f8ac8253713842b2f49b924890f"],
	"ruins":[1,"010000010020000020011032002","a1150fd8dcaa2f28803c9c2f5d755bc7f45c1ad56054a9a4f44f4dbaf1a377d6"],
	"match32":[1,"0020201122200010101","f17a02a5314ad870c5af59bd88a782a3d90abcd861f328dd7a521a3250231cde"],
	"rescued":[1,"0001200000022","4f95af0ce760de38506a016bbb8f3c193367a60cbddbee75aa8ec77b4d2d0584"],
	"rescue":[1,"1100011211","a8b0db111ea19e67e031d57a76ac1d67aa48256e8d6c0f02188ee3ac63847fec"],

}
const MENU := {"refuge":35,"procession":9,"gate21":41,"gate23":47,"gate25":47,"gate27":47,"gate29":47,
	"won1":31,"won2":36,"won3":63,"won4":2,"after-seto":46,
	"quick-game":0,"late-teana":47,"late-jono":1,"late-home":18,"late-v1":53,"late-v2":43,
	"late-rest3":27,"later-jono":56,"after-jono":31,"late-won2":12,"late-won3":62,"late-rest1":50,"late-rest2":10}
const SKY := "a0ffab907bf88bfc87a7861bd2b31aaa47d0bc831a448d40ecb4d5434d6e3444"
var count := 0


func sample(story: FMOpeningStory, digest: HashingContext) -> void:
	story._background()
	story._render()
	var img := story.raster.image()
	img.convert(Image.FORMAT_RGB8)
	digest.update(img.get_data())


func test_sky(story: FMOpeningStory) -> bool:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	story.page = 5
	story.shown = 0
	story.pan_time = 0
	story.prompt_frame = 0
	if story._pan_limit()!=160:
		return false
	story._accept()
	if story.pan_time!=160 or story.shown!=0 or story.page!=5:
		return false
	for i in 131:
		story.pan_time = i+30
		sample(story,digest)
	return digest.finish().hex_encode()==SKY


# Consecutive USA framebuffers from the last line of the invocation
# through the white fade. RGB555 in little-endian 32-bit words.
func test_seal(story: FMOpeningStory) -> bool:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	story.page = 18
	story._background()
	story.shown = 999
	story._accept()
	for tick in 959:
		story._seal_frame(tick)
		if story.music_id()!=(27 if tick<38 else (-1 if tick<614 else 28)):
			return false
		digest.update(story.raster.pixels.to_byte_array())
	if digest.finish().hex_encode()!="5952a824c76afd51d6b250c8625cb5cbbe218cecfff78c053ad9f78997aeef38":
		return false
	story._seal_frame(959)
	if story.page!=19 or story.shown!=0 or story.seal_time>=0 or story.locked:
		return false
	story.page = 18
	story.shown = 999
	story._background()
	story._accept()
	story._accept()
	return story.page==19 and story.shown==0 and story.seal_time<0 and story.seal_layers.is_empty() and not story.locked


# Captured USA transitions: number of fields, remaining eye timer
# and pre-Cross RNG state. These are independent input snapshots.
# Hash EVERY framebuffer (320x240, RGB555 in little-endian words),
# including blank fields, not just sampled text or face rectangles.
const TRANSITIONS := {
	"match21":["60e404db6c3fdabd205415055e3e21f5e76f2ce396010c387950c4a8c7e9cc17",
		[154,288,0x32a7e423],[172,288,0x2eb678c1],[172,288,0xf1d87ecf]],
	"match22":["8b9e9c60e2b625b90c1b4750be10443c75b86c6d10ae11ec3bfa887541ff02d7",
		[200,16,0x383c2a95],[200,68,0x1f0050c0],[200,28,0x394de3c7],[200,115,0x123902da]],
	"match23":["95c5113f2eab9468f7849e96b184e15bed22f3ecb1578b601be7e33237f9cd54",
		[154,44,0x32a7e423],[172,146,0xe2c26866],[172,110,0x5eee9f65]],
	"match24":["4080cc21342341be3c612d8d647b0171415a9dd57fe6172424d1d38c9f032ae3",
		[200,175,0x17c63e62],[200,33,0xf101db11],[200,135,0x71f9b8ec],[200,19,0xa13af563],[200,129,0x11b472a6]],
	"match25":["a9007c31e97a62b7516b77c5044c2cd57d1730d19ba1e17289844f67a19d51a0",
		[154,44,0x32a7e423],[172,146,0xe2c26866],[172,110,0x5eee9f65]],
	"match26":["ed60cf43b969d0f853219207b851f588290f90607e68fddbf6052a245691fc4f",
		[200,175,0x17c63e62],[200,33,0xf101db11],[200,135,0x71f9b8ec]],
	"match27":["061f5f26ba841d45cd536f4d318d5efd8f4216d65d018c4fa24f1e74b9d8c7cf",
		[154,288,0x32a7e423],[172,288,0x2eb678c1],[172,288,0xf1d87ecf]],
	"match28":["1c47b4efb56b4664a8c8d8c8633347cefe3c1312b1fbe679c3a42c8684bbc380",
		[200,288,0xe3b84ad6],[200,288,0xb2f83a4c],[200,288,0x1375cbf2],[200,288,0x8e9ca548]],
	"match29":["94970af121c95ecf001bb0bab4d2e5f6fcbb94b299b080c2f77f636b6c48a364",
		[154,288,0x32a7e423],[172,288,0x2eb678c1],[172,288,0xf1d87ecf]],
	"match30":["710739426cca03f334255a2c3d732978321206a98e26f4d4a041e669bafa49ff",
		[200,108,0x9ee38444],[200,12,0xf2712f9b],[200,187,0x9a6dd195],[300,3,0x21c2391d],[200,155,0x605e540f]],
}
var fields := 0


func test_dialogue(key: String, story: FMOpeningStory) -> bool:
	var data: Array = TRANSITIONS[key]
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	if data.size()!=story.pages.size():
		return false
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
		if story.page!=p+1 or story.outgoing!=p:
			return false
		for tick in trace[0]:
			story._dialogue_at(tick)
			digest.update(story.raster.pixels.to_byte_array())
			fields += 1
	return digest.finish().hex_encode()==data[0]


func test_council(story: FMOpeningStory) -> bool:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	story.page = 0
	for p in 6:
		story.shown = story.pages[p].length()
		story._accept()
		if story.page!=p+1 or story.outgoing!=p:
			return false
		# Six independent disc runs, four Cross fields before capture.
		var start: int = [110,78,46,14,110,78][p]
		for tick in 200:
			story.pan_time = start+tick
			story._background()
			story._dialogue_at(tick,true)
			digest.update(story.raster.pixels.to_byte_array())
			fields += 1
	story.page = 0
	story.shown = 999
	story._accept()
	story._dialogue_at(24)
	story._accept()
	if story.page!=1 or story.shown!=story.pages[1].length():
		return false
	return digest.finish().hex_encode()=="c623a8419e753a181ee64fce27bd692d5e56e2637fe50b434a47e5f13463be75"


func sequence(key: String, story: FMOpeningStory) -> bool:
	var data: Array = FRAMES[key]
	var frames: String = data[1]
	var choices := [{"id":"a"},{"id":"b"},{"id":"c"}].slice(0,data[0])
	if key=="ruins":
		choices[0].id = "world-map"
	var fifth := key in ["won22","won24","won26","won28","won30"]
	var cleared := []
	if fifth:
		for n in range(22,31,2):
			cleared.append("native:story-v2:match"+str(n))
	elif key=="match32":
		cleared.append("native:story-v2:match7")
	if not story.configure(OS.get_environment("FM_IMPORT_CACHE"),{
		"node":{"id":"native:story-v2:"+key},"available_choices":choices,"profile_name":"A",
		"completed_nodes":cleared,"rescued":fifth,"exploration":key=="refuge","arrival":3 if key=="refuge" else 0}):
		return false
	if story.pages.size()!=frames.length():
		return false
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for i in frames.length():
		if frames[i]=="-":
			continue
		story.page = i
		if fifth:
			var expected := 24 if i>=frames.length()-3 else (54 if i==frames.length()-4 else 17)
			if story.music_id()!=expected:
				return false
		story.shown = 999
		story.elapsed = 64 if (frames[i]=="M" and key!="late-v1") or int(frames[i])>=3 else 40
		story.menu_time = MENU.get(key,0) if frames[i]=="M" else 0
		story.prompt_frame = 0 if frames[i]=="M" else int(frames[i])%3
		story.pan_time = 160 if key=="ruins" else 1
		if key in ["procession","festival-duel","festival-pass","teana-next"]:
			var track := 15 if key=="teana-next" or (key=="procession" and i<3) else 52
			if story.music_id()!=track:
				return false
		if key=="refuge" and story.music_id()!=(13 if i<11 else 15):
			return false
		if key in ["shrine","shrine-council"] and story.music_id()!=12:
			return false
		if key=="shrine-council":
			story.pan_time = [86,74,22,10,86,74,22][i]
		if key=="match37" and frames[i]=="M":
			story.menu_time = 25 if i==3 else 8
		if key=="match36":
			story.pan_time = {3:11,14:3,15:71,16:83,17:91,18:324,19:337,20:347,21:341}.get(i,1)
		sample(story,digest)
		count += 1
	if digest.finish().hex_encode()!=data[2]:
		return false
	if key=="shrine-council":
		return test_council(story)
	if TRANSITIONS.has(key):
		return test_dialogue(key,story)
	if key=="match37":
		return test_seal(story)
	return key!="ruins" or test_sky(story)


# Use the actual match node and bridge flags. Include the first FB 80
# choice after winning, then every junction up to the exit.
func labyrinth() -> bool:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for step in 4:
		var story := FMOpeningStory.new()
		var campaign := {"node":{"id":"native:story-v2:match31"},"phase":"reward",
			"junction":step-1,"maze_wins":1,"completed_nodes":[],"profile_name":"A",
			"available_choices":[{"id":"right"},{"id":"left"}]}
		var ok := story.configure(OS.get_environment("FM_IMPORT_CACHE"),campaign)
		if not ok or story.pages.size()!=(3 if step==0 else 2):
			story.free()
			return false
		for page in story.pages.size():
			story.page = page
			story.shown = 999
			story.elapsed = 64
			if story._menu()!=(page==story.pages.size()-1) or story.music_id()!=22:
				story.free()
				return false
			story.menu_time = [23,10,60,7][step] if story._menu() else 0
			story.prompt_frame = 0 if story._menu() else [0,1,2,1][step]
			sample(story,digest)
			count += 1
		story.free()
	return digest.finish().hex_encode()=="a971133de89f3d8ba775d492bd06bcdb33b94781e1ed0962ff7f7a337f21281d"


func test_opening() -> bool:
	var story := FMOpeningStory.new()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var args := {"node":{"id":"native:story-v2:prologue"},"profile_name":"A","available_choices":[{"id":"simon"}]}
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	if not story.configure(cache,args):
		story.free()
		return false
	var moves := []
	story.advance.connect(func(id): moves.append(id))
	story.begin_prologue()
	var intro := story.prologue
	var ok := true
	for shot in 6:
		ok = ok and shot==intro.stage
		for t in [258,216,216,216,216,1344][shot]:
			var complete := intro.present(story,t)
			var song := 1
			if shot==5 and t>=200:
				song = 2 if t>=274 and t<1173 else (12 if t>=1285 else -1)
			ok = ok and not complete and story.music_id()==song
			digest.update(story.raster.pixels.to_byte_array())
		if shot!=5:
			story._accept()
	ok = ok and moves.is_empty() and intro.present(story,1344)
	story._accept()
	story._accept()
	ok = ok and moves==["simon"]
	story.free()
	story = FMOpeningStory.new()
	args.node.id = "native:story-v2:simon"
	args.available_choices.append({"id":"b"})
	if not story.configure(cache,args):
		story.free()
		return false
	for t in 203:
		story._dialogue_at(t)
		digest.update(story.raster.pixels.to_byte_array())
	story.free()
	return ok and digest.finish().hex_encode()=="0b6aab88c68ce7600a73893572e8b6e6a0c20bb67c18166ac96348b26c28208d"


# Settled scenes at the ruined palace, including the path through the
# guard before Sadin, the optional second visit and discovery of the map.
func palace_pages(story: FMOpeningStory, digest: HashingContext, phases: Array) -> bool:
	if story.pages.size()!=phases.size():
		return false
	for i in phases.size():
		story.page = i
		story.shown = 999
		story.elapsed = 40
		story.prompt_frame = phases[i]
		story.menu_time = phases[i]
		if story.music_id()!=13:
			return false
		story._background()
		story._render()
		digest.update(story.raster.pixels.to_byte_array())
		count += 1
	return true


func palace(story: FMOpeningStory) -> bool:
	var choices := []
	for i in 8:
		choices.append({"id":str(i),"unlocked":true})
	choices.append({"id":"palace-guard"})
	var args := {"node":{"id":"native:story-v2:temples"},"profile_name":"A",
		"available_choices":choices,"exploration":true}
	if not story.configure(OS.get_environment("FM_IMPORT_CACHE"),args):
		return false
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	story._ruins()
	story._accept()
	if not palace_pages(story,digest,[3,44]): return false
	story.selected = 1
	story._accept()
	if not story.city or story.selected!=1 or story.music_id()!=11: return false
	story._accept()
	story.page = 1
	story._accept()
	if not palace_pages(story,digest,[0,1,31]): return false
	story._accept()
	if not palace_pages(story,digest,[3,0]): return false
	story._room(true)
	if not palace_pages(story,digest,[3,1,1,1]): return false
	story._accept()
	if not story.city or story.selected!=1: return false
	story.destinations.erase("palace-guard")
	story.destinations["search-room"] = 8
	story._accept()
	story.page = 1
	story._accept()
	if not palace_pages(story,digest,[0,38]): return false
	story.selected = 1
	story._accept()
	if not palace_pages(story,digest,[1]): return false
	story._accept()
	if not story.city or story.selected!=1: return false
	story._visit(FMCampaignPages.GROUPS.papyrus,"city")
	if not palace_pages(story,digest,[1,3,3,3]): return false
	story._accept()
	if not story.city or story.selected!=1: return false
	story.destinations["palace-guard"] = 8
	story._accept()
	story.page = 1
	story._accept()
	story.page = 2
	story.selected = 1
	story._accept()
	if not palace_pages(story,digest,[3]): return false
	return digest.finish().hex_encode()=="6b7e52148423b0c33cbd6210d2023879a7d5a982666ed6ac746715009d2d34e4"


func _initialize() -> void:
	var failed := not test_opening()
	if failed:
		printerr("New Game opening mismatch")
	if not labyrinth():
		printerr("Labyrinth reward or junction mismatch")
		failed = true
	var visit := FMOpeningStory.new()
	if not palace(visit):
		printerr("Ruined palace mismatch")
		failed = true
	visit.free()
	for key in FRAMES:
		var story := FMOpeningStory.new()
		if not sequence(key,story):
			printerr("Story frame mismatch: ",key)
			failed = true
		story.free()
	if not failed and count==684 and fields==7990:
		print("FM_STORY_FRAMES_OK · ",count," dialogue frames, ",fields," timed dialogue fields, 2669 opening fields, 131 sky positions, 959 seal frames")
		quit()
	else:
		quit(1)
