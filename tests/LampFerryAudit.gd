extends "res://tests/RidgeRide.gd"

const Ferry := preload("res://scripts/patrol/LampFerry.gd")
const Flight := preload("res://scripts/patrol/LanternFlight.gd")
const River := preload("res://scripts/patrol/LanternRiver.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ForestPost")
	await _false_start()
	for key in Ferry.REACHES:
		await _cross(key)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("last_orbit", 425)
	var line: River = _map.active.get_node("LanternRiver")
	for i in 3:
		_expect(GameManager.has_story_flag(Ferry.FLAGS[i]) and line._awake[i], "recognise the passenger after a reload")
		_expect(line._tops[i].disabled and not GameManager.has_story_flag(River.FREE[i]), "no free bridge at the river")
	await _coast(River.HOOKS[0] - 260)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(49)
	_release()
	_expect(GameManager.has_story_flag(River.FREE[0]) and not line._tops[0].disabled, "release the first fish by jumping")
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	await _load_hill("ForestPost")
	await _goggles()
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("LAMP_FERRY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _false_start() -> void:
	await _arrive("lantern_mile", 1000)
	await _arrive("lantern_mile", 5576)
	var fish: Ferry = _map.active.get_node("LampFerry")
	_press_interact()
	_expect(not fish._rising and not fish.visible, "one low lamp cannot summon the fish alone")
	await _arrive("lantern_mile", 1988)
	await _swing(1)
	await _arrive("lantern_mile", 5576)
	_press_interact()
	await _frames(14)
	_expect(fish._aboard, "boarding starts close to the ground")
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _land()
	_expect(fish._aboard and not fish._won, "a hop straight up can land on the same back")
	await _frames(16)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _land()
	await _frames(55)
	_expect(not fish._won and not fish._rising and _on(_room.ground), "a missed leap earns no stamp")
	_expect(GameManager.player_hp == GameManager.player_max_hp, "safe first landing")
	await _arrive("lantern_mile", 5576)
	_expect(fish.can_focus(), "another attempt available")
	await _arrive("night_green", 600)


func _cross(key: String) -> void:
	var route: Array = Ferry.REACHES[key]
	var lamps: Array = Flight.FLIGHTS[key]
	var stamp: String = Ferry.FLAGS[route[0]]
	await _arrive(key, lamps[0][0])
	await _arrive(key, lamps[1][0] - 66)
	var fish: Ferry = _map.active.get_node("LampFerry")
	_expect(not fish.visible, key + " before the second light")
	await _swing(1)
	_expect(fish._flight._lit == 2, key + " cut the second cord on foot")
	await _arrive(key, route[1] - 50)
	var side := "move_left" if key == "lantern_mile" else "move_right"
	Input.action_press(side)
	_press_interact()
	await _frames(144)
	_expect(fish._aboard and not GameManager.has_story_flag(stamp), key + " hold a direction to aim")
	var deck := fish._rail.global_position
	_mapped_floor(_map, key, deck, true, key + " a moving back")
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	await _frames(19)
	_release()
	await _land()
	_expect(not _on(_room.ground) and GameManager.has_story_flag(stamp), key + " land on the high bank")
	_expect(_rider.hp == GameManager.player_max_hp and not fish._rising, key + " depart safely")
	_mapped_floor(_map, key, deck, false, key + " a clear channel")


func _goggles() -> void:
	GameManager.set_story_flag(Gifts.LAMP.part)
	GameManager.set_story_flag(Gifts.LAMP.service)
	await _arrive("lantern_tarn", 14450)
	await _arrive("lantern_tarn", 17752)
	var fish: Ferry = _map.active.get_node("LampFerry")
	_press_interact()
	await _frames(32)
	_expect(fish._aboard and fish._flight._lit == 1, "the lens supplies the other light")
	EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
	await _frames(76)
	_expect(fish.visible and fish._aboard and fish._time > 1.2, "finish the crossing even if the light goes out")
	await _arrive("lantern_tarn", 17752)
	_expect(not fish._rising and fish._top.disabled and not fish._won, "no credit or ghost rail after a reset")
