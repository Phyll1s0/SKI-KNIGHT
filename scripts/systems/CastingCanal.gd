extends "res://scripts/systems/SurveyWing.gd"

# A low strike releases the mine's return sling. The second arch raises
# the same little bell above the boots, in reach of a jump cut.
const Lift := preload("res://scripts/systems/FurnaceLift.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const NOTE := "foundry_return_chime"
const CLAPPER := "casting_long_note"
const TONGUE := "casting_high_note"
const MARK := "casting_choir_open"
const MOUTH := "rescue_cast_stove"
const BELT := "rescue_cast_canal"
const FOOT := "rescue_cast_heel"
const REED := "rescue_cast_tongue"
const WEST := "rescue_cast_drum"
const HEAD := "rescue_cast_gallery"
const END := "rescue_cast_pour"

const LOW_CUE := "挥剑敲钟"
const HIGH_CUE := "跳斩钟舌"
var _lesson := Lesson.new()
var _lift_steam := Lift.new()
var _bells: Array[Sprite2D] = []
var _lamps: Array[Sprite2D] = []
var _keys := [CLAPPER,TONGUE]
var _strike := [0.0,0.0]
var _time := 0.0
var balcony: Vector2

func build(map: Node2D, definitions: Array[Dictionary]) -> void:
	name = "CastingCanal"
	camera_zoom = 1.25
	_open_survey(map,definitions,"plate_forge",[
		Vector2(0,1770),Vector2(550,1770),Vector2(885,1752),Vector2(1290,1752),
		Vector2(1530,1785),Vector2(1975,1920),Vector2(2390,2014),Vector2(2820,2025),
		Vector2(3040,2010),Vector2(3460,1930),Vector2(3820,1908),Vector2(4150,1924),
		Vector2(4440,2010),Vector2(4930,2157),Vector2(5300,2190),Vector2(5600,2179),
		Vector2(6220,2070),Vector2(6720,2017),Vector2(7140,2017),Vector2(7510,2017)
	],2470)
	_rail("Flue",[Vector2(1880,1820),Vector2(2200,1757),
		Vector2(2600,1749),Vector2(3020,1788)],Span.FOUNDRY)
	_rail("Tram",[Vector2(4620,1930),Vector2(4960,1848),Vector2(5250,1826),
		Vector2(5570,1826),Vector2(6000,1878)],Span.GRANITE)
	var heel := _rail("ColdFlue",[Vector2(6010,1283),Vector2(6410,1292),
		Vector2(6780,1265),Vector2(7046,1265)],Span.MASONRY)
	var crown := _rail("SwingArc",[Vector2(4160,1260),Vector2(4490,1208),
		Vector2(4900,1180),Vector2(5340,1180),Vector2(5760,1236)],Span.FOUNDRY)
	var flow := _rail("Flow",[Vector2(2360,1198),Vector2(2580,1198),Vector2(2780,1260),Vector2(2990,1303),
		Vector2(3420,1260),Vector2(3880,1222)],Span.FOUNDRY,810)
	# The left edge of the centre pier clips the very tip of the lower
	# flue. Its broad plinth seats on the meltwater bed behind it.
	Span.pier(self, Span.FOUNDRY, flow, 3120, 760,
			func(p: Vector2) -> Vector2: return _foot(ground, p.x))
	_rime(heel)
	_rime(flow)
	var drum := _rail("Drum",[Vector2(500,1072),Vector2(660,1074),
		Vector2(916,1074),Vector2(1220,1124),
		Vector2(1620,1166),Vector2(2110,1152)],Span.FOUNDRY)
	# A missed crossing above the high bell feeds onto the flue, not back
	# to the kiln. The ridge above stays just beyond a double jump.
	var runoff := _shelf("ReturnChute", [
		Vector2(3630, 1020), Vector2(3750, 1006), Vector2(3950, 924),
		Vector2(4190, 805), Vector2(4320, 768), Vector2(4450, 757),
		Vector2(4860, 755), Vector2(5160, 754), Vector2(5310, 779)
	])
	# Carry the two arches on the banks, not on the kiln floor visible
	# through the gap. A support under every sample would stretch the span.
	var seat := PackedVector2Array([_foot(flow, runoff[0].x), flow[-1], crown[0], _foot(crown, runoff[4].x)])
	Span.span(self, Span.COMPASS, runoff.slice(0, 5), seat, -5, false, false, true)
	Span.span(self, Span.FOUNDRY, runoff.slice(4), crown, -5, false, true)
	Span.pier(self, Span.FOUNDRY, runoff, runoff[4].x, 670.0, _strut)
	_lowlands.append(runoff)
	var upper := _rail("Refinery",[Vector2(816,444),Vector2(948,444),Vector2(1290,471),
		Vector2(1830,563),Vector2(2100,560)],Span.FOUNDRY)
	_rail("Cinders",[Vector2(2400,503),Vector2(2980,438),Vector2(3280,464)],Span.COMPASS, 910)
	_rail("Grate",[Vector2(3600,444),Vector2(3940,403),Vector2(4260,397),
		Vector2(4520,432),Vector2(4680,455),Vector2(4780,466)],Span.TRESTLE)
	var mould := _shelf("Mould",[Vector2(5160,469),Vector2(5430,528),Vector2(5695,537),
		Vector2(5970,522)])
	var feet := PackedVector2Array([_foot(runoff, mould[0].x), runoff[-1], _foot(crown, 5510), crown[-1]])
	Span.span(self, Span.TRESTLE, mould, feet)
	_lowlands.append(mould)
	var pour := _rail("Pour",[Vector2(6176,466),Vector2(6600,396),
		Vector2(7170,396),Vector2(7360,396)],Span.FOUNDRY)
	_paint()
	_ridge_end(ground[0],false,1)
	_ridge_end(ground[-1],true,2)
	var car := _lift("SandSling",_foot(ground,7140),Vector2(7140,1265),CLAPPER)
	car.speed = 287
	# The roof ends at the basket. A continuous upper rail let the
	# cabin return through solid snow without taking its passenger.
	var loft := _lift("CrownSling",_foot(drum,792),upper[0] - Vector2.RIGHT * 93,TONGUE)
	loft.upper_station_offset = 120
	_cast(_foot(ground,1100),166)
	_cast(_foot(crown,5100),292)
	_pilot(_foot(ground,6845))
	_pilot(_foot(drum,1040))
	_draft("SideChimney",_foot(ground,Lift.DRAFT),982,508)
	_lesson.name = "FurnaceLesson"
	map.add_child(_lesson)
	_lift_steam.mount(self, _lesson)
	_refresh_bells()

	_register(MOUTH,"矿钟试音场",Rect2(0,1480,3250,990),"最低的铜钟",CLAPPER)
	_register(BELT,"听风炉沟",Rect2(3250,1480,4260,990),"托砂的吊斗",CLAPPER)
	_register(FOOT,"炉腰",Rect2(5790,710,1720,770),"上行的铜绳",TONGUE)
	_register(REED,"舌簧桥",Rect2(2230,710,3560,770),"高悬的钟舌",TONGUE)
	_register(WEST,"回声鼓楼",Rect2(0,710,2230,770),"钟下的第二盏灯",TONGUE)
	_register(HEAD,"烟道屋脊",Rect2(0,0,4290,710),"高炉上的落灰口",MARK)
	_register(END,"浇口",Rect2(4290,0,3220,710),"向上倾斜的铜槽",MARK)
	_passage("ToneArch",Vector2(7225,1234),_foot(ground,310),"echo_vault",MOUTH,"up",NOTE)
	var lintel := map.get_node("ToneArch")
	var fork := Brass.piece(lintel,Brass.CHIME,Vector2(0,-124),43)
	fork.z_index = 0
	_join("cast_drift",MOUTH,BELT,_foot(ground,3250),"right")
	_link("cast_sling",to_global(car.position),to_global(car.position+car.travel_offset),BELT,FOOT,"up",CLAPPER)
	_join("cast_reed",FOOT,REED,Vector2(5790,1270),"left")
	_join("cast_drum",REED,WEST,Vector2(2230,1170),"left")
	_link("cast_ram", to_global(_foot(ground,Lift.PUMP)), to_global(_foot(flow,Lift.PUMP)),
			MOUTH, REED, "up", CLAPPER)
	_link("cast_flue",to_global(_foot(ground,5325)),to_global(_foot(crown,5325)),BELT,REED,"up")
	_link("cast_loft",to_global(loft.position),to_global(loft.position+loft.travel_offset),WEST,HEAD,"up",TONGUE)
	_join("cast_pour",HEAD,END,Vector2(4290,401),"right")
	var chute: Dictionary = map.make_room_exit("cast_runoff", to_global(mould[0]), "down", REED, "shortcut")
	chute.survey_at_mouth = true
	for room in definitions:
		if room.id == END:
			room.exits.append(chute)
			break
	const Cage := preload("res://scripts/systems/ShiftCage.gd")
	Cage.install(map, definitions, REED, to_global(_foot(crown, 4590)), "blue_lantern_entrance", Vector2(700, 600))
	balcony = _foot(pour,7010)
	preload("res://scripts/patrol/PostBuffer.gd").new().mount(self, rider, pour, balcony.x, 1, "", false)
	preload("res://scripts/systems/BridgeBelay.gd").rig(self, [
		"ColdFlue", "SwingArc", "Flow", "Drum", "Refinery", "Cinders", "Grate", "Mould", "Pour"
	])
	preload("res://scripts/systems/Counterpoise.gd").new().build(map,definitions,self)

# The boiler levels are built from the bottom up. Keep a whole
# abutment on one landing even when a short flue ends behind it.
func _tier_banks(_edge: PackedVector2Array) -> Array[PackedVector2Array]:
	return _lowlands


# Thin hanging ice at the cap. Stretching the frozen vault all the
# way down two storeys makes a blue wall over the meltwater route.
func _rime(edge: PackedVector2Array) -> void:
	var top := Transform2D(0, Vector2.DOWN * 6)
	var bottom := Transform2D(0, Vector2.DOWN * 98)
	Span.span(self, Span.FRINGE, top * edge, bottom * edge, -4)


func _cast(foot: Vector2, height: float) -> void:
	_station(self,FRAME,foot + Vector2.DOWN*7,height,-2)
	var pin := foot + Vector2.UP * (height*0.77-5.0)
	var bell := Brass.piece(self,Brass.CHIME,pin,95,Vector2(0.5,0.12))
	bell.z_index = -1
	_bells.append(bell)

func _pilot(foot: Vector2) -> void:
	_station(self,FRAME,foot+Vector2.DOWN*3,103)
	var bell := Brass.piece(self,Brass.CHIME,foot+Vector2.UP*66,47,Vector2(0.5,0.12))
	bell.z_index = -1
	_lamps.append(bell)

func _refresh_bells() -> void:
	var all := true
	for i in _keys.size():
		var struck := GameManager.has_story_flag(_keys[i])
		_bells[i].self_modulate = Color("#b7edff") if struck else Color.WHITE
		_lit(_lamps[i],struck)
		if not struck: all = false
	_lift_steam._heated = GameManager.has_story_flag(CLAPPER)
	if all: GameManager.set_story_flag(MARK)

func _physics_process(dt: float) -> void:
	if not is_instance_valid(rider) or not view.has_point(rider.global_position): return
	_time += dt
	for i in _bells.size():
		var bell := _bells[i]
		var key: String = _keys[i]
		var point := bell.global_position + Vector2.DOWN*61
		if not GameManager.has_story_flag(key) and rider.can_take_trail_action():
			var off := rider.global_position - point
			if absf(off.x) < 136.0 + absf(rider.velocity.x) * 0.24 and absf(off.y) < 196.0:
				var hint := LOW_CUE if i == 0 else HIGH_CUE
				_lesson.suggest(self, "jump" if i == 1 and rider.is_on_floor() else "attack", hint)
		if _strike[i] == 0.0 and rider.can_take_trail_action() and Brass.cut_reaches(rider,point,Vector2(24,29)):
			_lesson.learned(LOW_CUE if i == 0 else HIGH_CUE)
			_strike[i] = 1.0
			bell.set_meta("swing",-rider._strike_facing)
			SoundManager.play_home_bell(i == 1)
			if not GameManager.has_story_flag(key):
				GameManager.set_story_flag(key)
				_refresh_bells()
				SaveSystem.save()
		_strike[i] = move_toward(_strike[i],0.0,dt*0.56)
		var force := float(_strike[i])
		var pulse := sin((1.0-force)*PI*7.0)*force*force
		bell.rotation = pulse*0.87*int(bell.get_meta("swing",1))
		if not GameManager.has_story_flag(key):
			bell.rotation += sin(_time*2.8)*0.09
			bell.self_modulate = Color(1.28,1.10,0.95)* (1.0 + 0.13*sin(_time*4.0))
			bell.self_modulate.a = 1.0
		_lamps[i].rotation = pulse*0.39
