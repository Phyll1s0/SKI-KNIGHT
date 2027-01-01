extends "res://tests/RidgeRide.gd"

const Route := preload("res://scripts/patrol/VillageSignal.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
var _relay: Route


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	for ability in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(ability)
	var snow := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _start_run()
	await _downhill(false)
	_expect(Route.total() == 1 and _relay._lit[1], "the low line handles only the forge")
	await _leave_hill()
	SaveSystem.apply_progress(snow, true)
	await _load_hill("MoonTraverse")
	await _start_run()
	await _downhill(true)
	_expect(Route.total() == 3 and _relay._lit.all(func(hit): return hit), "deliver the three addresses")
	await _leave_hill()
	await _resume(6110)
	_expect(_relay._lit[2] and Route.total() == 3, "the cabin stays lit")
	await _leave_hill()
	SaveSystem.apply_progress(snow, true)
	GameManager.set_story_flag("swallow_train")
	await _load_hill("MoonTraverse")
	await _start_run()
	await _coast(1410, true)
	_expect(_relay._packed[0] and Route.total() == 0, "the ledge swallows can lift the first light")
	await _leave_hill()
	await _resume(3780)
	_expect(_relay._packed[0] and not _relay._packed[1], "resume before the flags with one lamp")
	await _on_snow(_room.ground, _relay._ports[0].x)
	_expect(Route.total() == 0, "stopping at a flag is not a fast pass")
	await _on_snow(_room.ground, 3960)
	await _coast(4650)
	_expect(Route.total() == 1 and _relay._lit[0], "deliver after returning")
	await _leave_hill()
	SaveSystem.apply_progress(snow, true)
	EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
	_grant(Gifts.LAMP)
	await _load_hill("MoonTraverse")
	await _start_run()
	await _on_snow(_room.ground, Route.RIDGE[2])
	await _frames(4)
	_expect(not _relay._packed[2], "the goggles must be worn")
	EquipmentManager.equip(EquipmentManager.Slot.GOGGLES)
	Input.action_press("brake")
	await _frames(16)
	_release()
	_expect(_relay._packed[2] and not _relay._packed[0], "recover a missed lamp with the goggles")
	_grant(Gifts.FLAG)
	await _on_snow(_room.ground, _relay._ports[2].x - 81.0)
	_rider.face_passage_exit(false)
	Input.action_press("jump")
	await _frames(6)
	Input.action_press("attack")
	await _frames(9)
	_release()
	_expect(_relay._lit[2] and Route.total() == 1, "air cut rings the matched post")
	_expect(not _rider.is_on_floor() and _rider._parcel_moves.foothold > 0, "a struck flag offers another jump")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("VILLAGE_SIGNAL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _start_run() -> void:
	await _arrive("flag_fall", 265)
	_relay = _map.active.get_node("VillageSignal")


func _resume(x: float) -> void:
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("flag_fall", x)
	_relay = _map.active.get_node("VillageSignal")


func _grant(gift: Dictionary) -> void:
	GameManager.set_story_flag(gift.part)
	GameManager.set_story_flag(gift.service)


func _downhill(leap: bool) -> void:
	if leap:
		for x in [809.0, 2970.0]:
			await _coast(x)
			Input.action_press("move_right")
			Input.action_press("jump")
			await _frames(43)
			_release()
	else:
		await _coast(3550)
	await _coast(6550)
	_expect(_rider.hp == GameManager.player_max_hp, "the steep landing keeps the whole party intact")
