extends "res://tests/SkiTraversalAudit.gd"

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Target := preload("res://scripts/systems/InteractionTarget.gd")
const Lift := preload("res://scripts/systems/CableCar.gd")
const Turn := preload("res://scripts/player/SkiTurn.gd")
const Fields := preload("res://scripts/systems/UpperSnowfields.gd")

var rider: CharacterBody2D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("UpperSnowfieldsAudit needs a disposable QA profile")
		get_tree().quit(2)
		return
	for id in ["IceCave", "SnowyPeak"]:
		var map: Node2D = load("res://scenes/maps/" + id + ".tscn").instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		rider = map.get_node("Player")
		await _frames(4)
		_check_survey(map)
		if id == "IceCave":
			_check_footing(750, 855, 764)
			_check_footing(1220, 1340, 495)
			_check_footing(435, 485, 1257)
			_line(Patch.ICE, [Vector2(935, 617), Vector2(1100, 490), Vector2(1110, 490)])
			_line(Patch.SLUSH, [Vector2(580, 1310), Vector2(765, 1395), Vector2(1010, 1480)])
			_line(Patch.TRACK, [Vector2(3750, 1520), Vector2(4770, 1680), Vector2(5250, 1728)])
			_line(Patch.ICE, [Vector2(2640, 1080), Vector2(2800, 1080), Vector2(3000, 888)])
			_clear([Vector2(1220, 495), Vector2(1290, 495), Vector2(2440, 780)])
			_clear([Vector2(1380, 490), Vector2(1450, 780), Vector2(2150, 1040), Vector2(3860, 780)])
			_check_foundry(map)
			await _climb_falls(map.get_node("MountainWell"))
			await _cross_roof(map.get_node("CastingCanal"))
		else:
			_check_footing(5030, 5090, 400)
			_check_footing(5610, 5720, 326)
			_check_footing(1480, 1526, 784)
			_clear([Vector2(1580, 767), Vector2(1600, 760), Vector2(1640, 746)])
			_line(Patch.ICE, [Vector2(1690, 743), Vector2(1700, 742), Vector2(1780, 748), Vector2(1830, 742)])
			_clear([Vector2(1910, 717), Vector2(2030, 663), Vector2(2180, 607)])
			_line(Patch.ICE, [Vector2(4800, 809), Vector2(5120, 866), Vector2(5540, 791)])
			_line(Patch.ICE, [Vector2(6380, 814), Vector2(6775, 851), Vector2(7250, 939)])
			_line(Patch.ICE, [Vector2(6672, 401), Vector2(7064, 589)])
			_clear([Vector2(2500, 500), Vector2(3430, 320), Vector2(5120, 400), Vector2(7690, 940)])
			await _ride_wind_lines(map)
		get_tree().current_scene = self
		map.free()
		await _frames(3)
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("UPPER_SNOWFIELDS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_foundry(map: Node2D) -> void:
	var survey = map.get_node("HUD/Minimap")._survey
	var stamp := map.get_node("ChainFoundry/CastMark") as Node2D
	_expect(survey.room_at(stamp.global_position) == "stamp_walk"
		and is_equal_approx(survey.nearest_floor(stamp.global_position), 1370.0), "stamp charted on the wrong deck")
	_check_footing(6020, 6095, 1370)
	_line(Patch.TRACK, [Vector2(5410, 1516), Vector2(5515, 1485), Vector2(5642, 1491), Vector2(5750, 1517)])
	_clear([Vector2(5260, 1533), Vector2(5390, 1523)])
	# A jump west over the bell must be safe even when the bucket has
	# left the gap. Check the static catch, not the moving car.
	var service = map.get_node("ChainFoundry/ServiceWalk")
	var press = map.get_node("ChainFoundry/PressWalk")
	var crown: float = press.position.y + press.surface_y(225)
	var apex: float = crown - rider.jump_force * rider.jump_force / (2.0 * rider.gravity)
	for x in range(5480, 5651, 10):
		var y: float = service.position.y + service.surface_y(x - service.position.x)
		var at := Vector2(x, y - 24)
		_expect(y - apex <= rider.fall_damage_height_threshold, "unprotected drop at " + str(at))
		_expect(survey.room_at(at) == "die_bed" and absf(survey.nearest_floor(at) - y) < 1,
				"return shelf marked on wrong floor " + str(at))
	_clear([Vector2(5440, 1737), Vector2(5580, 1732), Vector2(5800, 1703)])
	var well := map.get_node("MountainWell") as Node2D
	_line(Patch.POWDER, [Vector2(2030, 346), Vector2(2070, 356), Vector2(2140, 406)])
	_clear([Vector2(1870, 322), Vector2(2070, 490), Vector2(2150, 494)])
	_line(Patch.SLUSH, [well.to_global(Vector2(1140, 656)), well.to_global(Vector2(1200, 649)),
		well.to_global(Vector2(1310, 636))])
	_check_footing(1740, 1920, -1056)
	var shop := map.get_node("SummitWorkshop") as Node2D
	_line(Patch.TRACK, [shop.to_global(Vector2(920, 412)), shop.to_global(Vector2(1143, 427)),
		shop.to_global(Vector2(1400, 457))])
	_line(Patch.SLUSH, [shop.to_global(Vector2(920, 705)), shop.to_global(Vector2(1400, 696))])
	_clear([shop.to_global(Vector2(730, 407)), shop.to_global(Vector2(1500, 469))])
	var canal := map.get_node("CastingCanal") as Node2D
	_line(Patch.SLUSH, [canal.to_global(Vector2(4930, 2157)), canal.to_global(Vector2(5600, 2179))])
	_line(Patch.TRACK, [canal.to_global(Vector2(4960, 1848)), canal.to_global(Vector2(5570, 1826))])
	_line(Patch.TRACK, [canal.to_global(Vector2(1400, 490)), canal.to_global(Vector2(1860, 563))])
	_line(Patch.TRACK, [canal.to_global(Vector2(6220, 459)), canal.to_global(Vector2(6720, 396))])
	_clear([canal.to_global(Vector2(1212, 465)), canal.to_global(Vector2(2048, 561)),
		canal.to_global(Vector2(6900, 396))])
	_clear([canal.to_global(Vector2(1100, 1752)), canal.to_global(Vector2(5100, 1180))])
	# The alloy train crosses three separate spans, with an open gap at each joint.
	var foundry := map.get_node("Counterpoise") as Node2D
	_line(Patch.TRACK, [foundry.to_global(Vector2(860, 1222)), foundry.to_global(Vector2(1220, 1160))])
	_line(Patch.TRACK, [foundry.to_global(Vector2(2070, 1166)), foundry.to_global(Vector2(2240, 1190))])
	_line(Patch.TRACK, [foundry.to_global(Vector2(3170, 1261)), foundry.to_global(Vector2(3630, 1142))])
	_clear([foundry.to_global(Vector2(2970, 1266)), foundry.to_global(Vector2(5220, 1934))])
	_clear([foundry.to_global(Vector2(1645, 1147)), foundry.to_global(Vector2(2640, 1230))])


func _climb_falls(well: Node2D) -> void:
	rider.travel_rescue_passage(well.to_global(Vector2(965, 644)))
	await _frames(6)
	await _ski(rider, 1810)
	_expect(StoryLogManager.snow_notes.pages.has("slush") and is_zero_approx(rider.snow_contact.wet),
		"the waterfall crossing must thaw before the return jump")
	await _hop_toward("move_left", 27)
	await _ski(rider, 1690)
	_expect(rider.is_on_floor() and GameManager.current_room_id == "rescue_prism_2",
		"turning from the dry shoulder must reach the upper ledge")


func _run_to(x: float, way := 1.0) -> void:
	var action := "move_right" if way > 0 else "move_left"
	Input.action_press(action)
	for i in 240:
		await _frames(1)
		if (rider.position.x - x) * way >= 0:
			break
	Input.action_release(action)
	_expect(absf(rider.position.x - x) < 20 and rider.is_on_floor(), "missed takeoff at " + str(x))


func _cross_roof(canal: Node2D) -> void:
	rider.travel_rescue_passage(canal.to_global(Vector2(840, 410)))
	await _frames(8)
	await _ski(rider, 1700)
	_expect(rider.snow_contact.surface == Patch.TRACK, "braking on the refinery rail")
	for lip in [2096, 3270, 4756, 5930]:
		await _run_to(lip)
		await _hop_toward("move_right", 35)
		if lip == 3270:
			await _ski(rider, 4270)
	var door := canal.get_node("Ingot") as Node2D
	await _ski(rider, door.global_position.x)
	_expect(rider.position.distance_to(door.global_position) < 36 and rider.snow_contact.surface == -1,
		"the pouring rail leaves room to stop at the ingot door")


func _ride_wind_lines(map: Node2D) -> void:
	EquipmentManager.equip(EquipmentManager.Slot.GOGGLES)
	var scour := map.get_node("GeneratedDescentRoutes/WindScour") as Node2D
	_expect(scour.is_visible_in_tree() and _layer(scour) > _layer(map.get_node("ExposedMountainside"))
		and _layer(scour) < _layer(rider.get_node("Sprite2D/TwinSkis")), "scour must sit under the skis")
	_clear([Vector2(5274, 438), Vector2(5425, 514), Vector2(5572, 595), Vector2(5710, 669)])
	rider.travel_rescue_passage(Vector2(4790, 371))
	await _frames(10)
	await _run_to(5520)
	await _hop_toward("move_right", 22)
	await _ski(rider, 6310)
	_expect(rider.position.y < 415 and not StoryLogManager.snow_notes.pages.has("wind"),
		"the second jet alone carries the skier; its approach is not a wind lip")

	# A normal hop here must stay below ShelfB without help from the high road.
	var shelf := Fields.profile(map.get_node("ShelfB"))
	var valley: PackedVector2Array = map.get_node("HomewardRun/Profile").polygon.slice(0, -2)
	rider.travel_rescue_passage(Patch.Land.foot(valley, 6000) + Vector2.UP * 35)
	await _frames(10)
	await _run_to(6280)
	Input.action_press("move_right")
	Input.action_press("jump")
	var clearance := INF
	for i in 110:
		await _frames(1)
		var p := rider.position
		clearance = minf(clearance, p.y - Patch.Land.foot(shelf, p.x).y)
		if i > 3 and rider.is_on_floor():
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	_expect(not StoryLogManager.snow_notes.pages.has("wind") and clearance > 115 and rider.is_on_floor()
		and rider.position.x > 6900, "the valley jump needs headroom below ShelfB: " + str(clearance))

	var well := map.get_node("MountainWell") as Node2D
	for floor_line in [well.route.bed, well.route.ledges[0], well.route.ledges[1]]:
		await _approach(well, PackedVector2Array(floor_line), 1660, 1480)
		await _hop_toward("move_left", 26)
		_expect(not StoryLogManager.snow_notes.pages.has("wind"), "caught the terrace wind from below")
	for x in [4500, 4800]:
		await _approach(map, valley, 3940, x)
		await _hop_toward("move_right", 32)
		_expect(not StoryLogManager.snow_notes.pages.has("wind"), "caught wind from the lift or under ShelfA")

	await _approach(well, PackedVector2Array(well.route.ledges[3]), 1660, 1480)
	await _ride_lip(well, 1480, PackedVector2Array(well.route.ledges[2]))
	_expect(GameManager.current_room_id == "rescue_lune_2" and StoryLogManager.snow_notes.pages.has("wind"),
		"the upper turn must cross the moon arch")
	var passage := map.get_node("RescuePassage") as Node2D
	var rear := passage.get_node("BackMountain") as Node2D
	await _approach(rear, PackedVector2Array(rear.route.decks[0]), 534, 794)
	await _ride_lip(rear, 794, PackedVector2Array(rear.route.decks[1]))
	await _approach(passage, Fields.profile(passage.get_node("Foldback")), 2200, 1940)
	await _ride_lip(passage, 1940, Fields.profile(passage.get_node("WatchGallery")))
	await _approach(map, PackedVector2Array(well.route.runout), 1680, 2020)
	await _ride_lip(map, 2020, map.get_node("SummitSpine/Profile").polygon.slice(0, -2), 10)

	var first := Fields.profile(map.get_node("ShelfA"))
	for fast in [false, true]:
		if fast:
			SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
			SkillManager.unlock(SkillManager.Skill.CARVING)
			EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD)
		await _approach(map, valley, 3940, 4600)
		await _ride_lip(map, 4600, valley, 36, first)
		await _approach(map, first, 4610, 4800)
		await _ride_lip(map, 4800, PackedVector2Array(map.FLAG_WALK[0]))
		await _run_to(5565)
		await _ride_lip(map.get_node("GeneratedDescentRoutes"), 5565, shelf)

	EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
	await _approach(well, PackedVector2Array(well.route.ledges[3]), 1660, 1480)
	await _ride_lip(well, 1480, PackedVector2Array(well.route.ledges[2]))


func _approach(host: Node2D, bed: PackedVector2Array, start: float, x: float) -> void:
	rider.travel_rescue_passage(host.to_global(Patch.Land.foot(bed, start)) + Vector2.UP * 32)
	await _frames(11)
	await _run_to(host.to_global(Vector2(x, 0)).x, signf(x - start))


func _ride_lip(host: Node2D, x: int, landing: PackedVector2Array, hold := 36, roof := PackedVector2Array()) -> void:
	var label := "%s x%d: " % [host.name, x]
	var lip: Wake
	for child in host.get_children():
		if child is Wake and child.kind == Wake.SPRING and child.position.x == x:
			lip = child
	if lip == null:
		failures.append(label + "missing wind lip")
		return
	var action := "move_right" if lip.way > 0 else "move_left"
	# A glint visible for one physics step can still miss every presentation.
	var seen: Array[Vector2] = []
	var watch := func():
		for child in lip.get_children():
			if child is Wake.Landing and child.is_visible_in_tree():
				seen.append(host.to_local(child.global_position))
	get_tree().process_frame.connect(watch)
	var clearance := INF
	var peak := rider.position.y
	Input.action_press(action)
	Input.action_press("jump")
	for tick in 110:
		await _frames(1)
		if tick == 2:
			_expect(lip._caught, label + "no lift on a grounded launch")
		if tick == hold - 1:
			Input.action_release("jump")
		peak = minf(peak, rider.position.y)
		if not roof.is_empty():
			clearance = minf(clearance, rider.position.y - Patch.Land.foot(roof, rider.position.x).y)
		if tick > 2 and rider.is_on_floor():
			break
	get_tree().process_frame.disconnect(watch)
	Input.action_release("jump")
	Input.action_release(action)
	_expect(rider.is_on_floor() and rider.position.y - peak <= rider.fall_damage_height_threshold
		and clearance > 72, label + "unsafe landing at " + str(rider.position))
	_expect(seen.is_empty() == (EquipmentManager.reading_range() == 0), label + "wrong lens visibility")
	for point in seen:
		_expect(point.x >= landing[0].x and point.x <= landing[-1].x
			and absf(point.y - Patch.Land.foot(landing, point.x).y) < 1
			and absf(point.x - host.to_local(rider.position).x) < 20, label + "wrong reflection: " + str(point))
	_expect(not lip.get_children().any(func(n): return n is Wake.Landing and n.visible),
		label + "reflection survived landing")


# A dry slope can still carry an untrained rider past a lamp or a takeoff.
# Check the floor on this level, not the snow on the route underneath it.
func _check_footing(west: float, east: float, y: float) -> void:
	var space := rider.get_world_2d().direct_space_state
	for i in 5:
		var p := Vector2(lerpf(west, east, i / 4.0), y)
		var ray := PhysicsRayQueryParameters2D.create(p + Vector2.UP * 12, p + Vector2.DOWN * 12, 1)
		var hit := space.intersect_ray(ray)
		_expect(not hit.is_empty() and absf(hit.normal.x) <= Turn.SLOPE, "no braking room at " + str(p))
		if not hit.is_empty():
			_clear([hit.position])


func _line(kind: int, feet: Array) -> void:
	for field: Patch in rider.snow_patches:
		if field.kind == kind and feet.all(func(p): return field.touches(p)):
			return
	failures.append("no continuous field at " + str(feet))


func _clear(feet: Array) -> void:
	for p: Vector2 in feet:
		_expect(not rider.snow_patches.any(func(field): return field.touches(p)), "expected snow at " + str(p))


func _check_survey(map: Node2D) -> void:
	var stops: Array[Vector2] = []
	var ridges := 0
	for node in map.find_children("*", "Node2D", true, false):
		if node is Target:
			stops.append(node.global_position)
		elif node is Lift:
			stops.append_array(node.survey_track())
		elif node is Wake and node.kind == Wake.SPRING:
			ridges += 1
			_expect(node.lip_only and _supported(node.global_position), "ungrounded wind lip " + str(node.global_position))
	if map.name == &"SnowyPeak":
		_expect(ridges == 7, "unexpected summit or gallery takeoff count")
	var skis := _layer(rider.get_node("Sprite2D/TwinSkis"))
	for field: Patch in rider.snow_patches:
		var host := field.get_parent() as Node2D
		var west := field.position.x - field.half_width
		var east := field.position.x + field.half_width
		_expect(field.is_visible_in_tree() and field.relief != null and _layer(field) < skis,
			"missing snow face at " + str(field.global_position))
		if host.name in [&"RescuePassage", &"UnderIceWorks", &"ServiceWalk"]:
			_expect(_layer(field) >= _layer(host), "snow behind the floor of " + str(host.name))
		if host.has_node("ExposedMountainside"):
			_expect(_layer(field) > _layer(host.get_node("ExposedMountainside")),
				"buried under the mountainside at " + str(field.global_position))
		# Reject a face which crosses a physical gap or registers on another floor.
		for x in range(ceili(west) + 4, floori(east), 37):
			var p := host.to_global(Patch.Land.foot(field.bed, x))
			_expect(_supported(p) and field.touches(p) and not field.touches(p + Vector2.UP * 30),
				"off the ski edge at " + str(p))
			_expect(rider.snow_patches.filter(func(other): return other.touches(p)).size() == 1,
				"duplicate surface at " + str(p))
		for stop in stops:
			var local := host.to_local(stop)
			var near := Patch.Land.foot(field.bed, clampf(local.x, west, east))
			_expect(absf(near.y - local.y) > 64 or absf(near.x - local.x) >= 145,
				"covered interaction or lift at " + str(stop))


func _supported(p: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(p + Vector2.UP * 3, p + Vector2.DOWN * 3, 1)
	return not rider.get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _layer(node: CanvasItem) -> int:
	var parent := node.get_parent() as CanvasItem
	return node.z_index + (_layer(parent) if node.z_as_relative and parent else 0)
