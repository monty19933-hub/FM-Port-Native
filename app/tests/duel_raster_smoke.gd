extends SceneTree

# SHA-256 of the unpacked RGB24 pixels of the original 320x240 framebuffer.
const Travel := preload("res://controls/world_travel.gd")
const GOLDENS := {
	"h3":"5815899bb5cd1a3b7ad4bb84cf07bba9adcd19f7c04dbd826c55569f1c6ab9f1",
	"h4":"e182fe956200908699c05427eda00c394a322c5dd02d5dc143ec81658ab30069",
	"dl19i":"3ba437172a7359ebd092cf0b0c879eaef2048b6e84d5eb17b0ff10f30a2f2a63",
	"dls0":"abca90bbe82d0f8eed072dc05294c264bc89ea0f53e07148ecc65378427f4eeb",
	"dls1":"e7f98e45c83080752ba6bc04bc28efefcbf9d5cff54cbad51e16839c5d933ec8",
	"dls2":"3b8ebf4bb39926952849631fc927be54046f227f9d5e83b5929d8f459831910b",
	"dls3":"2e2f611fa59f9135230c087dc64892e2e3a6050f7babe1b9fc73c4bf76998b64",
	"dls4":"1e4d375010cc1e463b111fd85655400453f8447602e32524f4c0959668806d90",
	"dls5":"ac0682b17a0714d5c1b19751830d550f09d294ed77b51342306890dbb98a7608",
	"dls7":"9727c8579ff726568b0bc0695f94555a30f4f29027c92c69d9536c97f386ef59",
	"dls8":"878d0c3b606a15f26f6e4aaa25497d4685477e0c461bffa68e75f3b0a40e29f5",
	"dlp":"c64fd0bacc64a09340545cd0441bd6cfd33b8bb970516dcb484d9d37d9e1e636",
	"dlk0":"fb860fb0c05a861c2f58cd32114125bc1dcf85b6c603eec032b5b39f73734ee8",
	"dlk1":"303c58b37554b06a6e8d7c91b175547ebd5613f866fa4877860b7e09767c97a9",
	"dlk2":"a43e49535fb91ed36b8569a134ef3459ec3291d8537060b8aa378c4a4b5c79a3",
	"dlk12":"5602cf0add03f05843134a9b6374d9222748fc3798add70356f5548b408abf7f",
	"dlk13":"b13ff0648761f2bd0f3f427df95e8875f8770d22a6b73647f3eb7172c03ee796",
	"dlk14":"097c7d49f9ce9aee02b74224bf045a4fd8e91a726d8e22b0b2d7600f82346234",
	"dlk16":"9b65d2de28ba0e3f8a66d4df01fdf190c1ad00d4e2109a830b5cbc8d63df80bc",
	"dlk17":"66211448c2ae99d98ba660841743075e136da1365474fa8e2f503ace8cf361e7",
	"dlk18":"142ac169765d0b626c6ba4d35be656c57d2ded8dfdb21f1615fb7823cf67e64e",
	"dlk19":"21958838b07e27fa6c642febb4fd3323ce59eb94b27a0f18b1a84f4388643df7",
	"dlk20":"15416a6d758450a6ef1d886b7efcab6cf420099157c66808e5b479217527a013",
	"dtm0":"992d8a9b275f4ea4f92b22a458fe7023ca200dbf70e088cdf4c69de0d873fa16",
	"dtm1":"169dbbb3649a41df5a3e150b6c890ec8e128559c353462a1e594181b2e481743",
	"dtm4":"a8383a9c096bfb075d7e5a505f4fc2e5e9f72a66b7a9c3c65cd41dbf42276e63",
	"dtm6":"5ef1d0ad794f2eaba50225f6b41096a47629857df4214954ec401b882d9f7509",
	"dtm7":"789ac0b106da4af50a08419dd530fb0cdb1f52af5c1a075d9dbd54e1be4f4778",
	"dtm8":"d0b05a97d6627d444cd854461a774e32d35ac7f77a1c7db9cc49c22c7be2d166",
	"dtm10":"f6f83c851b222c51ec5d3161d9a18113f22a3aba5a6b28a78c2ed842f84c59b6",
	"dtm11":"966d9eb255147fb680ac83bcef2b7c4443daf6c32bd6066fef7b19b1ec09a1ff",
	"dtm12":"4376455e878845151f570954d6ce7b7525ae889a4afff6273c24eb487f18c843",
	"dtm13":"31d88be37af148a4f316899f651ba84a4165856c0dc8a1dff26d404cd6c70f54",
	"dtm14":"3a572bf41abc43bdfc3646ec927b738bf6ff17ee8966599e9433a41e14f0cea2",
	"dtm15":"1484742a258952175ef673750e053bb7e46fecf5e4532303775b625d636de752",
	"dtm16":"75b47d92a806c4337f256025dc10c5774e715dbc797fc8114dff3441f9129e17",
	"dtm17":"7787ee3151aca08d71caadfc3e8a38ef2aae0b901010f8dac463f453fcce38d0",
	"dtm19":"7bae9d9ded657ff497330f568bcfb60dad50c56aefdb685a3ae7be039da5c20c",
	"dtm20":"a0c5fd20ba72bed39d4e9ebc5d2abd86c37d51f089ed8659f23b4ca344c8589e",
	"dtm21":"d3cb46015d57bcfac0d7e2dc1d0f76d99874570a86bfce7e9a8b9b47f4a46329",
	"dtm23":"fbc3a15d1d391e1c15f4a898ee5db981779055ed2d533870acb7029d585c28f7",
	"dtm25":"59e88e9df4a4c7c5bd61d63d8393f6bfe8b2e20ead1b6919a794dcb50dd5c5e5",
	"dtm27":"949a30aae9415279599d30ae2e7461524732fd6df688b237fecf30081784f2d9",
	"dtm38":"bc049661d6064bbf67b6ecc41f45cbbd1e861aa8e2d920ad824a0006cf819a9f",
	"magic_reveal":"8eaf245d9f8ad836f84feaaa8b3350cd35889dc83d91dd23578b0cdb4c0d6418",
	"magic_browse":"9a48e837c89d13a3385fa8dd7c73d25db848801c4206fbfe3da92ca7dd0d8169",
	"magic_place":"0012c7cc1a43004ab422a1475a9a3940bc77515ca999b2fd639b6b38a13eb2a9",
	"owner00":"e4207378fa441c771420b49541c90dc11b43101fdb9351ce419d9907e3ea864f",
	"owner01":"d2264b1fef7b551f7bd469cee7fc0e6af56cdfa7261bcd3d24dcd79284959a82",
	"owner10":"34dbd630f20604b6ab7c381dd0697e5c0c03f87e8bf96c5788db92ef69005c6f",
	"owner20":"0395b34416c04fbf7441afaa07f22d04119d4b9a0e2c9f4c4d994956d0a74554",
	"owner21":"a730d4f2f397830dd1e077387e5b9ac38227ca5ffec10d977d364c7d8579bbe3",
	"door":"75ae3de99ebbdb4ffa3300aad34ec49fbe55199fd9146f72d72661e962f3c4c6",
	"guard1":"3a1c3106822d45240ef451889660b71c2c2f494417a4f1012ae7bdac64bae947",
	"guard2":"224c94d6e2de42059e1766e414b0052508e3206e6e0fb6dc7dc73ed20d080119",
	"guard3":"ec79f4a09ccac7049b35150bc2f5e95b399d94d3cf708fbbe8f972b56a743ada",
	"guard4":"b563ed5a305f6ce931cf0654b9ce613d86679bb0d733dfd983428c0d7ae505c7",
	"guard5":"2519e317a676a9ce706cb85739462074d36f27353769a32050fcc1ca8c702406",
	"rescue":"00a30404b8c4193295bb3e40761686405308cc4aaade808560945dd66f45c53f",
	"temple":"d7d2d86776a74f26bdfbc40c410f87ce3934ba99f3eea90b0bec6bb11b86addb",
	"mage":"11b45ef34039f552a7510c7489f6770ac8c5ec507fbafb9d8a8da790c68e1b24",
	"scram":"ac3c06d66c1d3643dea97742b7ca01b526d77caf2ca1ed63298c769f9babb727",
	"secret":"f32f0e19d1e952cf98d808a2482d4225689d0a4b3d1812ef7c95581ad8891389",
	"vast":"cb54f4cb58d47cd714dbb825b6b234bf3e6ecfe8016cbe8ad3e2bbb4d47073e1",
	"terrain1":"948afd232a76efc7d5813a064f00f3545bcd57abfb89314057a101af301341ee",
	"terrain2":"10bdbe7f0326e5e1871afa9e3049e547e2af0b66a703345ab09597be8629b704",
	"terrain3":"85ae123fe1d7a5e6fb055db0b5f0e944e8fd9fa49b13adacc240578a06360e20",
	"terrain4":"6fccb94d4d548e5d0a5b9d60ba66d5ac8ad5291ac02dd825fdd915ee032cc11d",
	"terrain5":"c9b2f52e1d2c738595154c4970aaff23bd3541d631e7cfc65ac79aa6e48d089a",
	"terrain6":"31f17e219a0b364873038fcd562ff8c79afb7ed56971570fe88614538b3d4aa8",
	"call":"e1cf6c7866605c719a41b6f6b5710279b170274e15dc84144dd19d161034d555",
	"together":"72efdd35c2fd452fd10f62d3b8993a697e630ba4c41fc3bc6e20128a509bb085",
	"sadin":"3f2aaab7e18aed84c84642ec18185cf57e137c65fa3471b34c222e50805bd9e5",
	"wall":"2e5bc24581233856bc09c18d27c661a740bfad731f7fc1a0d77b7410449c5550",
	"jr220":"0666716dbf3e56ae2ac6507c60fb9284cea4c08bd921d1c69e1e952b3ff26469",
	"tr220":"01a2b9b5827dae869ec11496c24b5b7f2af98cfada323a779e159b162cfefd9f",
	"dd220":"bc333590690052fdda4b30c38b8b84bef43b846d1824924b1c1b0231caccac3c",
	"dd221":"1a8f3b59c9e0071eddbbdef9c0b4bf30616bee9e085e8ecf14306b0b21306676",
	"dd222":"4c0269635abb092755c673279d08f1e2ef39b18591fc01fcb19e63480262b0e5",
	"mapc":"71487618b4e9678931a56d21f3b6ed8f76c98f3730feffffda876fb2f1a16a63",
	"vv220":"8b83140c9a7ba48256d38aade47ebce0d572e1657bcb5dd287efd573d292d02a",
	"vv221":"c9e6ce60ac946157f4c4762634fef1ed6631b08ece65be786772c9c28c1cec25",
	"vv223":"41d48aa6bff20f419b86320b7ead49239363ae05396e8fc6e48d02259838ac5c",
	"vv224":"297ee75c09b201bf43494f1dc691b152a45099107437299fa343c5846fda9721",
	"vv226":"f13c3b9753c6fc4585a61527b0640c154233b295e1abdc1a5086fc8149deb29a",
	"vv228":"292728d954b4d59644c856ee4b34b4d2d1514649ef39a7256abfa0f2dd42bdda",
	"vv2210":"50b2d3b3428d73fded8fe0dd091539e41f705b53450b87df542b587e4a9f5224",
	"vv2211":"fa6dd0e663b77258e4301ba9e4ad9962308241e2c4053904522886049a7400be",
	"vv2213":"9c8afac47cc455a67924786ddad6560d256cb768d5de6c5eab240151a9c40213",
	"vv2214":"4cc0dc2dcb40fbe8a57132628c4515d3a878c743636e6d1bcbc85b5627f03e1e",
	"vr223":"f8bb5aaa141fad6eb1ff85800c5ae32e96adf173ade1e6cd1351c03e7b9b39eb",
	"vr227":"01a8f9c44f67e4725c43ddf08dc50ae656e9dafbb85d10df4eba2893b54db553",
	"vr228":"5ed5792f7fbea63df35735b36e3d1eb48d2af7c51cb26e9264a42ada2a9312a7",
	"vr229":"18a8a4c914be5a0f6beb11ad8229630019a8d9ce07c36512fe0349b285624cb5",
	"vr2210":"0a8e46baecc271cbaa88b790535feb51431e02677ffcd419f58498e888a6764c",
	"vr2211":"c3ea41622bcf440bde7872cdf906906d800d6ab980e219ec79c523bd67d330b7",
	"vr2213":"7c3527e6bf7a75a6085e520a0b016f81bf98d1452e9d947f5f0619d41d88caa7",
	"vr2214":"d5bbfe3c64c711ccef0bb63862556d44b94abbe36044521b7d7e28507505a2ae",
	"vr2215":"9ccd1ad962fcda6b4cab7c497d8a7c642cee453632f8aac51038ff167e8d2e96",
	"vr2217":"182e73f1a9afa09763499a2f1e83ba475a7e094294285d8cc6850817c566e82a",
	"vr2218":"89f656a8883cdc1993798aab139dd1448fc6bc5d6c4131c856c0d8bdef5ff2e4",
	"vr2219":"eeff80c3bd3e6fcef7efe14a14a1897a0dd774564db0919616906bdfd8a197ee",
	"vr2221":"716d72962333e1584d4420519171afa8e9509be1131b16dcb6b8b694f973164b",
	"vr2223":"1d49af113dbb7aca04773380db35cd20674c786271a3e7e1d8542bc17152e718",
	"ve230":"1677c4043ac33242fe1458b7524e9521435667e2c024a96139aa8e82dd19d894",
	"ve232":"0e2288d349a763d8fee06a758ebd86c2cfd00475bfcbaa6da78f2cda845a208a",
	"ve233":"0c924b00794a054a07097ff3b93bef819ede12dc47f9967ea4f972d3ad246781",
	"pan0_0":"b868231f42c0c1fc50599d90737eb23e511328832aa6a4701c83d568bd33e5d9",
	"pan0_1":"fb21fa373c9fe283be02faf503a90074b42f8b57078aac67952b3820a7aa903b",
	"pan1_0":"1548e658aaaa038d3813ecc1938dba548ba405ac15e46e72ff21eccb374bfa10",
	"pan1_1":"f8eff80b1e4366fd2a0945c68a0887e1b2b6df471e20795f93ed10435ad5a57b",
	"pan2_0":"e37d812bea402add9313458d323974f9c33c48ff0069e7310b15b7ecda6e291b",
	"pan2_1":"45e73cbfff6fbaa0fda42214a236fb3b9b298f7406b0c4ed39f3f149af76e5dc",
	"pan3_0":"8a178d467700833bac53084bbbda85f8c45994391541a2b6ac5b782bfedff097",
	"pan3_1":"f849ad644c7b95326fdce112b0f38a4070466cffd611f94bbbb0427cc06e106e",
	"pan4_0":"43da9175ac1a91eedc442584e1d2facb7e7408bc0df3bc4fd26be17bd6508836",
	"pan4_1":"d42bc0eae8699dc51f61f2e5248296632051ab080a9a70552381361cecc907a8",
	"pan5_0":"b109aa4cf8b7c40ea32e406e88102eb9f32a7d230e1d33d335834126f5fb068c",
	"pan5_1":"72e958ec564ffccff840a619bccff068c3b80386c5cf0f8840b2fb683fdefc1d",
	"pan6_0":"691c86ca4f660d0c9c80dc9f8a0a5dc39bee0cde2da58963f141020a077c1360",
	"pan6_1":"a07b2a5316ba1ba76b960a9774489e0b0e2eca4a140470ec522794cdd0ef9adf",
	"pan7_0":"ae98888f6b9c8b29def80c4014c09625b68f26ad348444ebf5b7725027b6714b",
	"pan7_1":"556e413879bd8e6ee7f95c3f0ca54ab167c53afa2dfca922f3646954149137ad",
	"pan8_0":"b22f3bb697c4b16af9948bbb109b2ba911e37e9b1e66338e1923410d66088257",
	"pan8_1":"2990e8b4a601e4aa2dc9330d2ff46d7c788f81fa6144446c1c6889bc18784749",
	"full7":"972a27b00eafb3852f2912813d26380f9a5849ba86f326d694b95d6d89d9e613",
	"full8":"454dffe5cda30b33bbc73ea4b792af74adc856670e091a1feccdfd4bfe207f31",
	"e9":"542ae7c7f21099644a5e64592d86bd2a397578a08c8d05e205e432db0888ef71",
	"rground":"0edf5a3319f30510b73577324b098a5422e9d76029b3b3c58ec90cbfe6d3f8a1",
	"rpal":"f483820dd1c8b393e4c714a17db7f4e16bbb776dc6872bcbcf4bc1ac50074952",
	"chapter2":"3bbbaf52db5acb9b84e8cc061fe9ef62c79bcc3fff9a8f04d16475acdb479622",
	"rstore":"e98de63ae756c38861fb4c80d9526ab529c016cc11cdca96e2f6460323ecb7df",
	"rshrine":"efbc2894f719b8f07d732179833d4f5d99406965c6efda54ab49cbf0a0cf4654",
	"w0":"387557fcd37d940112536eb90c79b8599af945cf2019f0200dd947299c4f54ee",
	"w1":"160748bef74f7ed8460622eda45d4a7342f8b31688755e417ecc2f06334b0112",
	"w2":"051a0831c03f900efd008d3b67fd70dc50d4d39d385416fc3eddd7b8971bb46d",
	"w3":"7a29a262852eaaa7eb6884f1573c2aba58c8383c968942902aa0ad212d0e7cb0",
	"w4":"2271c55946ecc176b2d5a924212faecd798665753bde593c7fefa4b8992459ed",
	"w5":"f0633e130c159375911991949ec4363bc803d4f23871915169ebe3807042e6e5",
	"w6":"f20ab4f54482825b3ab54c48e19e648f962146362e19e2d15aed3fa49509dfaf",
	"w7":"92b56f2488080b82f26098e572ec2fe3dc80b7768da24c8ca9f483e16d4a6748",
	"wl1":"5a777c96297a93ff6971daad615848b9b3c749cbccdbbbfe8c23a33d2510bae5",
	"map":"3940517806e1d1d2ca9be55eac0df9b33bfa08cac615d0993a3c063712672279",
	"downmap":"c16ee1b283ec01b73f532d68fa645983f6068de239acf35039983e841dadecf5",
	"midmap":"51e8f8e8e6b776e9e0559457ec44d8680140f566f5eaa7fa52f385444f428646",
	"shopmap":"1e1fb1ee1a6becc7255de6f374c144f3f5b0c677c0dcf5ec9a32d6447efc8d31",
	"rightmap":"810f272ec71e10be07c4e58f9d3bcdbb2f3151db243aaecd6dc0f435dfe6cc95",
	"atk5":"63f37e302f2194cbc9a959c67a79f5530a460f6dd1ef58ddb664bb2709b5280b",
	"atk13":"b3d6206851d0fd6ccbdfd66e99b0076ac66ede587cb87d6589a1dd8dd3bf1e61",
	"servant1":"fe3ad072646a4496837dadfc9491983c498d085708939f58fdfcb17b4bfdab3b",
	"guards2":"75c96003d03e9511c6b69b87918b208c90b03ddd58352dd237bdab2f6642deab",
	"power0":"64e0e81f6ec08a5ec3d8bee74c5ba89003367e0681b43fa43fe3e0a8f57d44a2",
	"puzzle0":"f2fa7fc6a100c86596c253ae8f5b569d81b825a7d895461551790be3866ff121",
	"refuse2":"f728ebeb647e9783ad5b484dd65d2814eeb8afdd65f5cf013aee879c8b47b0aa",
	"heishin0":"28ff28b82637953bf51be7de06274213ed6545d3486943fdeb62a404d55d1e8c",
	"cast":"a26e0e6fd1baa12acc1a8484cd77431924c7344f60fd5699938a974763ae9130",
	"marked":"ca470740fe2110cba86e3d96e80a6001befb2f980ffe35e42bd9ac895beedd38",
	"marked2":"3154d6548d2024f3727ab3a09652dcba0b3ace1a9d92719b871733bb4f3f2ee9",
	"spin":"716429caf597e3891080a19f8b3977a41faeb24a413cd38cb1f9aa5cdfb41143",
	"spin2":"30fcd2a04c9216fa50236d1e6d968a5504b8d5f2a9b06d81bc062d0a97ab6113",
	"one":"7533d7d8500f23e0aff9c5479cbd373407b90671fb5b12ebbeeb6bc230506624",
	"two":"86a5cb507b12849a9eeb3bd37bb7376b4f09e2c159938da988b0009f22f39678",
	"three":"6f00c365c691009b0db769eb938ec237f4f185609ad4f21399b8c7c3f7ec235b",
	"five":"bea25e33438798f5adc116201cf690473edb00f89660b337f96cf82499bcb031",
	"rise":"b52cdb6971f441f6021b634013781345b2eada79353029ecc4544d2da4614f68",
	"rise2":"46e93988af4e363b5822d077e4e792dabffce5abc32865b2e1018c17903351e7",
	"runaway":"267329ac721445a54058b319c26e02691cf3dece15abba74a88c327b21c7aa9b",
	"pal2":"eee4d1d045a8dab8bfd589d1d87d7041a5ec2bd9021ab475585e0eec28350366",
	"duelg":"15c934073d2cc4fab7a19499ae522fbbdc49cad06a94e1dbc29609d964881395",
	"ask":"16e2b578e3c8f07425ce1a3215a57084e326fbbdee17a07f334df02de7f94079",
	"other2":"725821fd346b59bbc648d70fd15e290408dd05132a0b0f4be7633f88ea020a9f",
	"vil3":"e64658bcf1e9e8fb96ad23e589390c551945c78cc8442634c891f53a2240228e",
	"heishin":"bf953ac7dc4646250ac2cd184ae56d9479b5e3fbedf808e43a23c7d9ccca1eda",
	"start":"326232c249f088d7c243b43cf51978cedb662f990abbdef1e728beb17b770bc0",
	"right":"6afbd1a9d02c6d027fb85e70cdc168f70823fc9e9f7b85f76cf453384deb4d10",
	"rh2":"6e5122006889cea7a9ac025670f2a32b7525c989961cd085875a99480c89de26",
	"sel":"163910b1ceff84d8c5249dee8434bafdcadd7e21ea8e594a4956a479e3ed6e13",
	"front":"6ad8e138c8218b049ea5fd1795a5202608279c8c416d2d52c6d534d698764935",
	"info":"9a66826fe822941413e5cd9084f9449f30b362dc361d2cdc773240cafba749b8",
	"eqinfo":"6bf35a6a32d95fdba0a83124841624dbd005facb04cec76444cdc27f587791a2",
	"mwinfo":"c468b24e3a3f39010c84d6e8a08366f97e969c19ab2329194cb8da95103e3ad9",
}
var failed := false


func compare(img: Image, name: String, folder: String) -> void:
	if not folder.is_empty():
		img.save_png(folder.path_join("test-"+name+".png"))
	if not GOLDENS.has(name):
		return
	img.convert(Image.FORMAT_RGB8)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(img.get_data())
	if digest.finish().hex_encode()!=GOLDENS[name]:
		printerr("Original frame mismatch: ",name)
		failed = true

# Match the age at each reference screenshot, independently of the
# live cursor, whose spin is continuous through every change of place.
func city_sample(story: FMOpeningStory, place: int) -> void:
	var city := story.city
	var phase: int = ([8,8,1,8,8] if city.ruined else [6,0,2,2,6])[place] if city.world<0 else [6,7,4,5,8,1,1,9,2][city.world]
	var frame: int = ([8,3,14,8,14][place] if city.ruined else [9,9,6,4,6][place]) if city.world<0 else 0
	story.raster.pixels = story.backdrop.duplicate()
	city.draw(story.raster,place,frame*6,posmod(phase-6,10)*4)


func _initialize() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	var folder := OS.get_environment("FM_DUEL_CAPTURE_DIR")
	var renderer := FMDuelRaster.new()
	if not renderer.open(cache):
		printerr("Missing verified WA projection")
		quit(1)
		return
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join("catalog/cards.json"))).cards
	for terrain in range(1,7):
		var board := {"terrain":terrain,"players":[{"life_points":8000,"deck_remaining":40,"hand":[]},{"life_points":8000,"deck_remaining":40}]}
		compare(renderer.render(board,0,"deal",5),"terrain"+str(terrain),folder)
	var hand: Array = []
	for id in [475,314,558,161,174]:
		hand.append(catalog[id-1])
	var state := {"players":[{"life_points":8000,"deck_remaining":35,"hand":hand},{"life_points":8000,"deck_remaining":40}]}
	for sample in [["start","hand",0,28],["right","hand",1,20],["rh2","hand",2,8],["sel","turn",0,10],["front","turn",0,0],["info","inspect",0,12],["eqinfo","inspect",1,0],["mwinfo","inspect",3,0],["zone","zone",2,0],["cast","guardian",0,0]]:
		var img := renderer.render(state,sample[2],sample[1],sample[3],0,sample[0]=="front")
		compare(img,sample[0],folder)
	compare(renderer.render(state,0,"hand",28,0,false,0),"marked",folder)
	compare(renderer.render(state,1,"hand",24,0,false,0),"marked2",folder)
	var placed := state.duplicate(true)
	placed.players[0].field = [{"card":hand[0],"slot":0,"guardian":"neptune"}]
	compare(renderer.render(placed,0,"field",5),"put",folder)
	var motion := FMBattleRaster.new()
	motion.open(cache)
	var duel := state.duplicate(true)
	duel.players[0].field = []
	duel.players[1].field = []
	var magic := duel.duplicate(true)
	magic.players[0].hand[1] = catalog[332]
	compare(motion.magic(magic,catalog[332],50),"magic_reveal",folder)
	compare(motion.render(magic,1,"place_magic",8),"magic_place",folder)
	magic.players[0].back_row = [catalog[332],null,null,null,null]
	compare(motion.render(magic,1,"back_row",5),"magic_browse",folder)
	for i in [11,17,35,41,53,65,71]:
		compare(motion.summon(duel,hand[0],0,i,false),"ss"+str((i+1)/6-2),folder)
	var clip := {"cards":[catalog[8],hand[0]],"lost":[false,true],"seed":0x6745e39d,"damage":200}
	# The undimmed first field (VRAM small +10) precedes the first
	# 0x620c0c0c subtract command. Preserve the old reference hashes.
	compare(motion.clash(clip,0),"atk5",folder)
	compare(motion.clash(clip,147),"atk13",folder)
	var city := FMOpeningStory.new()
	if not city.configure(cache,{"node":{"id":"native:story-v2:city"},"available_choices":range(5),"profile_name":"A"}):
		failed = true
	else:
		for i in 5:
			city_sample(city,i)
			compare(city.raster.image(),["downmap","map","midmap","shopmap","rightmap"][i],folder)
		city._ruins()
		for i in 5:
			city_sample(city,i)
			compare(city.raster.image(),["rground","rpal","chapter2","rstore","rshrine"][i],folder)
		for i in 9:
			city._show_world(i)
			city_sample(city,i)
			compare(city.raster.image(),"wl1" if i==8 else "w"+str(i),folder)
			var stop := (i+1)%8 if i<8 else 8
			for j in 2:
				var a := i%8 if j==0 else stop
				var b := stop if j==0 else i%8
				city._show_world(a)
				var route := Travel.route(a,b)
				if route.size()!=[15,27,23,15,31,31,15,15,15][i]:
					failed = true
					continue
				city.city.paint_step(city.raster,route[7])
				compare(city.raster.image(),"pan%d_%d"%[i,j],folder)
	city.free()
	for visit in 3:
		var store := FMOpeningStory.new()
		var options := range(8)
		if visit==0:
			options.append({"id":"meet-shopkeeper"})
		if not store.configure(cache,{"node":{"id":"native:story-v2:temples"},"profile_name":"A",
				"available_choices":options,"exploration":true,"arrival":4 if visit==1 else 0,
				"shop_met":visit!=0}):
			failed = true
			store.free()
			continue
		if visit!=1:
			store._ruins()
			store.selected = 4
			store._accept()
		if store.music_id()!=15:
			printerr("Wrong Hiding Card Shop track")
			failed = true
		if store.pages.size()!=(1 if visit==1 else 2):
			failed = true
		for j in store.pages.size():
			store.page = j
			store.shown = 999
			store.prompt_frame = 1
			store.menu_time = 57 if visit==1 else 49
			store._background()
			store._render()
			compare(store.raster.image(),"owner%d%d"%[visit,j],folder)
		store.free()
	for sample in [["heishin-again",0,0,0,"h3",1],
			["heishin-again",1,0,0,"h4",1],
			["shatter",1,0,0,"dl19i",2],
			["shatter",3,0,2,"dls0",2],
			["shatter",4,0,0,"dls1",2],
			["shatter",5,0,0,"dls2",2],
			["shatter",6,0,2,"dls3",2],
			["shatter",7,0,0,"dls4",2],
			["shatter",8,0,2,"dls5",2],
			["plead",0,0,0,"dls7",2],
			["plead",1,0,2,"dls8",2],
			["sleep",0,0,0,"dlp",1],
			["sleep",2,0,0,"dlk0",1],
			["sleep",3,0,0,"dlk1",1],
			["sleep",4,0,0,"dlk2",1],
			["wake",0,0,1,"dlk12",1],
			["wake",1,0,0,"dlk13",1],
			["wake",2,0,1,"dlk14",1],
			["wake",3,0,1,"dlk16",1],
			["wake",4,0,0,"dlk17",1],
			["wake",5,0,2,"dlk18",1],
			["wake",6,0,0,"dlk19",1],
			["wake",7,0,1,"dlk20",1],
			["wake",8,0,0,"dtm0",1],
			["wake",9,0,2,"dtm1",1],
			["tournament",0,0,1,"dtm4",1],
			["tournament",1,0,0,"dtm6",1],
			["tournament",2,0,2,"dtm7",1],
			["tournament",3,0,1,"dtm8",1],
			["tournament",4,0,1,"dtm10",1],
			["tournament",5,0,2,"dtm11",1],
			["tournament",6,0,0,"dtm12",1],
			["tournament",7,0,0,"dtm13",1],
			["tournament",8,0,1,"dtm14",1],
			["tournament",9,0,1,"dtm15",1],
			["tournament",10,0,2,"dtm16",1],
			["tournament",11,0,1,"dtm17",1],
			["tournament",13,0,0,"dtm19",1],
			["tournament",14,0,1,"dtm20",1],
			["tournament",15,0,0,"dtm21",1],
			["tournament",17,0,0,"dtm23",1],
			["tournament",19,0,1,"dtm25",1],
			["tournament",21,0,0,"dtm27",1],
			["round9",0,0,1,"dtm38",1],
			["match19",0,0,0,"jr220",1],
			["match20",0,0,1,"tr220",1],
			["decline",0,0,2,"dd220",1],
			["decline",1,0,1,"dd221",1],
			["decline",2,0,0,"dd222",1],
			["valley2",0,0,0,"mapc",2],
			["valley2",1,0,0,"vv220",2],
			["valley2",2,0,0,"vv221",2],
			["valley2",3,0,2,"vv223",2],
			["valley2",4,0,2,"vv224",2],
			["valley2",5,0,0,"vv226",2],
			["valley2",6,0,2,"vv228",2],
			["valley2",7,0,2,"vv2210",2],
			["valley2",8,0,0,"vv2211",2],
			["valley2",9,0,2,"vv2213",2],
			["valley2",10,0,0,"vv2214",2],
			["valley3",4,0,2,"vr223",3,95],
			["valley3",7,0,0,"vr227",3],
			["valley3",8,0,0,"vr228",3],
			["valley3",9,0,0,"vr229",3],
			["valley3",10,0,1,"vr2210",3],
			["valley3",11,0,0,"vr2211",3],
			["valley3",13,0,0,"vr2213",3],
			["valley3",14,0,2,"vr2214",3],
			["valley3",15,0,2,"vr2215",3],
			["valley3",17,0,0,"vr2217",3],
			["valley3",18,0,0,"vr2218",3],
			["valley3",19,0,0,"vr2219",3],
			["valley3",21,0,0,"vr2221",3],
			["valley3",23,0,0,"vr2223",3],
			["valley7",0,0,2,"ve230",1],
			["valley7",2,0,1,"ve232",1],
			["valley7",3,0,2,"ve233",1],
			["refuge",1,0,1,"call"],["refuge",25,19,0,"together"],
			["valley8",9,45,0,"sadin"],["valley19",0,0,0,"wall"],
			["rescue",0,0,0,"rescue",1],["rescue",4,0,2,"temple",1],
			["rescue",8,0,2,"mage",1],["rescue",9,0,0,"scram",1],
			["ahead",5,0,0,"door",1],["ahead",8,0,0,"guard1",1],
			["ahead",11,0,0,"guard4",1],["ahead",12,0,2,"guard5",1],
			["passage",2,0,0,"door",1],["passage",5,0,0,"guard1",1],
			["passage",6,0,0,"guard2",1],["passage",7,0,0,"guard3",1],
			["passage",8,0,0,"guard4",1],["passage",9,0,2,"guard5",1],
			["passage",0,0,2,"secret",1],["vast",0,53,0,"vast",2]]:
		var story := FMOpeningStory.new()
		if not story.configure(cache,{"node":{"id":"native:story-v2:"+sample[0]},"profile_name":"A",
				"exploration":true,"arrival":3,"available_choices":[{"id":"a"},{"id":"b"},{"id":"c"}].slice(0,sample[5] if sample.size()>5 else 3)}):
			failed = true
		else:
			story.page = sample[1]
			if sample[0] in ["passage","ahead"] and story.music_id()!=(23 if sample[4].begins_with("guard") else 22):
				printerr("Wrong passage music: ",sample[4])
				failed = true
			story.menu_time = sample[2]
			story.prompt_frame = sample[3]
			story.pan_time = 120 if sample[0]=="tournament" else (3 if sample[4]=="wall" else 1)
			if sample.size()>6:
				story.pan_time = sample[6]
			story.shown = 999
			story._background()
			story._render()
			compare(story.raster.image(),sample[4],folder)
		story.free()
	var ending := FMOpeningStory.new()
	if not ending.configure(cache,{"node":{"id":"native:story-v2:epilogue"},"available_choices":[{"id":"title"}],"profile_name":"A"}):
		failed = true
	else:
		for frame in [[4,1,"full7"],[5,2,"full8"],[10,0,"e9"]]:
			ending.page = frame[0]
			ending.prompt_frame = frame[1]
			ending.pan_time = 678
			ending.shown = 999
			ending._background()
			ending._render()
			compare(ending.raster.image(),frame[2],folder)
	ending.free()
	for sample in [["one","deal",20],["two","deal",28],["three","deal",40],["five","deal",61],["rise","lift",3],["rise2","lift",8],["spin","flip",0],["spin2","flip",4]]:
		compare(renderer.render(state,0,sample[1],sample[2]),sample[0],folder)
	for sample in [["warn","simon",0],["pickc","simon",3],["runaway","escape",0],["pal2","palace",0],["duelg","teana",1],["ask","teana",3],["other2","v1",0],["vil2","v2",0],["vil3","v3",0],["heishin","prologue",1]]:
		var story := FMOpeningStory.new()
		var id: String = sample[1]
		var choices := [1] if id in ["prologue","escape"] else ([1,2] if id in ["palace","simon"] else [1,2,3])
		if not story.configure(cache,{"node":{"id":"native:egypt-opening-v1:"+id},"available_choices":choices,"profile_name":"A"}):
			printerr("Story decode failed: ",id)
			failed = true
			story.free()
			continue
		story.page = sample[2]
		# The opening Duel Ground capture has a peak intensity of 188.
		story.menu_time = 30
		story.shown = 999
		story._render()
		compare(story.raster.image(),sample[0],folder)
		story.free()
	for id in FMOpeningStory.SCENES:
		var scene := FMOpeningStory.new()
		var count := 1
		if id in ["shatter","plead"]:
			count = 2
		if id in ["simon","listen1","listen2","listen3","palace","seto","flight","stay","heishin","pass","city","won1","won2","won3","won4"]:
			count = 2
		elif id in ["teana","return","v1","v2","v3"]:
			count = 3
		if not scene.configure(cache,{"node":{"id":"native:egypt-opening-v1:"+id},"available_choices":range(count),"profile_name":"A"}):
			printerr("Invalid page or option count: ",id)
			failed = true
		else:
			for i in scene.pages.size():
				scene.page = i
				scene.shown = 999
				var frame := "%s%d"%[id,i]
				scene.prompt_frame = 2 if frame in ["refuse2","heishin0"] else 0
				scene._background()
				scene._render()
				if GOLDENS.has(frame) or not folder.is_empty():
					compare(scene.raster.image(),frame,folder)
		scene.free()
	if not failed:
		print("FM_DUEL_RASTER_OK · ",GOLDENS.size()," original frames")
	quit(int(failed))
