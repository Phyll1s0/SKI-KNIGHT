extends "res://tests/SkiTraversalAudit.gd"

const SCENE := preload("res://scenes/maps/GlacierMaze.tscn")
const FLAG := "glacier_weighbridge_lowered"

func _ready() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	print("WEIGHHOUSE ",ok,": ",message)
	super._expect(ok,message)

func _enter():
	var map := SCENE.instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	return map

func _check_footings(map: Node2D) -> void:
	const Contour := preload("res://scripts/systems/RidgeContour.gd")
	var bed: PackedVector2Array = map.get_node("GlacierMoraine/Col").polygon.slice(0, -2)
	var works := map.get_node("Weighhouse")
	var pan := works.get_node("CatchBed") as StaticBody2D
	for x in range(1175, 1711, 10):
		var clearance: float = Contour.height_at(bed, x) - works._foot(pan, x).y
		_expect(clearance > 100.0, "the catch pan clears the lower road at x=%d" % x)
	for point: Vector2 in [Vector2(1832, 714), Vector2(1832, 559), Vector2(1008, 699), Vector2(1008, 615)]:
		var room := MapRoom.at_point(map._rooms, point)
		var upper := point.y < 630
		var deck := "weigh_west_flume" if point.x < 1300 else "weigh_east_flume"
		_expect(room != null and (room.room_id == deck) == upper, "flume boundary " + str(point))
	var hall := map.get_node("FirstLockGateVisual")
	var piers := hall.find_children("Footing*", "Sprite2D", false, false)
	_expect(piers.size() == 2, "the gate stands on both piers")
	for pier: Sprite2D in piers:
		var base := pier.global_transform * pier.get_rect()
		for x in [base.position.x, base.get_center().x, base.end.x]:
			_expect(base.end.y >= Contour.height_at(bed, x), "plinth meets moraine at x=%d" % x)

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("WeighhouseRouteAudit needs a disposable QA profile")
		get_tree().quit(2)
		return
	GameManager.set_story_flag(FLAG,false)
	GameManager.set_story_flag("glacier_speed_route_complete",false)
	var map = _enter()
	_check_footings(map)
	var p: CharacterBody2D = map._player
	var mini = map.get_node("HUD/Minimap")
	await _frames(15)
	await _ski(p,810)
	_expect(p.position.y>793 and not GameManager.is_room_discovered(map.scene_file_path,"weigh_west_flume"),"no-jump camp road stays on the snow: "+str(p.position))
	await _ski(p,320)
	await _hop_toward("move_right",24)
	await _ski(p,620)
	_expect(p.position.y<710 and GameManager.current_room_id=="weigh_west_flume","single jump from camp enters the flume: "+str(p.position))
	var works = map.get_node("Weighhouse")
	_expect(works._pan_load == 0.0, "the scale rests while riding the approach")
	await _ski(p,1455)
	_expect(works._pan_load > 0.95 and works._travel == 0.0, "the scale registers weight before the brake is released")
	_expect(p.position.y>677 and p.position.y<727 and GameManager.current_room_id=="glacier_weighhouse","a missed crossing lands on the weigh pan: "+str(p.position))
	_expect(InteractionFocus.focused == map.get_node("Weighhouse/ReleaseBeam"),"the brake is operable from the catch trough")
	_expect(not GameManager.is_room_discovered(map.scene_file_path,"weigh_sorting_loft"),"the receipt loft stays hidden below its hatch")
	_expect(not map.has_node("Weighhouse/LatchedDeck"),"no invisible bridge over the first gap")
	_press_interact()
	await _frames(31)
	_expect(works._travel > 0.0 and works._travel < 1.0 and not works.has_node("LatchedDeck"), "the moving leaves cannot support the rider")
	await _frames(64)
	_expect(map.has_node("Weighhouse/LatchedDeck") and GameManager.has_story_flag(FLAG),"the player's action seats a physical bridge")
	var found := false
	for run: Array in mini._survey.runs.get("glacier_weighhouse",[]):
		if is_equal_approx(run[0].y,582) and absf(run[1].x-run[0].x)>350:
			found = true
	_expect(found,"local survey updates immediately when the span is seated")
	await _ski(p,1806)
	await _ski(p,1970)
	_expect(p.position.x>1930 and p.position.y>770,"catch trough rejoins the moraine without jumping: "+str(p.position))
	await _ski(p,2450)
	_expect(p.position.x>2410 and not GameManager.is_room_discovered(map.scene_file_path,"weigh_east_flume"),"the moraine does not falsely reveal the eastern deck overhead")
	var old_instance: int = map.get_instance_id()
	GameManager.set_story_flag(FLAG,false)
	_expect(SaveSystem.load_save() and GameManager.has_story_flag(FLAG),"a disk reload restores the bridge flag")
	for i in 360:
		await get_tree().physics_frame
		var current := get_tree().current_scene
		if current != null and current.get_instance_id()!=old_instance and current.scene_file_path==SCENE.resource_path and not SceneManager.is_world_input_blocked():
			break
	map = get_tree().current_scene
	if not is_instance_valid(map) or map==self or map.scene_file_path!=SCENE.resource_path or map.get_instance_id()==old_instance:
		push_error("Save did not return to the glacier")
		get_tree().quit(1)
		return
	p = map._player
	await _frames(15)
	_expect(map.has_node("Weighhouse/LatchedDeck"),"bridge already seated when revisiting")
	await _ski(p,320)
	await _hop_toward("move_right",24)
	await _ski(p,1440)
	_expect(p.position.y<585 and p.is_on_floor(),"return trip coasts over the former gap: "+str(p.position))
	await _ski(p,1720)
	await _hop_toward("move_right",13)
	await _ski(p,1730)
	_expect(p.position.y<470,"clock balcony is reachable with a normal jump: "+str(p.position))
	await _ski(p,1850)
	_expect(p.is_on_floor() and p.position.y>497 and p.position.y<525,"overshooting the balcony lands on the banked snow: "+str(p.position))
	await _ski(p,1990)
	_expect(p.is_on_floor() and p.position.y>525 and p.position.y<545,"the bank runs out level with the east flume")
	await _ski(p,1720)
	await _hop_toward("move_right",13)
	await _ski(p,1730)
	await _hop_toward("move_left",28)
	await _ski(p,1550)
	_expect(p.position.y<368 and p.position.y>325 and GameManager.current_room_id=="weigh_sorting_loft","a turn back reveals the sorting loft: "+str(p.position))
	_expect(InteractionFocus.focused==map.get_node("Weighhouse/RationSlip"),"loft receipt can be read from its floor")
	_press_interact()
	await get_tree().process_frame
	_expect(StoryLogManager.is_read("glacier_sled_tare"),"the actual receipt is recorded in the journal")
	_press_interact()
	await get_tree().process_frame
	await _hop_toward("move_right",24)
	await _ski(p,1650)
	_expect(p.position.y<270 and GameManager.current_room_id=="nightwatch_gallery","maintenance hatch joins the patrol route: "+str(p.position))
	await _ski(p,1550)
	_expect(p.position.y>325 and p.position.y<370,"the same hatch allows a safe return to the loft: "+str(p.position))
	# Begin independently at the workshop; the run itself uses only ordinary ski input.
	p.travel_rescue_passage(Vector2(3270,730))
	Input.action_press("brake")
	await _frames(35)
	Input.action_release("brake")
	await _ski(p,2910)
	_expect(p.position.y<609,"the workshop snow tongue feeds the east tail without a jump: "+str(p.position))
	Input.action_press("move_left")
	for i in 1100:
		await get_tree().physics_frame
		if not is_instance_valid(p) or p._is_dead:
			Input.action_release("move_left")
			push_error("The reverse delivery killed the rider before the finish")
			get_tree().quit(1)
			return
		if p.position.x<393 or GameManager.has_story_flag("glacier_speed_route_complete"):
			break
	Input.action_release("move_left")
	_expect(GameManager.has_story_flag("glacier_speed_route_complete"),"a standard rider can complete the reverse delivery without a skill or a dash: "+str(p.position))
	_expect(not map.get_node("PortalToBlizzard")._is_unlocked(),"neither route bypasses the first lock")
	get_tree().current_scene = self
	map.free()
	await _frames(90)
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("WEIGHHOUSE_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
