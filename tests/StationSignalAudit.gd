extends "res://tests/RidgeRide.gd"

const Cable := preload("res://scripts/systems/CableCar.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	EquipmentManager.ensure_departure_goggles()
	for key in ["boss1_defeated", "boss2_defeated", "boss3_defeated"]:
		GameManager.set_story_flag(key)
	for wind in [0.25, 1.83, 4.25]:
		await _run_up(wind, true)
		await _run_up(wind, false)
	await _load_hill("IceCave")
	await _lamplight()
	await _drum()
	await _leave_hill()
	await _load_hill("SnowyPeak")
	await _apron()
	await _circuit()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("SnowyPeak")
	for wire in [_map.get_node("CrestLine"), _map.get_node("LowerLine")]:
		_expect(wire._live and not wire.is_physics_processing() and is_zero_approx(wire._bell.rotation),
				"the two bells are quiet on re-entry")
	for car in [_map.get_node("CableCar1"), _map.get_node("CableCar2")]:
		_expect(car.is_active() and car._spill.enabled, "both lift lamps stay on")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("STATION_SIGNAL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _stop(x: float, snow: float) -> void:
	_release()
	Input.action_press("brake")
	_rider.travel_rescue_passage(Vector2(x, snow - 26))
	await _frames(25)
	_expect(_rider.is_on_floor(), "standing on snow at " + str(x))


func _buffer(station: WorldInteraction, direction: float, gesture: String) -> void:
	Input.action_release("brake")
	Input.action_press("move_right" if direction > 0 else "move_left")
	_rider.velocity.x = 251 * direction
	_expect(not station.can_focus(), "outside the handle at first press")
	_press_interact()
	_expect(InteractionFocus._pending == station, "remember " + station.name)
	await _frames(7)
	_expect(station.is_completed() and station._player_nearby == _rider,
			station.name + " uses the rider on the contact frame")
	_expect(_rider._gesture == gesture and _rider.velocity.x * direction > 115,
			"free to keep skiing through " + station.name)
	_release()


func _lamplight() -> void:
	var lamp := _map.get_node("RelightBlueEntranceLantern") as WorldInteraction
	var shade: ShaderMaterial = _map._darkness_material
	var page := _map.get_node("StorySteleCaveEntry")
	await _stop(302, 780)
	var glint: Vector4 = shade.get_shader_parameter("reflected")
	_expect(glint.w > 0.0 and not lamp._wick._fire.visible, "unread page catches light before the lantern")
	GameManager.set_story_flag(Gifts.LAMP.part)
	GameManager.set_story_flag(Gifts.LAMP.service)
	await _frames(5)
	var sharp: Vector4 = shade.get_shader_parameter("reflected")
	_expect(sharp.w > glint.w and sharp.z > glint.z, "brake with the first lantern to broaden the reflection")
	page.mark_read(false)
	await _frames(4)
	var next: Vector4 = shade.get_shader_parameter("reflected")
	_expect(next.w == 0 or next.x > glint.x + 80, "a read page no longer catches the lamp")
	await _stop(615, 708)
	await _buffer(lamp, 1, "fit")
	_expect(lamp._wick._fire.visible and lamp.get_node("IceReflection").enabled, "blue flame and its snow")
	_map._dark_ambush_active = true
	_map._update_cave_darkness_overlay()
	_expect(shade.get_shader_parameter("reflected") == Vector4.ZERO, "keep the ambush dark")
	_map._dark_ambush_active = false


func _drum() -> void:
	var works := _map.get_node("UnderIceWorks")
	var skip := works.get_node("EastSkip") as Cable
	var wire = works.get_node("DrumLine")
	var clutch := works.get_node("DrumClutch") as WorldInteraction
	await _stop(3391, 1520)
	_expect(not wire._live and not skip.is_active(), "slack drum before use")
	await _buffer(clutch, -1, "haul")
	_expect(wire._live and skip.is_active() and skip._spill.enabled, "clutch, shaft and lamp engage together")
	_expect(wire.to_global(wire._pins[-1]).distance_to(skip.hoist_head()) < 0.1, "the return line meets the fixed pulley")
	GameManager.set_story_flag(Cable.DRUM, false)
	_expect(not skip.is_active() and not wire._live and not skip._spill.enabled, "a reset releases the whole circuit")
	await _stop(3192, 1462)
	_press_interact()
	await _frames(14)
	_expect(_rider.work_grip("haul").is_finite() and wire._live, "a stationary rider pulls the cord")


# Approach from below the pass with the first guard still on patrol.
# A summit gust can move the contact by over a body length in a few ticks.
func _run_up(wind: float, stop: bool) -> void:
	GameManager.heal(999)
	await _load_hill("SnowyPeak")
	await _stop(290.6, 881)
	_map._wind_dir = 1.0 if wind < 4.0 else -1.0
	_map._wind_timer = fmod(wind, 4.0)
	_release()
	Input.action_press("move_right")
	var wing = _map.get_node("StairFalcon")
	if stop:
		for tick in 410:
			await get_tree().physics_frame
			if _rider.position.x >= 1585:
				break
		_release()
		Input.action_press("brake")
		_expect(GameManager.player_hp < GameManager.player_max_hp, "wounded on the pass")
		_press_interact()
		_expect(GameManager.player_hp == GameManager.player_max_hp, "bandage at the uphill edge")
		await _frames(9)
		_press_interact()
		# In a headwind the falcon can already have committed. Include
		# its low sweep and full return before checking its next approach.
		await _frames(205)
		_expect(_rider.hp == _rider.max_hp and wing.state == wing.Beat.WATCH and
				not _rider.is_traversing_depth(), "a skier braking at the kit is outside the sweep")
	else:
		for tick in 410:
			await get_tree().physics_frame
			if wing.state == wing.Beat.FOLD:
				break
		_expect(wing.state == wing.Beat.FOLD, "flank a passing skier")
		var cut: Vector2 = wing.finish
		var health := GameManager.player_hp
		await _frames(16)
		_release()
		Input.action_press("brake")
		await _frames(34)
		_expect(wing.state == wing.Beat.LOW and wing.finish == cut and _rider.hp == health,
				"brake a quarter-second after the fold with wind " + str(wind))
	await _leave_hill()


func _apron() -> void:
	var kit := _map.get_node("SupplyPointSummitRun")
	var door := _map.get_node("RescuePassage/TrailMouth")
	await _stop(1370, 790)
	GameManager.player_hp = 58
	_rider.hp = 58
	await _frames(3)
	_expect(InteractionFocus.focused == door, "the flag belongs to the tunnel")
	_expect(kit.global_position.x - kit.interaction_radius >= door.global_position.x + door.right_reach,
			"medicine and tunnel have separate approaches")
	for x in [1441, 1514, 1580]:
		GameManager.player_hp = 58
		_rider.hp = 58
		kit._cooldown_timer = 0.01
		await _stop(x, 790 if x < 1550 else 767)
		_expect(InteractionFocus.focused == kit, "find the kit from " + str(x))
		_press_interact()
		await _frames(8)
		_expect(kit.has_node("InHand") and _rider.hp == _rider.max_hp, "one roll of bandage")
		_press_interact()
		await _frames(103)
		_expect(not _rider.is_traversing_depth() and GameManager.current_room_id == "crown_steps",
				"a second press never enters the tunnel")
		_expect(_rider.hp == _rider.max_hp and not kit.has_node("InHand"), "the patrol leaves a braking spot")
	# The notification is no longer true after a fresh hit.
	kit._cooldown_timer = 0.01
	GameManager.player_hp = 42
	await _frames(4)
	_press_interact()
	_expect(kit._recovery_feedback > 0, "healing was acknowledged")
	GameManager.player_hp -= 2
	await _frames(4)
	_expect(not kit.can_focus() and kit.prompt_label.text.is_empty(), "damage clears obsolete recovery text")


func _circuit() -> void:
	var lower := _map.get_node("StartDescentCableWinch") as WorldInteraction
	var upper := _map.get_node("CrestCableWinch") as WorldInteraction
	await _stop(9835, -11173)
	_expect(InteractionFocus.focused == upper, "the summit handle has its own reach")
	_press_interact()
	await _frames(15)
	_expect(_rider.work_grip("haul").is_finite() and lower.is_completed(), "pull once to release both")
	var bell := _map.get_node("CrestLine")._bell as Sprite2D
	_press_interact()
	var swing := Vector2.ZERO
	for tick in 38:
		await get_tree().physics_frame
		swing.x = minf(swing.x, bell.rotation)
		swing.y = maxf(swing.y, bell.rotation)
	_expect(GameManager.current_room_id == "rescue_crown_roost" and not _rider.is_traversing_depth(),
			"the adjacent downhill passage needs a deliberate step")
	_expect(not GameManager.has_story_flag(GameManager.HOME_COMPASS), "the prize stays on its stand")
	_expect(swing.x < -0.19 and swing.y > 0.29, "the signal swings to both sides")
	_expect(SaveSystem.read_slot(SaveSystem.active_slot).story_flags.get(Cable.SUMMIT, false), "commit before the ring ends")
