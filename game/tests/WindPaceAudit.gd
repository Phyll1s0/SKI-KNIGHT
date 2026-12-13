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
