extends "res://tests/RidgeRide.gd"

const Flight := preload("res://scripts/patrol/CoalFlight.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var initial := SaveSystem.capture_progress().duplicate(true)
	for key in Flight.HEARTHS:
		SaveSystem.apply_progress(initial, true)
		var chapter := "ChimeFault" if key == "west_heat" else "ForestPost"
		await _load_hill(chapter)
		await _carry(key, false, false)
		await _carry(key, true, false)
		await _leave_hill()
		SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
		await _load_hill(chapter)
		await _arrive(key, Flight.HEARTHS[key][1] - 248)
		var back: Flight = _map.active.get_node("CoalFlight")
		_expect(back._lit and not back._flying and _pressed(back), key + " the fire and its two tracks survive a reload")
		await _leave_hill()
		if key == "sap_kiln":
			await _load_hill("ChimeFault")
			await _carry("west_heat", false, true)
			await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	await _load_hill("ForestPost")
	await _arrive("sap_kiln", 4670)
	await _coast(4840)
	var pack: Flight = _map.active.get_node("CoalFlight")
	_expect(pack._flying, "pick up the live coals")
	await _arrive("sap_kiln", 9953)
	_expect(not pack._lit and not pack._flying, "a passage across both plumes cancels a delivery")
	await _leave_hill()
	GameManager.set_story_flag(Flight.Press.WAX)
	await _load_hill("ForestPost")
	await _carry("amber_west", false, true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("COAL_FLIGHT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _carry(key: String, jump: bool, extra: bool) -> void:
	var plan: Array = Flight.HEARTHS[key]
	await _arrive(key, plan[0] - 271)
	var pack: Flight = _map.active.get_node("CoalFlight")
	await _coast(plan[0] + 172)
	_expect(pack._banks.size() == 2 and pack._carry == (3 if extra else 2), key + " carry heat from the brazier")
	for i in [3, 4]:
		var x: float = plan[i]
		await _approach(x - 193)
		if jump and i == 3:
			Input.action_press("jump")
		await _coast(x + 100)
		if i == 3 and not extra:
			_expect(pack._carry == (2 if jump else 1), key + " jumping clears a cold plume")
		await _land()
	await _approach(plan[1] + 60)
	_expect(pack._lit == (jump or extra), key + " one moth is enough to light the kiln")
	_expect(GameManager.has_story_flag(pack._seal()) == pack._lit and _pressed(pack) == pack._lit, key + " only actual deliveries thaw both plumes")
	_expect(GameManager.player_hp == GameManager.player_max_hp, key + " the cold scatters moths without hitting the skier")


func _pressed(pack: Flight) -> bool:
	return pack._banks.size() == 2 and pack._banks.all(func(bank): return bank.kind == Patch.TRACK)


func _approach(x: float) -> void:
	var start := _foot().x
	if x - start > 1730:
		await _coast((start + x) / 2)
	await _coast(x)
