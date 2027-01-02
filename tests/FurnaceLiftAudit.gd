extends "res://tests/RidgeRide.gd"

const Canal := preload("res://scripts/systems/CastingCanal.gd")
const Lift := preload("res://scripts/systems/FurnaceLift.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
var _hall: Canal
var _steam: Lift


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	GameManager.set_story_flag(Canal.NOTE)
	await _enter()
	await _bell()
	await _lose_pressure()
	await _through_chimney()
	await _carry()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _enter()
	_expect(_steam._linked(), "the flue still powers the refinery wheel after reloading")
	await _wheel(_steam._west, 1190, 1, _steam._cinders)
	await _wheel(_steam._east, 6795, -1, _steam._crown)
	await _ring()
	await _leave_hill()
	for note in failures:
		push_error(note)
	if failures.is_empty():
		print("FURNACE_LIFT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _enter() -> void:
	await _load_hill("IceCave")
	_hall = _map.get_node("CastingCanal")
	_steam = _hall.get_node("FurnaceLift")
	_room = {"origin":_hall.global_position, "id":"casting run"}


func _foot() -> Vector2:
	return _hall.to_local(_rider.global_position + BOOTS)


func _bell() -> void:
	await _on_snow(_hall.ground, 1040)
	_expect(InteractionFocus.idle_caption == Canal.LOW_CUE, "the low bell takes a cut")
	await _swing(1)
	_expect(GameManager.has_story_flag(Canal.CLAPPER) and _steam._heated, "heat the grate")
	_expect(not _steam._linked(), "the first bell alone is not a ride to the roof")
	await _on_snow(_hall.ground, Lift.PUMP)
	_expect(_steam._charge == 0 and InteractionFocus.idle_caption == Lift.BELOW,
			"the travel brake cannot wind the ram")
	Input.action_press("jump")
	await _frames(5)
	_release()
	await _land()
	_expect(_on(_hall.ground), "an ordinary hop over the bronze back")
	Input.action_press("brake")
	await _frames(7)
	_expect(_steam._charge > 0 and InteractionFocus.idle_caption == Lift.FIRST, "compress the bellows")
	Input.action_press("jump")
	await _frames(5)
	_release()
	await _land()
	_expect(_on(_steam._flue), "a tap makes the dry flue")
	_expect(not _steam._linked(), "the middle step is not the return bridge")


func _lose_pressure() -> void:
	Input.action_press("jump")
	await _frames(9)
	_expect(_steam._flight == Lift.DRY, "leave the grate")
	await _on_snow(_steam._flow, 2975)
	_expect(not _steam._linked(), "a passage onto the same ledge cannot finish a jump")
	await _on_snow(_hall.ground, Lift.PUMP)
	Input.action_press("brake")
	await _frames(7)
	_release()
	await _frames(48)
	_expect(_steam._charge <= 0, "the pump bleeds pressure after releasing the brake")
	await _on_snow(_hall.ground, 3170)
	await _coast(3990)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(20)
	Input.action_release("jump")
	await _land()
	_expect(_on(_hall.ground) and _rider.hp == GameManager.player_max_hp,
			"land in the sump below the missed tram without losing health")


func _through_chimney() -> void:
	await _on_snow(_hall.ground, 4170)
	await _coast(5310)
	Input.action_press("jump")
	await _frames(3)
	_release()
	await _land()
	_expect(_on(_steam._crown), "release the stick over the vent even at speed")
	await _on_snow(_steam._crown, 5165)
	_rider.face_passage_exit(true)
	Input.action_press("jump")
	await _frames(17)
	_release()
	await _swing(-1)
	await _land()
	_expect(GameManager.has_story_flag(Canal.TONGUE) and GameManager.has_story_flag(Canal.MARK),
			"the airborne cut at the high bell still opens the ingot door")


func _carry() -> void:
	for key in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(key)
	TrailOptions.values.steady_brake = false
	for reverse in [false, true]:
		await _on_snow(_hall.ground, 3290 if reverse else 1755)
		await _coast(2520)
		Input.action_press("move_left" if reverse else "move_right")
		Input.action_press("brake")
		await _frames(5)
		_expect(_rider._carving_dash_timer > 0, "a carving dash enters the pump")
		Input.action_release("brake")
		for i in 2:
			Input.action_press("jump")
			await _frames(6)
			Input.action_release("jump")
			_expect(_rider._carving_dash_timer == 0, "a jet replaces the old dash")
			for tick in 140:
				await _frames(1)
				if _rider.is_on_floor():
					break
			if i == 0:
				await _frames(14)
				_expect(_on(_steam._flue), "time to jump again with the stick still held")
		_release()
		_expect(_on(_steam._drum if reverse else _steam._flow) and _steam._linked(),
				"the second push reaches the drum or the high bell")
	_expect(SaveSystem.read_slot(SaveSystem.active_slot).story_flags.get(Lift.RISE,false),
			"save the new roof route on landing")


func _wheel(snow: PackedVector2Array, at: int, way: int, landing: PackedVector2Array) -> void:
	await _on_snow(snow, at)
	Input.action_press("move_left" if way < 0 else "move_right")
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	await _land()
	_expect(_on(landing) and _rider.hp == GameManager.player_max_hp,
			"the wheel carries a held direction to the next rail at " + str(at))


func _ring() -> void:
	for key in [Gifts.FLOAT_RING.part, Gifts.FLOAT_RING.service]:
		GameManager.set_story_flag(key)
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	await _on_snow(_hall.ground, 1790)
	await _coast(2500)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(3)
	_expect(_steam._flight == Lift.WET, "the glacier ring can skip the pump stroke")
	_release()
	await _land()
	_expect(_on(_steam._flue), "skip water onto the dry flue")
