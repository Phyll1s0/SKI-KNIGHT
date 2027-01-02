extends "res://tests/RidgeRide.gd"

const Balloon := preload("res://scripts/systems/SurveyBalloon.gd")
var _basket: Balloon


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	EquipmentManager.ensure_departure_goggles()
	GameManager.set_story_flag("forest_post_passed")
	GameManager.set_story_flag("cirque_matches")
	await _load_hill("GlacierMaze")
	_basket = _map.get_node("EastCirque/SoundingBalloon")
	_rider.travel_rescue_passage(_basket.docks[0] + Vector2.UP * 29)
	await _frames(17)
	_press_interact()
	await _frames(14)
	_expect(not _rider.aboard_balloon and GameManager.has_story_flag(_basket.FIRE), "one press only lights the wick")
	var timing := []
	for phase in ["look", "burn", "burn", "coast", "wing", "wing"]:
		if phase == "wing": GameManager.set_story_flag("post_ice_reply")
		timing.append(await _trip(phase))
	_expect(timing[2] < timing[3] and timing[3] < timing[0], "releasing the key restores a leisurely pace")
	_expect(timing[4] < timing[2] and timing[5] < timing[1], "couriers pick up the slipstream on either heading")
	_expect(not GameManager.has_story_flag("cirque_haul_pin") and not GameManager.has_story_flag("boss1_defeated"),
			"no passenger collects a pin or bypasses the keeper by riding")
	_press_interact()
	await _frames(54)
	await _leave_hill()
	_expect(not is_instance_valid(InteractionFocus.carrier), "a scene change in transit cancels the hint")
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("BURNER_AUDIT_OK ticks=", timing)
	get_tree().quit(int(not failures.is_empty()))


func _trip(phase: String) -> int:
	var next := 1 - _basket.dock
	var camera: Camera2D = _rider.get_node("Camera2D")
	var framing := camera.position
	_expect(_basket.can_focus(), "stand at the basket, " + phase)
	_press_interact()
	await _frames(32)
	_expect(_rider.aboard_balloon and InteractionFocus.focused == null and InteractionFocus.carrier == _basket
			and "按住" in InteractionFocus.caption.text, "only the burner offers a hold action")
	if phase != "look": Input.action_press("interact")
	var ticks := 32
	var shoulder := false
	var raised := false
	var before := _basket.position
	while _rider.aboard_balloon and ticks < 500:
		await _frames(1)
		ticks += 1
		if phase == "coast" and ticks == 101: Input.action_release("interact")
		if phase == "burn" and ticks == 80:
			get_tree().paused = true
			var frozen := _basket.elapsed
			await _frames(9)
			_expect(frozen == _basket.elapsed and not InteractionFocus.caption.visible, "pause without burning fuel")
			get_tree().paused = false
		if _basket._heat > 0.9: raised = true
		if absf(_basket.position.x - 9510) < 25 and _basket.position.y < -810: shoulder = true
		if _rider.aboard_balloon:
			_expect(_basket.position.distance_to(before) < 42, "continuous flight")
			_expect(_rider.global_position.distance_to(_basket.global_position) < 75, "stay in the basket")
		before = _basket.position
	if Input.is_action_pressed("interact"): Input.action_release("interact")
	await _frames(26)
	_expect(_basket.dock == next and _rider.is_on_floor() and not _rider.aboard_balloon and shoulder, "clear the cliffs")
	_expect(raised == (phase != "look") and _basket._heat == 0.0 and camera.position == framing and not _basket.rim.visible,
			"both docks put away the burner and restore the view")
	_expect(InteractionFocus.carrier == null and InteractionFocus.focused == _basket,
			"holding never books the return or hides the landing")
	return ticks
