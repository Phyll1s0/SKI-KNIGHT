extends "res://tests/RidgeRide.gd"

const Surge := preload("res://scripts/patrol/Upstream.gd")
const School := preload("res://scripts/patrol/CharRun.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	await _load_hill("RimeWorks")
	for key in School.PASSES:
		await _spring(key)
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	EquipmentManager.equip(Slot.SUIT)
	await _skip("boot_point", false)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	for key in ["boot_point", "loop_pool"]:
		EquipmentManager.equip(Slot.SUIT)
		await _skip(key, true)
		EquipmentManager.unequip(Slot.SUIT)
		await _skip(key, false)
	await _leave_hill()
	for friend in [false, true]:
		if friend:
			GameManager.set_story_flag(Surge.Ice.MARK)
		await _load_hill("RimeWorks")
		for key in Surge.BERTHS:
			for direction in [1, -1]:
				if not friend:
					await _pool(key, direction, true, false)
				await _pool(key, direction, friend, friend)
		await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("RISING_WATER_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _spring(key: String) -> void:
	var plan: Array = School.PASSES[key]
	var way: int = plan[1]
	await _arrive(key, plan[0])
	var run: School = _map.active.get_node("CharRun")
	await _jump(_room.trout[0], way)
	if _room.trout.size() > 1:
		await _coast(_room.trout[0][-1].x - 60)
		Input.action_press("move_right")
		Input.action_press("jump")
		await _frames(2)
		await _land()
		_expect(_on(_room.trout[1]), key + " clear the second gap without a ring")
	await _coast(run._rim.x + way * 35)
	_expect(run._lit and GameManager.player_hp == GameManager.player_max_hp, key + " reach the high buoy safely")


func _pool(key: String, way: int, running: bool, friend: bool) -> void:
	var x: float = School.UNDER[key]
	await _arrive(key, x - way * (344 if running else 103))
	var lift := _map.active.get_node("CharRun/Upstream") as Surge
	var hp := GameManager.player_hp
	if running:
		_rider.velocity.x = way * 490
		await _coast(x - way * 87)
		Input.action_press("move_right" if way > 0 else "move_left")
	else:
		Input.action_press("brake")
		_rider.face_passage_exit(way < 0)
		await _frames(18)
	Input.action_press("attack")
	await _frames(10)
	Input.action_release("attack")
	if running and not friend:
		_expect(lift._air <= 0.0 and _rider.is_on_floor(), key + " passing cut keeps the lower route")
		_release()
		return
	_expect(lift._air > 0.0, key + " launch from a real stroke")
	await _land()
	var goal := lift._banks[1 if way > 0 else 0]
	_expect(_rider.is_on_floor() and _foot().distance_to(goal) < 54 and GameManager.player_hp == hp,
			key + " steer to the solid bank " + str(way))
	if key == "narrows":
		var knot = _map.active.get_node("FrozenFerry").knot
		var strength: int = knot.remaining
		await _frames(13)
		Input.action_press("attack")
		await _frames(13)
		Input.action_release("attack")
		_expect(knot.remaining < strength, "land within cutting distance, facing the rope")


func _skip(key: String, ready: bool) -> void:
	await _arrive(key, School.PASSES[key][0])
	var surf: StaticBody2D = _map.active.get_node("SkimmingWater")
	var survey := Survey.new()
	survey.collect(_map, [])
	var count := survey.floor_runs(key).size()
	await _jump(_room.trout[0], 1)
	_expect(surf.visible == ready and survey.floor_runs(key).size() == count + int(ready),
			key + " the chart and the current reflect both deliveries and the worn suit")
	var continuous := true
	var end: float = _room.trout[1][0].x + 145
	Input.action_press("move_right")
	for i in 247:
		await get_tree().physics_frame
		if not _rider.is_on_floor():
			continuous = false
		if _foot().x >= end:
			break
	_release()
	await _land()
	_expect(_foot().x >= end and continuous == ready, key + " carry speed over a full stream")
	_expect(_on(_room.trout[1] if ready else _room.ground) and GameManager.player_hp == GameManager.player_max_hp,
			key + " both a skim and a missed jump have a safe landing")
