extends "res://tests/SkiTraversalAudit.gd"

const MAP := preload("res://scenes/maps/IceCave.tscn")
const Chart := preload("res://scripts/ui/MountainChart.gd")
const STOPS := {
	"die_bed": "black_square_maze",
	"rescue_cast_tongue": "blue_lantern_entrance",
	"rescue_cast_pit": "black_square_maze",
	"rescue_cast_etch": "broken_bridge_well",
}
var cave: Node2D
var rider: CharacterBody2D


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _load_cave() -> void:
	cave = MAP.instantiate()
	cave.area_title = ""
	get_tree().root.add_child(cave)
	get_tree().current_scene = cave
	rider = cave.get_node("Player")
	await _frames(16)


func _dock(room: String, lift: Node2D) -> void:
	_expect(GameManager.current_room_id == room, "%s belongs to %s, got %s" % [lift.name, room, GameManager.current_room_id])
	var boots := rider.global_position + Vector2.DOWN * 24.5
	_expect(rider.is_on_floor() and boots.distance_to(lift.global_position) < 9.0,
		"%s foot: %s platform: %s" % [lift.name, boots, lift.global_position])
	if lift.visible:
		_expect(InteractionFocus.focused == lift, "focus " + lift.name + " not " + str(InteractionFocus.focused))
	else:
		_expect(not lift.can_focus() and InteractionFocus.focused != lift, "concealed " + lift.name)


func _approach(lift: Node2D, room: String) -> void:
	# Isolate each station in turn. Both legs from here use the real input and physics.
	rider.travel_rescue_passage(lift.global_position + Vector2.UP * 32)
	await _frames(14)
	_dock(room, lift)


func _ride(lift: Node2D, room: String) -> void:
	_press_interact()
	await _frames(6)
	_expect(rider.is_traversing_depth(), "board " + lift.name)
	var peak := 0.0
	for tick in 130:
		if not rider.is_traversing_depth():
			break
		peak = maxf(peak, absf(lift.cabin.position.y))
		await _frames(1)
	_expect(peak > 94 and not rider.is_traversing_depth(), "travel and release " + lift.name)
	_expect(lift.cabin.position.is_zero_approx() and lift.other.cabin.position.is_zero_approx(), "park " + lift.name)
	_expect(lift.cabin.z_index == 0 and lift.other.cabin.z_index == 0, "reset depth " + lift.name)
	await _frames(72)
	_dock(room, lift.other)


func _check_runoff() -> void:
	# Start on the pouring lip. From here only steering, momentum and
	# the real decks may keep us out of the kiln.
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	var wing := cave.get_node("CastingCanal") as Node2D
	for launch in [5190, 5570]:
		for release in [false, true]:
			var hp := GameManager.player_hp
			Input.action_press("brake")
			rider.travel_rescue_passage(wing.to_global(Vector2(launch, 434 if launch == 5190 else 498)))
			await _frames(22)
			Input.action_release("brake")
			_expect(rider.is_on_floor() and GameManager.current_room_id == wing.END, "start on mould")
			if launch == 5570:
				rider.wax_remaining = 12.0
			Input.action_press("move_left")
			var landed := []
			var grounded := true
			for tick in 350:
				await _frames(1)
				if GameManager.current_room_id not in [wing.END, wing.REED]:
					failures.append("strayed into " + GameManager.current_room_id)
					break
				if grounded != rider.is_on_floor():
					grounded = not grounded
					if grounded:
						landed.append(wing.to_local(rider.global_position))
						if landed[-1].y > 1100:
							break
						Input.action_press("move_left")
					elif release:
						Input.action_release("move_left")
			Input.action_release("move_left")
			_expect(GameManager.player_hp == hp and landed.size() == 2 and landed[-1].y > 1100
					and GameManager.current_room_id == wing.REED, "missed the spillway: " + str(landed))
	# The second jump can recover a fall, but it cannot skip the bell.
	for x in [4750, 5160, 5240]:
		rider.travel_rescue_passage(wing.to_global(Vector2(x, 721)))
		await _frames(22)
		_expect(rider.is_on_floor(), "return shelf " + str(x))
		Input.action_press("jump")
		await _frames(33)
		Input.action_release("jump")
		await _frames(1)
		Input.action_press("jump")
		await _frames(88)
		Input.action_release("jump")
		_expect(rider.is_on_floor() and GameManager.current_room_id == wing.REED, "climbed from chute " + str(x))


# Test the run-in as well as the arrival pose. Start on the actual
# bearing face, then use the normal brake and release it over the berth.
func _brake_approaches() -> void:
	var directions := {
		"cage_die_bed_down": 1, "cage_die_bed_up": 1,
		"cage_rescue_cast_etch_down": -1, "cage_rescue_cast_etch_up": -1,
		"cage_rescue_cast_pit_up": -1
	}
	for key: String in directions:
		var station := cave.get_node(key) as Area2D
		var dir: float = directions[key]
		var start := station.global_position - Vector2.RIGHT * 150 * dir
		var ray := PhysicsRayQueryParameters2D.create(start + Vector2.UP * 74, start + Vector2.DOWN * 78, 1)
		var footing := rider.get_world_2d().direct_space_state.intersect_ray(ray)
		_expect(not footing.is_empty(), "missing braking shoulder " + key)
		if footing.is_empty(): continue
		for speed in [480, 580]:
			Input.action_press("brake")
			rider.travel_rescue_passage(footing.position + Vector2.UP * 29)
			await _frames(8)
			rider.velocity.x = dir * speed
			await _frames(47)
			var rest := rider.global_position
			Input.action_release("brake")
			await _frames(30)
			_expect(rider.is_on_floor() and InteractionFocus.focused == station
					and rest.distance_to(rider.global_position) < 2.0,
					"drifting away from %s at %d: %s to %s" % [key, speed, rest, rider.global_position])


func _run() -> void:
	await _load_cave()
	var before := GameManager.player_hp
	for id: String in STOPS:
		var name_key := "cage_" + id
		var up := cave.get_node(name_key + "_up")
		var down := cave.get_node(name_key + "_down")
		var top: String = STOPS[id]
		var upper: MapRoom = cave.get_node("MapRooms/Room_" + top)
		var entries := upper.exits.filter(func(door): return door.id == down.name)
		_expect(entries.size() == 1, "one upper landing " + id)
		if entries.size() != 1:
			continue
		var entry: Dictionary = entries[0]
		_expect(entry.position == down.global_position and entry.passage_peer == up.global_position, "two charted feet " + id)
		_expect(Chart.unseen_secret(cave.scene_file_path, entry), "no chart preview " + id)
		_expect(not down.visible and up.visible, "no descent before discovery " + id)
		await _approach(down, top)
		down.use_focused()
		_expect(not rider.is_traversing_depth(), "no early use " + id)
		var lower: MapRoom = cave.get_node("MapRooms/Room_" + id)
		var pair: Array[Dictionary] = [lower.get_room_data(), upper.get_room_data()]
		var file := cave.scene_file_path
		GameManager.discover_room(file, id)
		GameManager.chart_ground(file, id, up.global_position + Vector2.RIGHT * 500)
		GameManager.chart_ground(file, top, down.global_position)
		_expect(Chart.paths(Chart.surveyed(file, pair)).is_empty(), "other end is not discovery " + id)
		await _approach(up, id)
		GameManager.chart_ground(file, id, up.global_position)
		_expect(Chart.route(Chart.surveyed(file, pair), id, top) == [id, top], "discovered return " + id)
		_expect(Chart.route(Chart.surveyed(file, pair), top, id).is_empty(), "closed shaft " + id)
		_press_interact()
		await _frames(22)
		rider.travel_rescue_passage(up.global_position + Vector2.UP * 29)
		await _frames(10)
		_expect(not down.visible and not GameManager.has_story_flag(name_key), "aborted " + id)
		_expect(up.cabin.position.is_zero_approx() and rider.get_node("Sprite2D/TwinSkis").visible, "reset " + id)
		await _ride(up, top)
		_expect(GameManager.has_story_flag(name_key) and down.visible and not Chart.locked(entry), "open " + id)
		_expect(SaveSystem._read_slot().get("story_flags", {}).get(name_key, false), "persist " + id)
		await _ride(down, id)
		_expect(not cave.get_node("PortalToPeak")._is_unlocked(), "keeper seal " + id)
	_expect(GameManager.player_hp == before, "safe landings")
	for key in ["cast_west_weight", "cast_east_weight", "cast_hammers_caught", "casting_choir_open", "foundry_return_chime"]:
		_expect(not GameManager.has_story_flag(key), "no puzzle reward " + key)
	cave.free()
	GameManager.story_flags.clear()
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	await _load_cave()
	for id: String in STOPS:
		var down := cave.get_node("cage_" + id + "_down")
		_expect(down.visible, "revisit " + id)
		await _approach(down, STOPS[id])
		await _ride(down, id)
	await _brake_approaches()
	await _check_runoff()
	cave.free()
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("SHIFT_CAGE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
