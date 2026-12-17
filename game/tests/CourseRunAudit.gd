extends "res://tests/HomecomingAudit.gd"

# No grants, position changes or input actions injected into the rider.
var stick := OS.get_cmdline_user_args().has("stick")

func _key(key: Key, down: bool) -> void:
	if not stick or key not in [KEY_A, KEY_D]:
		super._key(key, down)
		return
	var tilt := InputEventJoypadMotion.new()
	tilt.axis = JOY_AXIS_LEFT_X
	tilt.axis_value = (0.94 if key == KEY_D else -0.94) if down else 0.0
	Input.parse_input_event(tilt)

func _run() -> void:
	if not await _start_journey(): return
	await _take_letter()
	if not await _cross_pass("TestMap"): return
	await _roof_run()
	await _answer_bell()
	_hold([])
	await _frames(90)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("COURSE_RUN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _answer_bell() -> void:
	var trail := rider.get_parent()
	var bell = trail._strike_target_root
	var rung: Tween = bell._ring
	await _stop_at(2530)
	_hold([KEY_D])
	await _frames(3)
	await _tap(KEY_J)
	await _frames(12)
	_expect(rider._strike_facing == 1 and bell._ring == rung, "a cut facing away is silent")
	await _stop_at(2530)
	_hold([KEY_A])
	await _frames(3)
	await _tap(KEY_J)
	_expect(rider._strike_facing == -1 and bell._ring != rung, "the return cut touches the bell from the east")
	_expect(bell.swing < 0 and trail._strike_feedback_cooldown > 0, "a slow cut nudges the bronze left")
	_expect(is_equal_approx(bell.bronze.rotation, -bell.swing), "the hit shape follows the bronze")
	_hold([])
	await _frames(52)
	_expect(is_zero_approx(bell.bronze.rotation), "the bronze settles back under its hook")

func _take_letter() -> void:
	var note = rider.get_parent().get_node("PaperNote")
	_hold([KEY_D])
	for tick in 80:
		await _frames(1)
		if rider.position.x >= 226.0: break
	_expect(not note.can_focus() and not note.has_open_panel(), "the early tap starts outside the reading radius")
	_hold([KEY_D, KEY_F])
	await _frames(1)
	_hold([KEY_D])
	await _frames(9)
	_expect(note.has_open_panel() and get_tree().paused and StoryLogManager.is_read(note.entry_id),
			"a single early tap opens the letter at the table, never in the air")
	if note.has_open_panel(): await _tap(KEY_F)
	_expect(not get_tree().paused and not note.has_open_panel(), "the same press cannot reopen the letter")

func _roof_run() -> void:
	var trail := rider.get_parent()
	var hp := GameManager.player_hp
	var skis := rider.get_node("Sprite2D/TwinSkis")
	var previous: float = skis.bank_angle
	var worst := 0.0
	_hold([KEY_D])
	for tick in 260:
		await _frames(1)
		if rider.position.x >= 780.0:
			worst = maxf(worst, absf(rad_to_deg(skis.bank_angle - previous)))
		previous = skis.bank_angle
		if rider.position.x >= 935: break
	_hold([KEY_S])
	for tick in 55:
		await _frames(1)
		worst = maxf(worst, absf(rad_to_deg(skis.bank_angle - previous)))
		previous = skis.bank_angle
		if rider.is_on_floor() and absf(rider.velocity.x) < 40: break
	_expect(skis.loaded and worst <= 7.0, "front and tail follow the hollow without snapping: " + str(worst))
	_hold([KEY_S, KEY_D, KEY_SPACE])
	var poses: Array[int] = []
	var takeoff := 0.0
	var premature := false
	var steady := true
	var roof := false
	var skim := false
	var clear := false
	var carried := false
	for tick in 380:
		await _frames(1)
		if tick == 2: _hold([KEY_D, KEY_SPACE])
		if tick == 24: _hold([KEY_D])
		if rider._current_anim_name == "jump_edge":
			if rider.sprite.frame not in poses: poses.append(rider.sprite.frame)
			if takeoff == 0.0: takeoff = rider.velocity.x
			steady = steady and is_equal_approx(rider.velocity.x, takeoff)
		var x := rider.position.x
		if x > 2480 and x < 2640 and trail._strike_target_root.is_physics_processing():
			carried = true
		for flag in trail._pennants:
			if x < flag.position.x - 20.0 and flag.trim in [flag.Trim.TAKEN, flag.Trim.MISSED]:
				premature = true
		if x >= 1350 and x < 1450 and rider.is_on_floor() and rider.position.y < 540: roof = true
		if x >= 1660 and x < 1693 and not rider.is_on_floor():
			skim = true
			_expect(rider._current_anim_name == "ski", "a lip is not a second full jump")
		if x > 1743 and x < 1800 and rider.is_on_floor() and rider.position.y < 430: clear = true
		if x > 1830 and x < 1920 or x > 2180 and x < 2300: _hold([KEY_S])
		elif x > 2355 and x < 2400: _hold([KEY_D, KEY_J])
		elif x >= 1920: _hold([KEY_D])
		if x > 2640: break
	_expect(steady, "forward lean carries the takeoff speed")
	_expect(carried, "the lesson already carries the skis out of the dip")
	_expect(not premature, "a gate cannot score or fail before the boots reach its post")
	_expect(poses.size() == 7 and roof and skim and clear, "a single seven-pose spring reaches the roof and carries over the shaft")
	_expect(not GameManager.is_room_discovered(trail.scene_file_path, "snow_shed"), "staying on the roof leaves the interior unexplored")
	_expect(GameManager.has_story_flag("training_room_mastered"), "checking speed twice earns the run and a charged bell hit")
	for flag in trail._pennants:
		_expect(flag.trim == flag.Trim.TAKEN, "all four pennants acknowledged")
	_expect(GameManager.player_hp == hp and not GameManager.developer_mode_enabled, "the exercise is clean on a new save")
	print("COURSE poses=", poses, " max contact turn=", snappedf(worst, 0.1), " hp=", hp, " gamepad=", pad, " stick=", stick, " launch=", takeoff)
