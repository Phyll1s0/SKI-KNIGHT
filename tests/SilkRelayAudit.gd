extends "res://tests/RidgeRide.gd"

const Loom := preload("res://scripts/patrol/SilkRelay.gd")
const Paper := preload("res://scripts/ui/TerrainSurvey.gd")
var _course: Loom


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var camp := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _enter(3800)
	var sheet := Paper.new()
	_map.survey_routes(sheet)
	var rows := sheet.floor_runs(_room.id).size()
	await _coast(5320, true)
	_expect(_on(_room.ground) and _course._tops[1].disabled, "the low path never pulls the thread")
	await _on_snow(_room.ground, 4235)
	await _hop(1, 0)
	_expect(not GameManager.has_story_flag(Loom.MARKS[0]), "a touch alone doesn't pay out the silk")
	# The rider can jump as soon as the leading swallow leaves the drum.
	Input.action_press("move_right")
	for i in 156:
		await get_tree().physics_frame
		if _course._steps[1] > 0:
			break
	_release()
	_expect(_course._steps[1] > 0 and _course._tops[1].disabled
			and sheet.floor_runs(_room.id).size() == rows, "slack silk is not a floor")
	await _hop(-1, 1)
	_expect(sheet.floor_runs(_room.id).size() == rows + 1, "ink follows the taut return length")
	if not GameManager.has_story_flag(Loom.MARKS[1]):
		await _coast(4250, true)
	await _hop(1, 2)
	_expect(sheet.floor_runs(_room.id).size() == rows + 2, "third surface")
	_expect(not _course._fastened, "loom needs the last bird")
	await _coast(5592, true)
	_expect(_course._fastened and GameManager.has_story_flag(Loom.WIN), "unassisted fold")
	await _coast(6124)
	await _land()
	_expect(_on(_room.ground) and _rider.hp == GameManager.player_max_hp, "safe exit over the hollow")
	await _arrive("flag_base", 235)
	var away := Paper.new()
	_map.survey_routes(away)
	_expect(away.floor_runs("last_banner").size() == rows + 2, "same cloth after leaving")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _enter(4335)
	for i in 3:
		var span := PackedVector2Array(Loom.LINES[i])
		var old: Vector2 = _room.origin + Land.foot(span, 4265) + Vector2.UP * 30
		_expect(_map.book.settle_position(old) == old, "a saved ski on the same ribbon")
		await _on_snow(span, 4265)
		_expect(_course._seat == i and _course._fastened, "thread tension after reload")
	await _leave_hill()
	SaveSystem.apply_progress(camp, true)
	GameManager.set_story_flag("woven_shelter")
	await _load_hill("MoonTraverse")
	await _enter(4260)
	await _hop(1, 0)
	_expect(GameManager.has_story_flag(Loom.MARKS[0]), "completed tapestries pay out the first fold early")
	await _frames(31)
	await _hop(-1, 1)
	_expect(GameManager.has_story_flag(Loom.MARKS[1]) and not _course._fastened, "one more return to ski")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SILK_RELAY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _enter(x: float) -> void:
	await _arrive("last_banner", x)
	_course = _map.active.get_node("SilkRelay")


func _hop(side: int, target: int) -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	Input.action_press("move_right" if side == 1 else "move_left")
	await _frames(2)
	Input.action_release("brake")
	await _land()
	_expect(_course._seat == target, "reach ribbon %d, at %s" % [target, _foot()])
