extends "res://tests/RidgeRide.gd"

const Echo := preload("res://scripts/patrol/SplitChimes.gd")
const Gifts := Echo.Gifts
const KEY := "strike_walk"

var _rig: Echo
var _x: float
var _roof: PackedVector2Array


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var start := SaveSystem.capture_progress().duplicate(true)
	await _bridge({})
	await _rise(false, false)
	_expect(not Echo.paired(), "a regular jump cannot charge the bridge")
	await _arrive(KEY, _x - Echo.HALF - 45)
	_rider._facing = 1
	Input.action_press("attack")
	await _frames(29)
	_expect(_rig._lit == [true, false], "red tassel rings only its own bell")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _bridge({})
	_expect(_rig._lit == [true, false], "one half lights the spout on return")
	await _rise(true, true)
	await _pedal(false)
	_expect(Echo.paired(), "other tread finishes a stroke begun below")
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	await _bridge(Gifts.WHEEL)
	await _pedal(true)
	_expect(Echo.paired(), "brake on one tread with the weighted helmet")
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	await _bridge(Gifts.FLAG)
	await _arrive(KEY, _x - Echo.HALF - 45)
	_rider._facing = 1
	Input.action_press("jump")
	Input.action_press("attack")
	await _frames(25)
	_expect(Echo.paired() and not _rider.is_on_floor(), "a flag strike links the cracked bells")
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	GameManager.set_story_flag(Echo.TONES[0])
	await _bridge({})
	await _rise(false, false)
	await _leave_hill()
	await _bridge(Gifts.FLOAT_RING)
	await _rise(false, true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SPLIT_CHIMES_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _bridge(gift: Dictionary) -> void:
	if not gift.is_empty():
		GameManager.set_story_flag(gift.part)
		GameManager.set_story_flag(gift.service)
		if gift.slot != Gifts.Slot.SWORD:
			EquipmentManager.equip(gift.slot)
		_expect(Gifts.active(gift), gift.name)
	await _load_hill("ChimeFault")
	await _arrive(KEY, 15875)
	_rig = _map.active.get_node("SplitChimes")
	_x = _rig.position.x
	_roof = _room.sections[4].bridge


func _rise(braking: bool, high: bool) -> void:
	await _arrive(KEY, _x - 78)
	if braking:
		Input.action_press("brake")
	else:
		_rider.velocity.x = 386
		Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(64)
	await _land()
	_expect(_on(_roof) == high and GameManager.player_hp == GameManager.player_max_hp, "choice of road")
	_expect(not _rider.is_traversing_depth(), "never enter the door on behalf of the rider")


func _pedal(braking: bool) -> void:
	await _on_snow(_roof, _x + Echo.HALF - 96)
	Input.action_press("move_right")
	_rider.velocity.x = 399
	await _frames(12)
	if braking:
		Input.action_release("move_right")
		Input.action_press("brake")
	await _frames(21)
	_expect(_on(_roof), "both pedals stay flush with the upper snow")
