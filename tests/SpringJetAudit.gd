extends "res://tests/SluiceReturnAudit.gd"

const Pipe := preload("res://scripts/patrol/SpringJet.gd")
var _jet: Pipe


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	GameManager.set_story_flag("rime_gauge")
	await _tower()
	_expect(not _jet.is_visible_in_tree() and _way() == "", "no detour before the water is released")
	GameManager.set_story_flag("rime_inlet")
	_expect(_way() == "ice_ring" and not Wave.carries_reply(), "available without a letter")
	var dry := SaveSystem.capture_progress().duplicate(true)
	await _on_snow(_room.ground, Pipe.SEAL - 10)
	_press_interact()
	await _frames(46)
	var speech = _map.get_node("HUD").dialogue
	_expect(speech.visible and "挥剑" in speech.line.text and not _jet._released, "examination leaves the ice intact")
	await _leave_hill()
	for trial in ["no blade", "too soon", "strike", "reverse", "passage", "resume"]:
		SaveSystem.apply_progress(dry.duplicate(true), true)
		_pad = trial in ["strike", "passage", "too soon"]
		await _tower()
		await _line(trial)
		await _leave_hill()
	var thawed := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(thawed.story_flags.get(Pipe.OPEN, false) and not thawed.story_flags.get(Wave.DRIVE, false),
			"opening the spring saves no wheel or flight")
	SaveSystem.apply_progress(thawed.duplicate(true), true)
	await _brake_on_ice()
	for at in [8580, 8305, 8127]:
		SaveSystem.apply_progress(thawed.duplicate(true), true)
		await _tower()
		_expect(_jet._released and not _jet._riding and _way() == "spring", "map resumes at the nozzle")
		_pad = at != 8305
		await _line("win", at)
		await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _tower()
	_expect(_wave._opened and _way() == "" and not _jet.can_focus(), "the pressure is gone after loading")
	await _leave_hill()
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("SPRING_JET_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _tower() -> void:
	await _load_hill("RimeWorks")
	await _arrive("horsehead", 10010)
	_wave = _map.active.get_node("SluiceReturn")
	_jet = _wave.get_node("SpringJet")


func _way() -> String:
	return _wave.crossing(_rider.global_position + BOOTS).get("kind", "")


func _brake_on_ice() -> void:
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	_pad = false
	await _tower()
	await _on_snow(_room.ground, 8800)
	_press(KEY_A, true)
	var up := false
	for tick in 420:
		await _frames(1)
		if not up and _foot().x < 8310:
			_press(KEY_SPACE, true)
			up = true
		if _jet._riding and _foot().x < 7930: break
	_expect(_jet._riding, "brake during the spring leap")
	_press(KEY_A, false)
	_press(KEY_SPACE, false)
	Input.action_press("brake")
	await _frames(90)
	_expect(_on(_room.run.banks[0]) and absf(_rider.velocity.x) < 2 and not _jet._riding
			and not _wave._opened, "a skier can park on the ice before turning the wheel")
	var guide := preload("res://scripts/systems/AscentGuide.gd").ridge(_map, _rider.global_position)
	_expect(_way() == "press" and "压轮" in guide.tip and guide.action == "", "show the wheel even after a stop")
	Input.action_release("brake")
	await _coast(7700 if _foot().x < Wave.WHEEL else 7240)
	_expect(_wave._opened and GameManager.has_story_flag(Wave.DRIVE), "resume across the wheel on the same ice")
	await _leave_hill()


func _line(trial: String, start := 8310) -> void:
	var attack := trial in ["no blade", "win"]
	var jumped := trial == "strike"
	var dry_jump := trial == "no blade"
	var cut_seen := _jet._released
	var spout_seen := false
	var rose := false
	var hp: int = _rider.hp
	_press(KEY_A, true)
	for tick in 919:
		await _frames(1)
		var at := _foot()
		if at.x < 6900 or _wave._opened: break
		var caption := InteractionFocus.caption
		if caption.text == Pipe.CUT and caption.binding.is_empty(): cut_seen = true
		if caption.text == Pipe.RISE and caption.binding.is_empty(): spout_seen = true
		if not attack and at.x <= (9250 if _pad else 9010):
			attack = true
			_press(KEY_J, true)
		if at.x < 8840 and Input.is_action_pressed("attack"): _press(KEY_J, false)
		if trial == "resume" and at.x < 8610: break
		if not jumped and at.x < (8840 if trial == "too soon" else start):
			jumped = true
			_press(KEY_SPACE, true)
		if _jet._riding and not rose:
			rose = true
			var goal := preload("res://scripts/systems/AscentGuide.gd").ridge(_map, _rider.global_position)
			_expect(_way() == "press" and "滑过压轮" in goal.tip and goal.get("action") == "",
					"guide the skier across the bridge without asking for the handle below")
			if trial in ["reverse", "passage"]:
				_press(KEY_A, false)
				_press(KEY_SPACE, false)
				if trial == "passage": _rider.travel_rescue_passage(_rider.global_position)
				else: Input.action_press("move_right")
				await _frames(14)
				_expect(not _jet._riding and not _wave._opened, trial + " cancels before the wheel")
				break
	for code in TRAIL_KEYS: _press(code, false)
	_release()
	_expect(_jet._released != dry_jump and cut_seen, trial + " requires a real strike")
	_expect(rose == (trial in ["reverse", "passage", "win"]), trial + " must jump in the spring")
	_expect(GameManager.player_hp == hp and _wave._opened == (trial == "win"), trial + " safe landing")
	if trial == "win":
		_expect(spout_seen and _on(_room.run.banks[0]) and absf(_foot().x - Wave.WHEEL) < 100,
				"ride the pressure wheel on a real landing " + str(start))
