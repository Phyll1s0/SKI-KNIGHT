extends "res://tests/HomecomingAudit.gd"

# Two optional trials in a real run, before their respective keepers.
func _run() -> void:
	pad = false
	await super._run()
	if failures.is_empty(): print("COMPASS_JOURNEY_AUDIT_OK")

func _cross_highlands() -> void:
	await _stop_at(3038)
	await _trial()
	await super._cross_highlands()

func _rest(x: int) -> void:
	await super._rest(x)
	if x == 300 and rider.get_parent().name == "SnowyPeak":
		await _trial()
		await _moon_path()

func _moon_path() -> void:
	var well = rider.get_parent().get_node("MountainWell")
	await _stop_at(roundi(well.get_node("Trail0").global_position.x))
	await _tap(KEY_F)
	await _frames(50)
	if GameManager.current_room_id != "rescue_lune_0":
		_fail("enter the moon gate from the trial")
		return
	var origin := roundi(well.position.x)
	for mark in [[1035, KEY_D, 27], [1530, KEY_A, 26], [1110, 0, 0], [478, KEY_D, 28], [980, KEY_D, 37]]:
		await _stop_at(origin + mark[0])
		if mark[1]:
			_hold([mark[1], KEY_SPACE])
			await _frames(mark[2])
		else:
			_expect(GameManager.current_room_id == "rescue_lune_1", "middle orrery gallery")
	await _stop_at(origin + 1330)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("well_lune_part"), "recover the lining from the upper gallery")
	await _stop_at(origin + 1660)
	await _tap(KEY_F)
	await _frames(50)
	_expect(GameManager.current_room_id == "crown_steps" and rider.position.y < 390, "exit on the high ridge before the king")

func _trial() -> void:
	var map := rider.get_parent()
	var run = map.get_node("FlagRun")
	var door = map.get_node("RunMouth")
	await _stop_at(roundi(door.position.x))
	var hp := GameManager.player_hp
	var checkpoint := GameManager.respawn_position
	var original_mode := rider.platform_on_leave
	var mark = door.get_node("TrialPennant")
	_expect(InteractionFocus.focused == door and mark.trim == mark.Trim.WAITING, "the empty route is visible from the road")
	await _tap(KEY_F)
	await _frames(72)
	if GameManager.current_room_id != run.room_id:
		_fail("cannot enter " + run.room_id)
		return
	for i in run.course.size() - 1:
		var d: Vector3 = run.course[i]
		if i == 1:
			await _stop_at(roundi(run.position.x + d.x + d.z - 30))
			_hold([KEY_D])
			await _frames(14)
			_hold([])
			var false_takeoff := false
			for tick in 93:
				await _frames(1)
				if rider._current_anim_name.begins_with("jump"): false_takeoff = true
			_expect(not false_takeoff, "sliding off a lip and returning to a flag must not replay takeoff")
			var at: Vector2 = run.to_local(rider.position)
			_expect(run.last_safe == i and rider.is_on_floor() and absf(at.x - d.x - d.z*0.5) < 12, "return to the last planted flag")
		await _stop_at(roundi(run.position.x + d.x + d.z - 55))
		_hold([KEY_D])
		await _frames(17 if run.advanced else 14)
		var high: bool = run.advanced and i in run.HIGH_JUMPS
		if high:
			_hold([KEY_D, KEY_SPACE])
			await _frames(28)
			_hold([KEY_D])
			await _frames(3)
		_hold([KEY_D, KEY_SPACE])
		await _frames(38 if high else 48)
		_hold([KEY_S])
		await _frames(46)
		var point: Vector2 = run.to_local(rider.position)
		var next: Vector3 = run.course[i + 1]
		if not rider.is_on_floor() or point.x < next.x or point.x > next.x + next.z:
			_fail("%s gap %d: landed at %s" % [run.room_id, i, point])
			return
		if run._moving(i + 1):
			_expect(run.last_safe == i, "a moving saddle cannot become a retry point")
	_expect(hp == GameManager.player_hp, "no forced damage in " + run.room_id)
	var prize = run.get_node("Prize")
	await _stop_at(roundi(prize.global_position.x))
	await _tap(KEY_F)
	await _frames(24)
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(save.story_flags.get(prize.cache_id,false) and Vector2(save.respawn_x,save.respawn_y).is_equal_approx(checkpoint),
		"collecting the compass autosaves it without moving the camp")
	_expect(GameManager.has_story_flag(prize.cache_id) and mark.trim == mark.Trim.TAKEN, "the entrance remembers its compass")
	_expect(not prize.can_focus() and GameManager.respawn_position == checkpoint, "no repeated prize or overwritten checkpoint")
	await _stop_at(roundi(map.get_node("RunFinish").position.x))
	await _tap(KEY_F)
	await _frames(135)
	_expect(rider.platform_on_leave == original_mode, "restore ordinary cable momentum")
	_expect(rider.is_on_floor() and absf(rider.velocity.x) < 2 and absf(rider.position.x - door.position.x) < 6
		and InteractionFocus.focused == door, "the return sill holds without brake input")
	var gold := GameManager.gold
	await _tap(KEY_F)
	await _frames(67)
	_expect(GameManager.current_room_id == run.room_id and run.last_safe == 0, "start again at the first gate")
	if run.advanced:
		await _tap(KEY_F)
		await _frames(120)
		_expect(GameManager.gold == gold and InteractionFocus.focused == door, "retreat without another award")
	else:
		await _resume_trial(checkpoint,roundi(door.position.x),gold)

func _resume_trial(checkpoint: Vector2, entrance: int, gold: int) -> void:
	var hp := GameManager.player_max_hp
	await _tap(KEY_ESCAPE)
	for i in 4: await _tap(KEY_DOWN)
	var button := get_viewport().gui_get_focus_owner()
	if not is_instance_valid(button) or button.name != "MenuBtn":
		_fail("cannot reach main menu from the course")
		return
	await _tap(KEY_ENTER)
	await _frames(128)
	var menu := get_tree().current_scene
	if not is_instance_valid(menu) or menu.name != "MainMenu" or not menu.continue_btn.has_focus():
		_fail("the course save should default to Continue")
		return
	await _tap(KEY_ENTER)
	if not await _arrive("BlizzardHighlands"): return
	_expect(checkpoint.distance_to(rider.position) < 64 and GameManager.respawn_position.is_equal_approx(checkpoint),
		"resume on the surface, not in a gap")
	_expect(GameManager.has_story_flag(GameManager.GUIDE_COMPASS) and GameManager.player_max_hp==hp and GameManager.gold==gold,
		"no lost or duplicated reward on Continue")
	var map := rider.get_parent()
	var flag = map.get_node("RunMouth/TrialPennant")
	var prize = map.get_node("FlagRun/Prize")
	_expect(flag.trim==flag.Trim.TAKEN and prize._opened and not prize.can_focus(),"both ends of the trial remember collection")
	await _stop_at(3038)
	await _stop_at(entrance)
	_expect(InteractionFocus.focused==map.get_node("RunMouth"),"the completed course is still accessible")
