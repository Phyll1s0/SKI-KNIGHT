extends "res://tests/RidgeRide.gd"

const River := preload("res://scripts/patrol/LanternRiver.gd")
const Paper := preload("res://scripts/ui/TerrainSurvey.gd")
var _runway: River


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	for turn in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(turn)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD)
	var snow := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _enter(265)
	var sheet := Paper.new()
	_map.survey_routes(sheet)
	var count := sheet.floor_runs(_room.id).size()
	await _coast(3600)
	await _coast(7250)
	_expect(_attached() == 3 and _on(_room.ground), "plain valley road with no gifts")
	await _on_snow(_room.ground, 1574)
	Input.action_press("brake")
	await _swing(1)
	_release()
	_expect(_attached() == 2 and _runway._tops[1].disabled, "one clasp, not the distant ones")
	_expect(_on(_room.ground) and absf(_foot().x - 1574) < 50, "a parked cut does not tow the player")
	_expect(sheet.floor_runs(_room.id).size() == count + 1, "new rail on the active survey")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _enter(12202)
	_expect(_attached() == 2 and not _runway._tops[0].disabled, "one clasp after a stop")
	await _hop(1, 0)
	var one := Paper.new()
	_map.survey_routes(one)
	_expect(one.floor_runs(_room.id).size() == count + 1, "one new rail after return")
	await _leave_hill()
	SaveSystem.apply_progress(snow, true)
	# The first and last couriers sent their light. The forge is still
	# closed. Releasing its kite takes a real cut from the upper road.
	GameManager.set_story_flag(River.Village.HOME[0])
	GameManager.set_story_flag(River.Village.HOME[2])
	await _load_hill("MoonTraverse")
	await _enter(265)
	for i in 3:
		var action := "attack" if i == 1 else "jump"
		var x: float = River.HOOKS[i] - (135 if i == 1 else 260)
		await _coast(x)
		Input.action_press("move_right")
		Input.action_press(action)
		await _frames(49)
		_release()
		_expect(_attached() == 2-i, "when to let go of carp %d" % i)
		await _coast([2850, 5180, 7200][i])
		_expect(_rider.is_on_floor() and not _on(_room.ground), "high road %d" % i)
	_expect(_rider.hp == GameManager.player_max_hp, "safe across the ice and both arcades")
	await _arrive("last_orbit", 12202)
	_expect(not _runway._home, "release alone cannot finish the river")
	GameManager.take_damage(41)
	var hurt: int = _rider.hp
	await _hop(1, 0)
	await _coast(12521, true)
	await _hop(-1, 1)
	await _coast(12210, true)
	await _hop(1, 2)
	await _coast(12990, true)
	_expect(_runway._home and _rider.hp == hurt + 21, "touch the high light once")
	await _coast(13494)
	await _land()
	_expect(_on(_room.ground) and _rider.hp == hurt + 21, "land on the east bank")
	await _arrive("flag_base", 246)
	var away := Paper.new()
	_map.survey_routes(away)
	_expect(away.floor_runs("last_orbit").size() == count + 3, "three strokes away from the bowl")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _enter(12200)
	GameManager.take_damage(26)
	hurt = _rider.hp
	for i in 3:
		var span := PackedVector2Array(River.STEPS[i])
		var point: Vector2 = _room.origin + Land.foot(span, 12580) + Vector2.UP * 27
		_expect(_map.book.settle_position(point) == point, "the same high rail on resume %d" % i)
		await _on_snow(span, 12580)
		_expect(_runway._seat == i and _runway._home, "the three lamps stayed up")
	await _coast(12977, true)
	_expect(_rider.hp == hurt, "the high light cannot heal twice")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("LANTERN_RIVER_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _enter(x: float) -> void:
	await _arrive("last_orbit", x)
	_runway = _map.active.get_node("LanternRiver")


func _attached() -> int:
	return _runway._tops.filter(func(top): return top.disabled).size()


func _hop(way: int, target: int) -> void:
	Input.action_press("brake")
	Input.action_press("jump")
	Input.action_press("move_right" if way > 0 else "move_left")
	await _frames(2)
	Input.action_release("brake")
	await _land()
	_expect(_runway._seat == target, "reach carp %d at %s" % [target, _foot()])
