extends "res://tests/RidgeRide.gd"

const Forge := preload("res://scripts/patrol/BellCasting.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	var opening := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	await _arrive("ladle_yard", 14790)
	var first := await _return_run()
	for i in Forge.CASTS.size():
		_expect(_work(i).bank.kind == Patch.SLUSH, "passing on the snow leaves all runners uncast")
	await _arrive("ladle_yard", 14603)
	await _swing(1)
	_expect(not _cast(0), "only strike the real side of the bell")
	await _swing(-1)
	_expect(_cast(0), "the blade works the eastern ladle")
	var bridge := false
	for rail: PackedVector2Array in Land.tiers(_room):
		if rail[0].x <= 12600 and rail[-1].x >= 12600:
			bridge = true
			await _on_snow(rail, 12600)
			_expect(InteractionFocus.idle_caption.is_empty(), "no treadle prompt above the trough")
	_expect(bridge, "there is a return shelf over the mould")
	await _arrive("ladle_yard", 12784)
	_expect(InteractionFocus.idle_caption == Forge.CUES[1], "brake at the treadle")
	_expect(not _cast(1), "the treadle takes a real hold")
	Input.action_press("brake")
	await _frames(23)
	_expect(_cast(1) and not _cast(2), "pressing the centre leaves the far bell untouched")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	await _arrive("ladle_yard", 11297)
	_expect(_cast(0) and _cast(1) and not _cast(2) and not Forge.complete(), "two cold lips after reload")
	Input.action_press("jump")
	await _frames(23)
	_expect(Forge.complete() and _cast(2), "jump to ring the high bell")
	await _land()
	await _coast(11390)
	_expect(_rider.velocity.x > 410, "cooled copper carries the skier out of the slush")
	await _arrive("ladle_yard", 14790)
	var after := await _return_run()
	prints("LADLE_RETURN", first, after)
	_expect(after < first and GameManager.player_hp == GameManager.player_max_hp, "cast all three to speed up the low return")
	await _leave_hill()
	SaveSystem.apply_progress(opening, true)
	await _helm()
	SaveSystem.apply_progress(opening, true)
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	EquipmentManager.equip(Slot.SUIT)
	await _load_hill("ChimeFault")
	await _skim(0, false)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	EquipmentManager.unequip(Slot.SUIT)
	await _skim(0, false)
	EquipmentManager.equip(Slot.SUIT)
	for i in [1, 2, 0]:
		await _skim(i, true)
	_expect(Forge.complete(), "all three can be cast in another order")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("BELL_CASTING_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _helm() -> void:
	GameManager.set_story_flag(Gifts.WHEEL.part)
	EquipmentManager.equip(Slot.HELMET)
	await _load_hill("ChimeFault")
	for step in 3:
		if step == 1:
			GameManager.set_story_flag(Gifts.WHEEL.service)
			EquipmentManager.unequip(Slot.HELMET)
		if step == 2:
			EquipmentManager.equip(Slot.HELMET)
		await _arrive("ladle_yard", 12300)
		await _coast(12744)
		Input.action_press("brake")
		await _frames(3)
		_expect(_cast(1) == (step == 2), "only the completed helmet catches the wheel on a quick brake")
	await _leave_hill()


func _return_run() -> int:
	var start := Engine.get_physics_frames()
	for mark in [13520, 12470, 11560, 10820]:
		await _coast(mark)
	return Engine.get_physics_frames() - start


func _work(index: int) -> Forge:
	return _map.active.get_node("Casting" + str(index))


func _cast(index: int) -> bool:
	return _work(index).bank.kind == Patch.TRACK and GameManager.has_story_flag(Forge.CASTS[index][1])


func _skim(index: int, ready: bool) -> void:
	var x: float = Forge.CASTS[index][0]
	await _arrive("ladle_yard", x - 595)
	await _coast(x - 178)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(4)
	_expect(_cast(index) == ready, "only a complete, equipped float works the actual pool " + str(index))
	await _land()
	_expect(GameManager.player_hp == GameManager.player_max_hp, "safe landing after the sluice")
