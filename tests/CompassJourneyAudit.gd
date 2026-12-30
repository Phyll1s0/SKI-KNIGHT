extends "res://tests/HomecomingAudit.gd"

# Collect both compasses, slip off a lip and try the return after reloading.
func _run() -> void:
	pad = false
	await super._run()
	if failures.is_empty(): print("COMPASS_JOURNEY_AUDIT_OK")

func _rest(x: int) -> void:
	await super._rest(x)
	if x == 300 and rider.get_parent().name == "SnowyPeak":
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

func _run_to_keeper() -> bool:
	if not await _reach_course(): return false
	var previous := GameManager.respawn_position
	var original_mode := rider.platform_on_leave
	var advanced: bool = rider.get_parent().get_node("FlagRun").advanced
	if not await _flag_course(true, true): return false
	var gold := GameManager.gold
	await _ride_bypass()
	var camp := GameManager.respawn_position
	_expect(not previous.is_equal_approx(camp) and rider.global_position.distance_to(camp)<64 and rider.is_on_floor(), "camp moves only after leaving the course at its far end")
	_expect(rider.platform_on_leave == original_mode, "restore ordinary cable momentum")
	if not advanced:
		await _resume_trial(camp, 3280, gold)
	if not failures.is_empty():
		_fail("; ".join(failures))
		return false
	await _tap(KEY_F)
	await _frames(72)
	_expect(InteractionFocus.focused == rider.get_parent().get_node("RunFinish"),
		"the finished course opens a route back to the keeper")
	_expect(GameManager.respawn_position == camp and GameManager.gold == gold,
		"travel on the opened route never moves camp or grants the prize again")
	return true

func _resume_trial(checkpoint: Vector2, entrance: int, gold: int) -> void:
	var hp := GameManager.player_max_hp
	await _tap(KEY_ESCAPE)
	for next in ["EquipmentBtn", "BackpackBtn", "JournalBtn", "AchievementsBtn", "SettingsBtn", "MenuBtn"]:
		await _tap(KEY_DOWN)
		var button := get_viewport().gui_get_focus_owner()
		if not is_instance_valid(button) or button.name != next:
			_fail("cannot reach " + next + " from the course")
			return
		if next == "BackpackBtn":
			await _tap(KEY_ENTER)
			var bag = get_tree().get_first_node_in_group("backpack_ui")
			_expect(bag.visible and bag.wallet.text == str(gold) and bag.entries.has(GameManager.GUIDE_COMPASS),
				"the new compass and the purse travel back to camp")
			await _tap(KEY_ESCAPE)
			_expect(get_tree().paused and button.has_focus(), "close the pack before saving the run")
	await _tap(KEY_ENTER)
	await _frames(128)
	var menu := get_tree().current_scene
	if not is_instance_valid(menu) or menu.name != "MainMenu" or not menu.start_btn.has_focus():
		_fail("the course returns to Start")
		return
	await _tap(KEY_ENTER)
	if not menu.picker.slots.get_child(SaveSystem.active_slot - 1).has_focus():
		_fail("the book should default to the last course save")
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
	await _stop_at(entrance)
	_expect(InteractionFocus.focused==map.get_node("RunBypass"),"the completed course is still accessible")
