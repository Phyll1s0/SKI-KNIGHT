extends "res://tests/FirstAscentAudit.gd"

const Light := preload("res://scripts/patrol/LastLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
var forest: Node


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or GameManager.developer_mode_enabled:
		get_tree().quit(2)
		return
	forest = load("res://scenes/maps/ForestPost.tscn").instantiate()
	forest.area_title = ""
	get_tree().root.add_child(forest)
	get_tree().current_scene = forest
	rider = forest.get_node("Player")
	await _place("lantern_mile", 16980)
	await _jump(17170, KEY_D, 43)
	await _jump(19370, KEY_D, 42)
	await _jump(20615, KEY_D, 49)
	await _wait_for(Light.MILE)
	await _place("lantern_tarn", 12480)
	await _jump(12150, KEY_A, 45)
	await _stop_at(forest.active.route.origin.x + 11390)
	await _jump(11488, KEY_D, 56)
	await _wait_for(Light.LAKE)
	await _place("short_rise", 18600)
	var start: int = forest.active.route.origin.x
	await _stop_at(start + 21220)
	_expect(not GameManager.has_story_flag(Light.HOME) and _at().y > 1070, "road stole the light")
	await _stop_at(start + 18600)
	await _jump(19140, KEY_D, 49)
	# Miss the break, come to rest in the middle, climb back in the
	# opposite direction, then make the turn on the original pair of skis.
	await _stop_at(start + 20445)
	_expect(not GameManager.has_story_flag(Light.HOME) and _at().y > 970 and _at().y < 1080,
			"missed the catch below the mail route: " + str(_at()))
	await _jump(20115, KEY_A, 42)
	await _stop_at(start + 19670)
	await _jump(20060, KEY_D, 53)
	await _wait_for(Light.HOME)
	for target in ["night_green", "short_rise"]:
		if not forest.active.gates.has(target):
			failures.append("missing reverse passage: " + target)
			break
		var gate = forest.active.gates[target]
		_expect(gate.can_focus() and InteractionFocus.focused == gate, "inactive pass: " + target)
		await _tap(KEY_F)
		_hold([KEY_S])
		await _frames(120)
		_expect(forest.active.route.id == target and rider.is_on_floor(), "missed " + target)
	_hold([])
	if forest.active.route.id == "short_rise":
		var returned: Light = forest.active.get_node("LastLantern")
		_expect(returned._home and not returned.is_physics_processing(), "lit post reset on return")
	_expect(not GameManager.has_story_flag("night_baton") and not GameManager.has_story_flag("race_start"),
			"return shortcut completed a race")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("LAST_LANTERN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _place(id: String, x: int) -> void:
	var room: Dictionary = forest.book.routes[id]
	_hold([KEY_S])
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, x) + Vector2.UP * 26)
	forest._refresh_room_membership()
	await _frames(16)
	_expect(rider.is_on_floor(), "missing valley floor in " + id)


func _at() -> Vector2:
	return forest.active.to_local(rider.global_position) + Vector2.DOWN * 24


func _jump(x: int, way: Key, duration: int) -> void:
	_hold([way])
	var side := 1 if way == KEY_D else -1
	for i in 480:
		if (_at().x - x) * side >= 0:
			break
		await _frames(1)
	print("LEAP ", _at(), " ", rider.velocity)
	_expect(rider.is_on_floor(), "missed takeoff " + str(x))
	await _hop(way, duration)
	print("AIR ", _at(), " ", rider.velocity)


func _wait_for(stamp: String) -> void:
	var relay: Light = forest.active.get_node("LastLantern")
	await _stop_at(forest.active.route.origin.x + relay._stop.x)
	print("STOP ", stamp, " ", _at(), " ", relay._keeper.position, " ", relay._aboard)
	var previous := relay._keeper.position
	for i in 121:
		await _frames(1)
		_expect(relay._keeper.position.distance_to(previous) < 16.0, "jump at the berth: " + stamp)
		previous = relay._keeper.position
	_expect(GameManager.has_story_flag(stamp) and relay._home, "lamp never lit: " + stamp)
	_expect(rider.hp == 100, "damaged: " + stamp)
