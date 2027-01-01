extends "res://tests/RidgeRide.gd"

const Flow := preload("res://scripts/patrol/Backwash.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot
const VALE := "rescue_sails_vale"
var _site: Node2D
var _jet: Flow


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("RimeWorks")
	await _start_at("hollow_aqueduct")
	await _leap(false)
	await _start_at("hollow_aqueduct")
	await _swing(1)
	_expect(_jet._pressure > 0 and _rider.is_on_floor(), "a cut reverses water, not the skis")
	await _leap(false, 0, 6)
	_expect(not GameManager.has_story_flag(Flow.AQUEDUCT), "cutting a jump short earns no receipt")
	await _start_at("hollow_aqueduct")
	await _swing(1)
	await _leap(true)
	await _start_at("pendulum")
	_expect(_jet._fed, "upstream water reaches the pendulum")
	await _leap(true)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("BlizzardHighlands")
	await _start_at(VALE)
	_expect(_jet._fed, "the spillway still answers after loading")
	await _leap(true)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	for way in [-1, 1]:
		await _start_at("melt_nave")
		_expect(_jet._fed, "the spillway feeds the foundry")
		await _leap(true, way)
		_expect((_boot().x - _jet.position.x) * way > 193, "choose either bank above the gap")
	_expect(not GameManager.has_story_flag("bronze_eclipse"), "do not turn the sun on behalf of the player")
	await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	await _load_hill("BlizzardHighlands")
	await _run_in(1)
	await _run_in(-1)
	await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	await _load_hill("ChimeFault")
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	EquipmentManager.unequip(Slot.SUIT)
	await _start_at("melt_nave")
	await _leap(false)
	EquipmentManager.equip(Slot.SUIT)
	await _start_at("melt_nave")
	await _leap(true)
	await _drop_from_above()
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("BACKWASH_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _start_at(key: String, offset := -69.0) -> void:
	var x: float = Flow.FALLS[key][0] + offset
	if key == VALE:
		_site = _map.get_node("SpillwaySails")
		_release()
		Input.action_press("brake")
		_rider.travel_rescue_passage(_site.to_global(Land.foot(_site.ground, x) + Vector2.UP * 28))
		await _frames(13)
		Input.action_release("brake")
	else:
		await _arrive(key, x)
		_site = _map.active
	_jet = _site.get_node("Backwash")
	_expect(_rider.is_on_floor(), key + " start at the foot of the falls")


func _boot() -> Vector2:
	return _site.to_local(_rider.global_position) + BOOTS


func _run_in(way: int) -> void:
	await _start_at(VALE, -1122 * way)
	var lip := 786 if way > 0 else 2270
	Input.action_press("move_right" if way > 0 else "move_left")
	for i in 260:
		await get_tree().physics_frame
		if (_boot().x - lip) * way >= 0:
			break
	_expect(_jet._pressure <= 0 and _rider.velocity.x * way > 340, "unassisted approach")
	await _leap(true, way)


func _leap(upper: bool, way := 0, cut := -1) -> void:
	Input.action_press("jump")
	if way != 0:
		Input.action_press("move_right" if way > 0 else "move_left")
	await _frames(1)
	for i in 255:
		await get_tree().physics_frame
		if i == cut:
			Input.action_release("jump")
		if _rider.is_on_floor():
			break
	_release()
	await _frames(2)
	_expect((_boot().y <= _jet.position.y - _jet._height + 86) == upper,
			_jet._site + " choose high or low landing at " + str(_boot()))
	_expect(_rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp, "safe touchdown")


func _drop_from_above() -> void:
	_rider.travel_rescue_passage(_jet.global_position + Vector2.UP * (_jet._height + 37))
	Input.action_press("jump")
	var caught := false
	for i in 100:
		await get_tree().physics_frame
		caught = caught or _jet._carried
		if i > 10 and _rider.is_on_floor():
			break
	_release()
	_expect(not caught and _boot().y > _jet.position.y - 25, "a missed bridge is never an upstream jump")
