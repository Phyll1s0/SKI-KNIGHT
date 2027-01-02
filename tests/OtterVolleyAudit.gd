extends "res://tests/RidgeRide.gd"

const Volley := preload("res://scripts/patrol/OtterVolley.gd")
const Suit := Volley.Gifts.FLOAT_RING


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("RimeWorks")
	for key in Volley.BANKS:
		for side in [1, -1]:
			await _play(key, side, true, true)
			await _play(key, side, false, false)
	GameManager.set_story_flag(Suit.part)
	EquipmentManager.equip(Suit.slot)
	await _play("boot_point", -1, false, false)
	GameManager.set_story_flag(Suit.service)
	EquipmentManager.unequip(Suit.slot)
	await _play("signal_hill", 1, false, false)
	EquipmentManager.equip(Suit.slot)
	for key in Volley.BANKS:
		await _play(key, -1, false, true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("OTTER_VOLLEY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _play(key: String, way: int, swing: bool, leap: bool) -> void:
	var x: float = Volley.BANKS[key]
	await _arrive(key, x - way * 824)
	var volley := _map.active.get_node("OtterVolley") as Volley
	var hp := GameManager.player_hp
	_rider.velocity.x = way * 466
	Input.action_press("move_right" if way > 0 else "move_left")
	var tried := false
	var rang := false
	var took := false
	var flashed := false
	var first := key == "boot_point" and way == 1 and swing
	for tick in 265:
		await get_tree().physics_frame
		var distance := (_foot().x - x) * way
		var gap := (volley._orb.x * way) - distance
		if InteractionFocus.idle_caption == Volley.SERVE:
			flashed = true
		if swing and not tried and volley._phase == Volley.SKIP and volley._orb.is_finite() and gap < 171.0:
			Input.action_press("attack")
			tried = true
		else:
			Input.action_release("attack")
		if volley._phase == Volley.RING:
			rang = true
		if leap and distance > -70 and _rider.is_on_floor() and not took:
			Input.action_press("jump")
		took = took or volley._launch
		if (took and _rider.is_on_floor()) or (not leap and distance > 320):
			break
	_release()
	var desc := "%s way %s cut %s up %s " % [key, way, swing, leap]
	_expect(flashed == first, desc + "one lesson until the first return")
	_expect(swing == rang, desc + "only the active sword rings the bell")
	_expect(took == leap, desc + "take off on request")
	_expect(_on(volley._roof if leap else _room.ground), desc + "finish on the chosen path")
	_expect(GameManager.player_hp == hp, desc + "no damage")
