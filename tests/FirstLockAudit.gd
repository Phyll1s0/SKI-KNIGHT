extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	GameManager.story_flags.clear()
	GameManager.set_story_flag("boss1_intro_seen")
	var m = preload("res://scenes/maps/GlacierMaze.tscn").instantiate()
	m.area_title = ""
	get_tree().root.add_child(m)
	get_tree().current_scene = m
	var p = m._player
	var lift = m.get_node("RightCableCar")
	var chart = m.get_node("HUD/Minimap")._survey
	var scene: String = m.scene_file_path
	p.travel_rescue_passage(Vector2(1090,820))
	await _frames(32)
	Input.action_press("brake")
	await _frames(10)
	var patrol := preload("res://scenes/enemies/SnowmanSoldier.tscn").instantiate()
	patrol.position = p.position + Vector2.UP * 32
	m.add_child(patrol)
	patrol.set_physics_process(false)
	PlaytestTelemetry.start_new_save_session()
	var hp := GameManager.player_hp
	var shelf := StaticBody2D.new()
	shelf.position = p.position + Vector2.UP * 17
	var face := CollisionShape2D.new()
	face.shape = RectangleShape2D.new()
	face.shape.size = Vector2(110, 5)
	face.one_way_collision = true
	shelf.add_child(face)
	m.add_child(shelf)
	await _frames(12)
	_expect(p.get_node("RiderContact").overlaps_body(patrol), "the fixture really overlaps across the shelf")
	_expect(GameManager.player_hp == hp, "an overlapping patrol on the upper shelf cannot hurt the rider below")
	shelf.queue_free()
	patrol.position.x -= 90
	await _frames(8)
	patrol.position = p.position
	await _frames(100)
	_expect(GameManager.player_hp == hp - 20, "slow contact hurts once even if the overlap outlasts invulnerability")
	EquipmentManager.equip(EquipmentManager.Slot.HELMET)
	patrol.position.x -= 90
	await _frames(8)
	patrol.position = p.position
	await _frames(8)
	_expect(GameManager.player_hp == hp - 34, "helmet absorbs 30 percent on the second crossing")
	var contacts: Dictionary = PlaytestTelemetry.build_report().contacts
	_expect(contacts.get("SnowmanSoldier") == {"hits":2,"raw":40,"lost_hp":34,"absorbed":6,"excess":0},
		"no extra charge through the shelf, invulnerability or sustained overlap")
	PlaytestTelemetry.discard_session()
	Input.action_release("brake")
	patrol.queue_free()
	GameManager.gain_exp(299)
	_expect(GameManager.player_level==1,"no early level on the first patrols")
	GameManager.gain_exp(1550)
	_expect(GameManager.player_level==3 and GameManager.player_exp==1849,"retain surplus until the first lock opens")
	GameManager.heal(200)
	# A beginner must stop at the beacon, not skid past it into the thaw tunnel.
	var beacon := m.get_node("LightMeltCampBeacon") as Node2D
	for approach in [570, 1090]:
		p.travel_rescue_passage(Vector2(approach, 820))
		await _frames(20)
		await _ski(p, beacon.position.x)
		_expect(p.is_on_floor() and absf(p.position.x - beacon.position.x) < 25
				and absf(p.velocity.x) < 1 and InteractionFocus.focused == beacon,
				"stop on snow at the beacon from %d: %s" % [approach, p.position])
	p.travel_rescue_passage(Vector2(570,820))
	await _frames(38)
	_expect(not m.get_node("CampRelayLift").is_active(),"cold west lift")
	m.get_node("LightMeltCampBeacon").interact(false,false)
	await _frames(219)
	_expect(p.position.y<530,"lit beacon powers the west lift: "+str(p.position))
	p.travel_rescue_passage(Vector2(3370,665))
	await _frames(70)
	_expect(lift.position==lift._start,"empty car waits below the grille")
	_expect(chart.known_winches(scene, "first_lock_antechamber").is_empty(), "one stop cannot reveal the lock lift")
	await _ski(p,3250)

	Input.action_press("brake")
	await _frames(279)

	Input.action_release("brake")
	_expect(p.position.y<158 and p.is_on_floor(),"ride through the lock floor without a skill")
	for room in ["first_lock_antechamber", "lynx_lock_room"]:
		var lines: Array = chart.known_winches(scene, room)
		_expect(lines.size() == 1 and lines[0].size() == 3 and lines[0][0].y > lines[0][1].y
				and absf(lines[0][2].y - p.position.y - 24) < 6, "the same deck at both ends of the lock lift: " + room)
	var full: FullMap = m.get_node("HUD/Minimap").full_map
	full.open_map()
	await _frames(2)
	var fit := full._survey_view(p.global_position, full.SURVEY_ZOOM)
	var inside := Rect2(Vector2.ZERO, full._map_canvas.size).grow(-18)
	for stop in lift.survey_track():
		_expect(inside.has_point(fit * (stop + Vector2.UP * 10)), "both sides of the lock fit on the first sheet")
	full.close_map()
	if p.position.y<158:
		await _ski(p,3330)
		_expect(not m.get_node("VaultMouth").can_focus(),"the old lift connects to the cirque, not the guardian")
		await _ski(p,3570)
		_expect(p.position.x>3460,"the western balcony is no longer a dead end")
	# Recall from the flume after walking away at the top. The old lip held
	# the skier 9 px above the car, just outside its boarding tolerance.
	p.travel_rescue_passage(Vector2(3238, 712))
	Input.action_press("brake")
	await _frames(610)
	_expect(p.is_on_floor() and p.position.y < 158 and absf(p.position.x - 3250) < 43,
		"the snow trough seats a returning skier on the west half of the deck: " + str(p.position))
	Input.action_release("brake")
	var ledge = m.get_node("HaulGallery")
	p.travel_rescue_passage(m.get_node("SledHatch").position+Vector2.UP*30)
	Input.action_press("brake")
	await _frames(32)
	_expect(InteractionFocus.focused == m.get_node("SledHatch"),"the hatch can be used from the eastern saddle")
	_press_interact()
	await _frames(55)
	_expect(GameManager.current_room_id=="cirque_pass", "the shaft needs a pin")
	var mini = m.get_node("HUD/Minimap")
	var saddle: Array = mini._survey.floor_runs("cirque_pass")
	var stop: CollisionShape2D = m.get_node("EastCirque/PassBuffer").get_child(0)
	var shutter: CollisionShape2D = m.get_node("LockShutter/Col")
	var bumper := stop.global_transform * stop.shape.get_rect()
	var grate := shutter.global_transform * shutter.shape.get_rect()
	var floor_seen := false
	for run in saddle:
		if run[0].x < grate.position.x and run[1].x > grate.end.x and is_equal_approx(run[0].y, grate.end.y):
			floor_seen = is_equal_approx(run[1].y, grate.end.y)
		_expect(not run[0].is_equal_approx(bumper.position) and not run[0].is_equal_approx(grate.position),
				"the one-way stop and falling gate are not floating platforms")
	_expect(floor_seen, "the shutter stands on an unbroken snowbank")
	await _inspect_saddle(m, p)
	var hatch = m.get_node("SledHatch")
	_expect(mini._prints.known("cirque_pass").is_empty(), "a visit alone has no pin to fit")
	GameManager.set_story_flag("cirque_haul_pin")
	var visits := GameManager.sighted_places.duplicate(true)
	GameManager.sighted_places.erase(m.scene_file_path)
	_expect(mini._prints.known("cirque_pass").is_empty(), "the pin cannot reveal a hidden entrance")
	GameManager.sighted_places = visits
	_expect(mini._prints.center("cirque_pass").is_equal_approx(hatch.global_position)
			and mini._prints.known(ledge.DRUM).is_empty(), "the pin recalls just the known entrance")
	var view: Dictionary = mini._get_room_map_transform()
	var marks: Array = mini._survey_markers(view.offset, view.scale, [])
	_expect(marks.filter(func(mark): return mark.has("socket") and mark.front == hatch.mouth).size() == 1,
			"fit the pin into the hatch stamp")
	_expect(not m.get_node("SledHatch/RecessedMouth/TimberBarrier").visible, "the pin removes the boards at the hatch")
	_expect("运药斜井" in m.get_node("SledHatch").prompt_label.text, "an open hatch names the shaft")
	_press_interact()
	await _frames(65)
	_expect(GameManager.current_room_id==ledge.BASIN,"the eastern hatch enters the sled rut")
	_expect(mini._prints.known("cirque_pass").is_empty() and not hatch.socket.visible
			and not GameManager.has_story_flag(ledge.RELEASE), "the pin goes down to the winch with the skier")
	_expect(not ledge.get_node("DrumBasket").is_active(), "a still basket before release")
	p.travel_rescue_passage(m.get_node("LiftBrake").position+Vector2.UP*34)
	await _frames(20)
	_press_interact()
	await _frames(10)
	_expect(ledge.get_node("DrumBasket").is_active(), "the brake frees the drum")
	var drum = ledge.get_node("DrumBasket")
	_expect(chart.known_winches(scene, ledge.DRUM).is_empty(), "releasing the brake does not reveal the high return")
	await _ski(p, drum.global_position.x)
	Input.action_press("brake")
	await _frames(175)
	_expect(p.is_on_floor() and p.global_position.y < ledge.position.y+670,
			"slide straight onto the basket from the brake and ride to the high return")
	var route: Array = chart.known_winches(scene, ledge.DRUM)
	_expect(route.size() == 1 and route[0].size() == 3
			and route[0][2].is_equal_approx(drum.global_position + Vector2.UP * 10),
			"surveyed drum follows the basket from the winch")
	p.travel_rescue_passage(m.OUTER_DOOR+Vector2.UP*30)
	await _frames(24)
	_expect(InteractionFocus.focused==m.get_node("VaultMouth") and GameManager.current_room_id==ledge.VESTIBULE,"challenge is only at the head of the upper return")
	_press_interact()
	await _frames(65)
	_expect(GameManager.current_room_id=="star_vault" and not m.get_node("LockShutter/Col").disabled and
		m.get_node("LockShutter").position.x>8100,"starting the duel leaves the eastern pass shut")
	Input.action_release("brake")
	for f in failures: push_error(f)
	if failures.is_empty(): print("FIRST_LOCK_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _inspect_saddle(map: Node, skier: CharacterBody2D) -> void:
	var pocket = map.get_node("HUD/Minimap")
	var hatch = map.get_node("SledHatch")
	var door = map.get_node("EastCirque/PassSnowDoor")
	var gate = map.get_node("LockShutter")
	var at_hatch: Dictionary = pocket._get_room_map_transform()
	var near: Array = pocket._survey_markers(at_hatch.offset, at_hatch.scale, [])
	_expect(not near.any(func(mark): return mark.has("grille")), "unseen grille stays off the map")
	skier.travel_rescue_passage(door.global_position + Vector2(45,-32))
	await _frames(24)
	var view: Dictionary = pocket._get_room_map_transform()
	var saved := GameManager.sighted_places.duplicate(true)
	var marks: Array = pocket._survey_markers(view.offset, view.scale, [])
	_expect(marks.any(func(mark): return mark.get("front") == door.mouth)
			and marks.any(func(mark): return mark.get("front") == hatch.mouth)
			and hatch.mouth.barrier.visible, "the open return differs from the boarded shaft")
	_expect(marks.any(func(mark): return mark.has("grille")), "show the closed pass on surveyed snow")
	gate.hide()
	marks = pocket._survey_markers(view.offset, view.scale, [])
	_expect(not marks.any(func(mark): return mark.has("grille")), "the released gate leaves no floating stamp")
	_expect(saved == GameManager.sighted_places, "the live barrier does not grant a visit")
	gate.show()
	skier.travel_rescue_passage(hatch.global_position + Vector2.UP * 30)
	await _frames(24)
