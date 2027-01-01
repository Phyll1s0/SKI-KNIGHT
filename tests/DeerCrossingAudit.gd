extends "res://tests/RidgeRide.gd"

const Crossing := preload("res://scripts/patrol/DeerCrossing.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("TestMap")
	var clearing: Crossing = _map.get_node("DeerCrossing")
	Input.action_press("brake")
	_rider.travel_rescue_passage(Vector2(2490, 697))
	await _frames(19)
	Input.action_release("brake")
	Input.action_press("move_right")
	for i in 177:
		await get_tree().physics_frame
		if _rider.position.x >= 2918:
			break
	_release()
	_expect(clearing._flight > 0 and not GameManager.has_story_flag(Crossing.FRIEND), "fast approach to the guard startles the deer")
	_expect(_rider.position.x > 2910 and GameManager.player_hp == GameManager.player_max_hp, "a crossing cannot block the first descent")
	await _leave_hill()
	await _load_hill("MoonTraverse")
	await _arrive("earthrise", 7170)
	_expect(not _map.active.has_node("DeerCrossing"), "the moonlit stag only follows a familiar skier")
	await _leave_hill()
	await _load_hill("ForestPost")
	await _arrive("frost_hand", 1070)
	await _coast(2140)
	await _coast(3300)
	await _coast(4650, true)
	var glade: Crossing = _map.active.get_node("DeerCrossing")
	await _frames(312)
	_expect(glade._bound == 7 and not glade._lit, "the deer runs to the far side of the meadow")
	await _coast(3000)
	await _coast(1900)
	await _coast(511, true)
	await _coast(1270, true)
	Input.action_press("brake")
	await _frames(45)
	_expect(glade._greeted and GameManager.has_story_flag(Crossing.FRIEND), "return and wait quietly to win its trust")
	_release()
	await _coast(2550)
	await _coast(3500)
	await _coast(4540)
	await _frames(92)
	var banks: Array = _rider.snow_patches.filter(func(p): return absf(p.position.x - 2275) < 1 or absf(p.position.x - 4141) < 1)
	_expect(banks.size() == 2 and banks.all(func(p): return p.kind == Patch.TRACK), "hoof prints run across both drifts")
	await _arrive("pink_pitch", 13480)
	await _coast(13900)
	var deer: Crossing = _map.active.get_node("DeerCrossing")
	var bridge: PackedVector2Array = _room.orchard[0]
	_expect(deer._lit and not bridge.is_empty() and deer._rest[3] == Land.foot(bridge, 15210), "follow the stag onto the pink ridge")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("earthrise", 7170)
	var returned: Crossing = _map.active.get_node_or_null("DeerCrossing")
	_expect(returned and returned._lit, "the deer comes back in the final chapter after reload")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("DEER_CROSSING_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))
