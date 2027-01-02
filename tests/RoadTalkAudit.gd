extends "res://tests/RidgeRide.gd"


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.input_hints = true
	await _load_hill("ForestPost")
	var talk = _map.get_node("HUD").dialogue
	await _arrive("timber_cut", 4145)
	await _listen(talk, "小狐狸", ["红果", "种子"])
	_expect(not _map.active.get_node("FoxGrove")._fed, "a conversation does not shake the branch")
	await _hear(1)
	await _hear(-1)
	await _turn_away(true)
	await _turn_away(false)
	await _arrive("post_yard", 11215)
	await _listen(talk, "邮橇", ["松木滑木", "滑木匠铺"])
	_expect(not GameManager.has_story_flag("post_sled_away"), "viewing the sled cannot repair it")
	TrailOptions.values.input_hints = false
	await _bend()
	await _arrive("fir_line", 653)
	Input.action_press("move_right")
	var lead := 0
	for tick in 176:
		await _frames(1)
		var caption := InteractionFocus.caption
		if caption.text == "信箱旁起跳，上桥取信" and caption.binding.is_empty(): lead += 1
		if _foot().x > 1700: break
	_expect(lead >= 40, "give the letter a readable approach without turning on extra key tips")
	await _arrive("fir_line", 3240)
	_rider.velocity.x = 605
	Input.action_press("move_right")
	var notice := false
	var use := false
	for i in 102:
		await get_tree().physics_frame
		var cue := InteractionFocus.caption
		if "邮橇分拨场" in cue.text:
			if _foot().x < 3500 and cue.binding.is_empty(): notice = true
			if absf(_foot().x - 3790) < 126 and not cue.binding.is_empty(): use = true
		if _foot().x > 4300: break
	_expect(notice and use and _map.active.route.id == "fir_line", "preview, active prompt and no auto entry")
	await _leave_hill()
	await _saddle()
	await _child_mail()
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("ROAD_TALK_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _child_mail() -> void:
	for delivered in [false, true]:
		if delivered: GameManager.set_story_flag("post_ice_reply")
		await _load_hill("EndingVillage")
		await _bank(-684, 509)
		var sled := _map.get_node("ParcelSled")
		_expect(InteractionFocus.focused == sled and sled.has_node("WhitePostReply") == delivered,
				"the paper bird stays tied to the toy only after the delivery")
		await _listen(_map.get_node("HUD").dialogue, "橇上的纸条",
				["回信", "灯油坡"] if delivered else ["红邮橇", "白信坡"])
		_expect(is_zero_approx(sled.distance) and not GameManager.has_story_flag("post_sled_runner"),
				"looking at the toy never moves or repairs either sled")
		await _leave_hill()


func _bend() -> void:
	await _arrive("timber_cut", 6740)
	_rider.face_passage_exit(false)
	_press_interact()
	await _frames(95)
	_expect(_map.active.route.id == "sled_shop" and _rider._facing == -1
			and _rider.sprite.flip_h, "arrive facing the runner on the left")
	if _map.active.route.id != "sled_shop": return
	_room = _map.active.route
	var gate := _foot()
	Input.action_press("move_right")
	var shown := 0
	for i in 100:
		await _frames(1)
		if InteractionFocus.caption.text == "向左找松木滑木":
			shown += 1
	_expect(shown > 42 and _foot().x > gate.x + 500,
			"let the player explore beyond the door while naming the turn")
	_release()
	await _coast(gate.x - 474, true)
	_expect(InteractionFocus.caption.text != "向左找松木滑木", "no repeated nudge after taking the turn")


func _hear(side: int) -> void:
	var steering := "move_right" if side > 0 else "move_left"
	await _arrive("timber_cut", 4200 - side * 395)
	var talk = _map.get_node("HUD").dialogue
	var target = _map.active.get_node("FoxGrove/FoxDen")
	_rider.velocity.x = 590 * side
	Input.action_press(steering)
	for tick in 87:
		if target.can_focus(): break
		await _frames(1)
	_expect(target.can_focus(), "pass the fox on the run")
	var x := _foot().x
	var speed := absf(_rider.velocity.x)
	_expect(speed > 350, "still skiing when the sign is first reachable")
	_press_interact()
	await _frames(138)
	_expect(talk.visible and "红果" in talk.line.text and absf(_foot().x - x) < 24, "brake for a conversation under held steering")
	if talk.visible:
		_press_interact()
		await _frames(65)
		_expect(talk.visible and "种子" in talk.line.text, "a page turn keeps the brake")
		_press_interact()
		await _frames(74)
		_expect(not talk.visible and (_foot().x - x) * side > 100, "resume the old push after the final page")


func _turn_away(reverse: bool) -> void:
	await _arrive("timber_cut", 4215)
	var talk = _map.get_node("HUD").dialogue
	Input.action_press("move_right")
	await _frames(3)
	_press_interact()
	await _frames(24)
	_expect(talk.visible, "stop to read at the den")
	var start := _foot().x
	Input.action_release("move_right")
	if not reverse: await _frames(5)
	var direction := -1 if reverse else 1
	Input.action_press("move_left" if reverse else "move_right")
	await _frames(89)
	_expect(not talk.visible and (_foot().x - start) * direction > 240,
			"new steering can leave the conversation on either side")


func _saddle() -> void:
	await _load_hill("GlacierMaze")
	var talk = _map.get_node("HUD").dialogue
	var hatch = _map.get_node("SledHatch")
	var post = _map.get_node("PassWatch")
	await _bank(7901, 688)
	_expect(InteractionFocus.focused == hatch and hatch.locked(), "shaft is missing a pin")
	await _listen(talk, "斜井口", ["绞盘销", "红帐篷"])
	_expect(hatch.locked() and not GameManager.has_story_flag("cirque_matches"), "inspecting does not claim the key")
	GameManager.set_story_flag("cirque_matches")
	await _listen(talk, "斜井口", ["火柴", "点火"])
	GameManager.set_story_flag("cirque_burner_lit")
	await _listen(talk, "斜井口", ["气球", "测风所"])
	await _bank(8284, 652)
	_expect(InteractionFocus.focused == post and not post._light.visible, "read the closed pass at the bars")
	await _listen(talk, "东风鞍口", ["木板", "绞盘销"])
	GameManager.set_story_flag("cirque_haul_pin")
	_expect(not hatch.locked(), "pin opens the shaft")
	# A save from before the patrol campaign still goes straight down.
	await _listen(talk, "东风鞍口", ["岚爪", "运药斜井"])
	GameManager.set_story_flag(preload("res://scripts/patrol/PatrolLinks.gd").FRESH)
	await _listen(talk, "东风鞍口", ["分流塔", "斜井"])
	GameManager.set_story_flag("rime_works_passed")
	await _listen(talk, "东风鞍口", ["岚爪", "斜井"])
	GameManager.set_story_flag("boss1_defeated")
	_expect(post._light.visible and post._silk.visible and not post.can_focus(), "only the unlocked gate flies silk")
	await _leave_hill()
	await _load_hill("BlizzardHighlands")
	talk = _map.get_node("HUD").dialogue
	post = _map.get_node("PassWatch")
	var flag = _map.get_node("RunMouth")
	_expect("风轮修院" in flag.prompt_label.text, "first visit names the workshop")
	await _bank(3700, 220)
	_expect(InteractionFocus.focused == post and not post._light.visible, "read the ice door")
	await _listen(talk, "冰窟封门", ["巫师", "风柱"])
	GameManager.set_story_flag("wind_abbey_passed")
	GameManager.set_story_flag("rescue_flag_run_crossed")
	await _listen(talk, "冰窟封门", ["守风台"])
	_expect(not GameManager.has_story_flag("boss2_defeated"), "not a substitute for climbing to the court")
	GameManager.set_story_flag("boss2_defeated")
	_expect(post._light.visible and not post.can_focus(), "clear the lamp after the keeper falls")
	await _leave_hill()
	await _load_hill("BlizzardHighlands")
	_expect("回风旗谷" in _map.get_node("RunMouth").prompt_label.text and _map.get_node("PassWatch")._light.visible,
			"the same flag serves the returner and the open cave keeps its light")
	await _leave_hill()


func _bank(x: float, y: float) -> void:
	Input.action_press("brake")
	_rider.travel_rescue_passage(Vector2(x, y - 27))
	await _frames(31)
	_expect(_rider.is_on_floor(), "approach from the same floor at " + str(x))


func _listen(talk: Control, title: String, clues: Array) -> void:
	Input.action_press("brake")
	await _frames(110)
	_expect(talk.actor == null, "no automatic dialogue at " + title)
	for turn in 2:
		for piece: String in clues:
			_press_interact()
			await _frames(174)
			_expect(talk.visible and talk.speaker.text == title and piece in talk.line.text,
					title + " keeps " + piece + " until another press")
		_press_interact()
		await _frames(28)
		_expect(not talk.visible, title + " dismisses")
	Input.action_release("brake")
