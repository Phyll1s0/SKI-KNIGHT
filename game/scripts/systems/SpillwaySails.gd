extends "res://scripts/systems/PlatePass.gd"

const COURT := "boss2_defeated"
const VALE := "rescue_sails_vale"
const GALLERY := "rescue_sails_gallery"
const LOFT := "rescue_sails_loft"
const PRINT := "plate_wind"
var vanes: Array[Flag] = []

func build(map: Node2D, definitions: Array[Dictionary]) -> void:
	name = "SpillwaySails"
	_open(map,definitions,PRINT,[
		Vector2(0,674), Vector2(290,674), Vector2(416,697), Vector2(576,767),
		Vector2(842,898), Vector2(1180,1030), Vector2(1370,1077), Vector2(1510,1088),
		Vector2(1700,1075), Vector2(1890,1040), Vector2(2210,946), Vector2(2470,898),
		Vector2(2670,886), Vector2(2950,904), Vector2(3110,905), Vector2(3330,882),
		Vector2(3500,858), Vector2(3630,854), Vector2(3900,854)],1300)
	var east := _shelf("HeadRace",[Vector2(2350,534),Vector2(2450,512),Vector2(2560,509),
		Vector2(2704,528),Vector2(2920,563),Vector2(3070,570),Vector2(3220,570)])
	var waist := _shelf("WindTable",[Vector2(1230,474),Vector2(1330,486),Vector2(1500,535),
		Vector2(1660,552),Vector2(1850,541),Vector2(2010,497),Vector2(2120,485)])
	var loft := _shelf("WheelHouse",[Vector2(340,401),Vector2(580,401),Vector2(730,409),
		Vector2(900,429),Vector2(1010,430)])
	_paint()
	for deck in [east,waist,loft]:
		var mid := floori(deck.size()*0.5)
		Span.span(self,Span.TRESTLE,deck.slice(0,mid+1),ground,-5)
		Span.span(self,Span.GRANITE,deck.slice(mid),ground,-5,true)
	var foot := _foot(ground,3060)
	_draft("SailShaft",foot,272,540)
	for at in [_foot(east,2470),_foot(waist,1360)]:
		var cloth := Flag.new()
		cloth.position = at
		cloth.scale.x = -1
		cloth.z_index = -1
		add_child(cloth)
		vanes.append(cloth)
	_negative(PRINT,_foot(loft,553),"背风的一面",
		"风门卫长赫尔岑背对着镜头，铜盾斜斜插进雪地，替身后那一排挤满孩子的雪橇挡住了整夜暴风。","回风轮室")

	var flag := StoryLogManager.get_read_flag(PRINT)
	_register(VALE,"溢洪引槽",Rect2(0,0,3900,1300),"向东下倾的水槽",flag)
	_register(GALLERY,"反帆栈桥",Rect2(1090,0,2260,665),"两面朝西的风旗",flag)
	_register(LOFT,"回风轮室",Rect2(0,0,1090,549),"旧风轮下的相机",flag)
	_passage("ChapelSpillway",Vector2(4350,-8826),_foot(ground,170),"wind_chapel",VALE,"right",COURT)
	_passage("LakeSpillway",Vector2(3850,751.2),_foot(ground,3740),"lake_inlet",VALE,"up",COURT)
	_link("sail_shaft",to_global(foot),to_global(_foot(east,3060)),VALE,GALLERY,"up")
	_link("sail_top",to_global(waist[0]),to_global(loft[-1]),GALLERY,LOFT,"left")
	_link("sail_drop",to_global(loft[0]),to_global(_foot(ground,310)),LOFT,VALE,"down")

func _physics_process(delta: float) -> void:
	if not is_instance_valid(rider) or not view.has_point(rider.global_position): return
	var at := to_local(rider.global_position)
	# The two west-facing sails billow over the gaps. A brake or a turn
	# immediately gives back the ordinary airborne steering.
	for flag in vanes:
		var offset := at - flag.position
		var caught := offset.x > -405 and offset.x < 116 and offset.y < 64 and rider.velocity.x < -65
		flag.guide(1.0 if caught else 0.0,0.4,2.0)
		if caught and not rider.is_on_floor() and not Input.is_action_pressed("brake") \
				and Input.get_axis("move_left","move_right") < 0:
			rider.velocity.x = move_toward(rider.velocity.x, -maxf(460.0,absf(rider.velocity.x)), 610.0*delta)
