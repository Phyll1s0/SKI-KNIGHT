extends "res://tests/RidgeRide.gd"

const Wave := preload("res://scripts/patrol/SluiceReturn.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const School := preload("res://scripts/patrol/CharRun.gd")
const Mail := preload("res://scripts/patrol/FirstDelivery.gd")
var _pad := false
var _wave: Wave


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	await _load_hill("RimeWorks")
	await _arrive("horsehead", 10010)
	_wave = _map.active.get_node("SluiceReturn")
	_expect(not _wave.visible and not Wave.carries_reply(), "no water on the first visit")
	GameManager.set_story_flag("rime_gauge")
	GameManager.set_story_flag("rime_inlet")
	_expect(_wave.visible and not Wave.carries_reply(), "the return is open without a side quest")
	await _coast(7380, true)
	_expect(not GameManager.has_story_flag(Wave.DRIVE) and _on(_room.ground), "lower road remains playable")
	await _leave_hill()
	var original := SaveSystem.capture_progress().duplicate(true)
	await _from_below(original)
	for path in ["no cut", "reverse", "brake", "passage", "letter", "trout", "coat", "at wheel"]:
		SaveSystem.apply_progress(original.duplicate(true), true)
		_pad = path in ["reverse", "trout", "coat", "at wheel"]
		if path == "coat":
			GameManager.set_story_flag(Gifts.FLOAT_RING.part)
			GameManager.set_story_flag(Gifts.FLOAT_RING.service)
			_expect(not Wave.carries_reply(), "a folded coat cannot lend a step")
			EquipmentManager.equip(EquipmentManager.Slot.SUIT)
		else:
			GameManager.set_story_flag(School.Link.MARK if path == "trout" else Mail.REPLY)
		await _load_hill("RimeWorks")
		await _arrive("horsehead", 10010)
		_wave = _map.active.get_node("SluiceReturn")
		_expect(Wave.carries_reply() and not _wave._opened, path + " ready")
		await _cross(path)
		await _leave_hill()
		if path in ["letter", "trout", "coat"]:
			var camp := GameManager.respawn_position
			SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
			_expect(GameManager.has_story_flag(Wave.DRIVE) and GameManager.respawn_position.distance_to(camp) < 2,
					path + " valve and camp persisted")
			await _load_hill("RimeWorks")
			await _arrive("horsehead", 10010)
			_wave = _map.active.get_node("SluiceReturn")
			_expect(_wave._opened and not _wave._surf, path + " calm on reload")
			await _on_snow(_room.run.banks[0], camp.x - _room.origin.x)
			_expect(_foot().distance_to(camp - _room.origin + BOOTS) < 10, path + " return on the upper bank")
			await _leave_hill()
	for failure in failures: print("SLUICE_RETURN_FAIL ", failure)
	if failures.is_empty(): print("SLUICE_RETURN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _from_below(original: Dictionary) -> void:
	for trial in ["stay", "let go", "tap", "hurt", "back", "passage", "pause", "jump", "at ring", "incoming"]:
		SaveSystem.apply_progress(original.duplicate(true), true)
		await _load_hill("RimeWorks")
		await _arrive("horsehead", 10010)
		_wave = _map.active.get_node("SluiceReturn")
		await _rope_trial(trial)
		await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	var camp := GameManager.respawn_position
	SceneManager.redirect_to(GameManager.respawn_scene, SceneManager.SAVE_RESPAWN_POINT)
	await _load_hill("RimeWorks")
	await _frames(80)
	_room = _map.book.routes.horsehead
	_expect(_map.active.route.id == "horsehead" and _on(_room.ground)
			and _rider.global_position.distance_to(camp) < 8 and absf(_rider.velocity.x) < 2,
			"start on the lower floor, parked under the same wheel " + str(_rider.global_position - camp))
	_expect(_map.active.get_node("SluiceReturn")._opened and not _map.active.get_node("SluiceReturn/ValvePull").visible,
			"the saved wheel runs without offering the cord again")
	await _leave_hill()
	SceneManager.redirect_to("", "")


# All three approaches share one wheel. A pull from the snow should
# require contact as well as a held button and a deliberate left stroke.
func _rope_trial(trial: String) -> void:
	var rope = _wave.get_node("ValvePull")
	var done := trial in ["at ring", "incoming"]
	_pad = trial in ["incoming", "let go", "back", "tap"]
	if trial == "stay":
		await _on_snow(_room.ground, Wave.WHEEL)
		Input.action_press("brake")
		_press(KEY_F, true)
		await _frames(60)
		_expect(rope._held and not _wave._opened, "no pull at rest")
	else:
		await _on_snow(_room.ground, 8195)
		_press(KEY_A, true)
		var held := false
		var grabbed := false
		var limit := 7480 if trial == "at ring" else 7820
		for i in 480:
			await _frames(1)
			if not held and _foot().x < limit:
				held = true
				_press(KEY_F, true)
			if held and trial == "tap" and _foot().x < 7730 and Input.is_action_pressed("interact"):
				_press(KEY_F, false)
			if rope._held and not grabbed:
				grabbed = true
				_expect(absf(_foot().x - Wave.WHEEL) < 111, trial + " catches only under the wheel")
			if grabbed and rope._load > 0.2 and not done:
				match trial:
					"let go": _press(KEY_F, false)
					"back":
						_press(KEY_A, false)
						Input.action_press("move_right")
					"jump": _press(KEY_SPACE, true)
					"hurt": _rider.take_damage(3, Vector2.ZERO, "valve test")
					"passage": _rider.travel_rescue_passage(_rider.global_position)
					"pause":
						_press(KEY_M, true)
						await _frames(3)
						_press(KEY_M, false)
						_expect(get_tree().paused and not rope._held, "opening the map releases the rope")
						_press(KEY_M, true)
						await _frames(3)
						_press(KEY_M, false)
						_expect(not get_tree().paused, "back on snow")
				await _frames(34)
				break
			if _wave._opened or _foot().x < 7130: break
		_expect(grabbed == (trial != "tap"), trial + " requires a continuous grip")
		_expect(not rope._held and not rope._armed, trial + " disengaged")
		_expect(_wave._opened == done and GameManager.has_story_flag(Wave.DRIVE) == done, trial + " opened only by pulling")
	for code in TRAIL_KEYS: _press(code, false)
	_release()
	await _frames(4)
	if done:
		var camp: Vector2 = GameManager.respawn_position - _room.origin
		var data := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(data.story_flags.get(Wave.DRIVE, false) and _on(_room.ground)
				and absf(camp.y + 26 - Land.foot(_room.ground, camp.x).y) < 1,
				trial + " opens the same valve and saves on the snow")
	else:
		_expect(not GameManager.has_story_flag(Wave.DRIVE) and not rope._held, trial + " never opens on cancel")


func _press(code: Key, down: bool) -> void:
	_ski_input(code, down, _pad)


func _cross(path: String) -> void:
	var hp: int = _rider.hp
	var leap := false
	var led := false
	var blade := false
	var landed := false
	var broke := false
	var surfed := false
	_press(KEY_A, true)
	for tick in 530:
		await get_tree().physics_frame
		var at := _foot()
		if at.x < 9560 and not leap:
			leap = true
			_press(KEY_SPACE, true)
		if _wave._leap > 0: led = true
		if led and _rider.is_on_floor() and not landed and _on(_room.run.banks[1]):
			landed = true
			_press(KEY_SPACE, false)
		if at.x < (7595 if path == "at wheel" else 8780) and not blade and path != "no cut":
			if path == "at wheel":
				var mark := _wave.crossing(_rider.global_position + BOOTS)
				_expect(mark.get("kind") == "press" and mark.get("action") == "attack", "strike a dry wheel on the bridge")
			blade = true
			_press(KEY_J, true)
		if _wave._surf and not surfed:
			surfed = true
			if path in ["brake", "reverse", "passage"]:
				_press(KEY_A, false)
				_press(KEY_J, false)
				if path == "passage":
					await _arrive("horsehead", 10010)
				else:
					Input.action_press("brake" if path == "brake" else "move_right")
				await _frames(24)
				broke = not _wave._surf
				break
		if at.x < 7240 or GameManager.has_story_flag(Wave.DRIVE):
			break
	for code in TRAIL_KEYS: _press(code, false)
	_release()
	_expect(led and landed, path + " leap to the float")
	_expect(surfed == (path not in ["no cut", "at wheel"]), path + " only a real slash launches")
	if path in ["brake", "reverse", "passage"]:
		_expect(broke, path + " released the wave")
	var win := path in ["letter", "trout", "coat", "at wheel"]
	_expect(_wave._opened == win and GameManager.has_story_flag(Wave.DRIVE) == win, path + " actual valve")
	if win:
		_expect(_on(_room.run.banks[0]) and absf(_foot().x - Wave.WHEEL) < (130 if path == "at wheel" else 100) and hp == _rider.hp,
				path + " reach the wheel safely")
