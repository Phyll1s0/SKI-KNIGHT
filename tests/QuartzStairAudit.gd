extends "res://tests/RidgeRide.gd"

const Stair := preload("res://scripts/patrol/QuartzStair.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot
const Cirque := preload("res://scripts/systems/EastCirque.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	for key in Stair.GALLERIES:
		await _arrive(key, Stair.BEDS[key][0])
		_expect(not _map.active.has_node("QuartzStair"), key + " the original low road is always open")
	await _leave_hill()
	await _load_hill("GlacierMaze")
	await _climb("cirque_bivouac", -1)
	await _leave_hill()
	await _load_hill("RimeWorks")
	await _climb("horsehead", 1)
	await _climb("standpipe", -1)
	await _climb("vent_gorge", 1)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	await _climb("flame_basin", -1)
	await _climb("bell_water", 1)
	_expect(not GameManager.has_story_flag("molten_gold"), "a new way to the mould cannot bypass its quest")
	await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	await _load_hill("RimeWorks")
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	EquipmentManager.equip(Slot.SUIT)
	await _spring(false)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	EquipmentManager.unequip(Slot.SUIT)
	await _spring(false)
	EquipmentManager.equip(Slot.SUIT)
	await _spring(true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("QUARTZ_STAIR_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _climb(key: String, way: int) -> void:
	var gallery := Stair.GALLERIES.has(key)
	var plan: Array = Stair.BEDS[key]
	var x: float = plan[0] - way * 54
	var wing: Node2D
	if key == "cirque_bivouac":
		wing = _map.get_node("EastCirque")
		_rider.travel_rescue_passage(Land.foot(PackedVector2Array(Cirque.VALLEY), x) - Vector2(0, 29))
		Input.action_press("brake")
		await _frames(17)
	else:
		await _arrive(key, x)
		wing = _map.active
	var stair := wing.get_node_or_null("QuartzStair") as Stair
	_expect(stair != null, key + " grow the corresponding outcrop")
	if not stair:
		return
	for i in [1, 2]:
		_mapped_floor(_map, key, wing.to_global(plan[i]), gallery, key + " before a strike")
	if not gallery:
		_rider.face_passage_exit(way < 0)
		Input.action_press("brake")
		Input.action_press("attack")
		await _frames(33)
		_release()
		_expect(stair._open == 1, key + " the blade opens only the first step")
		for i in [1, 2]:
			_mapped_floor(_map, key, wing.to_global(plan[i]), i == 1, key + " after a strike")
	for j in [1, 2, 3]:
		var toe := wing.to_local(_rider.global_position) + BOOTS
		if j < 3:
			way = int(signf(plan[j].x - toe.x))
		elif key in ["standpipe", "vent_gorge", "flame_basin"]:
			way *= -1
		Input.action_press("brake")
		await _frames(14)
		Input.action_press("jump")
		await _frames(1)
		Input.action_release("brake")
		Input.action_press("move_right" if way > 0 else "move_left")
		await _land()
		var landed := wing.to_local(_rider.global_position) + BOOTS
		_expect(_rider.is_on_floor() and landed.y < toe.y - 10, key + " uphill from " + str(toe) + " to " + str(landed))
		if j < 3:
			_expect(absf(landed.y - plan[j].y) < 3, key + " jump to the right tier")
	_mapped_floor(_map, key, wing.to_global(plan[2]), true, key + " return lip")
	_expect(GameManager.player_hp == GameManager.player_max_hp, key + " climb without fall damage")


func _spring(ready: bool) -> void:
	await _arrive("standpipe", 9760)
	var seam: Stair = _map.active.get_node("QuartzStair")
	await _coast(9120, true)
	_expect(seam._spring == ready and (seam._open == 2) == ready, "both tasks and the worn suit are required")
	_expect(absf(_foot().y - Land.foot(_room.ground, _foot().x).y) < 5, "the new growth leaves a clear low route")
