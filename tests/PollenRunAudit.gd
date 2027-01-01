extends "res://tests/RidgeRide.gd"

const Meadow := preload("res://scripts/patrol/PollenRun.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var opening := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _arrive("long_gaze", 690)
	await _coast(1950)
	_expect(_lit(0) and not _lit(1), "first flowers open at the skis")
	await _coast(3800)
	_expect(not _lit(1), "slide below the pollen")
	await _arrive("blue_rise", 342)
	_expect(not _map.active.has_node("PollenRun"), "the wind waits for all three meadows")
	await _arrive("long_gaze", 2610)
	await _hop(3300, 45)
	_expect(_lit(1) and not _lit(2), "touch the pollen while airborne without the birds")
	await _hop(4758, 19)
	_expect(_on(_room.high_span), "reach the viaduct")
	await _hop(5723, 19)
	_expect(Meadow.complete() and not GameManager.has_story_flag(Meadow.MEDICINE), "the two flags open the lilies")
	GameManager.take_damage(37)
	await _coast(8175)
	_expect(GameManager.player_hp == GameManager.player_max_hp - 17 and GameManager.has_story_flag(Meadow.MEDICINE),
			"one full bouquet heals a wounded skier on the runout")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("long_gaze", 7600)
	GameManager.take_damage(37)
	await _coast(8145)
	_expect(Meadow.complete() and GameManager.player_hp == GameManager.player_max_hp - 37, "no second bouquet after reload")
	for x in [754, 824, 901, 967]:
		await _arrive("blue_rise", 342)
		await _hop(x, 59)
		_expect(_rider.is_on_floor() and _foot().distance_to(Vector2(1270, 663)) < 80, "reach the upper flag pass from " + str(x))
		_expect(GameManager.player_hp == GameManager.player_max_hp, "a full petal jump lands safely")
	await _arrive("blue_rise", 342)
	await _hop(825, 6)
	_expect(_on(_room.ground) and GameManager.player_hp == GameManager.player_max_hp, "release early to stay below the viaduct")
	await _leave_hill()
	SaveSystem.apply_progress(opening, true)
	GameManager.set_story_flag("post_swallow_fir_line")
	await _load_hill("MoonTraverse")
	await _arrive("long_gaze", 2670)
	await _coast(3910)
	_expect(_lit(1) and not _lit(0) and not _lit(2), "the forest swallow carries the second seed for a low crossing")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("POLLEN_RUN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _hop(x: float, ticks: int) -> void:
	await _coast(x)
	Input.action_press("jump")
	Input.action_press("move_right")
	await _frames(ticks)
	Input.action_release("jump")
	await _land()


func _lit(index: int) -> bool:
	return GameManager.has_story_flag(Meadow.BULBS[index])
