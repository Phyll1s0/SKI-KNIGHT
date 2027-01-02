extends "res://tests/RidgeRide.gd"

# Follow the mark the map would display to somebody standing directly
# under a part. After setting up the approach, use only riding inputs.
const Guide := preload("res://scripts/systems/AscentGuide.gd")
var visits := 0


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	for zone in ["ForestPost", "RimeWorks", "WindAbbey"]:
		await _load_hill(zone)
		for step in Guide.WORK[_map.book.chapter]:
			var route: Dictionary = _map.book.routes[step[1]]
			var box: Dictionary = route.stops.filter(func(s): return s.flag == step[0]).front()
			if Land.foot(route.ground, box.place.x).y > box.place.y + 55:
				if route.id == "head_gate":
					await _arrive(route.id, 17870)
					var from_door := Guide.ridge(_map, _rider.global_position)
					_expect(from_door.get("boarding") == "桥头" and from_door.get("action") == "jump", "directly onto the ice")
					if from_door.has("approach"):
						await _ledge(route, from_door.approach.x - route.origin.x, box)
				await _arrive(route.id, box.place.x)
				var goal := Guide.ridge(_map, _rider.global_position)
				_expect(goal.has("approach") and goal.key == step[0], route.id + " boarding point")
				if route.id == "head_gate":
					_expect(goal.get("boarding") == "风柱" and goal.get("approach") == route.origin + route.weir.seat,
							"return to the updraft after dropping below the bridge")
				if goal.has("approach"):
					for offset in [0, -45, 45]:
						await _climb(box, goal, offset)
			GameManager.set_story_flag(step[0])
		await _leave_hill()
	_expect(visits >= 21, "ledges, lifts and updrafts")
	for failure in failures: print("FOOTHOLD_FAIL ", failure)
	if failures.is_empty(): print("FOOTHOLD_AUDIT_OK landings=", visits)
	get_tree().quit(int(not failures.is_empty()))


func _ledge(route: Dictionary, tip: float, box: Dictionary) -> void:
	var ice: PackedVector2Array = route.sections[box.section].bridge
	for speed in [false, true]:
		for dx in [-96, 0, 96]:
			if speed:
				await _arrive(route.id, 17870)
				await _coast(tip + dx)
			else:
				await _arrive(route.id, tip + dx)
			_expect("桥头" in InteractionFocus.caption.text, "see the launch while approaching the ice")
			Input.action_press("move_left")
			Input.action_press("jump")
			await _frames(13)
			await _land()
			_expect(_on(ice), "land on the bridge whether or not the skier stopped")


func _climb(box: Dictionary, goal: Dictionary, offset: int) -> void:
	var section: Dictionary = _room.sections[box.section]
	var takeoff: Vector2 = goal.approach - _room.origin
	var way := "move_right" if takeoff.x < box.place.x else "move_left"
	var label := str(box.flag, " from ", offset)
	await _on_snow(_room.ground, takeoff.x + offset)
	_release()
	if section.has("steps"):
		_expect("矮台" in InteractionFocus.caption.text and InteractionFocus.caption.binding.is_empty(),
				label + " the takeoff remains visible with key tips off")
		Input.action_press("brake")
		Input.action_press("jump")
		await _frames(24)
		Input.action_release("jump")
		await _land()
		var low := _foot()
		_expect(absf(low.y - section.steps[0].y) < 22, label + " first step")
		var next := Guide.ridge(_map, _rider.global_position)
		_expect(next.get("action") == "jump" and not next.has("approach"), label + " second jump")
		_expect(("向右" if way == "move_right" else "向左") + "跳上高台" in InteractionFocus.caption.text,
				label + " change direction on a vertical landing")
		Input.action_press(way)
		for tick in 25:
			await get_tree().physics_frame
			if absf(_foot().x - low.x) > 63: break
		Input.action_press("jump")
	else:
		var riding := section.has("lower")
		Input.action_press("brake" if riding else "jump")
		for tick in 330:
			await get_tree().physics_frame
			if _foot().y <= box.place.y + (6 if riding else -13): break
		_release()
		Input.action_press(way)
	for tick in 108:
		await get_tree().physics_frame
		if tick == 31 and Input.is_action_pressed("jump"):
			Input.action_release("jump")
		if absf(_rider.global_position.x - goal.at.x) < 60 and Input.is_action_pressed(way):
			Input.action_release(way)
			Input.action_press("brake")
		if _rider.is_on_floor() and tick > 4 and absf(_foot().y - box.place.y) < 48 and absf(_foot().x - box.place.x) < 87:
			break
	_release()
	Input.action_press("brake")
	await _frames(19)
	var device = _map.active.marks[box.flag]
	var final := Guide.ridge(_map, _rider.global_position)
	_expect(_rider.is_on_floor() and device.can_focus() and InteractionFocus.focused == device,
			label + " reaches the handle after braking")
	_expect(final.get("key") == box.flag and not final.has("approach"), label + " proceed from same level")
	visits += 1
