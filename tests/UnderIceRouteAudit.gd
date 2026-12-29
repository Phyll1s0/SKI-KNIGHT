extends "res://tests/SkiTraversalAudit.gd"

const MAP := preload("res://scenes/maps/IceCave.tscn")
var rider: CharacterBody2D
var cave: Node2D

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("UnderIceRouteAudit needs a disposable QA profile")
		get_tree().quit(2)
		return
	cave = MAP.instantiate()
	cave.area_title = ""
	get_tree().root.add_child(cave)
	get_tree().current_scene = cave
	rider = cave.get_node("Player")
	var works := cave.get_node("UnderIceWorks")
	var skip := works.get_node("EastSkip")
	var flag: String = skip.activation_flag
	_expect(works._signals.size() == 2 and works._signals.all(func(s): return not s.get_node("ReflectedLight").enabled),
		"both landings are dark before the clutch engages")
	GameManager.set_story_flag(flag,false)
	await _frames(12)
	_expect(not skip.is_active() and not works.get_node("SkipHatch").get_child(0).disabled, "the east shortcut is physically sealed from above")
	var clutch := works.get_node("DrumClutch/WorldObject") as Sprite2D
	var lamp := skip.get_node("Hanger/BoardingLamp") as Sprite2D
	var pool := lamp.get_node("ReflectedLight") as PointLight2D
	var head := skip.get_node("LiftTrack").find_child("UpperMount", true, false) as Sprite2D
	var crown := head.global_position
	_expect(not pool.enabled and skip._shaft == skip.get_node("LiftTrack")
		and skip._hook.global_position.is_equal_approx(crown - skip.travel_offset),
		"the unpowered car hangs below the east bracket with the boarding lamp off")
	var hook := skip.get_node("Hanger") as Node2D
	var deck: CollisionShape2D = skip.get_node("Col")
	var edge := deck.to_global(deck.shape.get_rect().position)
	var cradle := clutch.global_transform * clutch.get_rect()
	_expect(cradle.end.x < hook.global_position.x and cradle.end.y <= edge.y + 5,
		"the operative drum stands on the bank, clear of the cable")
	var strap_start := hook.global_position + Vector2.UP * 82.0
	var strap_end := hook.global_position.lerp(edge, 0.88)
	_expect(lamp.global_position.distance_to(Geometry2D.get_closest_point_to_segment(
		lamp.global_position, strap_start, strap_end)) < 0.5, "the lamp hangs from the left cable")
	# Cross the lip before turning. Braking a board width short can leave
	# the tail planted on the ramp and send the rider back up the approach.
	await _ski(rider,855)
	var beacon := cave.get_node("RelightBlueEntranceLantern")
	_expect(InteractionFocus.focused == beacon, "the uphill fork does not hide the lamp from its downhill side")
	Input.action_press("move_right")
	for frame in 60:
		await get_tree().physics_frame
		if rider.position.x>=885 and not rider.is_on_floor(): break
	Input.action_release("move_right")
	_at("old west lip", 885,735,810)
	await _ski(rider,470)
	_at("turn below intake",470,1200,1280)
	_expect(InteractionFocus.focused != beacon, "the lamp cannot be reached from the river")
	await _ski(rider,1700)
	_at("river beneath gallery",1700,1540,1605)
	_expect(GameManager.current_room_id == "buried_river", "lower river is charted independently")
	await _ski(rider,2136)
	await _ride_to(1032, 850)
	_at("middle shaft rejoins old maze",2136,980,1051)
	await _hop_toward("move_left",22)
	await _ski(rider,2050)
	_at("step off onto deep bridge",2050,940,1052)
	# Clearing the broken bridge must not strand the rider on the closed hatch.
	await _hop_toward("move_right",24)
	await _ski(rider,2450)
	_at("clears the broken bridge",2450,900,1040)
	await _ski(rider,3528)
	_at("closed hatch carries skis into the antechamber",3528,740,770)
	_expect(not skip.is_active(), "the upper route does not repair the lift remotely")
	# Return to the west junction for an independent high-line traversal.
	rider.travel_rescue_passage(Vector2(830,1047))
	await _frames(16)
	await _ski(rider,470)
	await _ski(rider,1065)
	await _hop_toward("move_right",24)
	await _ski(rider,1710)
	_at("travels above the spring",1710,1290,1360)
	await _ski(rider,2067)
	await _hop_toward("move_right",30)
	await _ski(rider,2650)
	_expect(InteractionFocus.focused == works.get_node("InspectionBox"),"high line reaches the inspection cache")
	await _ski(rider,3240)
	_at("both lines meet at drum",3240,1440,1525)
	_expect(InteractionFocus.focused == works.get_node("DrumClutch"),"clutch is reachable on foot")
	GameManager.set_story_flag("ice_cave_blue_lantern_relit")
	Input.action_press("brake")
	await _frames(28)
	_expect(cave._lamp_focus > 0.95 and cave._relay_light() == Vector4.ZERO, "no light leads to the sealed shaft")
	Input.action_release("brake")
	_press_interact()
	await _frames(5)
	var hatch := works.get_node("SkipHatch")
	_expect(GameManager.has_story_flag(flag) and skip.is_active() and pool.enabled, "the clutch powers the skip and its lamp")
	_expect(works._signals.all(func(s): return s.get_node("ReflectedLight").enabled),
		"the upper bearing answers the lower landing")
	GameManager.set_story_flag("highland_wind_trace")
	Input.action_press("brake")
	await _frames(27)
	var beam: Vector4 = cave._relay_light()
	_expect(beam.w > 0.7 and Vector2(beam.x,beam.y).distance_to(pool.get_global_transform_with_canvas().origin) < 1,
		"the lamp lights the actual car glass")
	Input.action_release("brake")
	await _frames(16)
	_expect(not cave.blocks_turret_sight(rider.position) and cave._relay_light().w > 0.5,
		"the old gauge holds the light, not protection from the press")
	await _frames(80)
	_expect(skip.position.y == 1532 and not hatch.get_child(0).disabled, "skip and cover wait for boarding")
	_expect(cave._relay_light() == Vector4.ZERO, "the borrowed light fades")
	var before_ride := GameManager.player_hp
	await _ski(rider,3344)
	await _ride_to(760,900)
	await _frames(6)
	_expect(hatch.get_child(0).disabled, "the cover opens only when the car is flush")
	await _ski(rider,3435)
	_at("east turnout joins core landing",3435,710,785)
	_expect(GameManager.current_room_id == "white_night_core_antechamber","skip exits west of the giant seal")
	_expect(not cave.get_node("PortalToPeak")._is_unlocked(),"new route cannot bypass boss")
	await _frames(150)
	_expect(skip.position.y == 790, "the upper stop holds for a return trip")
	_expect(head.global_position.is_equal_approx(crown) and skip._hook.global_position.is_equal_approx(crown),
		"the cable reels up to the fixed cantilever")
	await _ski(rider,3344)
	await _frames(280)
	_at("the rider can descend from the upper stop",3344,1480,1510)
	_expect(not hatch.get_child(0).disabled and GameManager.player_hp == before_ride, "cover closes clear of the rider")
	rider.travel_rescue_passage(Vector2(3528,744))
	await _frames(420)
	_expect(skip.position.y == 790 and hatch.get_child(0).disabled, "approaching from the core recalls the skip")
	var mini := cave.get_node("HUD/Minimap")
	for id in ["spillway_turn","inspection_walk","buried_river","drumhouse"]:
		_expect(mini._survey.runs.has(id),id+" has surveyed collision")
	get_tree().current_scene = self
	cave.free()
	cave = MAP.instantiate()
	get_tree().root.add_child(cave)
	_expect(cave.get_node("UnderIceWorks/EastSkip").is_active(),"revisiting keeps the repaired east shaft")
	cave.free()
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("UNDER_ICE_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _at(label: String,x: float,lo: float,hi: float) -> void:
	print(label, ": ",rider.position)
	_expect(absf(rider.position.x-x)<55 and rider.position.y>=lo and rider.position.y<=hi,label+" at "+str(rider.position))

func _ride_to(height: float, ticks: int) -> void:
	Input.action_press("brake")
	for i in ticks:
		await get_tree().physics_frame
		if rider.is_on_floor() and rider.position.y<=height:
			break
	Input.action_release("brake")
