extends "res://tests/RidgeRide.gd"

const Delivery := preload("res://scripts/patrol/FirstDelivery.gd")
const Harness := preload("res://scripts/patrol/MailHarness.gd")
const Guide := preload("res://scripts/systems/AscentGuide.gd")
var clerk: Delivery


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	GameManager.set_story_flag("post_sled_runner")
	await _load_hill("ForestPost")
	await _arrive("post_yard", 11215)
	_press_interact()
	await _frames(24)
	_expect(GameManager.has_story_flag("post_sled_away") and _map.active.harness != null, "hitched in the yard")
	if _map.active.harness:
		await _tow(_map.active.dispatch)
	await _on_snow(_room.ground, 15460)
	_press_interact()
	await _frames(114)
	_expect(_map.active.route.id == "white_mail" and Delivery.underway(), "tow through the actual door")
	if _map.active.route.id == "white_mail" and Delivery.underway():
		var travel := SaveSystem.capture_progress().duplicate(true)
		_room = _map.active.route
		clerk = _map.active.get_node("Postmistress")
		_expect(clerk._rope != null and not clerk._relay.visible, "one sledge")
		await _tow(clerk._wagon)
		# The player can double back past the entrance, not just within
		# the short mail run. The rope must not go missing on the old road.
		await _coast(17010, true)
		_expect(clerk._rope.visible and absf(_foot().x - clerk._wagon.position.x) <= Harness.REACH + 9,
				"rope through the return")
		await _on_snow(_room.ground, clerk.position.x - 119)
		await _frames(18)
		var left := clerk._wagon.position
		var before := GameManager.gold
		_press_interact()
		await _frames(8)
		_expect(not Delivery.underway() and clerk._relay.visible and clerk._rope == null, "manual handover")
		_expect(absf(left.x - clerk._relay.position.x) < 4 and not GameManager.has_story_flag(Delivery.REPLY),
				"keep the runners still without a letter")
		_press_interact()
		await _frames(19)
		_expect(GameManager.gold == before, "no extra payout on repeated dialogue")
		await _leave_hill()
		for jump in [false, true]:
			SaveSystem.apply_progress(travel.duplicate(true), true)
			await _load_hill("ForestPost")
			await _arrive("white_mail", 17960)
			clerk = _map.active.get_node("Postmistress")
			await _ride(jump)
			await _leave_hill()
		SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
		await _load_hill("ForestPost")
		await _arrive("white_mail", 21315)
		clerk = _map.active.get_node("Postmistress")
		_expect(not clerk._rope and clerk._relay.visible and not clerk._envelope.visible, "handed over after reload")
		_expect(Guide.ridge(_map, _rider.global_position).get("key") == "east", "ready to leave")
		await _leave_hill()

		# An earlier swallow stamp also pays for a reply on the low run.
		SaveSystem.apply_progress(travel.duplicate(true), true)
		GameManager.set_story_flag("post_swallow_fir_line")
		await _load_hill("ForestPost")
		await _arrive("white_mail", 17960)
		clerk = _map.active.get_node("Postmistress")
		_expect(clerk._envelope.visible, "bridge remains open before handing over the earlier stamp")
		await _on_snow(_room.ground, clerk.position.x - 119)
		await _frames(18)
		_press_interact()
		await _frames(8)
		_expect(GameManager.has_story_flag(Delivery.REPLY) and not GameManager.has_story_flag(Delivery.HIGH),
				"earlier stamp delivers a reply without claiming the upper bridge")
		_expect(not clerk._envelope.visible, "retire the letter after the low delivery")
		await _leave_hill()
		SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
		await _load_hill("ForestPost")
		await _arrive("white_mail", 17960)
		clerk = _map.active.get_node("Postmistress")
		_expect(not clerk._envelope.visible and not clerk._rope, "no duplicate errand after reloading a stamped delivery")
	await _leave_hill()
	for issue in failures: print("DELIVERY_FAIL ", issue)
	if failures.is_empty(): print("FIRST_DELIVERY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _tow(wagon: Sprite2D) -> void:
	var stopped := wagon.position
	Input.action_press("brake")
	await _frames(108)
	_expect(wagon.position.distance_to(stopped) < 1.0, "no self-propulsion")
	_release()
	await _coast(stopped.x + 676, true)
	var forward := wagon.position.x
	_expect(forward > stopped.x + 300, "tension")
	await _coast(forward - 525, true)
	_expect(wagon.position.x < forward - 175, "opposite hook")
	Input.action_press("brake")
	await _frames(30)
	var parked := wagon.position.x
	var skier := _foot()
	await _frames(70)
	_expect(_foot().distance_to(skier) < 2 and absf(wagon.position.x - parked) < 2, _room.id + " halted together")
	_release()


func _ride(high: bool) -> void:
	var jumps := [18437, 19487] if high else []
	var flight := 0
	var tracked := [false, false]
	var bridge := 0
	var gap := 0
	var previous := clerk._wagon.position
	var latched := true
	var carried := false
	_rider.velocity.x = 576
	Input.action_press("move_right")
	for tick in 880:
		await get_tree().physics_frame
		if not Delivery.underway(): break
		var foot := _foot()
		var cue := InteractionFocus.caption
		if cue.text == "按住跳上断桥取信" and cue.binding.is_empty(): bridge += 1
		if cue.text == "按住跳过桥缝" and cue.binding.is_empty(): gap += 1
		var wagon := clerk._wagon.position
		latched = latched and absf(wagon.x - foot.x) <= Harness.REACH + 14 and clerk._rope.visible
		carried = carried or wagon.x - previous.x > 3
		previous = wagon
		for i in 2:
			var deck: PackedVector2Array = _room.run.banks[i]
			if wagon.x > deck[0].x and wagon.x < deck[-1].x and absf(wagon.y - Land.foot(deck, wagon.x).y) < 9:
				tracked[i] = true
		if flight > 0:
			flight -= 1
			if flight == 0: Input.action_release("jump")
		elif not jumps.is_empty() and foot.x > jumps.front() and _rider.is_on_floor():
			jumps.pop_front()
			Input.action_press("jump")
			flight = 55
	_release()
	await _frames(5)
	var flags: Dictionary = SaveSystem.read_slot(SaveSystem.active_slot).story_flags
	_expect(bridge >= 28 and (gap >= 13 if high else gap == 0), "only the bridge route suggests a second jump")
	_expect(latched and carried and tracked == [high, high], "same trail as skier " + str(high))
	_expect(flags.get("post_sled_delivered", false) and clerk._relay.visible, "auto catch when sliding past")
	_expect(flags.get(Delivery.HIGH, false) == high and flags.get(Delivery.REPLY, false) == high,
			"receipt only for a letter that was actually carried")
