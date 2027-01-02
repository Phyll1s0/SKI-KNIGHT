extends "res://tests/RidgeRide.gd"

const Hall := preload("res://scripts/patrol/AbbeyGlass.gd")
const Stair := preload("res://scripts/patrol/PrismWalk.gd")
var _glass: Hall
var _way: Stair


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	GameManager.set_story_flag("rescue_kite")
	await _load_hill("WindAbbey")
	await _fall()
	await _approach()
	await _windows()
	# The third light was lit in the hall, without the return loaded.
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("WindAbbey")
	for x in [5105, 5530, 5690, 6390]:
		await _climb(x)
	await _coast(7620)
	_expect(_rider.hp == GameManager.player_max_hp, "leave on the far side undamaged")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("ABBEY_GLASS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _back(x: float) -> void:
	await _arrive("kite_run", x)
	_way = _map.active.get_node("PrismWalk")


func _fall() -> void:
	# The old jump can clear the first shoulder and miss the far
	# half of the broken viaduct, 445 px above the bottom.
	await _back(4143)
	await _coast(4650)
	Input.action_press("jump")
	await _coast(5370)
	_expect(_on(_room.sections[1].bridge.slice(0,3)), "land on the west spur")
	await _coast(6980)
	_expect(_on(_room.ground) and _rider.hp == GameManager.player_max_hp,
			"fall through the old gap without losing health")


func _approach() -> void:
	await _arrive("slack_hall", 17678)
	_glass = _map.active.get_node("AbbeyGlass")
	await _coast(Hall.AT[1])
	await _coast(22630)
	for word in Hall.LIT:
		_expect(not GameManager.has_story_flag(word), "a straight passage keeps " + word + " dark")
	await _arrive("slack_hall", Hall.AT[2])
	_expect(not GameManager.has_story_flag(Hall.LIT[2]), "a travel brake is not a pull")
	await _arrive("slack_hall", Hall.AT[1])
	var pane := _glass._panes[1]
	var before: float = pane.grip.y
	GameManager.set_story_flag("trout_released")
	await _frames(2)
	_expect(_glass._gift(1) and pane.grip.y > before + 13, "the freed trout lowers its own ring")
	GameManager.set_story_flag("trout_released", false)
	for side in 2:
		GameManager.set_story_flag(Hall.Twins.mark("weather_tower",side))
	_expect(_glass._gift(2) and not _glass._gift(0), "the joined span carries wind to the crane")


func _windows() -> void:
	# Open the third pane first. It must leave a reachable low step.
	await _arrive("slack_hall", 21304)
	await _coast(Hall.AT[2] - 187)
	Input.action_press("brake")
	await _frames(4)
	_release()
	await _frames(3)
	_expect(GameManager.has_story_flag(Hall.LIT[2]) and _rider.wax_remaining > 0,
			"an early brake draws wind, releasing it warms the runners")
	await _back(5310)
	_expect(_way._order == [2], "only the crane is back")
	_survey(1)
	await _on_snow(_way._rails[0], 5700)
	await _arrive("slack_hall", 19280)
	await _coast(Hall.AT[1] - 170)
	Input.action_press("jump")
	Input.action_press("move_right")
	await _frames(3)
	_release()
	await _land()
	_expect(GameManager.has_story_flag(Hall.LIT[1]), "a short jump through the fish ring")
	await _back(5340)
	_survey(2)
	await _arrive("slack_hall", 19314)
	await _coast(Hall.AT[0])
	Input.action_press("move_left")
	Input.action_press("attack")
	await _frames(17)
	_release()
	_expect(GameManager.has_story_flag(Hall.LIT[0]), "a late downhill cut catches the bell pull")
	for key in Hall.LIT:
		_expect(SaveSystem.read_slot(SaveSystem.active_slot).story_flags.get(key,false),
				"save the lit window " + key)


func _survey(count: int) -> void:
	for i in 3:
		var rail: PackedVector2Array = _way._rails[i]
		var center := _way.to_global(rail[0].lerp(rail[1],0.5))
		_expect(_way._steps[i].disabled == (i >= count) and _way._beams[i].visible == (i < count),
				"paint only solid steps, level " + str(i))
		_mapped_floor(_map, "kite_run", center, i < count, "lit windows " + str(count))
		if i < count:
			var seat := center + Vector2.UP * 28
			_expect(_map.book.settle_position(seat) == seat, "keep the saved ski above the glass")


func _climb(x: int) -> void:
	await _back(4560 if x < 5750 else 6900)
	_survey(3)
	_rider.wax_remaining = 0
	await _coast(x)
	for i in 3:
		var west := i == 1 or (i == 0 and x > 5750)
		Input.action_press("move_left" if west else "move_right")
		Input.action_press("jump")
		await _frames(3)
		_release()
		await _land()
		_expect(_way._level == i and _on(_way._rails[i]),
				"from %d level %d at %s" % [x, i, _foot()])
	_expect(_rider.hp == GameManager.player_max_hp and _rider.wax_remaining > 0,
			"reach the old bridge by the three stained-glass steps")
