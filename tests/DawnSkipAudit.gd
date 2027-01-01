extends "res://tests/RidgeRide.gd"

const Pool := preload("res://scripts/patrol/DawnSkip.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Gifts := Pool.Gifts
var _pond: Pool


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var camp := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	await _arrive("melt_nave", 21491)
	_pond = _map.active.get_node("DawnSkip")
	var sheet := Survey.new()
	_map.survey_routes(sheet)
	var before := sheet.floor_runs(_room.id).size()
	_expect(not _pond._bird.visible and _pond._steps[0].disabled, "still glass before the wheel")
	GameManager.set_story_flag(Pool.JOB)
	await _frames(44)
	_expect(_pond._bird.visible and sheet.floor_runs(_room.id).size() == before + 1, "one visible landing")
	await _frames(66)
	_expect(sheet.floor_runs(_room.id).size() == before + 3 and _pond._glass._heat == 1.0,
			"dawn reveals three real footholds")
	await _hop()
	_expect(_pond._seat == 0, "reach the bow without the suit")
	await _hop()
	_expect(_pond._seat == 1 and not _pond._won, "the first jump stops in the glass")
	await _hop()
	_finish()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	await _arrive("melt_nave", 22790)
	_pond = _map.active.get_node("DawnSkip")
	_expect(_pond._won and _pond._hot and not _pond._steps[2].disabled, "the sun survives a restart")
	await _leave_hill()
	SaveSystem.apply_progress(camp, true)
	for key in [Pool.JOB, Pool.Hammer.WIN, Gifts.FLOAT_RING.part, Gifts.FLOAT_RING.service]:
		GameManager.set_story_flag(key)
	EquipmentManager.equip(Gifts.FLOAT_RING.slot)
	for move in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(move)
	await _load_hill("ChimeFault")
	await _water(true)
	await _water(false)
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("DAWN_SKIP_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _hop() -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right")
	await _land()
	Input.action_press("brake")
	await _frames(18)
	_release()


func _water(cut: bool) -> void:
	# This angle grazes the bottom corner of the first skiff. A side
	# strike there used to take all but 48 px/s of a 1070 px/s leap.
	await _arrive("melt_nave", 21040)
	_pond = _map.active.get_node("DawnSkip")
	await _coast(21324)
	Input.action_press("jump")
	Input.action_press("move_right")
	await _frames(15)
	_expect(_rider.velocity.x > 900 and _foot().y < 875 and not _rider.is_on_floor(),
			"float ring clears the underside")
	if cut:
		_release()
		await _frames(114)
		_expect(_on(_room.ground) and not _pond._won and not _pond._banked, "cut short below the reflection")
	else:
		await _frames(88)
		_expect(not _rider.is_on_floor() and _pond._from == 1 and _pond._banked, "echo carries a held jump")
		await _land()
		_finish()
	_expect(_rider.get_collision_exceptions().is_empty() and _rider.hp == GameManager.player_max_hp,
			"clear the contact exception and stop safely")


func _finish() -> void:
	_expect(_pond._seat == 2 and _pond._won and GameManager.has_story_flag(Pool.WIN),
			"send the gold swallow to the ridge")
	_expect(_rider.hp == GameManager.player_max_hp, "safe arrival")
