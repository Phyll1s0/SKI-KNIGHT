extends "res://tests/FirstAscentAudit.gd"

# Take the optional bell route, then coast to the bottom of the pass.
# The trap must be visible before the lip, and still bite if we never jump.
func _run() -> void:
	if not await _start_journey(): return
	_expect(not rider.snow_underfoot, "no spray on the cabin floor")
	await _frames(110)
	_expect(InteractionFocus.idle_caption == "移动", "wait for the skier before offering movement")
	if not await _cross_pass("EndingVillage"): return
	_expect(rider.position.x < -900, "the cabin opens onto the west shelf")
	_hold([KEY_D])
	var prompt := InteractionFocus.caption
	var toy := rider.get_parent().get_node("ParcelSled")
	var passed_toy := false
	for frame in 92:
		await _frames(1)
		if rider.position.x < -857.0: continue
		if rider.position.x > -468.0: break
		passed_toy = passed_toy or InteractionFocus.focused == toy
		_expect(prompt.visible and prompt.text == "刹车" and prompt.binding == KeybindManager.get_prompt_text("brake"),
				"the brake cue stays up from the cabin through the child's sled")
	_expect(passed_toy, "the note stays within reach during the lesson")
	for frame in 64:
		if rider.position.x >= -260.0: break
		await _frames(1)
	_expect(rider.position.x < -220.0 and prompt.visible and prompt.text == "跳跃"
		and prompt.binding == KeybindManager.get_prompt_text("jump"), "see the jump key before the stall")
	await _stop_at(0)
	_expect(InteractionFocus.idle_caption == "跳跃", "jump at the woodpile")
	for x in [212, 552]:
		_hold([KEY_D, KEY_SPACE])
		await _frames(25)
		await _stop_at(x)
		print("VILLAGE_STEP ", rider.position)
		_expect(rider.position.y < 585, "land above street level")
	await _stop_at(685)
	_expect(InteractionFocus.idle_caption == "挥剑", "blade near the bell")
	var village := rider.get_parent()
	var bell = village.get_node("AnswerBell")
	_expect(not bell.get_node("AnimationPlayer").is_playing() and is_zero_approx(bell.swing),
			"the village waits for the first cut")
	_hold([KEY_D, KEY_J])
	await _frames(4)
	_hold([KEY_S])
	# A single sample can coincide with the rope passing through vertical.
	# Catch the first swing and its return on the same trip to the pass.
	var high := 0.0
	var low := 0.0
	for tick in 36:
		await _frames(1)
		high = maxf(high, bell.swing)
		low = minf(low, bell.swing)
	_expect(high > 0.4 and low < -0.18, "the blade sets the bell swinging in both directions")
	await _frames(44)
	_expect(is_zero_approx(bell.swing), "the practice bell settles")
	for lamp in village.get_node("VillageSignalWire").get_children():
		_expect(not lamp.lit and lamp.modulate == Color.WHITE, "practice leaves no station lit")
	_expect(GameManager.has_story_flag("first_village_chime"), "answer the practice bell")
	_expect(not GameManager.has_story_flag("home_bell_answered") and not StoryLogManager.is_read("rescue_village_reply"), "leave the homecoming intact")
	if not await _cross_pass("TestMap"): return
	var map := rider.get_parent()
	var cam := rider.get_node("Camera2D") as Camera2D
	var trap := map.get_node("GorgeRime") as Area2D
	_expect(rider.snow_underfoot, "snow resumes outside")
	_expect(absf(cam.get_screen_center_position().x - rider.position.x) < 200, "start in sight of the village")
	for id in ["MailLift", "ParcelHoist", "LastPost/MailSling", "LastPost/ClockSling", "LastPost/DispatchSling"]:
		var car = map.get_node(id)
		_expect(car._shaft == car.get_node("LiftTrack"), id + " winds in the line")
		_expect(car.modulate.a == 1.0 and car._spill.enabled == car.is_active(), id + " lamp shows power")
	var post = map.get_node("LastPost")
	var last_hook := 0.0
	for bag in post.packed:
		var hook: Vector2 = post.to_local(bag.global_position)
		_expect(hook.x > last_hook + 44.0 and hook.x < 6560 and absf(hook.y - 332.5) < 2.0,
				"the sorting rack has four spaced hooks: " + str(hook))
		last_hook = hook.x
	var checked_close := false
	var saved := 0
	var braking := 0
	var seen := 0
	var previous := GameManager.player_hp
	_hold([KEY_D])
	for frame in 2400:
		await _frames(1)
		if rider.position.x > 4740: break
		var cue := InteractionFocus.caption
		if cue.visible and cue.text == "已存档" and rider.position.x < 1400.0:
			saved += 1
			_expect(cue.binding.is_empty(), "do not offer rest while leaving the camp")
		if cue.visible and cue.text == "刹车" and rider.position.x > 2600.0:
			if braking == 0:
				var guard := map.get_node("Enemy5") as Node2D
				var right := cam.get_screen_center_position().x + cam.get_viewport_rect().size.x / (2.0 * cam.zoom.x)
				_expect(right >= guard.global_position.x + 32.0, "the soldier is in frame at the first brake cue")
			braking += 1
			_expect(cue.binding == KeybindManager.get_prompt_text("brake"), "use the assigned brake")
		if not checked_close and rider.position.x > 745.0:
			checked_close = true
			_check_last_turn()
		var center := cam.get_screen_center_position()
		var half := cam.get_viewport_rect().size / (cam.zoom * 2.0)
		var distance := (trap.position - center).abs()
		if distance.x + 56 <= half.x and distance.y + 14 <= half.y:
			seen += 1
		else:
			seen = 0
		if rider.position.x > 4480 and GameManager.player_hp < previous:
			break
		previous = GameManager.player_hp
	_hold([])
	_expect(checked_close, "coast past the first camp")
	_expect(braking >= 30 and InteractionFocus.idle_caption.is_empty(), "see the brake before the guard and clear it on the far side")
	_expect(saved >= 60 and saved <= 85, "read the save on a fast pass: " + str(saved))
	_expect(previous - GameManager.player_hp == trap.damage, "the no-jump line still catches the rime")
	var lead := seen - 1 # Don't count the tick on which damage landed.
	_expect(lead >= 60, "one second to read the ice before contact: " + str(lead))
	print("GORGE_VIEW ", lead, " frames")
	var caught := false
	var landed := false
	var draft = map.get_node("GorgeRecoveryGust")
	_expect(draft.has_node("WindSilk"), "a pennant at the foot of the recovery updraft")
	for frame in 180:
		await _frames(1)
		if draft._bodies.has(rider): caught = true
		if caught and rider.is_on_floor() and rider.position.x > 4762 and rider.position.y < 650:
			landed = true
			break
	_expect(landed, "release after the ice to reach the eastern shelf")
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("FIRST_LIGHT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

# Use the real, unsaved trail between the camp and the first inscription.
func _check_last_turn() -> void:
	_expect(get_tree().root.close_requested.is_connected(SaveSystem._flush_survey_on_close),
		"desktop close flushes the last stretch of snow")
	var before := SaveSystem._read_slot()
	SaveSystem._flush_survey_on_close()
	var after := SaveSystem._read_slot()
	_expect(before.charted_tracks != after.charted_tracks and after.charted_tracks ==
		JSON.parse_string(JSON.stringify(GameManager.charted_tracks)), "keep the last turns on the map")
	before.erase("charted_tracks")
	after.erase("charted_tracks")
	_expect(before == after, "retain the exact camp status and rewards")
