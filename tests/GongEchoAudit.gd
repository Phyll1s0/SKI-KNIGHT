extends "res://tests/RidgeRide.gd"

const Duet := preload("res://scripts/patrol/GongEcho.gd")
const Wheel := Duet.Gifts.WHEEL


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	_expect(Duet._brush(Vector2(-43,-56)) and not Duet._brush(Vector2(-43,-73)), "the ski can clip or clear the rim")
	var gold := GameManager.gold
	var xp := GameManager.player_exp
	await _load_hill("ChimeFault")
	await _interrupted()
	for key in Duet.FORKS:
		await _run_pair(key, 1, 0, false)
		await _run_pair(key, -1, 1, false)
		_expect(not GameManager.has_story_flag(Duet.mark(key)), key + " a single gong has no partner")
		await _run_pair(key, 1, 2, false)
		_expect(GameManager.has_story_flag(Duet.mark(key)), key + " a complete pair carries")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	for key in Duet.FORKS:
		_expect(GameManager.has_story_flag(Duet.mark(key)), key + " duet persists")
		await _run_pair(key, -1, 2, false)
	GameManager.set_story_flag(Wheel.part)
	EquipmentManager.equip(Wheel.slot)
	await _run_pair("hearth_bend", 1, 2, true)
	GameManager.set_story_flag(Wheel.service)
	EquipmentManager.unequip(Wheel.slot)
	await _run_pair("hearth_bend", -1, 2, true)
	EquipmentManager.equip(Wheel.slot)
	await _run_pair("hearth_bend", 1, 2, true)
	await _leave_hill()
	_expect(GameManager.gold == gold and GameManager.player_exp == xp, "the echo cannot collect or pay twice")
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("GONG_ECHO_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _interrupted() -> void:
	var x: float = Duet.FORKS.hearth_bend[0]
	await _arrive("hearth_bend", x - 55)
	var pair := _map.active.get_node("GongEcho") as Duet
	await _swing(1)
	_expect(pair._first == 0, "heard the near horn")
	await _arrive("hearth_bend", x - 67)
	_expect(pair._first == -1, "returning to the same bank clears the half-pair")
	await _swing(1)
	_expect(pair._first == 0, "the horn is available after returning")
	_rider._hurt_control_timer = 0.22
	await _frames(3)
	_expect(pair._first == -1 and not pair._ghost.visible, "hurt cancels the answering rider")
	await _frames(24)
	await _swing(1)
	_expect(pair._first == 0, "can start again")
	await _arrive("hearth_bend", Duet.FORKS.hearth_bend[1] - 60)
	await _swing(1)
	_expect(pair._first == 1 and not pair._known, "a passage cannot carry a half-pair")


func _run_pair(key: String, way: int, notes: int, braking: bool) -> void:
	var plan: Array = Duet.FORKS[key]
	var first := 0 if way > 0 else 1
	await _arrive(key, plan[first] - way * 577)
	var pair := _map.active.get_node("GongEcho") as Duet
	var hp := GameManager.player_hp
	var last := -100
	var played := 0
	var joined := false
	var seen := false
	_rider.velocity.x = way * 440
	Input.action_press("move_right" if way > 0 else "move_left")
	for tick in 360:
		await get_tree().physics_frame
		var i := first if played == 0 else 1 - first
		var high: bool = plan[i + 2]
		var gap: float = (plan[i] - _foot().x) * way
		var jump_at := 235 if key == "undertone" and way > 0 else 145
		var lead := 52 if braking else (jump_at if high else 116)
		if played < notes and gap <= lead:
			Input.action_press("brake" if braking else ("jump" if high else "attack"))
			last = tick
			played += 1
		if tick == last + 4:
			Input.action_release("brake" if braking else "attack")
		if tick == last + 49 and Input.is_action_pressed("jump"):
			Input.action_release("jump")
		seen = seen or pair._ghost.visible
		if pair._win > 0 and not joined:
			joined = true
			_expect(_rider.wax_remaining > 0 and _rider.edge_time > 0, key + " catch the warm edge")
		if (_foot().x - plan[1 - first]) * way > 526:
			break
	_release()
	var complete := notes == 2 and (not braking or Duet.Gifts.active(Wheel))
	_expect(seen == (notes > 0 and (not braking or Duet.Gifts.active(Wheel))) and joined == complete, "%s side %d actions %d helmet %s" % [key, way, notes, braking])
	_expect(GameManager.player_hp == hp, key + " no damage from the horns")
