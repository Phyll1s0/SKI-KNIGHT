extends "res://scripts/systems/SurveyWing.gd"

const Conductor := preload("res://scripts/enemies/BronzeCantor.gd")
const ROOM := "rescue_cast_choir"
const PRINT := "plate_forge"

var maestro: Conductor
var lens: Plate

func build(map: Node2D, definitions: Array[Dictionary], foyer: Node2D) -> void:
	name = "Choir"
	camera_zoom = 1.0
	_open_survey(map,definitions,"furnace",[Vector2(0,648),Vector2(1780,648)],944,2)
	_paint()
	_ridge_end(ground[0],false,3)
	_ridge_end(ground[-1],true,3)
	_station(self,WHEEL,Vector2(70,654),238)
	_station(self,WHEEL,Vector2(1719,654),238).flip_h = true
	_register(ROOM,"炉心厅",Rect2(0,0,1780,944),"收起双锤的铸钟师",Conductor.WON)
	foyer._tunnel(self,"ChoirArch",foyer.CAST,ROOM,foyer.citadel,Vector2(215,648),"up",foyer.OPEN)
	map.register_court(ROOM, Conductor.WON, foyer.to_global(foyer.citadel), false)
	lens = _negative(PRINT,Vector2(1370,648),"空出的一席",
		"炉边的钟模里刻着：「不报时。只给山脚报平安。」\n一排粗陶杯，独有最矮的那只没沾煤灰。翻过杯底，是凿子刻的我的小名。","炉心厅")
	_passage("FounderHome",Vector2(4780,1560),Vector2(1570,648),"stamp_walk",ROOM,
		"up",StoryLogManager.get_read_flag(PRINT))
	_reward(GameManager.has_story_flag(Conductor.WON))
	GameManager.room_changed.connect(_entered)

func _reward(won := true) -> void:
	lens.visible = won
	lens.rider = rider if won else null

func _entered(scene: String, room: String, _title: String) -> void:
	if scene != world.scene_file_path or GameManager.has_story_flag(Conductor.WON): return
	if room != ROOM:
		if is_instance_valid(maestro):
			maestro.queue_free()
			maestro = null
		return
	if is_instance_valid(maestro): return
	maestro = Conductor.new()
	maestro.name = "BronzeCantor"
	maestro.rider = rider
	maestro.silenced.connect(_reward)
	add_child(maestro)
