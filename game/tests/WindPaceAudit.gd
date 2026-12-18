extends "res://tests/SkiTraversalAudit.gd"

# The runner compares this physical trajectory at 30, 60 and 120 render frames per second.
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	for id in ["BlizzardHighlands", "SnowyPeak"]:
		var map = load("res://scenes/maps/" + id + ".tscn").instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		var rider: CharacterBody2D = map.get_node("Player")
		await _frames(30)
		if id == "BlizzardHighlands":
			var field = map._storm
			var original: bool = TrailOptions.values.snow
			TrailOptions.values.snow = false
			field.advance(0.3, -1, 1, false)
			_expect(field.drift < 0 and not field.visible and not field.spindrift.visible,
				"disabling snow keeps wind but hides both layers")
			TrailOptions.values.snow = true
			field.advance(0.4, 1, 1, false)
			var loud: float = map.weather_trim_db()
			_expect(field.visible and field.spindrift.direction.x > 0, "both layers turn downwind")
			field.advance(0.4, 0, 0, false)
			_expect(not field.spindrift.visible and map.weather_trim_db() < loud - 6, "lee attenuates wind")
			field.advance(0.1, 0, 0, true)
			_expect(not field.visible, "no snow inside")
			TrailOptions.values.snow = original
		Input.action_press("move_right")
		for tick in 270:
			if tick in [83, 171]: Input.action_press("jump")
			if tick in [115, 216]: Input.action_release("jump")
			if tick % 5 == 0: print("WIND_TRACK ", id, " ", tick, " ", (rider.position * 100).round())
			await get_tree().physics_frame
		Input.action_release("move_right")
		_expect(rider.position.x > 1100, "must cross the first slope in " + id)
		get_tree().current_scene = self
		map.free()
		await _frames(3)
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("WIND_PACE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
