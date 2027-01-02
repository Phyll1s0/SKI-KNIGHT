extends "res://tests/RidgeRide.gd"

const Print := preload("res://scripts/patrol/DoubleExposure.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("ForestPost")
	await _interrupt()
	await _cross(1, false)
	await _cross(-1, false)
	await _leave_hill()
	await _pair_keepsake("ForestPost", "pine_cellar", "afterlight_post")
	GameManager.set_story_flag(Print.Gift.LAMP.part)
	GameManager.set_story_flag(Print.Gift.LAMP.service)
	await _load_hill("ForestPost")
	await _cross(1, true)
	await _cross(-1, true)
	_expect(StoryLogManager.ridge_album.pictures.is_empty(), "a silhouette is not a new album stop")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("DOUBLE_EXPOSURE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _interrupt() -> void:
	TrailOptions.values.input_hints = false
	await _arrive("pine_cellar", 6894)
	var film: Print = _map.active.get_node("DoubleExposure")
	_expect(film._first < 0 and InteractionFocus.idle_caption.is_empty(), "no picture on arrival")
	TrailOptions.values.input_hints = true
	await _frames(5)
	_expect(InteractionFocus.idle_caption == Print.POSE and InteractionFocus.idle_keys ==
			KeybindManager.get_prompt_text("brake"), "show a single brake cue")
	Input.action_press("brake")
	await _frames(7)
	_expect(film._first == 0 and film._drift.kind == Print.Snow.TRACK, "press one side flat")
	_rider._hurt_control_timer = 0.12
	await _frames(3)
	_expect(film._first < 0 and film._drift.kind == Print.Snow.POWDER, "clear the print after a hit")
	_release()
	await _frames(19)
	Input.action_press("brake")
	await _frames(7)
	_expect(film._first == 0, "can repeat")
	await _arrive("pine_cellar", 6900)
	_expect(film._first < 0 and not film._plates[0]._hold, "no exposure across a reset on the same snow")
	await _coast(7690)
	_expect(film._first < 0 and _on(_room.ground), "ordinary transit stays free")
	await _on_snow(film._roof, 7515)
	Input.action_press("brake")
	await _frames(7)
	_expect(film._first < 0, "bridge does not press the glass below")


func _cross(way: int, stamped: bool) -> void:
	var i := 0 if way == 1 else 1
	var dir := "move_right" if way > 0 else "move_left"
	await _arrive("pine_cellar", Print.WINDOWS[i] - way * 455)
	var film: Print = _map.active.get_node("DoubleExposure")
	var hp := GameManager.player_hp
	_rider.velocity.x = 580 * way
	await _coast(Print.WINDOWS[i] - 78 * way)
	Input.action_press(dir)
	Input.action_press("brake")
	await _frames(5)
	_expect(film._first == i and film._plates[i]._hold, "enter through either arch")
	Input.action_release("brake")
	await _coast(Print.WINDOWS[1 - i] + way * (234 if stamped else 173))
	_expect(film._plates[i]._seal.visible == stamped, "the actual paired print adds its seal")
	Input.action_press(dir)
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("jump")
	await _frames(12)
	_expect(film._plates[1 - i]._hold and film._plates[1 - i]._jump, "tap at the far rim for the airborne portrait")
	await _land()
	_expect(_on(film._roof) and hp == GameManager.player_hp, "catch the original bridge before its lip")
	_expect((_rider.wax_remaining > 0) == stamped, "only the complete print warms the skis")
