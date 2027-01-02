extends "res://tests/RidgeRide.gd"

const School := preload("res://scripts/patrol/CharRun.gd")
const Link := School.Link
const Gifts := School.Gifts
const Return := preload("res://scripts/patrol/Upstream.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	await _camp()
	var before := SaveSystem.capture_progress().duplicate(true)
	for trip in [[false, true], [true, true], [true, false]]:
		SaveSystem.apply_progress(before.duplicate(true), true)
		await _load_hill("RimeWorks")
		await _inlet(trip[0], trip[1])
		await _leave_hill()
	SaveSystem.apply_progress(before, true)
	await _load_hill("RimeWorks")
	await _tide(false)
	await _midstream_save()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("RimeWorks")
	_expect(not GameManager.has_story_flag(Link.MARK), "the cut alone cannot rescue the char")
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	for key in Link.BANKS:
		await _pass(key)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("RimeWorks")
	await _tide(true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SPRING_LINK_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


# A cut used to send the rider over the main door and onto a distant
# optional bank. Both the fish and the skier must reach the near shore.
func _inlet(pad: bool, cut: bool) -> void:
	GameManager.set_story_flag(Link.MARK, false)
	await _arrive("rime_tail", 428)
	var gate: Node = _map.active.get_node("Door_lamp_horsehead")
	var cues := ["向右跳上冰台", "挥剑割绳", gate.prompt_label.text]
	var keys := [KEY_SPACE, KEY_J, KEY_F]
	var waits := [37, 34, 25] if pad else [0, 0, 0]
	var next := 0
	var press := -1
	var release := -1
	_ski_input(KEY_D, true, pad)
	for tick in 665:
		await _frames(1)
		if release == tick: _ski_input(keys[next - 1], false, pad)
		if next == 3: break
		var cue := InteractionFocus.caption
		if press < 0 and cues[next] in cue.text and not cue.binding.is_empty():
			press = tick + waits[next]
		if press != tick: continue
		if next == 1 and not cut:
			next = 2
			press = -1
			continue
		_ski_input(keys[next], true, pad)
		release = tick + 4
		press = -1
		next += 1
	_ski_input(KEY_D, false, pad)
	_ski_input(KEY_F, false, pad)
	Input.action_press("brake")
	await _frames(106)
	_release()
	_expect(next == 3 and _rider.is_on_floor() and _map.active.route.id == "horsehead"
			and InteractionFocus.focused == _map.active.gates.get("lamp_rime_tail"),
			"enter the tower after riding the shelf " + str([pad, cut]))
	var flags: Dictionary = SaveSystem.read_slot(SaveSystem.active_slot).story_flags
	_expect(GameManager.has_story_flag(Link.MARK) == cut and flags.get(Link.MARK, false) == cut,
			"crossing with the fish awards the rescue " + str([pad, cut]))


func _midstream_save() -> void:
	await _arrive("rime_tail", School.PASSES.rime_tail[0])
	var pool: School = _map.active.get_node("CharRun")
	var race := pool._link
	await _on_snow(pool._roof, pool._rim.x - 72)
	Input.action_press("brake")
	await _swing(1)
	_release()
	await _coast(race._lip.lerp(race._far, 0.42).x)
	Input.action_press("brake")
	await _frames(40)
	_expect(_on(race._channel) and race._bridge.visible, "stand on a real stream")
	_expect(SaveSystem.save(), "save on the stream")
	_release()


func _pass(key: String) -> void:
	GameManager.set_story_flag(Link.MARK, false)
	var plan: Array = School.PASSES[key]
	var way: int = plan[1]
	var action := "move_right" if way > 0 else "move_left"
	await _arrive(key, plan[0] - 370 * way)
	var pool: School = _map.active.get_node("CharRun")
	var race := pool._link
	var middle := race._bridge.to_global(race._lip.lerp(race._far, 0.5))
	_expect(not race._bridge.visible, key + " no stored current")
	_mapped_floor(_map, key, middle, false, key + " start with open water")
	_rider.velocity.x = way * 583
	await _coast(plan[0] + 108 * way)
	Input.action_press(action)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _land()
	_expect(_on(pool._roof), key + " tap late without sailing past the ring")
	_expect(Gifts.hint(Gifts.FLOAT_RING).contains("圈"), key + " kit points to the next cut")
	await _coast(pool._rim.x - way * 44)
	Input.action_press(action)
	Input.action_press("attack")
	await _frames(10)
	Input.action_release("attack")
	_expect(race._bridge.visible and not GameManager.has_story_flag(Link.MARK), key + " spring answers a moving cut")
	_mapped_floor(_map, key, middle, true, key + " live current")
	await _coast(race._lip.lerp(race._far, 0.36).x)
	Input.action_press("brake")
	await _frames(370)
	_expect(_on(race._channel), key + " wait out the spray without falling")
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	await _frames(85)
	_expect(_on(race._channel) and race._bridge.visible, key + " a hop on the water keeps its support")
	_release()
	await _coast(race._far.x + way * 85)
	await _frames(3)
	_expect(GameManager.has_story_flag(Link.MARK) and _on(race._bank), key + " carry the fish to shore")
	_expect(_rider.hp == GameManager.player_max_hp, key + " safe on the second rail")
	_mapped_floor(_map, key, middle, false, key + " drain behind the skis")


# Follow the same on-screen invitations a new rider sees. The fire may be
# skipped. In particular neither a jump nor leaning on the pan pulls a lever.
func _camp() -> void:
	var before := SaveSystem.capture_progress().duplicate(true)
	EquipmentManager.ensure_departure_goggles()
	GameManager.set_story_flag("post_sled_away")
	GameManager.set_story_flag("winter_patrol")
	var at_camp := SaveSystem.capture_progress().duplicate(true)
	for trip in [[0, false], [1, true], [2, false], [3, true], [4, false], [4, true]]:
		SaveSystem.apply_progress(at_camp.duplicate(true), true)
		await _load_hill("GlacierMaze")
		await _follow_camp(trip[0], trip[1])
		await _leave_hill()
	SaveSystem.apply_progress(before, true)


func _follow_camp(actions: int, pad: bool) -> void:
	var works := _map.get_node("Weighhouse")
	var beam := works.get_node("ReleaseBeam")
	var fire := _map.get_node("LightMeltCampBeacon")
	var cues := [fire.prompt_action_text, "金鳟", beam.prompt_action_text, "向右跳上送橇道"]
	var keys := [KEY_F, KEY_SPACE, KEY_F, KEY_SPACE]
	var stages := 0
	var armed := -1
	var held := -1
	var pan := false
	var upper := false
	var delay := [35, 30, 34, 25] if pad else [10, 8, 13, 9]
	_rider.travel_rescue_passage(Vector2(242,844))
	Input.action_press("brake")
	await _frames(28)
	Input.action_release("brake")
	_ski_input(KEY_D, true, pad)
	for tick in 490:
		await _frames(1)
		var foot := _rider.global_position + BOOTS
		if _rider.is_on_floor():
			pan = pan or works.on_pan(foot)
			upper = upper or foot.x > 1660 and foot.y < 595
		if tick == held: _ski_input(keys[stages - 1], false, pad)
		if stages < actions:
			var caption := InteractionFocus.caption
			if armed < 0 and cues[stages] in caption.text and not caption.binding.is_empty():
				armed = tick + delay[stages]
			if armed == tick:
				_ski_input(keys[stages], true, pad)
				held = tick + 3
				stages += 1
				armed = -1
		if foot.x > 2010 and _rider.is_on_floor(): break
	_ski_input(KEY_D, false, pad)
	_ski_input(KEY_F, false, pad)
	_ski_input(KEY_SPACE, false, pad)
	var report := "camp actions %d/%d pad=%s" % [stages, actions, pad]
	_expect(_rider.position.x > 2010 and stages == actions, "follow visible cues " + report)
	_expect(fire.is_completed() == (actions >= 1) and pan == (actions >= 2), "fish takeoff " + report)
	_expect(beam.is_completed() == (actions >= 3) and upper == (actions == 4), "reach chosen deck " + report)
	_expect(not GameManager.is_room_discovered(_map.scene_file_path, "weigh_west_flume"), "no phantom deck " + report)
	if actions >= 2: _expect(GameManager.player_hp == GameManager.player_max_hp, "clear the cat " + report)


func _tide(friend: bool) -> void:
	for way in [-1, 1]:
		var x: float = School.UNDER.high_tide
		await _arrive("high_tide", x - way * 352)
		var run: Return = _map.active.get_node("CharRun/Upstream")
		await _coast(x - way * 97)
		Input.action_press("move_right" if way > 0 else "move_left")
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump")
		_expect((run._air > 0.0) == friend, "only a rescued fish answers a tap")
		await _land()
		_expect(_on(_room.ground) != friend, "meet the same fish on the next visit")
		if friend:
			_expect(_foot().distance_to(run._banks[1 if way > 0 else 0]) < 73, "choose either bank")
		_expect(not GameManager.has_story_flag(Gifts.OUTLET), "the sluice still needs its own work")
