extends "res://tests/SkiTraversalAudit.gd"

const Well := preload("res://scripts/systems/WellMouth.gd")
const Workshop := preload("res://scripts/systems/SummitWorkshop.gd")
const AREAS := ["TestMap", "GlacierMaze", "BlizzardHighlands", "IceCave", "SnowyPeak"]
const GALLERY := ["TrailMouth", "WayBack", "InsideLatch", "Shutter", "DeepMouth", "RearEntry", "LoftMouth", "RearExit"]

var idle := 0
var steered := 0
var max_drift := 0.0


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	# Revisit the workshops and spillway after their fights. Each gallery's
	# own one-way latch must still be opened from the inside before re-entry.
	for plan in Workshop.PLANS:
		GameManager.set_story_flag(EquipmentManager.FITTINGS[plan.slot].flag)
	GameManager.set_story_flag("boss2_defeated")
	for area in AREAS:
		var map = load("res://scenes/maps/" + area + ".tscn").instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		var sources: Array[Area2D] = []
		for id in GALLERY:
			sources.append(map.get_node("RescuePassage/" + id))
		if area == "GlacierMaze":
			var west = map.get_node("EastCirque/WestSnowDoor")
			GameManager.set_story_flag(west.unlock_flag)
			sources.append(west)
		if area == "BlizzardHighlands":
			sources.append(map.get_node("SpillwaySails/LakeSpillwayReturn"))
		if map.has_node("MountainWell"):
			for door in map.get_node("MountainWell").get_children():
				if door is Well:
					sources.append(door)
			for id in ["Gate0", "Gate1"]:
				sources.append(map.get_node("SummitWorkshop/" + id))
		for door in sources:
			await _land(map, door, area)
		get_tree().current_scene = self
		map.free()
		await _frames(6)
		print("DOORSTEP ", area, " idle=", idle, " steered=", steered, " max_drift=", max_drift)
	_expect(idle == 62 and steered == 62, "missing a crossing")
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("DOORSTEP_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _land(map, door: Area2D, area: String) -> void:
	var rider: CharacterBody2D = map.get_node("Player")
	var back: Area2D = door.peer if door is Well else door.other
	var foot := back.global_position
	var room := MapRoom.at_point(map._rooms, foot + Vector2.UP * 24.5)
	var side := 1 if room.room_rect.get_center().x > foot.x else -1
	var steer := "move_left" if side < 0 else "move_right"
	var path := area + "/" + str(door.name)
	var before := rider.floor_stop_on_slope
	for held in [false, true]:
		# Isolate gravity from enemy knockback. Cold and physical collisions
		# still run. The only placement is on the approach, before pressing F.
		rider._invincible_timer = 6.0
		Input.action_press("brake")
		rider.travel_rescue_passage(door.global_position + Vector2.UP * 33)
		await _frames(18)
		Input.action_release("brake")
		if InteractionFocus.focused != door:
			failures.append(path + " cannot interact")
			return
		if held:
			Input.action_press(steer)
		_press_interact()
		for tick in 90:
			if not rider.is_traversing_depth():
				break
			await _frames(1)
		if not held:
			await _frames(16)
			var standing := rider.global_position
			await _frames(134)
			var drift := standing.distance_to(rider.global_position)
			max_drift = maxf(max_drift, drift)
			_expect(drift < 1 and absf(rider.global_position.x - foot.x) < 2 and rider.is_on_floor(),
					path + " slipped " + str(rider.global_position - foot))
			_expect(InteractionFocus.focused == back and back.can_focus(), path + " lost the return prompt")
			idle += 1
			Input.action_press(steer)
		else:
			steered += 1
		_expect(not rider.is_traversing_depth() and GameManager.current_room_id == room.room_id,
				path + " wrong landing")
		await _frames(18)
		Input.action_release(steer)
		_expect((rider.global_position.x - foot.x) * side > 4.0 and rider.floor_stop_on_slope == before,
				path + (" held direction blocked" if held else " cannot push off"))
