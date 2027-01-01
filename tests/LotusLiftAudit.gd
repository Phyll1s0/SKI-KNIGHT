extends "res://tests/RidgeRide.gd"

const Flower := preload("res://scripts/patrol/LotusLift.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
var _flower: Flower
var _sheet: Survey
var _floors := 0


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var camp := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	await _start_leaf(22150)
	await _coast(22745, true)
	_expect(not _flower._charged and not _flower._taken and _on(_room.ground), "ski through the basin")
	await _start_leaf(22150)
	await _turn(1)
	_expect(_flower._charged and _runs() == _floors + 1, "the west leaf opens")
	await _turn(1)
	_expect(_flower._standing(_foot() - _flower.position) == 0, "the lower leaf catches a short jump back")
	await _coast(22760, true)
	await _frames(34)
	_expect(_on(_room.ground) and _runs() == _floors, "leave early and let the leaf fold back")
	_expect(not _flower._taken and not GameManager.has_story_flag(Flower.WIN), "no ember below the high leaf")
	await _ascent(22150, false)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	await _start_leaf(22212)
	_expect(_flower._taken and not _flower._bud._globe.visible, "do not issue the ember twice")
	_expect(not _flower._charged and not _flower._turned and _flower._tops[2].disabled, "reload the closed flower")
	await _leave_hill()
	SaveSystem.apply_progress(camp, true)
	GameManager.set_story_flag(Gifts.WHEEL.part)
	GameManager.set_story_flag(Gifts.WHEEL.service)
	GameManager.set_story_flag("sun_brace")
	EquipmentManager.equip(Gifts.WHEEL.slot)
	await _load_hill("ChimeFault")
	await _ascent(22585, true)
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("LOTUS_LIFT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _start_leaf(x: int) -> void:
	await _arrive("ore_petal", x)
	_flower = _map.active.get_node("LotusLift")
	_sheet = Survey.new()
	_map.survey_routes(_sheet)
	_floors = _runs()


func _runs() -> int:
	return _sheet.floor_runs("ore_petal").size()


func _ascent(x: int, automatic: bool) -> void:
	await _start_leaf(x)
	for i in 3:
		var side: int = [1 if x < Flower.ROOT else -1, -1, 1][i]
		await _turn(side, automatic and i == 0)
		_expect(_flower._standing(_foot() - _flower.position) == i, "board leaf %d from %d" % [i, x])
		_expect(_runs() == _floors + mini(i + 1, 2), "chart only the solid leaves")
		_expect(not _flower._taken and not GameManager.has_story_flag(Flower.WIN), "reach for the ember first")
	await _turn(1)
	_expect(_flower._taken and GameManager.has_story_flag(Flower.WIN), "light the bell after the last jump")
	_expect(_on(_room.ground) and _rider.hp == GameManager.player_max_hp, "return safely to the road")
	_expect(_runs() == _floors and not _flower._charged, "the valley can be climbed again")


func _turn(way: int, hands_free := false) -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right" if way > 0 else "move_left")
	for tick in 165:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_release()
	if not hands_free:
		Input.action_press("brake")
	await _frames(70)
	_release()
