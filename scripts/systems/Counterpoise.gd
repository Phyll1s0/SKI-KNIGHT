extends "res://scripts/systems/SurveyWing.gd"

const Rig := preload("res://scripts/systems/ClapperRig.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const WEST := "cast_west_weight"
const EAST := "cast_east_weight"
const OPEN := "cast_hammers_caught"
const HUB := "rescue_cast_pit"
const GLASS := "rescue_cast_glass"
const RED := "rescue_cast_copper"
const BOILER := "rescue_cast_cauldron"
const ETCH := "rescue_cast_etch"
const CHANNEL := "rescue_cast_scrap"
const WALL := "rescue_cast_wall"
const BATH := "rescue_cast_bath"
const CAST := "rescue_cast_dome"
var pilots: Array[Sprite2D] = []
var citadel: Vector2

func build(map: Node2D, definitions: Array[Dictionary], canal: Node2D) -> void:
	name = "Counterpoise"
	camera_zoom = 1.08
	_open_survey(map, definitions, "furnace", [
		Vector2(0,1856),Vector2(1340,1856),Vector2(1880,1978),Vector2(2190,2023),
		Vector2(2480,2040),Vector2(2940,2040),Vector2(3200,1996),Vector2(3470,1924),
		Vector2(3870,1889),Vector2(4004,1899),Vector2(4246,1899),Vector2(4400,1911),Vector2(4580,1934),Vector2(5310,1934),
		Vector2(5710,1882),Vector2(5980,1850),Vector2(6330,1844),Vector2(6570,1878),
		Vector2(7290,2077),Vector2(7630,2131),Vector2(8120,2131),Vector2(8450,2096),
		Vector2(8860,1980),Vector2(9210,1934),Vector2(10250,1934)
	],2360,1)
	var dais := _rail("Crown", [Vector2(4218,1122),Vector2(4670,1099),
		Vector2(5350,1099),Vector2(5630,1130)],Span.FOUNDRY)
	var pewter := _rail("Pewter", [Vector2(434,1222),Vector2(860,1222),Vector2(1220,1160),
		Vector2(1520,1156)],Span.TRESTLE)
	_rail("Silver",[Vector2(1770,1137),Vector2(2070,1166),
		Vector2(2240,1190),Vector2(2480,1190)],Span.PRISM)
	var black := _rail("Black",[Vector2(2800,1270),Vector2(3170,1261),
		Vector2(3630,1142),Vector2(4032,1122)],Span.PRISM)
	var copper := _rail("Copper",[Vector2(8610,1091),Vector2(8890,1091),Vector2(9220,1165),
		Vector2(9520,1195),Vector2(9783,1195)],Span.FOUNDRY)
	_rail("Tongs",[Vector2(7620,1065),Vector2(7880,1049),Vector2(8360,1050)],Span.FOUNDRY)
	var bed := _rail("Dross",[Vector2(5990,1046),Vector2(6310,1019),Vector2(6630,1026),
		Vector2(7100,1120),Vector2(7400,1127)],Span.MASONRY)
	# A third, recessed line gives the press a quiet ceiling and a way around it.
	var crown := _rail("BellChimney",[Vector2(5990,541),Vector2(6320,503),
		Vector2(6850,503),Vector2(7250,568)],Span.GRANITE)
	_draft("FlameJet",_foot(bed,7200),502,442)
	_lift("QuenchBucket",Vector2(5897,541),Vector2(5724,1130)).speed = 262
	_paint()
	_ridge_end(ground[0],false,2)
	_ridge_end(ground[-1],true,2)
	_lift("WestLift",_foot(ground,340),Vector2(340,1222),WEST)
	_lift("EastLift",_foot(ground,9876),Vector2(9876,1195),EAST)
	_station(self,WHEEL,_foot(pewter,890),125)
	_station(self,WHEEL,_foot(copper,9280),146)
	_hammer("Bass",_foot(ground,948),WEST,2.39,0.85)
	_hammer("Treble",_foot(ground,9470),EAST,3.17,1.03)
	for i in 2:
		var pin := _foot(dais,5000+(-189 if i == 0 else 189))
		_station(self,FRAME,pin+Vector2.DOWN*4,112)
		var bell := Brass.piece(self,Brass.CHIME,pin+Vector2.UP*56,56)
		bell.z_index = -1
		pilots.append(bell)
	GameManager.story_flag_changed.connect(_latch)
	_latch(WEST,true)
	_spawn(preload("res://scenes/enemies/EchoShell.tscn"),"CoolingShell",_foot(ground,2700),27)
	_spawn(preload("res://scenes/enemies/BoringBell.tscn"),"SlagBell",_foot(ground,7780),24)
	_spawn(preload("res://scenes/enemies/ShaftPress.tscn"),"SootPress",_foot(bed,6510),232)
	var pack := preload("res://scenes/systems/SupplyPoint.tscn").instantiate()
	pack.position = _foot(crown,6650) + Vector2.UP*24
	pack.name = "CoolWater"
	pack.display_name = "冷却槽"
	add_child(pack)

	_register(HUB,"熔炉分水台",Rect2(3530,1500,2800,860),"空着的双钟座",OPEN)
	_register(GLASS,"泄水冷渠",Rect2(1640,1500,1890,860),"听音的石壳",WEST)
	_register(RED,"重锤房",Rect2(0,1500,1640,860),"深摆的黑铜锤",WEST)
	_register(BOILER,"铅银渠",Rect2(0,0,2590,1500),"银色回桥",WEST)
	_register(ETCH,"酸洗廊",Rect2(2590,0,1480,1500),"黑石铸桥",WEST)
	_register(CHANNEL,"弃渣坑",Rect2(6330,1500,2360,860),"黄铜护足",EAST)
	_register(WALL,"快锤房",Rect2(8690,1500,1560,860),"急摆的赤铜锤",EAST)
	_register(BATH,"回火桥",Rect2(5860,0,4390,1500),"落锤顶的冷泉",EAST)
	_register(CAST,"撞钟穹顶",Rect2(4070,0,1790,1500),"对生的两枚铜钟",OPEN)
	canal._tunnel(self,"Ingot",canal.END,HUB,canal.balcony,_foot(ground,5010),"right",canal.MARK)
	var link := _lift("TippingBucket",Vector2(4125,1122),_foot(ground,4125))
	link.speed = 314
	link.upper_station_offset = -128
	preload("res://scripts/systems/BridgeBelay.gd").rig(self, [
		"Crown", "Pewter", "Silver", "Black", "Copper", "Tongs", "Dross", "BellChimney"
	])
	_join("pit_west",HUB,GLASS,_foot(ground,3530),"left")
	_join("west_note",GLASS,RED,_foot(ground,1640),"left")
	_join("pit_east",HUB,CHANNEL,_foot(ground,6330),"right")
	_join("east_note",CHANNEL,WALL,_foot(ground,8690),"right")
	_link("melt_west",to_global(_foot(ground,340)),to_global(Vector2(340,1222)),RED,BOILER,"up",WEST)
	_link("melt_east",to_global(_foot(ground,9876)),to_global(Vector2(9876,1195)),WALL,BATH,"up",EAST)
	_link("bucket",to_global(_foot(ground,4125)),to_global(Vector2(4125,1122)),HUB,CAST,"up")
	_join("cast_etch",BOILER,ETCH,Vector2(2590,1220),"right")
	_join("cast_west",ETCH,CAST,Vector2(4070,1130),"right")
	_join("cast_east",BATH,CAST,Vector2(5860,1090),"left")
	var camp := preload("res://scenes/systems/SavePoint.tscn").instantiate()
	camp.name = "FurnaceRest"
	camp.position = _foot(ground,4660) + Vector2.UP * 24
	add_child(camp)
	const Cage := preload("res://scripts/systems/ShiftCage.gd")
	var ridge := preload("res://scripts/systems/UpperSnowfields.gd").profile(map.get_node("MeltGalleryEast"))
	Cage.install(map, definitions, HUB, to_global(_foot(ground, 5220)),
		"black_square_maze", _foot(ridge, 1570))
	Cage.install(map, definitions, ETCH, to_global(_foot(black, 2970)), "broken_bridge_well", Vector2(2440, 780))
	citadel = _foot(dais,5000)
	preload("res://scripts/systems/BellCourt.gd").new().build(map,definitions,self)

func _hammer(id: String, foot: Vector2, key: String, rate: float, width: float) -> void:
	_station(self,FRAME,foot+Vector2.DOWN*11,362)
	var rig := Rig.new()
	rig.name = id
	rig.position = foot + Vector2.UP*263
	rig.rider = rider
	rig.speed = rate
	rig.arc = width
	rig.latch = key
	add_child(rig)

func _latch(key: String, _value: bool) -> void:
	if key not in [WEST,EAST]: return
	var west := GameManager.has_story_flag(WEST)
	var east := GameManager.has_story_flag(EAST)
	_lit(pilots[0],west)
	_lit(pilots[1],east)
	if west and east: GameManager.set_story_flag(OPEN)

func _spawn(scene: PackedScene, id: String, foot: Vector2, above: float) -> void:
	var unit := scene.instantiate()
	unit.name = id
	unit.position = foot + Vector2.UP*above
	add_child(unit)
