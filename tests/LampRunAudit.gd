extends "res://tests/SkiTraversalAudit.gd"

const Lights := preload("res://scripts/patrol/LampRun.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
var _mine: Node2D
var _rider: CharacterBody2D


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") \
			or GameManager.developer_mode_enabled or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	_expect(Lights.extra_light() == Vector2.ZERO, "no extra light at departure")
	await _enter()
	var initial := GameManager.gold
	var earned := 0
	for key in Lights.LINES:
		var room: Dictionary = _mine.book.routes[key]
		var line: Lights = await _find(room)
		var side := 1 if key in ["east_bearings", "blue_log"] else -1
		_expect(line.stops.size() >= 3 and not line._complete, key + " optional line")
		await _ride(room, line, -side, 0)
		_expect(_mine.heat > 0 and not line._complete and GameManager.gold == initial + earned,
			key + " warm low road, no payout")
		if key == "flame_basin":
			await _ride(room, line, side, 1)
			_expect(not line._complete and GameManager.gold == initial + earned,
				"a partial double crest is not enough")
			_expect(not line._lamps[0].material.get_shader_parameter("burning"), "reset the missed crossing")
		var prior := Lights.extra_light()
		await _ride(room, line, side, line._lamps.size())
		earned += 6 * line._lamps.size()
		var archive := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(line._complete and archive.story_flags.get(line._flag, false) and
			archive.gold == initial + earned, key + " save the light with the purse")
		_expect(Lights.extra_light().x > prior.x, key + " extend the light")
	var lit := Lights.extra_light()
	await _leave()
	# Rebuild each actual hillside from the slot and make the return jump.
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	GameManager.story_flags.clear()
	SaveSystem.apply_progress(saved, true)
	await _enter()
	for key in Lights.LINES:
		var room: Dictionary = _mine.book.routes[key]
		var line: Lights = await _find(room)
		var side := -1 if key in ["east_bearings", "blue_log"] else 1
		_expect(line._complete and line._lamps.all(func(lamp): return lamp.material.get_shader_parameter("burning")),
			key + " lights survive the trip")
		await _ride(room, line, side, line._lamps.size())
		_expect(GameManager.gold == initial + earned and Lights.extra_light() == lit, key + " no repeated payout")
	await _leave()
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("LAMP_RUN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _enter() -> void:
	_mine = preload("res://scenes/maps/ChimeFault.tscn").instantiate()
	_mine.area_title = ""
	get_tree().root.add_child(_mine)
	get_tree().current_scene = _mine
	await _frames(7)
	_rider = _mine.get_node("Player")


func _leave() -> void:
	get_tree().current_scene = self
	_mine.free()
	await _frames(5)


func _find(room: Dictionary) -> Lights:
	var start: Vector2 = _mine.book.course_mark(room, Lights.LINES[room.id][0], 0.29)
	_rider.travel_rescue_passage(room.origin + start + Vector2.UP * 32)
	await _frames(5)
	return _mine.active.get_node("LampRun")


# Start on the approach. Once moving, only use direction and jump.
func _ride(room: Dictionary, line: Lights, way: int, jumps: int) -> void:
	var points := line.stops.duplicate()
	if way < 0:
		points.reverse()
	var approach := Land.foot(room.ground, points[0].x - way * 315)
	_rider.travel_rescue_passage(room.origin + approach + Vector2.UP * 28)
	await _frames(9)
	var action := "move_right" if way == 1 else "move_left"
	var health := GameManager.player_hp
	var mark := 1
	var lag := 215 if room.id == "blue_log" else 165
	Input.action_press(action)
	for frame in 820:
		await get_tree().physics_frame
		var gap: float = (points[mark].x + room.origin.x - _rider.global_position.x) * way
		if mark <= jumps and _rider.is_on_floor() and gap <= lag and gap > 0:
			Input.action_press("jump")
		if gap <= 0:
			Input.action_release("jump")
			mark += 1
			if mark == points.size():
				break
	Input.action_release("jump")
	Input.action_release(action)
	await _frames(4)
	var where := "%s %d jumps=%d" % [room.id, way, jumps]
	_expect(mark == points.size() and GameManager.player_hp == health, where + " safe runout")
	_expect((_rider.wax_remaining > 0) == (jumps == line._lamps.size()), where + " runners warm only after all jumps")
