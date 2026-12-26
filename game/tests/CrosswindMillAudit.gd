extends "res://tests/FirstAscentAudit.gd"

const Mill := preload("res://scripts/patrol/CrosswindMill.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const ARCH := 3
var world: Node2D
var runs := 0
var headwind := false


func _run() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	world = preload("res://scenes/maps/WindAbbey.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	rider = world.get_node("Player")
	await _frames(8)
	var flags := GameManager.story_flags.duplicate()
	var gold := GameManager.gold
	var xp := GameManager.player_exp
	_chart()
	await _ride(15020, 17730, [], [])
	await _ride(17770, 15020, [], [])
	await _ride(15020, 17730, [15490], [ARCH])
	await _ride(17770, 15020, [17660], [ARCH])
	await _ride(15020, 17730, [15490, 16500], [ARCH, 0])
	await _ride(17770, 15020, [17660, 16950], [ARCH, 0, ARCH])
	await _ride(15020, 15020, [15490, 16500], [ARCH, 0, ARCH], "miss")
	await _ride(15020, 15020, [15490, 16500], [ARCH, 0, 1, ARCH], "turn")
	await _ride(720, 3460, [], [])
	await _ride(3460, 720, [], [])
	await _ride(720, 3460, [935], [0])
	await _ride(3460, 720, [3340], [2])
	await _ride(720, 3460, [935, 1540], [0, 1], "spill")
	await _ride(3460, 720, [3340, 2890], [2, 1, 0])
	await _ride(720, 3460, [935, 1540], [0, 1, 2])
	await _ride(15020, 15020, [15490, 16500], [ARCH, 0, 1, ARCH], "turn", 65)
	await _ride(720, 3460, [935, 1540], [0, 1, 2])
	_expect(headwind, "exposed cutters never slowed the return")
	_expect(flags == GameManager.story_flags, "optional line changed progress")
	_expect(gold == GameManager.gold and xp == GameManager.player_exp, "optional line changed economy")
	get_tree().current_scene = self
	world.free()
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("CROSSWIND_MILL_AUDIT_OK runs=", runs)
	get_tree().quit(0 if failures.is_empty() else 1)


func _chart() -> void:
	var paper := Survey.new()
	world.survey_routes(paper)
	var other := {"id": "west_tooth", "chapter": 1, "decks": []}
	Mill.lay(other)
	_expect(other.decks.is_empty(), "mill crossed chapters")
	for room: Dictionary in world.book.routes.values():
		if room.id not in ["west_tooth", "boreal_porch"]:
			_expect(not room.has("mill_beds"), "mill outside its two rooms")
			continue
		var west: bool = room.id == "west_tooth"
		_expect(room.width == (21450 if west else 14950), room.id + " width")
		_expect(room.has("overlooks") and room.has("zoom"), room.id + " sightline")
		if not west:
			_expect(room.lifts.size() == 1 and room.lifts[0][2] == "east_wheel", "changed winch")
			_expect(room.ports[2].lock == "crosswind_hook", "changed latch")
		for port in room.ports:
			var berth: Vector2 = room.origin + port.place + Vector2.UP * 26
			_expect(world.book.settle_position(berth) == berth, room.id + " lost old berth")
		for deck in room.decks:
			var rail: PackedVector2Array = deck.surface
			var at: Vector2 = room.origin + rail[1]
			_expect(paper.runs[room.id].has([room.origin + rail[0], at, false]), room.id + " chart")
			_expect(world.book.settle_position(at + Vector2.UP * 26) == at + Vector2.UP * 26, room.id + " upper save")


# Stage only the original low approach. From here on, use the same keyboard
# events as FirstAscent; count contacts, not crossings of a waypoint in air.
func _ride(start: int, finish: int, jumps: Array, expected: Array, path := "", wait := 25) -> void:
	runs += 1
	var west := start > 10000
	var room: Dictionary = world.book.routes.west_tooth if west else world.book.routes.boreal_porch
	if world.active.route.id != room.id:
		rider.travel_rescue_passage(room.origin + Land.foot(room.ground, start) + Vector2.UP * 25)
		world._refresh_room_membership()
		world._adjust_view()
		await _frames(7)
	else:
		await _stop_at(start)
	var mill := world.active.get_node_or_null("CrosswindMill") as Mill
	if not mill:
		failures.append("mill missing in " + room.id)
		return
	var hp: int = rider.hp
	var trace := "%s %d %s: " % [room.id, start, path]
	var way := 1 if start <= finish else -1
	var touched := []
	var index := 0
	var hop := -100
	var stopped := false
	var slide := false
	var cut := false
	var speed := 0.0
	var lip := 0.0
	var framed := true
	for tick in 950:
		var foot := mill.to_local(rider.global_position) + Vector2.DOWN * 24
		var bed := mill._support(foot)
		if west and rider.is_on_floor():
			var arch: PackedVector2Array = room.sections[5].bridge
			if foot.x >= arch[0].x and foot.x <= arch[-1].x and absf(Land.foot(arch, foot.x).y - foot.y) < 5:
				bed = ARCH
		if bed >= 0 and (touched.is_empty() or touched.back() != bed):
			touched.append(bed)
			trace += "%d@%d " % [bed, foot.x]
		framed = framed and rider.get_viewport_rect().grow(-25).has_point(rider.get_global_transform_with_canvas().origin)
		slide = slide or mill._slide * way > 0
		cut = cut or (bed == 1 and mill._cut > 0.75 and rider.velocity.x < -350)
		if west and bed == 1 and foot.x < 17000 and mill._lee < 0.1:
			headwind = headwind or (speed < -120 and rider.velocity.x > speed + 4)
		speed = rider.velocity.x
		if not west and bed == 1 and foot.x > 2600 and way > 0:
			lip = speed
		if (start != finish or stopped) and (foot.x - finish) * way >= 0 and rider.is_on_floor():
			break
		if start == finish and not stopped and foot.x >= 17200:
			_hold([KEY_S])
			await _frames(wait)
			way = -1
			hop = tick
			stopped = true
		elif path == "spill" and not stopped and foot.x > 2110:
			_hold([KEY_S])
			await _frames(78)
			stopped = true
		elif index < jumps.size() and (foot.x - jumps[index]) * way >= 0:
			hop = tick
			index += 1
		var keys := [KEY_D if way > 0 else KEY_A]
		if tick - hop < (4 if path == "miss" and stopped else 38):
			keys.append(KEY_SPACE)
		_hold(keys)
		await _frames(1)
	_hold([])
	var end := mill.to_local(rider.global_position) + Vector2.DOWN * 24
	trace += "end=" + str(end)
	_expect(touched == expected and index == jumps.size(), trace + " expected " + str(expected))
	_expect(rider.is_on_floor() and absf(end.y - Land.foot(room.ground, end.x).y) < 5 and
			(end.x - finish) * way >= 0 and hp == rider.hp, trace + " unsafe rejoin")
	_expect(framed, trace + " camera")
	_expect(cut == (west and expected.has(1)) and slide == (not west and expected.has(1)), trace + " mechanism")
	if not west and way > 0 and expected.has(1):
		_expect(lip > 430 if path != "spill" else (lip > 0 and lip < 320), trace + " eave speed " + str(lip))
