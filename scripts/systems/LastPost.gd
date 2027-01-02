extends "res://scripts/systems/SurveyWing.gd"

const PRINT := "plate_post"
const MARKS := ["post_seal_wing","post_seal_valley","post_seal_viaduct","post_seal_roof"]
const OPEN := "post_seals_joined"
const RECALL := "post_sling_unlatched"
const WEST := "rescue_post_desk"
const BRANCH := "rescue_post_sort"
const EAST := "rescue_post_basin"
const TURN := "rescue_post_haul"
const RAIL := "rescue_post_rail"
const BELFRY := "rescue_post_clock"
const ROOF := "rescue_post_roof"
const CAMERA := "rescue_post_balcony"

var stamps: Array[Sprite2D] = []
var letters: Array[Sprite2D] = []
var silk: Array[Flag] = []
var packed: Array[Sprite2D] = []
var lens: Plate

func build(map: Node2D, definitions: Array[Dictionary]) -> void:
	name = "LastPost"
	_open_survey(map, definitions, PRINT, [
		Vector2(0,1872),Vector2(610,1872),Vector2(840,1890),Vector2(1080,1944),
		Vector2(1370,1976),Vector2(1790,1950),Vector2(2010,1908),Vector2(2270,1864),
		Vector2(2450,1853),Vector2(2660,1864),Vector2(3010,1982),Vector2(3370,2100),
		Vector2(3520,2120),Vector2(3950,2120),Vector2(4430,2010),Vector2(4710,1978),
		Vector2(4850,1986),Vector2(5150,2057),Vector2(5460,2077),Vector2(5860,2077),
		Vector2(6140,2042),Vector2(6440,1925),Vector2(6680,1870),Vector2(7340,1870)
	],2310)

	# Miss the canopy and the sorting trough feeds back to its first lip.
	var chute := _rail("BagChute",[Vector2(985,1770),Vector2(1200,1718),
		Vector2(1430,1675),Vector2(1600,1666),Vector2(1850,1666),Vector2(2120,1690)],Span.TIMBER)
	var gantry := _rail("WinchWalk",[Vector2(2980,1840),Vector2(3340,1770),
		Vector2(3540,1756),Vector2(3890,1756),Vector2(4300,1804),Vector2(4570,1832)],Span.TRESTLE)
	var turn := _rail("RedSpur",[Vector2(5240,1190),Vector2(5550,1180),
		Vector2(5890,1250),Vector2(6140,1275),Vector2(6846,1275)],Span.MASONRY)
	var rail := _rail("ReturnLine",[Vector2(3460,1180),Vector2(3760,1138),
		Vector2(3940,1128),Vector2(4530,1128),Vector2(4720,1166),Vector2(4960,1225)],Span.MASONRY)
	var wing := _rail("Reversal",[Vector2(2060,1195),Vector2(2390,1220),
		Vector2(2580,1221),Vector2(2820,1210),Vector2(3160,1160)],Span.TIMBER)
	var clock := _rail("ClockGallery",[Vector2(205,1108),Vector2(550,1108),
		Vector2(876,1162),Vector2(1060,1196),Vector2(1240,1201),Vector2(1792,1165)],Span.POST)
	var deck := _shelf("SnowEaves",[Vector2(515,484),Vector2(950,484),Vector2(1240,527),
		Vector2(1480,531)])
	var roof := _shelf("Slate",[Vector2(1700,500),Vector2(2060,472),Vector2(2510,472)])
	var dormer := _shelf("Dormer",[Vector2(2800,400),Vector2(3080,412),Vector2(3340,457),
		Vector2(3790,477),Vector2(3970,477)])
	var sunrise := _shelf("Dawn",[Vector2(4300,488),Vector2(4670,456),
		Vector2(5080,346),Vector2(5420,336)])
	var terrace := _shelf("CameraBalcony",[Vector2(5660,452),Vector2(6160,435),
		Vector2(6345,412),Vector2(6900,412),Vector2(7078,427)])
	# The viaduct feet sit on the middle run. Bridge the holes in that
	# run behind the open arches. Keep the express shaft clear on the
	# right, where the camera balcony overhangs the mail terminal.
	var banks := clock.duplicate()
	banks.append_array(wing)
	banks.append_array(rail)
	banks.append_array(turn)
	Span.span(self, Span.TRESTLE, deck, banks)
	Span.span(self, Span.TIMBER, roof, banks, -5, true)
	Span.span(self, Span.POST, dormer, banks)
	var shoulder := PackedVector2Array([_foot(rail, 4660), rail[-1]])
	shoulder.append_array(turn)
	Span.span(self, Span.TRESTLE, sunrise, shoulder, -5, true)
	Span.span(self, Span.POST, terrace, turn)
	_paint()
	# The sorting hollow catches a fall from the winch; the long mail
	# runners above it keep their ruts right through the fly-by seals.
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	Patch.place(self, rider, ground, 3720, 1220, Patch.POWDER)
	Patch.place(self, rider, chute, 1540, 1020, Patch.TRACK, true)
	Patch.place(self, rider, turn, 5900, 1260, Patch.TRACK, true)
	Patch.place(self, rider, rail, 4210, 1390, Patch.TRACK, true)
	Patch.place(self, rider, wing, 2610, 990, Patch.TRACK, true)
	Patch.place(self, rider, clock, 1250, 600, Patch.TRACK, true)
	preload("res://scripts/patrol/SortingPress.gd").mount(self, BRANCH, [gantry, rail])
	_ridge_end(ground[0],false)
	_ridge_end(ground[-1],true,2)

	var carriage := _lift("MailSling", _foot(ground,6940), Vector2(6940,1275), "", true)
	var second := _lift("ClockSling", _foot(clock,422), Vector2(422,484), "", true)
	var express := _lift("DispatchSling", Vector2(7170,427), _foot(ground,7170), RECALL, true)
	express.speed = 345
	# Give the skier's head room to clear the planks from below. Braking
	# in the updraft must arrest the rider above the rail, not under it.
	var vent := _draft("BagVent", _foot(gantry,3670), 577, 471)
	vent.clear_deck = true
	_draft("Leeward",_foot(wing,2370),681,502)
	preload("res://scripts/systems/AirMail.gd").new().open(self, [
		"ClockGallery", "Reversal", "ReturnLine", "RedSpur",
		"SnowEaves", "Slate", "Dormer", "Dawn", "CameraBalcony"
	])
	_station(self,HOUSE,_foot(ground,532)+Vector2.DOWN*4,169)
	_station(self,HOUSE,_foot(turn,6480)+Vector2.DOWN*4,138)
	_station(self,HOUSE,_foot(deck,780)+Vector2.DOWN*4,156)
	_station(self,HOUSE,_foot(terrace,6210)+Vector2.DOWN*3,162)
	_imprint(chute,1730)
	_imprint(ground,5680)
	_imprint(rail,4250,true)
	_imprint(dormer,3640)
	# Empty hooks belong to the scene. A bag only arrives after its stamp.
	packed = preload("res://scripts/systems/RescueWorks.gd").hang_mail(self, _foot(terrace, 6450))
	lens = _negative(PRINT,_foot(terrace,6640),"倒着盖的邮戳",
		"相机底盒刻着五道槽。\n四只邮袋口全朝山下，铜戳却偏偏盖在信封背面。连回信的邮资，师父也提前付好了。","朝日投递台")
	if lens.is_node_ready():
		_refresh_seals()
	else:
		lens.ready.connect(_refresh_seals, CONNECT_ONE_SHOT)

	_register(WEST,"雾间邮局",Rect2(0,1450,2820,860),"天窗下的红邮袋",MARKS[0])
	_register(BRANCH,"分拣滑槽",Rect2(2820,1450,2200,860),"绞索下的暖风井",MARKS[1])
	_register(EAST,"接袋湾",Rect2(5020,1450,2320,860),"载信的空篮",MARKS[1])
	_register(TURN,"折返索道",Rect2(5080,815,2260,635),"横越雾谷的第一孔桥",MARKS[2])
	_register(RAIL,"背风拱廊",Rect2(1890,815,3190,635),"翼形铜戳",MARKS[2])
	_register(BELFRY,"报时塔",Rect2(0,815,1890,635),"报时索",MARKS[3])
	_register(ROOF,"赤瓦屋脊",Rect2(0,0,4160,815),"向晨光抬升的屋檐",MARKS[3])
	_register(CAMERA,"朝日投递台",Rect2(4160,0,3180,815),"屋檐上的照相机",StoryLogManager.get_read_flag(PRINT))
	_passage("PostArch",Vector2(4354,346),_foot(ground,228),"mentor_observatory",WEST,"up")
	_join("first_bag",WEST,BRANCH,_foot(ground,2820),"right")
	_join("post_bay",BRANCH,EAST,_foot(ground,5020),"right")
	_join("post_rail",TURN,RAIL,Vector2(5080,1204),"left")
	_join("post_clock",RAIL,BELFRY,Vector2(1890,1180),"left")
	_join("roof_clock",ROOF,CAMERA,Vector2(4160,482),"right")
	_link("post_haul",to_global(carriage.position),to_global(carriage.position+carriage.travel_offset),EAST,TURN,"up")
	_link("post_ascent",to_global(second.position),to_global(second.position+second.travel_offset),BELFRY,ROOF,"up")
	_link("post_reclaim",to_global(_foot(gantry,3670)),to_global(_foot(rail,3670)),BRANCH,RAIL,"up")
	_link("post_draft",to_global(_foot(wing,2370)),to_global(_foot(roof,2370)),RAIL,ROOF,"up")
	_link("post_express",to_global(express.position),to_global(express.position+express.travel_offset),CAMERA,EAST,"down",RECALL)
	_passage("RoofDispatch",Vector2(6410,336),_foot(terrace,6930),"mail_viaduct",CAMERA,
		"up",StoryLogManager.get_read_flag(PRINT))
	const Descent := preload("res://scripts/systems/RidgeReturn.gd")
	Descent.install(self, rooms, EAST, ground, 6560, Descent.MAIL, "post_cutting", Vector2(5500, 717))
	Descent.install(self, rooms, BELFRY, clock, 810, Descent.CLOCK, "bell_hill", Vector2(4056, 715.8))

func _imprint(edge: PackedVector2Array, x: float, reverse := false) -> void:
	var at := _foot(edge,x)
	var sign := _station(self,STAMP,at+Vector2.DOWN*2,111,-1)
	sign.flip_h = reverse
	sign.offset.x = 81.0 if not reverse else -81.0
	stamps.append(sign)
	var letter := _station(self,BAG,at+Vector2(-35 if reverse else 35,-10),55,-1)
	letters.append(letter)
	var banner := Flag.new()
	banner.position = _foot(edge,x+(110 if reverse else -110))
	add_child(banner)
	silk.append(banner)

func _refresh_seals() -> void:
	var complete := true
	for i in MARKS.size():
		var taken := GameManager.has_story_flag(MARKS[i])
		if taken and silk[i].trim != Flag.Trim.TAKEN: silk[i].cross_gate(true)
		_lit(stamps[i],not taken)
		letters[i].visible = not taken
		packed[i].visible = taken
		complete = complete and taken
	_lit(lens.camera,complete)
	lens.slide.visible = complete and not StoryLogManager.is_read(PRINT)
	lens.rider = rider if complete else null
	if complete and not GameManager.has_story_flag(OPEN): GameManager.set_story_flag(OPEN)

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(rider) or not view.has_point(rider.global_position): return
	var boot := to_local(rider.global_position)+Vector2.DOWN*24
	if not GameManager.has_story_flag(RECALL) and boot.x > 6010 and boot.y < 510 and rider.is_on_floor():
		GameManager.set_story_flag(RECALL)
		SaveSystem.save()
	for i in stamps.size():
		if GameManager.has_story_flag(MARKS[i]): continue
		var d := boot - stamps[i].position
		if absf(d.y)>58 or absf(d.x)>470: continue
		var speed := absf(rider.velocity.x)
		silk[i].guide(speed,185,INF)
		if absf(d.x)>38 or speed<185 or not rider.is_on_floor(): continue
		GameManager.set_story_flag(MARKS[i])
		SoundManager.play_home_bell(false)
		_refresh_seals()
		SaveSystem.save()
