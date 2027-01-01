extends "res://tests/RidgeRide.gd"

const Tracks := preload("res://scripts/systems/PawTrail.gd")
const GOGGLES := EquipmentManager.Slot.GOGGLES


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("PackTraverse")
	var trail: Tracks = _map.get_node("PawTrail")
	await _plant(trail, 0, 0)
	_expect(not trail.visible and not Tracks.remembers(), "the viaduct awaits a trace of the old star")
	await _leave_hill()
	await _load_hill("TestMap")
	trail = _map.get_node("PawTrail")
	EquipmentManager.unequip(GOGGLES)
	await _plant(trail, 0, 0)
	_expect(not trail.visible, "an unworn lens shows no recollection")
	EquipmentManager.equip(GOGGLES)
	await _plant(trail, 0, 0)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(3)
	_expect(trail._air == 0 and _rider.velocity.x < 0, "a return jump stays a return")
	await _land()
	await _leap(trail, 0, -61)
	_expect(Tracks.remembers() and GameManager.has_story_flag(Tracks.RECORDS[0]), "meet at the lookout")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("PackTraverse")
	await _leap(_map.get_node("PawTrail"), 0, 74)
	_expect(GameManager.has_story_flag(Tracks.RECORDS[1]), "climb out of the broken span")
	await _leave_hill()
	await _load_hill("GlacierMaze")
	trail = _map.get_node("EastCirque/PawTrail")
	await _plant(trail, 0, 0)
	_expect(not trail.visible, "the living keeper stays at its post before the first lock")
	await _leave_hill()
	var old := SaveSystem.read_slot(SaveSystem.active_slot)
	old.story_flags["boss1_defeated"] = true
	old.erase("skills")
	old.erase("evolution_count")
	SaveSystem.apply_progress(old, true)
	_expect(SkillManager.can_brake_on_ice(), "even a returning skier can plant on the first ice print")
	await _load_hill("GlacierMaze")
	trail = _map.get_node("EastCirque/PawTrail")
	await _leap(trail, 0, -103)
	_expect(trail._solid and not GameManager.has_story_flag(Tracks.RECORDS[2]), "the far gap is still to come")
	GameManager.take_damage(35)
	await _leap(trail, 1, 31)
	_expect(GameManager.has_story_flag(Tracks.RECORDS[2]), "the keeper has walked both ledges")
	_expect(_rider.hp == GameManager.player_max_hp - 10, "an earlier rescue adds warmth")
	await _leap(trail, 1, -41)
	_expect(_rider.hp == GameManager.player_max_hp - 10, "no repeating heal on the same run")
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	GameManager.set_story_flag("hidden_cache_training_peak")
	_expect(Tracks.remembers(), "older ridge visits still lead to the viaduct")
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("PAW_TRAIL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _plant(trail: Tracks, mark: int, offset: int) -> void:
	_release()
	var print_at: Dictionary = trail._marks[mark]
	var at := Land.foot(print_at.rail, print_at.pin.x + offset)
	Input.action_press("brake")
	_rider.travel_rescue_passage(trail.to_global(at) + Vector2.UP * 28)
	await _frames(24)


func _leap(trail: Tracks, mark: int, offset: int) -> void:
	await _plant(trail, mark, offset)
	_expect(trail.visible and trail._pressure > 0.2, "feet on the paw prints")
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("brake")
	_expect(trail._air > 0, "a deliberate takeoff gets the keeper's stride")
	await _land()
	var end := trail.to_local(_rider.global_position) + BOOTS
	var goal: Vector2 = trail._marks[mark].goal
	_expect(_rider.is_on_floor() and end.distance_to(goal) < 97, "land on the right road " + str(end))
	await _frames(8)
