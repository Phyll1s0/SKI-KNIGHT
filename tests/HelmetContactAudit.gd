extends "res://tests/BladeAudit.gd"

# A flat run isolates the two damage sources. The same approach must cost a
# sentry one sword hit, even if the rider crosses helmet range while drawing.
var _swings := 0


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	var ground := StaticBody2D.new()
	var line := CollisionPolygon2D.new()
	line.polygon = PackedVector2Array([Vector2(0,400), Vector2(2100,400), Vector2(2100,550), Vector2(0,550)])
	ground.add_child(line)
	add_child(ground)
	EquipmentManager.ensure_departure_goggles()
	rider = preload("res://scenes/player/Player.tscn").instantiate()
	rider.position = Vector2(900,366)
	add_child(rider)
	rider.attack_performed.connect(func(_point, _flow): _swings += 1)
	await _frames(30)
	for direction: int in [1, -1]:
		for offset: int in [54, 93]:
			var plain := await _pass(direction, offset, false, true)
			var helmet := await _pass(direction, offset, true, true)
			_expect(plain > 0 and plain == helmet,
				"one forward cut at %d/%d, helmet on or off (%d/%d)" % [direction, offset, plain, helmet])
		_expect(await _pass(direction, 54, false, false) == 0, "no unarmed contact damage")
		var charge := await _pass(direction, 54, true, false)
		_expect(charge > 0, "a free run still uses the helmet")
		_expect(await _pass(direction, 54, true, false, true) == charge, "a held attack cannot disable the helmet")
		await _charge_then_cut(direction)
	await _return_cut()
	await _frames(56)
	rider.free()
	ground.free()
	for reason in failures: push_error(reason)
	if failures.is_empty(): print("HELMET_CONTACT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _press_sword(pad: bool, down: bool) -> void:
	if pad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		button.pressed = down
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_J
		key.physical_keycode = KEY_J
		key.pressed = down
		Input.parse_input_event(key)
	Input.flush_buffered_events()


func _reset(direction: int, helmet: bool) -> void:
	GameManager.heal(999)
	EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET] = int(helmet)
	rider.travel_rescue_passage(Vector2(900,370))
	rider.face_passage_exit(direction < 0)
	await _frames(43)


func _pass(direction: int, offset: int, helmet: bool, cut: bool, held := false) -> int:
	await _reset(direction, helmet)
	if held:
		_press_sword(direction < 0, true)
		await _frames(50)
	var target = _actor("IceTurret", offset * direction)
	await _frames(2)
	var hp: int = target.hp
	var hits := 0
	var last := hp
	_swings = 0
	rider.velocity.x = direction * 580
	var ski := "move_right" if direction > 0 else "move_left"
	Input.action_press(ski)
	if cut: _press_sword(direction < 0, true)
	for tick in 30:
		await _frames(1)
		if cut and tick == 3: _press_sword(direction < 0, false)
		if last != target.hp:
			hits += 1
			last = target.hp
	if held: _press_sword(direction < 0, false)
	Input.action_release(ski)
	_expect(_swings == int(cut) and hits == int(cut or helmet),
		"damage events for one pass " + str([direction, offset, helmet, cut, held, _swings, hits, hp - last]))
	target.free()
	return hp - last


func _charge_then_cut(direction: int) -> void:
	await _reset(direction, true)
	var near = _actor("IceTurret", 95 * direction)
	var far = _actor("IceTurret", 168 * direction)
	await _frames(2)
	var hp: int = near.hp
	var other: int = far.hp
	var ski := "move_right" if direction > 0 else "move_left"
	rider.velocity.x = direction * 580
	Input.action_press(ski)
	for tick in 14:
		await _frames(1)
		if near.hp < hp: break
	var ram: int = near.hp
	_expect(ram < hp and far.hp == other, "only the first guard catches the helmet")
	_press_sword(direction < 0, true)
	await _frames(4)
	_press_sword(direction < 0, false)
	await _frames(11)
	Input.action_release(ski)
	_expect(near.hp == ram and far.hp < other, "the late cut still reaches the next guard")
	far.free()
	await _frames(39)
	rider.travel_rescue_passage(near.global_position + Vector2(70 * direction, 0))
	rider.face_passage_exit(direction > 0)
	await _frames(8)
	_press_sword(direction < 0, true)
	await _frames(4)
	_press_sword(direction < 0, false)
	await _frames(13)
	_expect(near.hp < ram, "a new uphill cut after helmet contact")
	near.free()


func _return_cut() -> void:
	await _reset(1, true)
	var sentry = _actor("GlacierGuard", 65)
	var hp: int = sentry.hp
	_press_sword(false, true)
	await _frames(10)
	_press_sword(false, false)
	var after: int = sentry.hp
	await _frames(40)
	rider.travel_rescue_passage(sentry.position + Vector2(67,0))
	rider.face_passage_exit(true)
	await _frames(6)
	_press_sword(true, true)
	await _frames(10)
	_press_sword(true, false)
	_expect(after < hp and sentry.hp < after, "a new cut on the way back hits the same guard")
	sentry.free()
