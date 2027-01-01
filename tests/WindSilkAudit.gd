extends "res://tests/RidgeRide.gd"

const Flight := preload("res://scripts/patrol/BellFlight.gd")
const Silk := preload("res://scripts/patrol/SpringSilk.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var opening := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("WindAbbey")
	await _arch()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(GameManager.has_story_flag(Flight.KEY + "_tuned") and not GameManager.has_story_flag(Flight.KEY),
			"the latch survives reload while the coins stay inside")
	SaveSystem.apply_progress(opening, true)
	await _load_hill("WindAbbey")
	await _by_hand()
	await _climb("nunatak", 3820, 4270, 1)
	await _climb("fray_cliff", 8420, 8940, 1)
	await _climb("dyer_hall", 7400, 6890, -1)
	await _climb("storm_walk", 13370, 12610, -1)
	await _climb("wind_mill", 7920, 8330, 1)
	await _short_jump()
	GameManager.set_story_flag(Gifts.LAMP.part)
	await _through(false)
	GameManager.set_story_flag(Gifts.LAMP.service)
	await _through(true)
	EquipmentManager.unequip(Slot.GOGGLES)
	await _through(false)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("WIND_SILK_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _arch() -> void:
	await _arrive("fold_closet", 4110)
	var row: Flight = _map.active.get_node("BellFlight")
	var box: Node2D = _map.active.marks[Flight.KEY]
	await _coast(7060)
	await _coast(9110)
	await _coast(11030)
	_expect(row._played.is_empty() and not box._unlatched(), "skating the valley cannot ring the high pair")
	await _arrive("fold_closet", 4250)
	await _jump(_room.exposure.runs[0], 1)
	await _coast(6900)
	_expect(row._played == "大大" and not box._unlatched(), "high notes alone cannot open the chest")
	await _coast(9090)
	await _coast(10980)
	_expect(row._played == "大大小小" and box._unlatched() and not box._opened,
			"the arch and its two low bells lift the latch, leaving the reward inside")


func _by_hand() -> void:
	await _arrive("fold_closet", 13100)
	var box: Node2D = _map.active.marks[Flight.KEY]
	_expect(not box._unlatched(), "fresh chest")
	for way in [-1, -1, 1, 1]:
		await _on_snow(_room.ground, box.position.x + box.SPAN * way)
		box.use_focused()
	_expect(box._unlatched() and not box._opened, "the two fixed bells still answer the letter")
	await _on_snow(_room.ground, box.position.x)
	var before := GameManager.gold
	box.use_focused()
	box.use_focused()
	_expect(box._opened and GameManager.gold == before + box.data.gold, "collect the coins exactly once")


func _climb(key: String, start: float, lip: float, way: int) -> void:
	var flag := "freed_crane_" + key
	var reel: float = Silk.LOOMS[key][1]
	await _arrive(key, start)
	await _coast(reel + 120 * way)
	_expect(not GameManager.has_story_flag(flag) and _on(_room.ground), key + " open valley under the reel")
	await _arrive(key, start)
	var steps: Array = _room.silks
	await _jump(steps[0], way)
	await _coast(lip, true)
	if key == "wind_mill":
		await _leap(steps[1], -1)
		await _coast(7820, true)
	await _leap(steps[-1], way)
	await _coast(reel + 90 * way)
	_expect(GameManager.has_story_flag(flag) and _rider.wax_remaining > 0, key + " crane launched from the top")
	var end: Vector2 = steps[-1][-1 if way > 0 else 0]
	await _coast(end.x + 880 * way)
	await _land()
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp,
			key + " safe run out at full speed")


func _leap(rail: PackedVector2Array, way: int) -> void:
	Input.action_press("jump")
	Input.action_press("move_right" if way > 0 else "move_left")
	await _frames(2)
	_expect(_rider.velocity.y < -665, _room.id + " load the cloth")
	await _land()
	_expect(_on(rail), _room.id + " catch the next frame at " + str(_foot()))


func _short_jump() -> void:
	await _arrive("wind_mill", 8250)
	await _on_snow(_room.silks[1], 7530)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(5)
	Input.action_release("jump")
	await _land()
	_expect(_rider.is_on_floor() and _foot().x < 7440 and GameManager.player_hp == GameManager.player_max_hp,
			"recover below after missing the west edge")
	await _frames(3)
	var silk: Silk = _map.active.get_node("SpringSilk")
	_expect(not silk._draft, "the silk's lift ends at the next real landing")


func _through(ready: bool) -> void:
	await _arrive("nunatak", 4300)
	await _jump(_room.silks[1 if ready else 0], 1)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "the goggles leave both landings safe")
