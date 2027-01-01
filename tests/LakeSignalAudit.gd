extends "res://tests/RidgeRide.gd"

const Lake := preload("res://scripts/patrol/LakeSignal.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var opening := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	var quiet := await _at("undertone")
	_expect(not quiet._ice, "the first echo casts no invisible bridge")
	await _leave_hill()
	await _load_hill("RimeWorks")
	var first := await _cross("moor_line", 1)
	_expect(first._answered == [true, false] and not Lake._open("undertone"), "a single reply")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("RimeWorks")
	first = await _cross("moor_line", 2)
	_expect(Lake.complete("moor_line") and Lake._open("undertone"), "the second reply after reloading")
	GameManager.set_story_flag(Lake.Gifts.FLOAT_RING.part)
	GameManager.set_story_flag(Lake.Gifts.FLOAT_RING.service)
	EquipmentManager.unequip(Lake.Gifts.FLOAT_RING.slot)
	var bare := await _cross("colour_pass", 0)
	_expect(bare._answered == [false, false], "an unworn suit cannot ring the bells")
	await _leave_hill()
	EquipmentManager.equip(Lake.Gifts.FLOAT_RING.slot)
	await _load_hill("RimeWorks")
	var water := await _cross("colour_pass", 0)
	_expect(Lake.complete("colour_pass") and water._calves[1].visible, "skimming the second crystal")
	await _leave_hill()
	EquipmentManager.unequip(Lake.Gifts.FLOAT_RING.slot)
	await _load_hill("ChimeFault")
	await _cross("undertone", 3)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(Lake.complete("undertone"), "strike both bells travelling west")
	await _load_hill("MoonTraverse")
	await _drop()
	await _leave_hill()
	SaveSystem.apply_progress(opening, true)
	GameManager.set_story_flag(Lake.TRACE)
	_expect(Lake._open("undertone") and not Lake._open("shadow_cup"), "an old gauge opens the well")
	GameManager.set_story_flag(Lake.FORK)
	await _load_hill("MoonTraverse")
	await _cross("shadow_cup", 1)
	_expect(Lake.complete("shadow_cup"), "the old fork answers the second call")
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("LAKE_SIGNAL_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _at(key: String) -> Lake:
	var plan: Array = Lake.SOUNDS[key]
	var side := signf(plan[1].x - plan[0].x)
	await _arrive(key, plan[0].x - 171 * side)
	return _map.active.get_node("LakeSignal")


func _board(key: String) -> Lake:
	var tide := await _at(key)
	_expect(tide._ice != null, key + " opening")
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right" if tide._way == 1 else "move_left")
	await _land()
	Input.action_press("brake")
	_expect(tide._aboard and tide._hauling, key + " jump from the valley")
	return tide


func _cross(key: String, cuts: int) -> Lake:
	var tide := await _board(key)
	if not tide._aboard:
		return tide
	var sheet := Survey.new()
	_map.survey_routes(sheet)
	_expect(sheet.cabins.has(tide._ice) and tide._ice.survey_track().size() > 2, key + " live track")
	var next := 0
	var count := 0
	for i in 660:
		if tide._travel >= 1:
			break
		if next < 2 and (tide._posts[next].position.x - _foot().x) * tide._way < 91:
			if cuts & (1 << next):
				Input.action_press("attack")
				count = 5
			next += 1
		if count > 0:
			count -= 1
			if count == 0:
				Input.action_release("attack")
		await _frames(1)
	await _frames(4)
	_expect(tide._aboard and _foot().distance_to(Lake.SOUNDS[key][1]) < Lake.HALF, key + " both crests")
	_expect(GameManager.player_hp == GameManager.player_max_hp, key + " full health on arrival")
	return tide


func _drop() -> void:
	var tide := await _board("shadow_cup")
	for i in 346:
		if tide._travel > 0.37:
			break
		await _frames(1)
	_release()
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(32)
	await _land()
	_expect(not tide._aboard and _rider.is_on_floor(), "leave the whale along the opposite bank")
	_expect(GameManager.player_hp == GameManager.player_max_hp and not Lake.complete("shadow_cup"),
			"the spray catches a fall without marking the bells")
