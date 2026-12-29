extends "res://tests/SkiTraversalAudit.gd"

const Tide := preload("res://scripts/patrol/TideBalance.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
var map: Circuit
var rider: CharacterBody2D
var room: Dictionary
var rig: Tide


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	map = preload("res://scenes/maps/RimeWorks.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	rider = map.get_node("Player")
	await _frames(8)
	var flags := GameManager.story_flags.duplicate()
	var money := Vector2i(GameManager.gold, GameManager.player_exp)
	var other := {"chapter": 1, "id": "pendulum"}
	Tide.lay(other)
	_expect(not other.has("tide_balance"), "do not mount outside the second act")
	for route in map.book.routes.values():
		_expect(route.has("tide_balance") == (route.id in ["pendulum", "ebb_chime"]), "scope " + route.id)
	if not failures.is_empty():
		push_error(str(failures))
		get_tree().quit(1)
		return
	for id in ["pendulum", "ebb_chime"]:
		var ends := Vector2(17900, 21240) if id == "pendulum" else Vector2(3810, 6270)
		await _low(id, ends.x, ends.y)
		await _low(id, ends.y, ends.x)
		_survey()
		await _frame(id)
	var old := SaveSystem.capture_progress().duplicate(true)
	await _miss()
	await _clock()
	flags[Tide.WOUND] = true
	_expect(GameManager.story_flags == flags, "unrelated flag at the clock")
	await _boat()
	flags[Tide.HOME] = true
	var sailed := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(sailed.story_flags == flags and GameManager.story_flags == flags, "only two new memories")
	SaveSystem.apply_progress(sailed, true)
	await _downhill()
	await _return_ferry()
	_expect(flags == GameManager.story_flags and money == Vector2i(GameManager.gold, GameManager.player_exp),
			"repeat ride changed a task or the economy")
	SaveSystem.apply_progress(old, true)
	await _start("pendulum", 18400)
	_expect(not GameManager.has_story_flag(Tide.WOUND) and not _powered(), "old clock is still unwound")
	await _start("ebb_chime", 4850)
	await _frames(190)
	_expect(not GameManager.has_story_flag(Tide.HOME) and rig._travel == 1.0, "no recall in old file")
	await _boat(true)
	_expect(not GameManager.has_story_flag(Tide.WOUND), "skiff should not wind the clock")
	get_tree().current_scene = self
	map.queue_free()
	await _frames(5)
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("TIDE_BALANCE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# Fixtures only place the skier on the original valley floor. Moving faces,
# the high line and both persistent changes must be reached on skis.
func _start(id: String, x: float) -> void:
	room = map.book.routes[id]
	var here: Vector2 = room.origin + Land.foot(room.ground, x) + Vector2.UP * 26
	_expect(map.book.settle_position(here) == here, "old berth shifted in " + id)
	rider.travel_rescue_passage(here)
	await _frames(10)
	rig = map.active.get_node("TideBalance")
	_expect(room.width == 25650 and rider.is_on_floor() and map.active.route.id == id, "setup " + id)


func _foot() -> Vector2:
	return map.active.to_local(rider.global_position) + Vector2.DOWN * 24


func _survey() -> void:
	var sheet := Survey.new()
	map.survey_routes(sheet)
	var rail: PackedVector2Array = room.tide_balance
	for i in range(1, rail.size()):
		_expect(sheet.runs[room.id].has([room.origin + rail[i - 1], room.origin + rail[i], false]),
				"missing surveyed span in " + room.id)
	for car in rig._cars:
		_expect(sheet.cabins.has(car) and room.rect.has_point(car.survey_track()[0]), "live position " + room.id)
	_expect(room.overlooks.size() >= 2 and room.zoom >= 0.87, "camera " + room.id)


func _frame(id: String) -> void:
	var clock := id == "pendulum"
	await _start(id, 18690 if clock else 6000)
	map._adjust_view()
	var canvas := map.active.get_global_transform_with_canvas()
	var screen := rider.get_viewport_rect()
	var bearing := Tide.AXLE if clock else Tide.EAST
	_expect(screen.has_point(canvas * _foot()) and screen.has_point(canvas * bearing),
			"moving deck and approach in view " + id)
	await _start(id, 19510 if clock else 4520)
	map._adjust_view()
	var yard := map.active.get_node("TrailYard") as Polygon2D
	for vertex in yard.polygon:
		var point := yard.get_global_transform_with_canvas() * vertex
		if not screen.has_point(point) or point.y < 90:
			_expect(false, "cut off landmark " + id + str(point))
			break


func _powered() -> bool:
	return rider.snow_patches.any(func(p): return p.bed == room.tide_balance and p.kind == Tide.Patch.TRACK)


func _low(id: String, start: float, finish: float) -> void:
	await _start(id, start)
	var flags := GameManager.story_flags.duplicate()
	var hp: int = rider.hp
	var way := signf(finish - start)
	var action := "move_right" if way > 0 else "move_left"
	var error := 0.0
	Input.action_press(action)
	for tick in 1200:
		var sole := _foot()
		if (sole.x - finish) * way >= 0:
			break
		error = maxf(error, absf(sole.y - Land.foot(room.ground, sole.x).y))
		await get_tree().physics_frame
	Input.action_release(action)
	print("TIDE LOW ", id, " ", way, " gap=", error, " end=", _foot())
	_expect((_foot().x - finish) * way >= 0 and error < 4 and hp == rider.hp, "low road " + id)
	_expect(flags == GameManager.story_flags, "progress under " + id)


func _hop(way: int, run: int, hold := 38) -> void:
	var action := "move_right" if way == 1 else "move_left"
	Input.action_press(action)
	await _frames(run)
	var start := _foot()
	var speed := rider.velocity.x
	Input.action_press("jump")
	var peak := start.y
	for i in 120:
		if i == hold:
			Input.action_release("jump")
		await get_tree().physics_frame
		peak = minf(peak, _foot().y)
		if i > 1 and rider.is_on_floor():
			break
	Input.action_release("jump")
	Input.action_release(action)
	var landing := _foot()
	Input.action_press("brake")
	await _frames(21)
	Input.action_release("brake")
	print("TIDE HOP ", start, " @", speed, " peak=", peak, " land=", landing,
			" stop=", _foot(), " aboard=", rig._aboard, " hp=", rider.hp)


func _clock() -> void:
	await _start("pendulum", 18225)
	var hp: int = rider.hp
	await _hop(1, 13)
	_expect(rig._aboard == 0, "board west pan")
	var lowest := -INF
	var highest := INF
	var gap := 0.0
	for tick in 224:
		var pan := rig._cars[0].position
		lowest = maxf(lowest, pan.y)
		highest = minf(highest, pan.y)
		gap = maxf(gap, absf(pan.y - _foot().y))
		gap = maxf(gap, absf(pan.y + rig._cars[1].position.y - Tide.REST * 2))
		await get_tree().physics_frame
	_expect(gap < 2 and lowest - highest > 43 and not _powered(), "loaded counterweight " + str(gap))
	for i in 246:
		if rig._cars[0].position.y > 802.0:
			break
		await get_tree().physics_frame
	await _hop(1, 26)
	_expect(rig._aboard == 1, "transfer onto east pan")
	for i in 246:
		if rig._cars[1].position.y < 774.0 and rig._load == -1:
			break
		await get_tree().physics_frame
	await _hop(1, 27)
	_expect(GameManager.has_story_flag(Tide.WOUND) and rider.hp == hp and _powered(), "clock landing")
	await _runout(21290)


func _runout(finish: float) -> void:
	var hp: int = rider.hp
	var way := signf(finish - _foot().x)
	var action := "move_right" if way > 0 else "move_left"
	Input.action_press(action)
	for tick in 530:
		if (_foot().x - finish) * way >= 0 and _on_ground():
			break
		await get_tree().physics_frame
	Input.action_release(action)
	var runout := (_foot().x - finish) * way
	print("TIDE REJOIN ", room.id, " ", _foot(), " hp=", rider.hp)
	_expect(runout >= 0 and runout < 235 and _on_ground() and rider.hp == hp, "rejoin " + room.id)


func _boat(turn_back := false) -> void:
	await _start("ebb_chime", 5050 if turn_back else 6020)
	var hp: int = rider.hp
	_expect(rig._bells.is_empty() == turn_back, "dock chime follows the clock independently")
	if turn_back:
		Input.action_press("move_right")
		for tick in 250:
			if _foot().x >= 5620:
				break
			await get_tree().physics_frame
		await _hop(1, 0)
	else:
		await _hop(-1, 7)
	_expect(rig._aboard == 0, "east pier")
	var dx := _foot().x - rig._cars[0].position.x
	var drift := 0.0
	for tick in (79 if turn_back else 161):
		drift = maxf(drift, absf(_foot().x - rig._cars[0].position.x - dx))
		await get_tree().physics_frame
	print("TIDE BERTH ", _foot(), " ", rig._travel)
	var ready := rig._travel > 0.33 and rig._travel < 0.45 if turn_back else rig._travel == 0.0
	_expect(rig._aboard == 0 and ready and drift < 12 and not GameManager.has_story_flag(Tide.HOME),
			"ferry across the inlet, drift " + str(drift))
	# Arrive at the pier or jump straight off the moving bow on the return tide.
	await _hop(-1, 0 if turn_back else 21)
	_expect(GameManager.has_story_flag(Tide.HOME) and rider.hp == hp, "upstream landing")
	await _runout(3760)


func _miss() -> void:
	var hp: int = rider.hp
	await _start("ebb_chime", 6020)
	await _hop(-1, 7)
	await _frames(21)
	Input.action_press("move_left")
	await _frames(48)
	Input.action_release("move_left")
	Input.action_press("brake")
	await _frames(211)
	Input.action_release("brake")
	_expect(rig._travel == 1.0 and rig._aboard < 0 and not GameManager.has_story_flag(Tide.HOME)
			and rider.hp == hp and _on_ground(), "empty boat returns after an early exit")
	await _start("pendulum", 18738)
	await _hop(1, 8)
	_expect(rig._aboard == 1, "second pan from below")
	await _hop(1, 19, 4)
	_expect(_on_ground() and not _powered() and rider.hp == hp, "short jump falls to snow for free")


func _on_ground() -> bool:
	return rider.is_on_floor() and absf(_foot().y - Land.foot(room.ground, _foot().x).y) < 2


func _downhill() -> void:
	await _start("pendulum", 21170)
	_expect(_powered(), "power on return")
	var hp: int = rider.hp
	var carried := false
	Input.action_press("move_left")
	for tick in 560:
		var at := _foot()
		if tick == 6:
			Input.action_press("jump")
		if tick == 46:
			Input.action_release("jump")
		if at.x < 20100 and at.x > 19800 and rider.is_on_floor() and at.y < 690 and rider.velocity.x < -480:
			carried = true
		if at.x < 18100:
			break
		await get_tree().physics_frame
	Input.action_release("jump")
	Input.action_release("move_left")
	print("TIDE RETURN ", _foot(), " hp=", rider.hp, " driven=", carried)
	_expect(carried and _on_ground() and rider.hp == hp, "power carries the reverse climb")


func _return_ferry() -> void:
	await _start("ebb_chime", 3890)
	var hp: int = rider.hp
	await _frames(159)
	_expect(rig._travel == 0.0, "west recall")
	var high := false
	Input.action_press("move_right")
	for tick in 480:
		if tick == 18:
			Input.action_press("jump")
		if tick == 51:
			Input.action_release("jump")
		if rider.is_on_floor() and _foot().y < 800 and _foot().x < 4760:
			high = true
		if _foot().x > 4960:
			break
		await get_tree().physics_frame
	Input.action_release("jump")
	Input.action_release("move_right")
	Input.action_press("brake")
	await _frames(183)
	Input.action_release("brake")
	print("TIDE RETURN BERTH ", _foot(), " ", rig._travel, " hp=", rider.hp, " high=", high)
	_expect(high and rig._aboard == 0 and rig._travel == 1.0 and rider.hp == hp,
			"eastbound ferry from the recovered bank")
	await _runout(6290)
