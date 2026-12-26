extends "res://tests/SkiTraversalAudit.gd"

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Contour := preload("res://scripts/systems/RidgeContour.gd")

var patches: Array[Patch]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or GameManager.developer_mode_enabled:
		push_error("FoothillSnowAudit needs a disposable QA profile and normal controls")
		get_tree().quit(2)
		return
	for id in ["TestMap", "GlacierMaze", "BlizzardHighlands", "PackTraverse"]:
		var map: Node2D = load("res://scenes/maps/%s.tscn" % id).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(6)
		patches = map.get_node("Player").snow_patches
		for patch in patches:
			_check_bed(patch)
		match id:
			"TestMap": await _post(map)
			"GlacierMaze": await _cirque(map)
			"BlizzardHighlands": _highlands(map)
			"PackTraverse": await _pack(map)
		get_tree().current_scene = self
		map.free()
		await _frames(2)
	for fault in failures:
		push_error(fault)
	if failures.is_empty(): print("FOOTHILL_SNOW_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_bed(patch: Patch) -> void:
	var parent := patch.get_parent() as Node2D
	var district := parent if parent.has_node("ExposedMountainside") else get_tree().current_scene
	var mesh := district.get_node("ExposedMountainside") as MeshInstance2D
	var name_at := "%s %s" % [district.name, patch.global_position]
	_expect(patch.z_index == mesh.z_index + 1 and patch.z_index < patch.skier.z_index,
			name_at + " snow is above the mountain and behind the rider")
	# Check the actual physics surface independently of the painting,
	# including translated galleries and the space beneath one-way decks.
	var space := patch.get_world_2d().direct_space_state
	var samples := ceili(patch.half_width * 2 / 60.0)
	for i in samples + 1:
		var x := patch.position.x + lerpf(1 - patch.half_width, patch.half_width - 1, float(i) / samples)
		var at := parent.to_global(Vector2(x, Contour.height_at(patch.bed, x)))
		# The one-way lee crest meets the lake at a very shallow angle.
		# Probe only the named bed, not the lip a few pixels above it.
		var query := PhysicsRayQueryParameters2D.create(at + Vector2.UP, at + Vector2.DOWN, 1)
		var hit := space.intersect_ray(query)
		_expect(not hit.is_empty() and hit.position.distance_to(at) < 1 and patch.touches(hit.position),
				name_at + " follows the collision at " + str(at))
		_expect(not patch.touches(at + Vector2.DOWN * 45), name_at + " does not reach below the bed")


func _field(at: Vector2, kind: int, width: float, deck := false) -> void:
	var match_at := patches.filter(func(p): return p.touches(at))
	_expect(match_at.size() == 1 and match_at[0].kind == kind and match_at[0].runout == deck
			and match_at[0].half_width * 2 >= width, "one continuous field at " + str(at))


func _snow(at: Vector2) -> void:
	_expect(not patches.any(func(p): return p.touches(at)), "plain snow or open gap at " + str(at))


func _approach(parent: Node2D, bed: PackedVector2Array, station: float) -> void:
	for dx in range(-350, 351, 25):
		var x := station + dx
		_snow(parent.to_global(Vector2(x, Contour.height_at(bed, x))))


func _post(map: Node2D) -> void:
	_field(Vector2(1940, 717), Patch.POWDER, 350)
	_field(Vector2(7370, 474), Patch.TRACK, 350, true)
	for rule in map._CONTROL_GATE_RULES:
		_snow(rule.base)
	var edge: PackedVector2Array = map.get_node("PassRunout/Shape").polygon.slice(0, -2)
	for x in range(2690, 3040, 5):
		var y := Contour.height_at(edge, x)
		_snow(Vector2(x, y))
		_expect(absf(Contour.height_at(edge, x + 5) - y) < 0.4, "turnable exit at %d" % x)
	var post := map.get_node("LastPost") as Node2D
	_field(post.to_global(Vector2(3700, 2120)), Patch.POWDER, 1000)
	_field(post.to_global(Vector2(4200, 1128)), Patch.TRACK, 1200, true)
	_snow(Vector2(7705, 686))
	# The upper bank starts at the fork. A skier in sword reach must already
	# share the courier's room, without exposing the gorge below to its wave.
	var guard := map.get_node("BellCourier") as CharacterBody2D
	var rooms := get_tree().get_nodes_in_group("map_room")
	var ledge := Vector2(4320, 525)
	var approach := MapRoom.at_point(rooms, ledge)
	_expect(approach != null and approach.room_id == guard.RULES.get_spawn_room_id(guard),
			"the mouth of the inspection ridge belongs to the duel")
	var rider := map.get_node("Player") as CharacterBody2D
	_expect(guard.RULES.share_lane(guard, rider, ledge - rider.global_position), "clear upper lane")
	_expect(not guard.RULES.share_lane(guard, rider, Vector2(4360, 680) - rider.global_position),
			"the low road stays below the courier's reach")
	await _ski(rider, 2730)
	Input.action_press("move_right")
	for tick in 90:
		await get_tree().physics_frame
		if rider.position.x >= 2860: break
	_expect(rider.velocity.x > 140, "rolling into the turn")
	Input.action_release("move_right")
	Input.action_press("move_left")
	for tick in 90:
		await get_tree().physics_frame
		if rider.velocity.x < 0: break
	Input.action_release("move_left")
	_expect(rider.velocity.x < 0 and rider.position.x < 3040, "reverse before the cedars without braking")


func _west_flume(map: Node2D) -> void:
	_field(Vector2(840, 645), Patch.ICE, 350, true)
	_snow(Vector2(620, 700))
	_snow(Vector2(1070, 625))
	var road := map.get_node("GlacierMoraine") as Node2D
	var beacon := map.get_node("LightMeltCampBeacon") as Node2D
	_approach(road, road.get_node("Col").polygon.slice(0, -2), road.to_local(beacon.global_position).x)
	var rider := map.get_node("Player") as CharacterBody2D
	var camp: float = map.get_node("SavePoint1").position.x
	var hp := GameManager.player_hp
	await _ski(rider, 320)
	await _hop_toward("move_right", 24)
	await _ski(rider, 620)
	_expect(rider.is_on_floor() and rider.position.y < 710 and rider._underfoot() == null,
			"jump from camp lands on snow before the ice")
	# Hold through the ice, then leave a reaction gap before braking.
	Input.action_press("move_right")
	var ice_ticks := 0
	var longest := 0
	for tick in 180:
		await get_tree().physics_frame
		if rider.snow_contact.surface == Patch.ICE and rider.is_on_floor():
			ice_ticks += 1
			longest = maxi(longest, ice_ticks)
		else:
			ice_ticks = 0
		if rider.position.x >= 1070: break
	Input.action_release("move_right")
	Input.action_press("brake")
	await _frames(45)
	Input.action_release("brake")
	_expect(longest >= 35, "continuous west flume ice contact: %d ticks" % longest)
	_expect(rider.is_on_floor() and is_zero_approx(rider.velocity.x) and rider.position.x >= 1070
			and rider.position.x < 1230 and rider.position.y < 600, "stop before the open bridge: " + str(rider.position))
	await _ski(rider, camp)
	_expect(absf(rider.position.x - camp) < 25 and rider.is_on_floor() and rider.position.y > 830
			and is_zero_approx(rider.velocity.x) and GameManager.player_hp == hp,
			"return down the flume to camp: " + str(rider.position))


func _cirque(map: Node2D) -> void:
	await _west_flume(map)
	_snow(Vector2(4090, 587))
	_field(Vector2(4180, 572), Patch.ICE, 300, true)
	_snow(Vector2(4540, 549)) # breakable span
	_field(Vector2(4705, 410), Patch.ICE, 350, true)
	_field(Vector2(4920, 608), Patch.POWDER, 700, true)
	_field(Vector2(4340, 892), Patch.POWDER, 650)
	_field(Vector2(7000, 951), Patch.ICE, 450)
	var cirque := map.get_node("EastCirque")
	var valley := PackedVector2Array(cirque.VALLEY)
	_approach(cirque, valley, cirque.get_node("Chimney").position.x)
	_approach(cirque, valley, 7618)
	for post in map.get_node("Weighhouse").return_route():
		_snow(post)
	var haul := map.get_node("HaulGallery") as Node2D
	_field(haul.to_global(Vector2(2040, 1315)), Patch.ICE, 2000)
	_field(haul.to_global(Vector2(3100, 1158)), Patch.POWDER, 400)
	_field(haul.to_global(Vector2(2110, 572)), Patch.ICE, 450, true)
	_approach(haul, haul.ground, haul.to_local(map.get_node("LiftBrake").global_position).x)
	_snow(map.OUTER_DOOR)
	# Approach from the real camp. Check both jumps from the drift and
	# the snow landing before taking the ice across the breaking span.
	var rider := map.get_node("Player") as CharacterBody2D
	await _ski(rider, 4320)
	_expect(absf(rider.position.x - 4320) < 25 and rider.is_on_floor() and is_zero_approx(rider.velocity.x),
			"stop at the sample lip from camp: " + str(rider.position))
	# A jump reaches the pocket without ever testing the low ceiling below.
	# First ski through it both ways, then turn back into the same jump.
	var hp := GameManager.player_hp
	await _ski(rider, 5200)
	_expect(InteractionFocus.focused == cirque.get_node("Matches"), "pass under the pocket to the red tent")
	await _ski(rider, 4320)
	_expect(absf(rider.position.x - 4320) < 25 and rider.is_on_floor()
			and is_zero_approx(rider.velocity.x) and GameManager.player_hp == hp,
			"return under the pocket without damage: " + str(rider.position))
	_expect(not GameManager.is_room_discovered(map.scene_file_path, "cirque_core"), "the low run stays below the sample")
	await _hop_toward("move_right", 30)
	await _ski(rider, 4575)
	_expect(GameManager.current_room_id == "cirque_core", "a jump from the drift reaches the blue core")
	_expect(not GameManager.is_room_discovered(map.scene_file_path, "cirque_moraine"),
			"a jump inside the pocket does not reveal the shelf overhead")
	await _ski(rider, 3560)
	await _ski(rider, 3672)
	await _hop_toward("move_right", 32)
	await _ski(rider, 4090)
	_expect(GameManager.current_room_id == "cirque_moraine" and absf(rider.position.x - 4090) < 25
			and is_zero_approx(rider.velocity.x), "brake on the western bench: " + str(rider.position))
	await _ski(rider, 4948)
	_expect(rider.is_on_floor() and rider.position.y < 600, "cross the break and regain grip on the eastern bench")
	await _ski(rider, 5330)
	_expect(absf(rider.position.x - 5330) < 24 and GameManager.current_room_id == "cirque_moraine",
			"pass under the serac without jumping: " + str(rider.position))
	await _ski(rider, 4948)
	_expect(absf(rider.position.x - 4948) < 24 and rider.position.y < 600, "return to the serac takeoff")
	await _hop_toward("move_right", 28)
	_expect(GameManager.current_room_id == "cirque_moraine", "a low hop stays below the lock spur")
	await _ski(rider, 5022)
	await _hop_toward("move_right", 32)
	await _ski(rider, 5200)
	_expect(GameManager.current_room_id == "cirque_arete" and rider.position.y < 500, "the serac still links both decks")
	# Arrive just beyond the basket, before the first keeper grants parallel turns.
	# On the old lip a short overshoot sent the rider down to the pass patrol.
	var basket := cirque.get_node("SoundingBalloon")
	var dock: Vector2 = basket.docks[0]
	rider.travel_rescue_passage(dock + Vector2(-29, -25))
	await _frames(6)
	rider.velocity.x = 342.0
	await _frames(12)
	_expect(not SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING)
			and rider.position.x > dock.x + 20 and rider.is_on_floor(),
			"coast past the unlit basket on ordinary skis: " + str(rider.position - dock))
	await _ski(rider, dock.x)
	_expect(absf(rider.position.x - dock.x) < 18 and rider.is_on_floor()
			and is_zero_approx(rider.velocity.x) and InteractionFocus.focused == basket,
			"turn on snow at the basket without a skill: " + str(rider.position))
	# The drop beside the archive is a route, not a pixel-perfect trick.
	# Straddle the centreline and test both edges with real ski collisions.
	for x in [2434, 2448, 2460]:
		rider.travel_rescue_passage(Vector2(x, 245))
		var before_drop := GameManager.player_hp
		Input.action_press("brake")
		await _frames(62)
		Input.action_release("brake")
		_expect(rider.is_on_floor() and GameManager.current_room_id == "weigh_east_flume"
				and GameManager.player_hp == before_drop, "no fall, ambush or snag at %d: %s" % [x, rider.position])


func _lip(parent: Node2D, bed: PackedVector2Array, x: float, way: float) -> void:
	var at := Vector2(x, Contour.height_at(bed, x))
	var found := parent.get_children().filter(func(c): return c is Wake and c.position.is_equal_approx(at))
	_expect(found.size() == 1 and found[0].kind == Wake.SPRING and found[0].way == way and found[0].lip_only,
			"directional jump-only lip at " + str(parent.to_global(at)))
	_snow(parent.to_global(at))


func _highlands(map: Node2D) -> void:
	_field(Vector2(6985, 913), Patch.SCREE, 250)
	var lake := map.get_node("SurveyLake")
	var bank: PackedVector2Array = lake.get_node("FloorLake/Col").polygon.slice(0, -2)
	_approach(lake, bank, 6490)
	_approach(lake, bank, lake.get_node("ReturnLift").position.x)
	var rock := lake.get_node("KiteRock")
	_lip(lake, rock.transform * rock.profile, 8750, -1)
	_snow(Vector2(8750, Contour.height_at(bank, 8750)))
	var pass_way := map.get_node("SpillwaySails") as Node2D
	_field(pass_way.to_global(Vector2(1070, 987)), Patch.SCREE, 450)
	_snow(pass_way.to_global(Vector2(1510, 1088)))
	_field(pass_way.to_global(Vector2(1890, 1040)), Patch.SCREE, 450)
	_lip(pass_way, pass_way.ground, 780, 1)
	_lip(pass_way, pass_way.ground, 2260, -1)


func _pack(map: Node2D) -> void:
	_field(Vector2(1350, 591), Patch.TRACK, 600, true)
	_field(Vector2(1350, 811), Patch.ICE, 1000)
	_field(Vector2(2440, 659), Patch.POWDER, 700, true)
	_snow(Vector2(2800, 934))
	_snow(Vector2(4190, 554))
	_field(Vector2(4350, 795), Patch.TRACK, 1000)
	var rider := map.get_node("Player") as CharacterBody2D
	await _ski(rider, 875)
	await _hop_toward("move_right", 32)
	await _ski(rider, 2140)
	_expect(InteractionFocus.focused == map.get_node("SurveyRecord"), "brake after the climb at the survey")
	await _ski(rider, 2375)
	_expect(rider.is_on_floor() and GameManager.current_room_id == "pack_shelf", "a missed jump lands on the bench")
	await _ski(rider, 3420)
	_expect(map.get_node("TraverseRest").has_nearby_player(), "ordinary strides leave the drift for the inn")
	await _ski(rider, 875)
	_expect(rider.is_on_floor() and absf(rider.position.x - 875) < 25, "the low ice returns to a snowy takeoff")
