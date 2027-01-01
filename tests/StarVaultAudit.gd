extends "res://tests/RidgeRide.gd"

const Vault := preload("res://scripts/patrol/StarVault.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const PASSES := {
	"return_glow": "drift_quiet", "red_angle": "old_mark",
	"ring_seat": "axle_ledge", "lens_cell": "crossing_ears",
}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var fresh := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	for key in Vault.CHARTS:
		await _stars(key, "short")
		await _stars(key, "roll")
		await _stars(key, "cut")
		await _stars(key, "turn")
		await _stars(key, "below")
	for gift in [Gifts.LAMP, Gifts.FLOAT_RING, Gifts.KITE]:
		GameManager.set_story_flag(gift.part)
	for key in Vault.CHARTS:
		await _stars(key, "short")
	for gift in [Gifts.LAMP, Gifts.FLOAT_RING, Gifts.KITE]:
		GameManager.set_story_flag(gift.service)
	await _stars("ring_seat", "short")
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	for key in Vault.CHARTS:
		await _stars(key, "gift")
	await _leave_hill()
	SaveSystem.apply_progress(fresh, true)
	for flag in ["cedar_antlers", "upstream_aqueduct", "freed_crane_fray_cliff"]:
		GameManager.set_story_flag(flag)
	SaveSystem.save()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	for key in Vault.CHARTS:
		await _stars(key, "memory")
		await _stars(key, "entry")
	for flag in ["moon_dust", "polar_film", "lunar_drive", "earthshine", "old_summit"]:
		_expect(not GameManager.has_story_flag(flag), "no star completes " + flag)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("STAR_VAULT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _stars(key: String, mode: String) -> void:
	var plan: Array = Vault.CHARTS[key]
	var x: float = plan[1].x
	var side := int(signf(plan[2].x - x))
	var forward := "move_right" if side > 0 else "move_left"
	var rolling := mode in ["roll", "entry", "below"]
	var high := mode in ["gift", "memory", "entry"]
	var label := key + " " + mode
	await _arrive(key, x - side * (590 if rolling else 0))
	var chart: Vault = _map.active.get_node("StarVault")
	if rolling:
		Input.action_press(forward)
		for j in 260:
			await get_tree().physics_frame
			if (_foot().x - x) * side >= (291 if mode == "below" else -122):
				break
		_expect(chart._step == 0 and _rider.is_on_floor(), label + " ground stays open")
		if mode == "below":
			_expect((_foot().x - x) * side > 285, label + " no obstruction")
			return
	else:
		Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press(forward)
	var stars := []
	for i in 370:
		await get_tree().physics_frame
		if i == 18 and mode == "turn":
			Input.action_release(forward)
			Input.action_press("move_left" if side > 0 else "move_right")
		if i == 19 and mode == "cut":
			Input.action_release("jump")
		if chart._step and not chart._last_star in stars:
			stars.append(chart._last_star)
		if _rider.is_on_floor():
			break
	_release()
	var at := _foot()
	var end: Vector2 = plan[5 if high else 3]
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp,
			label + " safe landing " + str(at))
	if mode in ["cut", "turn"]:
		_expect(stars == [1], label + " gave control back after the first star " + str(stars))
		return
	_expect(stars == ([1,2,4] if high else [1,2]), label + " constellation " + str(stars))
	_expect(absf(at.x - end.x) < 150 and absf(at.y - end.y) < 50, label + " bank " + str(at))
	if high:
		var pass_to: Node2D = _map.active.gates[PASSES[key]]
		_expect(absf(at.x - pass_to.position.x) < 1180 and absf(at.y - pass_to.position.y) < 98,
				label + " arrive near the upper pass")
