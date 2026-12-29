extends "res://tests/SkiTraversalAudit.gd"

const Rig := preload("res://scripts/patrol/ThreadShuttle.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Abbey := preload("res://scenes/maps/WindAbbey.tscn")
var world: Node2D
var rider: CharacterBody2D
var woven := 0
var runs := 0


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	var other := {"id": "fray_cliff", "chapter": 4, "decks": []}
	Rig.lay(other)
	_expect(not other.has("thread_beds") and other.decks.is_empty(), "rig crossed chapters")
	GameManager.story_flag_changed.connect(_flag)
	await _enter()
	var before := GameManager.story_flags.duplicate()
	var gold := GameManager.gold
	var xp := GameManager.player_exp
	_chart(false)
	await _ride(6800, 9900, [], "valley")
	await _ride(9900, 6870, [], "valley")
	await _ride(6800, 9900, [7080, 7920, 8640], "steps")
	await _ride(9900, 6870, [9710, 8900, 8160], "steps")
	await _ride(6800, 9900, [7080, -7550, 7920, 8640], "steps")
	await _ride(6800, 9900, [7080, -7830, 7955], "comb")
	await _ride(9900, 6870, [9710, -8970, 8850], "comb")
	await _ride(6800, 9900, [7080, -7840, 7840], "comb")
	await _ride(9900, 6870, [9710, -8960, 8960], "comb")
	await _ride(6800, 9900, [7080, -7830, 7955, 8660], "drop")
	await _ride(12490, 15900, [], "valley")
	await _ride(15980, 12510, [], "valley")
	await _ride(12490, 15900, [12890], "trestle")
	await _ride(15980, 12510, [15660], "trestle")
	await _ride(12490, 15900, [12890, 13210], "lee")
	await _ride(15980, 12510, [15660, 15340], "lee")
	await _ride(12490, 15900, [12890, 13210, 13530], "miss")
	await _ride(12490, 15900, [12890, 13210], "roof")
	await _ride(15980, 12510, [15660, 15340], "turn")
	_expect(woven == 0 and GameManager.story_flags == before, "lower routes granted progress")
	await _ride(12490, 15900, [12890, 13210, 13765], "transfer")
	_expect(woven == 1, "real handoff did not wind the distant comb")
	_chart(true)
	var save := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(save.get("story_flags", {}).get(Rig.WEFT, false), "transfer missing from isolated save")
	await _ride(6800, 9900, [7080, 7990], "cloth")
	await _ride(9900, 6870, [9710, 8820], "cloth")
	await _ride(6800, 9900, [], "valley")
	await _ride(15980, 12510, [15660, 15340, 14790], "transfer")
	before[Rig.WEFT] = true
	_expect(woven == 1 and GameManager.story_flags == before, "repeat handoff changed progress")
	_expect(gold == GameManager.gold and xp == GameManager.player_exp, "journey changed economy")
	_leave()
	SaveSystem.apply_progress(save, true)
	await _enter()
	_chart(true)
	await _ride(9900, 6870, [9710, 8820], "cloth")
	_leave()
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("THREAD_SHUTTLE_AUDIT_OK runs=", runs, " ties=", woven)
	get_tree().quit(0 if failures.is_empty() else 1)


func _enter() -> void:
	world = Abbey.instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	rider = world.get_node("Player")
	await _frames(6)


func _leave() -> void:
	get_tree().current_scene = self
	world.free()


func _flag(key: String, active: bool) -> void:
	if key == Rig.WEFT and active:
		woven += 1


func _chart(tied: bool) -> void:
	var paper := Survey.new()
	world.survey_routes(paper)
	for room: Dictionary in world.book.routes.values():
		var cliff: bool = room.id == "fray_cliff"
		if not cliff and room.id != "red_card":
			_expect(not room.has("thread_beds"), "foreign rig in " + room.id)
			continue
		_expect(room.width == (23350 if cliff else 15550), room.id + " length")
		_expect(room.thread_beds.size() == (4 if tied and not cliff else 3), room.id + " deck count")
		_expect(room.has("overlooks") and room.has("zoom"), room.id + " camera")
		for rail: PackedVector2Array in room.thread_beds:
			var at: Vector2 = room.origin + rail[1]
			_expect(paper.runs[room.id].has([room.origin + rail[0], at, false]), room.id + " missing chart edge")
			_expect(world.book.settle_position(at + Vector2.UP * 26) == at + Vector2.UP * 26, "lost upper berth")
		for port in room.ports:
			var berth: Vector2 = room.origin + port.place + Vector2.UP * 26
			_expect(world.book.settle_position(berth) == berth, room.id + " moved old berth")


# Only stage the snow approach. Negative marks are sword strokes; every
# platform change below is a result of the player's own move_and_slide.
func _ride(start: int, finish: int, marks: Array, path: String) -> void:
	runs += 1
	var cliff := start > 11000
	var room: Dictionary = world.book.routes.fray_cliff if cliff else world.book.routes.red_card
	var way := signi(finish - start)
	var near := 0 if way > 0 else 1
	var drive := "move_right" if way > 0 else "move_left"
	var label := "%s %s %d: " % [room.id, path, way]
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, start) + Vector2.UP * 25)
	world._refresh_room_membership()
	world._adjust_view()
	await _frames(7)
	var rig := world.active.get_node_or_null("ThreadShuttle") as Rig
	if not rig:
		failures.append(label + "not installed")
		return
	var paper := Survey.new()
	world.survey_routes(paper)
	_expect(paper.cabins.size() == (3 if cliff else 0), label + "wrong moving marks")
	var live: Survey = world.get_node("HUD/Minimap")._survey
	_expect(live.runs[room.id].size() == paper.runs[room.id].size(), label + "stale surfaces")
	_expect(world.book.routes.fray_cliff.lifts.size() == paper.cabins.size(), label + "stale cable")
	for boat in paper.cabins:
		var line: PackedVector2Array = boat.survey_track()
		_expect(live.cabins.has(boat) and live.runs[room.id].has([line[0], line[1], true]), label + "cable missing")
	var hp: int = rider.hp
	var beds := {}
	var boats := {}
	var bridge := false
	var carried := false
	var charged := false
	var hop := -100
	var slash := -100
	var index := 0
	var turned := false
	var roof := false
	var framed := true
	var trace := ""
	Input.action_press(drive)
	for tick in 1400:
		var foot := rig.to_local(rider.global_position) + Vector2.DOWN * 24
		var bed := rig._support(foot)
		if bed >= 0 or rig._aboard >= 0 or rig._floating:
			framed = framed and rider.get_viewport_rect().grow(-30).has_point(
					rider.get_global_transform_with_canvas().origin)
		if bed >= 0 and not beds.has(bed):
			beds[bed] = tick
			trace += " bed%d@%d" % [bed, foot.x]
		if rig._aboard >= 0 and not boats.has(rig._aboard):
			boats[rig._aboard] = tick
			trace += " boat%d@%d" % [rig._aboard, foot.x]
		if cliff and rider.is_on_floor() and absf(foot.x - Rig.LOOM) < 1250:
			bridge = bridge or absf(Land.foot(room.sections[4].bridge, foot.x).y - foot.y) < 4
		carried = carried or rig._sailing
		charged = charged or rider.wax_remaining > 0
		if (foot.x - finish) * way >= 0:
			break
		if path == "roof" and not roof and bed == 2:
			# Jump vertically from the cloth, not from the moving bobbin.
			Input.action_release(drive)
			Input.action_press("brake")
			await _frames(33)
			Input.action_release("brake")
			await _frames(3)
			Input.action_press("jump")
			await _frames(53)
			Input.action_release("jump")
			Input.action_press(drive)
			roof = true
		if path == "turn" and not turned and rig._aboard == near and rig._draw_in >= 180:
			Input.action_press("brake")
			await _frames(18)
			var still := rig._boats[near].position
			await _frames(22)
			_expect(rig._aboard == near and still.distance_to(rig._boats[near].position) < 1, label + "brake slipped")
			Input.action_release("brake")
			Input.action_release(drive)
			way *= -1
			drive = "move_right" if way > 0 else "move_left"
			Input.action_press(drive)
			finish = start
			turned = true
		if tick == hop + 43:
			Input.action_release("jump")
		if tick == slash + 4:
			Input.action_release("attack")
		if path == "drop" and index == 3:
			if tick == hop + 26:
				Input.action_press("brake")
			if tick == hop + 38:
				Input.action_release("brake")
		while index < marks.size() and (foot.x - absi(marks[index])) * way >= 0:
			if marks[index] < 0:
				Input.action_press("attack")
				slash = tick
			else:
				Input.action_press("jump")
				hop = tick
			index += 1
		await _frames(1)
	for key in ["move_left", "move_right", "brake", "jump", "attack"]:
		Input.action_release(key)
	var end := rig.to_local(rider.global_position) + Vector2.DOWN * 24
	var lower := absf(end.y - Land.foot(room.ground, end.x).y) < 5
	label += trace + " -> " + str(end)
	_expect((end.x - finish) * way >= 0 and lower and rider.is_on_floor() and hp == rider.hp, label + " rejoin")
	_expect(framed, label + " camera lost the rider")
	_expect(index == marks.size() and carried == (path in ["comb", "drop"]), label + " wrong gust")
	match path:
		"valley", "trestle":
			_expect(bridge == (path == "trestle") and boats.is_empty() and beds.is_empty(), label)
		"turn":
			_expect(turned and boats.keys() == [near], label)
		"roof":
			_expect(roof and boats.has(Rig.CROWN) and woven == 0, label)
		"lee", "miss":
			_expect(boats.keys() == [near, 1 - near] and beds.has(2), label)
		"transfer":
			_expect(boats.has(near) and boats.has(Rig.CROWN) and boats[near] < boats[Rig.CROWN], label)
		"steps", "drop":
			_expect(beds.keys() == [near, 2, 1 - near], label)
		"comb":
			_expect(beds.keys() == [near, 1 - near], label)
		"cloth":
			_expect(beds.keys() == [near, 3, 1 - near] and charged, label)
