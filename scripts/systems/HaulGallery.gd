extends "res://scripts/systems/PlatePass.gd"

const BASIN := "rescue_haul_bed"
const TRESTLE := "rescue_haul_trestle"
const DRUM := "rescue_haul_winch"
const RETURN := "rescue_haul_return"
const LENS := "rescue_haul_loft"
const VESTIBULE := "rescue_haul_vestibule"
const PRINT := "plate_ice"
const RELEASE := "haul_brake_released"
const LEDGE := Vector2(648,386)
const VAULT_MOUTH := ORIGIN + LEDGE
const Lift := preload("res://scenes/systems/CableCar.tscn")

func build(map: Node2D, definitions: Array[Dictionary], inner_door: Vector2) -> void:
	name = "HaulGallery"
	_open(map,definitions,PRINT,[
		Vector2(0,937), Vector2(380,937), Vector2(620,978), Vector2(875,1058),
		Vector2(1300,1198), Vector2(1530,1266), Vector2(1770,1307), Vector2(2040,1315),
		Vector2(2260,1289), Vector2(2690,1184), Vector2(2940,1158), Vector2(3260,1158),
		Vector2(3510,1118), Vector2(3690,1104), Vector2(3900,1104), Vector2(4050,1104),
		Vector2(4230,1126), Vector2(4550,1206)],1540)

	# Two ways out from the hatch. The timber road looks down into the original sled rut.
	var bridge := _shelf("SledWay",[Vector2(562,862),Vector2(719,862),Vector2(916,896),
		Vector2(1340,984),Vector2(1590,1002),Vector2(1760,987)])
	var roof := _shelf("IceWindow",[Vector2(1950,953),Vector2(2150,946),
		Vector2(2470,971),Vector2(2630,963),Vector2(2990,938),Vector2(3200,924),Vector2(3240,912)])
	var head := _shelf("Capstan",[Vector2(2550,599),Vector2(2860,557),Vector2(3010,559),
		Vector2(3170,580),Vector2(3540,648),Vector2(3700,666),Vector2(3888,666)])
	# Put the steep shoulders on grippy snow. A novice starting on the
	# glass itself could skid backwards for five seconds before turning.
	var run := _shelf("OverheadRail",[Vector2(1490,489),Vector2(1620,489),Vector2(1780,540),
		Vector2(1832,554),Vector2(2110,572),Vector2(2220,572),Vector2(2340,565),Vector2(2370,550)])
	var lip := _shelf("StarBalcony",[Vector2(328,386),LEDGE,Vector2(877,386),
		Vector2(1002,402),Vector2(1208,433),Vector2(1315,433)])
	# Catch a westbound exit at either speed. Neither rise is reachable on a single jump.
	var apron := _shelf("SnowChute",[Vector2(0,645),Vector2(126,649),Vector2(272,665),Vector2(339,672)])
	var step := _shelf("Counterweight",[Vector2(4040,566),Vector2(4190,566)])
	var loft := _shelf("CameraLoft",[Vector2(4302,467),Vector2(4550,467)])
	_paint()
	# Keep the medicine sled above the gap, clear of either snow edge.
	# The real tow line hangs from the red bow on the load.
	var vista: Sprite2D = $Panorama
	vista.scale = Vector2.ONE * (1665.0 / vista.texture.get_height())
	vista.position.y = 1352 - 1665 * 0.5
	# A single frozen basin below the trestle. The powder ends 380 px
	# before the brake; the return shelves regain snow before each leap.
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	Patch.place(self, rider, ground, 1860, 2160, Patch.ICE)
	Patch.place(self, rider, ground, 3145, 410, Patch.POWDER)
	# The timber road carries sled runners above the ice. Leave 350 px
	# of snow for the takeoff over the break to the inscription.
	Patch.place(self, rider, bridge, 1095, 630, Patch.TRACK, true)
	Patch.place(self, rider, roof, 2890, 620, Patch.ICE, true)
	Patch.place(self, rider, head, 3230, 580, Patch.ICE, true)
	Patch.place(self, rider, run, 2090, 480, Patch.ICE, true)
	# The lower track drops away under the sled way. One full-width
	# arch would flatten the lamp and stretch its posts at the shallow lip.
	Span.span(self, Span.TIMBER, bridge.slice(0, 3), ground, -5, false, false, true)
	Span.span(self, Span.TIMBER, bridge.slice(2, 4), ground, -5, true, true, true)
	Span.span(self, Span.TIMBER, bridge.slice(3), ground, -5, false, true)
	Span.span(self, Span.PRISM, roof, ground)
	Span.span(self, Span.ICE, apron, ground)
	# The moon gallery has a central foot as well as two end posts.
	# Join the shelves inside the openings between the columns.
	var bank := ground.slice(0, 2)
	bank.append(_foot(ground, 510))
	bank.append_array(bridge)
	bank.append_array(roof)
	bank.append_array(ground.slice(12))
	# Inset the paired granite toes from the ice window's thin lip.
	var cap := head.duplicate()
	cap.insert(2, _foot(head, 2950))
	Span.span(self, Span.GRANITE, cap.slice(0, 3), bank, -5, false, false, true)
	Span.span(self, Span.GRANITE, cap.slice(2), bank, -5, true, true)
	Span.span(self, Span.ICE, run, bank)
	Span.span(self, Span.MOON, lip, bank)
	# These narrow ledges rise more than 500 px above the basket.
	var bed := func(at: Vector2) -> Vector2: return _foot(ground, at.x)
	Span.pier(self, Span.FOUNDRY, step, 4115, 520, bed)
	Span.pier(self, Span.ICE, loft, 4426, 750, bed)
	for at in [bridge[-1],_foot(head,2650),_foot(run,1570),_foot(step,4150)]:
		var flag := Flag.new()
		flag.position = at
		flag.scale.x = -1 if at.y < 735 and at.x<4000 else 1
		flag.z_index = -1
		add_child(flag)

	var lift := Lift.instantiate()
	lift.name = "DrumBasket"
	# The one-way deck must start flush with the sled track, not above the skis.
	lift.position = _foot(ground,3952)+Vector2.DOWN*10
	lift.travel_offset = Vector2(0,head[-1].y+10-lift.position.y)
	lift.activation_flag = RELEASE
	lift.pass_from_below = true
	lift.await_rider = true
	lift.upper_station_offset = -115.0
	lift.speed = 172.0
	add_child(lift)
	var lesson := preload("res://scripts/systems/CirqueGuide.gd").new()
	lesson.name = "HaulLesson"
	map.add_child(lesson)
	preload("res://scripts/systems/BridgeBelay.gd").rig(self, [
		"SledWay", "IceWindow", "Capstan", "OverheadRail", "StarBalcony",
		"SnowChute", "Counterweight", "CameraLoft"
	], lesson)
	preload("res://scripts/systems/MedicineTow.gd").new().mount(self, lesson)
	map.ensure_world_interaction({"name":"LiftBrake", "id":RELEASE, "position":to_global(_foot(ground,3730)),
		"display_name":"运药索", "prompt":"转动绞盘松闸", "completion":"绞盘松开了，站上右边的升降台。", "style":4})
	map.get_node("StorySteleDeepLock").position = to_global(_foot(roof,2220))
	_negative(PRINT,_foot(loft,4430),"逆行的吊篮",
		"往山下放的空吊篮结满了霜。凑近底片细看，篮底还扒着一只戴破手套的小手，死死攥着药橇垂下来的红绳。","绞盘暗室")

	_register(BASIN,"运药斜井",Rect2(0,0,3420,1540),"冰壁上的两道橇痕",RELEASE)
	_register(TRESTLE,"悬橇栈道",Rect2(490,739,2790,293),"三锁铭文",StoryLogManager.get_read_flag("three_lock_rhyme"))
	# The sled rut passes inside the trestle's bounds at the hatch.
	# Follow the two upper decks so the low ride stays in the shaft.
	var top: Vector2 = rooms[-1].rect.position
	var edge := PackedVector2Array([top])
	for deck in [bridge, roof]:
		for point: Vector2 in deck:
			edge.append(to_global(point + Vector2.DOWN * 6))
	edge.append(Vector2(rooms[-1].rect.end.x, top.y))
	rooms[-1].outline = edge
	_register(DRUM,"绞盘井",Rect2(3420,0,1130,1540),"绞车与药篮",RELEASE)
	_register(RETURN,"回索冰檐",Rect2(1400,0,2495,728),"朝西的绳结","boss1_defeated")
	_register(VESTIBULE,"残星台",Rect2(0,0,1400,621),"爪痕下的星纹","boss1_defeated")
	_register(LENS,"绞盘暗室",Rect2(4030,0,520,613),"上升的配重",StoryLogManager.get_read_flag(PRINT))
	const Cirque := preload("res://scripts/systems/EastCirque.gd")
	var snow := _foot(PackedVector2Array(Cirque.VALLEY),7908)
	# The red cord on the cloud platform fits the empty eye on the hatch.
	# A rider already through the old winch keeps the return route on upgrade.
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	var cleared := GameManager.has_story_flag("boss1_defeated") or GameManager.has_story_flag(RELEASE) \
			or GameManager.is_room_discovered(map.scene_file_path,BASIN)
	var latch := "" if cleared else Relics.PIN_FLAG
	_passage("SledHatch",snow,_foot(ground,218),"cirque_pass",BASIN,"down","",true)
	var back := get_node("SledHatchReturn")
	back.passage_verb = "返回东风鞍口"
	back._refresh()
	var hatch := map.get_node("SledHatch")
	const Links := preload("res://scripts/patrol/PatrolLinks.gd")
	hatch.passage_verb = "穿过 · 冰川引水" if Links.needs_pass("RimeWorks") else "下井 · 运药斜井"
	hatch.unlock_flag = latch
	hatch.approach_name = "斜井口"
	hatch.locked_reading = _pin_hint
	hatch.socket = Relics.mount(hatch,Relics.PIN,Vector2(50,-51),38)
	hatch.socket.visible = not cleared
	if not cleared:
		GameManager.room_discovered.connect(_take_pin_down)
	hatch._refresh()
	for room in rooms:
		if room.id == "cirque_pass":
			for way in room.exits:
				if way.target_room == BASIN: way.unlock_flag = latch
	_link("sled_fork",to_global(_foot(ground,404)),to_global(bridge[0]),BASIN,TRESTLE,"up")
	_link("sled_bed",to_global(_foot(ground,3380)),to_global(_foot(ground,3490)),BASIN,DRUM,"right")
	_link("sled_drop",to_global(roof[-1]),to_global(_foot(ground,3450)),TRESTLE,DRUM,"right")
	_link("haul_rise",to_global(lift.position),to_global(head[-1]),DRUM,RETURN,"up",RELEASE)
	_link("haul_lens",to_global(lift.position+lift.travel_offset),to_global(step[0]),DRUM,LENS,"right")
	_link("haul_return",to_global(run[0]),to_global(lip[-1]),RETURN,VESTIBULE,"left")
	_link("haul_home",to_global(lip[0]),to_global(_foot(ground,212)),VESTIBULE,BASIN,"down")
	for room in rooms:
		if room.id == VESTIBULE:
			var link: Dictionary = world.make_room_exit("haul_vault",VAULT_MOUTH,"up","star_vault","boss")
			link.passage_peer = inner_door
			room.exits.append(link)


# The socket helps identify the hatch. The pin itself rides down with the
# skier to the brake, the same state used on return from a saved game.
static func _pin_hint() -> String:
	var start := "井门缺一枚绞盘销。"
	if GameManager.has_story_flag("cirque_burner_lit"):
		return start + "左上方的气球已经点着了。\n向左下到风柱，起跳登上气球。绞盘销在云上测风所右边。"
	if GameManager.has_story_flag("cirque_matches"):
		return start + "带上火柴，往左滑进谷底的风柱。\n乘风跳上高处，给气球点火。搭它上云端取销。"
	return start + "得搭气球上云端去取。\n沿谷底向左。红帐篷前的铁箱里有点火用的火柴。"


func _take_pin_down(scene: String, id: String) -> void:
	if scene == world.scene_file_path and id == BASIN:
		world.get_node("SledHatch").socket.hide()
