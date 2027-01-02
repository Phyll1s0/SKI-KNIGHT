extends Node2D

# Distances are authored in metres along the actual piste (100 px per
# metre), at the place where the crag crosses the middle of the view.
# Its speed relative to the snow sets the apparent distance into the pass.
const High := preload("res://scripts/effects/HighRidges.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Air := preload("res://scripts/effects/ColdAir.gdshader")
const FIR := "res://assets/generated/foregrounds/post_valley.png"
const PINE := Rect2(16,1,590,625)
const TOWN := Rect2(639,1,609,625)
const ROOT := Rect2(1,635,625,617)
const MILL := Rect2(629,634,623,618)
const VALLEY := {
	"fir_line":[[34, PINE, 362, 661, 0.56], [99, TOWN, 248, 439, 0.27],
			[156, ROOT, 431, -667, 0.43], [193, PINE, 310, -562, 0.54]],
	"post_yard":[[29, TOWN, 278, -510, 0.36], [90, PINE, 367, 583, 0.53],
			[129, MILL, 304, -553, 0.32], [190, PINE, 455, -712, 0.62]],
	"timber_cut":[[59, MILL, 278, 531, 0.28], [121, ROOT, 409, -677, 0.36],
			[161, PINE, 402, 655, 0.56], [213, MILL, 351, -629, 0.42]],
	"turn_basin":[[17, PINE, 416, -720, 0.51], [68, ROOT, 374, 592, 0.44],
			[154, MILL, 318, 589, 0.37], [219, PINE, 306, 509, 0.46]],
	"sled_shop":[[32, TOWN, 393, 642, 0.36], [92, PINE, 446, 776, 0.52], [166, ROOT, 310, -531, 0.49]],
	"post_incline":[[28, ROOT, 370, -598, 0.45], [135, TOWN, 216, -414, 0.24], [201, PINE, 394, 652, 0.50]],
	"forage":[[36, PINE, 370, 579, 0.44], [81, ROOT, 463, -738, 0.61],
			[156, PINE, 337, -583, 0.43], [216, TOWN, 280, 485, 0.29]],
	"wind_fir":[[58, ROOT, 451, -691, 0.51], [131, TOWN, 258, -463, 0.27], [197, PINE, 407, 646, 0.56]],
	"white_mail":[[56, PINE, 350, 583, 0.46], [107, TOWN, 264, -482, 0.26], [187, ROOT, 417, 741, 0.56]],
	"saw_cradle":[[34, MILL, 241, 411, 0.31], [147, PINE, 405, -642, 0.55], [187, ROOT, 393, -648, 0.43]],
	"lantern_crane":[[32, MILL, 353, 607, 0.39], [76, PINE, 407, -699, 0.58], [169, TOWN, 203, 415, 0.28]],
	"saw_bridge":[[43, PINE, 407, 673, 0.57], [137, MILL, 316, -537, 0.39], [198, PINE, 343, -518, 0.5]],
	"resin_stacks":[[65, MILL, 354, 658, 0.36], [159, ROOT, 359, -627, 0.4]],
	"saw_apron":[[20, ROOT, 300, 516, 0.41], [89, MILL, 282, -496, 0.3]],
	"siding":[[36, TOWN, 299, 491, 0.3], [78, PINE, 400, -614, 0.56]],
	"lamp_oil":[[36, ROOT, 357, 573, 0.51], [86, TOWN, 296, 514, 0.28]],
	"stamp_sort":[[54, MILL, 307, 569, 0.36]],
	"rope_floor":[[28, PINE, 380, 651, 0.51], [83, TOWN, 244, -435, 0.24]],
	"amber_west":[[41, PINE, 405, -668, 0.57], [121, MILL, 325, 533, 0.38], [182, ROOT, 452, -713, 0.46]],
	"blue_pith":[[34, ROOT, 449, 726, 0.52], [146, PINE, 343, 678, 0.53]],
	"spout_run":[[22, MILL, 286, 535, 0.27], [78, PINE, 318, -585, 0.49],
			[139, ROOT, 419, 712, 0.48], [215, MILL, 264, -502, 0.3]],
	"steamer":[[32, MILL, 360, -601, 0.41], [112, PINE, 391, 708, 0.55]],
	"pink_pitch":[[31, PINE, 384, 644, 0.44], [95, TOWN, 214, -405, 0.29], [154, ROOT, 352, -577, 0.47]],
	"sun_tree":[[34, ROOT, 411, 657, 0.54], [72, PINE, 333, 588, 0.53], [151, TOWN, 301, -514, 0.34]],
	"long_wick":[[19, ROOT, 397, -698, 0.44], [65, TOWN, 286, 481, 0.29], [121, PINE, 413, 673, 0.6]],
	"night_green":[[21, TOWN, 343, -657, 0.29], [82, PINE, 415, 705, 0.58], [135, ROOT, 338, 561, 0.38]],
	"lantern_mile":[[36, ROOT, 345, -623, 0.48], [103, PINE, 417, -666, 0.54],
			[163, TOWN, 298, 510, 0.3], [231, ROOT, 465, 758, 0.56]],
	"thin_span":[[36, MILL, 249, 424, 0.34], [127, PINE, 324, 537, 0.52]],
	"reed_house":[[49, TOWN, 289, -509, 0.34], [107, PINE, 429, 679, 0.56], [208, ROOT, 396, 642, 0.49]],
	"frost_hand":[[67, ROOT, 421, -655, 0.5], [118, PINE, 460, -780, 0.56],
			[175, TOWN, 251, 497, 0.28], [243, PINE, 346, 630, 0.41]],
	"lantern_tarn":[[38, PINE, 400, 640, 0.55], [88, ROOT, 378, -629, 0.45], [206, TOWN, 240, 421, 0.35]],
	"short_rise":[[39, PINE, 371, -656, 0.55], [131, MILL, 329, 561, 0.31], [182, ROOT, 405, 638, 0.47]],
}
const NIGHT := ["night_green", "long_wick", "lantern_mile", "lantern_tarn", "spout_run"]

const RIME := "res://assets/generated/foregrounds/tide_relics.png"
const FANG := Rect2(1,1,608,572)
const BONES := Rect2(630,94,622,478)
const WRECK := Rect2(1,602,615,642)
const WEIR := Rect2(631,603,621,643)
# A run of ridges leads to the same wreck from both sides of the
# narrows. The old sea bed is exposed only at the inland end of the bay.
const INLET := {
	"rime_tail":[[69, FANG, 365, 556, 0.47], [134, WEIR, 313, 543, 0.34], [207, FANG, 476, -758, 0.51]],
	"shingle":[[32, FANG, 316, -573, 0.39], [229, FANG, 421, 676, 0.52]],
	"flood_lamp":[[111, FANG, 416, -772, 0.51],
			[214, WEIR, 251, 480, 0.31]],
	"standpipe":[[81, FANG, 336, -535, 0.33], [158, WEIR, 379, -728, 0.52]],
	"head_gate":[[49, WEIR, 418, 851, 0.45], [130, FANG, 285, -475, 0.27], [228, FANG, 426, 755, 0.54]],
	"spill_ice":[[41, WEIR, 231, -409, 0.26], [124, FANG, 452, 674, 0.46], [185, FANG, 254, -494, 0.25]],
	"rime_flume":[[34, FANG, 365, -696, 0.55], [198, FANG, 424, 785, 0.43]],
	"vent_gorge":[[29, FANG, 291, -485, 0.28], [112, BONES, 342, 803, 0.51], [174, FANG, 386, 647, 0.37]],
	"loop_pool":[[47, WEIR, 367, -631, 0.47], [146, FANG, 380, -683, 0.44]],
	"silt_mouth":[[142, FANG, 361, -628, 0.42], [213, WRECK, 258, 442, 0.27]],
	"narrows":[[23, WRECK, 396, -659, 0.46], [92, FANG, 427, 793, 0.49]],
	"watch_jetty":[[61, WRECK, 261, 414, 0.25], [154, FANG, 376, -655, 0.46]],
	"skiff_hold":[[26, WRECK, 340, -557, 0.37], [95, FANG, 265, 432, 0.26], [154, WRECK, 231, 417, 0.23]],
	"boot_point":[[30, FANG, 463, -775, 0.52], [113, WRECK, 286, 519, 0.32], [171, FANG, 365, 601, 0.5]],
	"moor_line":[[51, WRECK, 402, 668, 0.42], [106, FANG, 364, 594, 0.38], [152, BONES, 335, -735, 0.47],
			[244, FANG, 237, -457, 0.24]],
	"signal_hill":[[52, WRECK, 254, 433, 0.28], [132, FANG, 448, -763, 0.52]],
	"fog_hat":[[28, FANG, 320, 501, 0.36], [87, WRECK, 311, -549, 0.31]],
	"head_pool":[[28, WEIR, 327, 615, 0.33], [102, FANG, 272, -456, 0.25], [183, BONES, 361, 817, 0.43]],
	"reflected_dam":[[174, WEIR, 388, 696, 0.45]],
	"tube_neck":[[65, FANG, 421, -715, 0.48]],
	"spring_sill":[[32, FANG, 291, 524, 0.26], [93, WEIR, 392, -684, 0.47], [165, FANG, 389, -612, 0.37]],
	"red_pool":[[52, BONES, 338, 793, 0.49], [116, FANG, 382, -626, 0.41]],
	"low_tide":[[29, FANG, 363, -637, 0.44], [86, BONES, 235, -531, 0.3]],
	"colour_pass":[[52, FANG, 326, 594, 0.41], [118, BONES, 421, -881, 0.53], [188, FANG, 370, -645, 0.37]],
	"slack_tide":[[31, FANG, 329, -518, 0.36], [86, WEIR, 271, -543, 0.25]],
	"high_tide":[[23, FANG, 351, 627, 0.39], [182, FANG, 432, -760, 0.54]],
	"red_flume":[[41, FANG, 408, -684, 0.47]],
}

const ABBEY := "res://assets/generated/foregrounds/abbey_crags.png"
const CHIMES := Rect2(1,1,600,601)
const WEAVERS := Rect2(612,1,628,601)
const EYE := Rect2(1,614,613,638)
const STEEPLE := Rect2(634,610,618,642)
# Bearing, silhouette, exposed height, width, parallax. A negative
# width turns the face towards the opposite end of the pass.
const WIND := {
	"nunatak":[[24, EYE, 355, 729, 0.49], [106, CHIMES, 259, -564, 0.3], [221, STEEPLE, 302, 535, 0.23]],
	"weather_tower":[[68, CHIMES, 388, 811, 0.58], [175, STEEPLE, 233, -445, 0.25]],
	"slack_hall":[[98, EYE, 351, -614, 0.39], [183, WEAVERS, 246, 440, 0.26]],
	"canvas_gully":[[55, WEAVERS, 355, -626, 0.35], [137, EYE, 308, 670, 0.53]],
	"sail_spindle":[[98, EYE, 364, 651, 0.51], [157, CHIMES, 279, -583, 0.34]],
	"storm_walk":[[37, STEEPLE, 290, 478, 0.28], [83, EYE, 425, -750, 0.48],
			[160, CHIMES, 338, 588, 0.35], [224, WEAVERS, 225, -419, 0.21]],
	"singing_roof":[[44, CHIMES, 224, 398, 0.25], [113, STEEPLE, 333, 566, 0.31],
			[207, CHIMES, 484, -802, 0.52]],
	"wake_arch":[[29, STEEPLE, 305, -581, 0.31], [159, EYE, 444, 731, 0.54]],
	"fold_closet":[[32, CHIMES, 282, 490, 0.37], [107, EYE, 380, -725, 0.46]],
	"wind_mill":[[22, STEEPLE, 253, -424, 0.29], [115, CHIMES, 345, 591, 0.39]],
	"west_tooth":[[51, EYE, 398, -750, 0.45], [170, STEEPLE, 305, 550, 0.36]],
	"spire_knot":[[93, CHIMES, 422, 751, 0.51]],
	"cloud_spokes":[[36, WEAVERS, 226, 426, 0.24], [113, STEEPLE, 265, -528, 0.32],
			[211, EYE, 306, 567, 0.46]],
	"lee_quarry":[[28, CHIMES, 298, -539, 0.3], [105, EYE, 388, -725, 0.48], [167, CHIMES, 462, 773, 0.59]],
	"boreal_porch":[[79, STEEPLE, 332, 581, 0.33]],
	"dyer_hall":[[39, WEAVERS, 274, 447, 0.32], [104, EYE, 292, -570, 0.45]],
	"red_card":[[29, WEAVERS, 235, -452, 0.25], [127, CHIMES, 399, 660, 0.48]],
	"spare_bed":[[57, WEAVERS, 233, 428, 0.23]],
	"fray_cliff":[[38, WEAVERS, 368, -627, 0.36], [69, EYE, 404, 762, 0.52],
			[112, CHIMES, 331, 604, 0.34], [168, STEEPLE, 346, -575, 0.32],
			[204, WEAVERS, 261, 484, 0.24]],
	"camp_cloth":[[38, EYE, 373, -675, 0.45], [129, WEAVERS, 347, 611, 0.36]],
	"kite_yard":[[143, CHIMES, 259, 518, 0.24]],
	"lost_train":[[91, EYE, 373, -688, 0.54], [166, WEAVERS, 258, 501, 0.28]],
	"feather_gap":[[73, EYE, 374, 642, 0.52], [159, CHIMES, 255, 489, 0.26]],
	"sky_stair":[[41, STEEPLE, 307, -523, 0.33], [137, EYE, 450, -787, 0.57]],
	"paper_wing":[[52, WEAVERS, 326, 588, 0.36], [142, STEEPLE, 268, -460, 0.31]],
	"kite_run":[[41, CHIMES, 274, 524, 0.28]],
}

class Outcrop extends Sprite2D:
	var peak: Vector2
	var pace: float

var _camera: Camera2D
var _skier: CharacterBody2D
var _faces: Array[Outcrop] = []
var _lights: Array[ShaderMaterial] = []
const BELLS := ["forge_striker", "forge_treadle", "forge_crown", "molten_gold", "bronze_eclipse"]
const LENSES := ["dawn_light", "dusk_light", "sky_east", "sky_west", "earthshine"]
const WINDOWS := ["viaduct_mail_delivered", "rail_letter", "lamp_fed", "woven_shelter"]
var _forge := false
var _summit := false


static func dress(wing) -> void:
	var key: String = wing.route.id
	if High.SHAFT.has(key):
		place(wing, load(High.MINE), High.SHAFT[key], Color("163356"))
	elif High.SKY.has(key):
		var dusk := Color("354d83") if key in High.BLUE_HOUR else Color("6378a0")
		place(wing, load(High.WATCH), High.SKY[key], dusk)
	elif WIND.has(key):
		place(wing, load(ABBEY), WIND[key], Color("6683ac"))
	elif INLET.has(key):
		place(wing, load(RIME), INLET[key], Color("467fa6"))
	elif VALLEY.has(key):
		var shade := Color("1f3f78") if key in NIGHT else Color("516994")
		place(wing, load(FIR), VALLEY[key], shade)


static func foothills(world: Node2D, camera: Camera2D) -> void:
	# Leave the summit unobstructed on departure. The tower appears on
	# the far bank on the way down from the iron bell.
	var cliff := new()
	cliff.z_index = -15
	cliff._camera = camera
	world.add_child(cliff)
	var plate := load(FIR) as Texture2D
	cliff._place(plate, Vector2(1460,407), PINE, -513, 0.50, Color("60759a"))
	cliff._place(plate, Vector2(3280,489), TOWN, 462, 0.37, Color("657a9c"))
	cliff._place(plate, Vector2(5810,403), ROOT, -473, 0.45, Color("606d99"))
	cliff._process(0.0)


static func moraine(world: Node2D, camera: Camera2D) -> Sprite2D:
	var cliff := new()
	cliff.z_index = -15
	cliff._camera = camera
	world.add_child(cliff)
	var plate := load(RIME) as Texture2D
	cliff._place(plate, Vector2(191,375), FANG, -729, 0.44, Color("577cba"))
	cliff._place(plate, Vector2(2029,78), WEIR, 469, 0.28, Color("466ca1"))
	# Keep the rib cage in the valley, below the open gap between the two banks.
	cliff._place(plate, Vector2(5935,540), BONES, 820, 0.48, Color("396991"))
	cliff._process(0.0)
	return cliff._faces.back()


static func place(wing, plate: Texture2D, group: Array, tint: Color) -> void:
	var cliff := new()
	cliff._forge = High.SHAFT.has(wing.route.id)
	cliff._summit = High.SKY.has(wing.route.id)
	if cliff._forge or cliff._summit:
		cliff._skier = wing.rider
	cliff.z_index = -11
	cliff._camera = wing.rider.get_node("Camera2D")
	wing.add_child(cliff)
	for row: Array in group:
		var at := Land.foot(wing.ground, row[0] * 100.0)
		var sheet := plate
		if cliff._forge and row[1] in [High.CHAIN, High.POOLS, High.FOSSIL, High.ADIT]:
			sheet = load(High.LODE)
		elif cliff._summit and row[1] in [High.SERACS, High.PINES, High.STONES, High.DOMES]:
			sheet = load(High.CIRQUE)
		cliff._place(sheet, at + Vector2.UP * row[2], row[1], row[3], row[4], tint)
	cliff._process(0.0)


func _place(plate: Texture2D, top: Vector2, crop: Rect2, width: float, pace: float, mist: Color) -> void:
	var face := Outcrop.new()
	face.texture = plate
	face.region_enabled = true
	face.region_rect = crop
	face.region_filter_clip_enabled = true
	face.offset.y = crop.size.y * 0.5
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.scale = Vector2.ONE * absf(width) / crop.size.x
	face.flip_h = width < 0
	face.peak = top
	face.pace = pace
	var cover := ShaderMaterial.new()
	cover.shader = Air
	var size := plate.get_size()
	cover.set_shader_parameter("cell", Vector4(crop.position.x/size.x, crop.position.y/size.y,
			crop.size.x/size.x, crop.size.y/size.y))
	# Mine arches are scenery. Keep the full line of rails well behind
	# the snow-covered ledges that the player can actually land on.
	var haze := 0.66 - 0.81 * pace
	if _forge and crop == High.ADIT:
		haze = maxf(0.57, haze)
	cover.set_shader_parameter("mist", Color(mist, haze))
	if _forge:
		cover.set_shader_parameter("mine", true)
		cover.set_shader_parameter("pools", crop == High.POOLS)
	if _summit:
		cover.set_shader_parameter("summit", true)
	if _forge or (_summit and crop in [High.GLASS, High.ARMILLARY, High.DOMES]) or crop in [TOWN, MILL, WEAVERS, ROOT]:
		if _lights.is_empty():
			GameManager.story_flag_changed.connect(_signal)
		_lights.append(cover)
		_warm(cover)
	face.material = cover
	_faces.append(face)
	add_child(face)


func _signal(key: String, _lit: bool) -> void:
	var keys := BELLS if _forge else LENSES if _summit else WINDOWS
	if key in keys:
		for material in _lights:
			_warm(material)


func _warm(material: ShaderMaterial) -> void:
	if _forge or _summit:
		var keys := BELLS if _forge else LENSES
		var heat := 0.0
		for mark in keys:
			if GameManager.has_story_flag(mark):
				heat += 1.0 / keys.size()
		material.set_shader_parameter("firelight", heat)
		return
	var windows := 0.0
	if GameManager.has_story_flag("viaduct_mail_delivered") or GameManager.has_story_flag("rail_letter"):
		windows += 0.45
	if GameManager.has_story_flag("lamp_fed") or GameManager.has_story_flag("woven_shelter"):
		windows += 0.55
	material.set_shader_parameter("firelight", windows)


func _process(_dt: float) -> void:
	if not is_instance_valid(_camera):
		return
	var eye := to_local(_camera.get_screen_center_position())
	for face in _faces:
		var distance := (face.peak.x - eye.x) * face.pace
		face.visible = absf(distance) < 1700.0
		if face.visible:
			var rise := (eye.y - face.peak.y - 244) * (1.0 - face.pace) * 0.55
			face.position = Vector2(eye.x + distance, face.peak.y + rise)
			if is_instance_valid(_skier):
				face.material.set_shader_parameter("rider", _skier.global_position)
