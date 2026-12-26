extends "res://tests/SkiTraversalAudit.gd"

const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Paper := preload("res://scripts/ui/SurveyPaper.gd")
const ShortDoor := preload("res://scripts/systems/RescueDoor.gd")
const Cage := preload("res://scripts/systems/ShiftCage.gd")
const Well := preload("res://scripts/systems/WellMouth.gd")

# Include the rest of the public route after each patrol circuit. Do not
# classify optional shortcuts, express trains or paid travel as ridge rooms.
const CONTINUATION := {
	"GlacierMaze": ["cirque_balloon", "cirque_cloud", "rescue_haul_bed", "rescue_haul_winch",
			"rescue_haul_return", "rescue_haul_vestibule", "star_vault"],
	"BlizzardHighlands": ["rescue_flag_run", "rescue_flag_roost", "wind_chapel", "second_lock_wind_gate"],
	"IceCave": ["chain_crucible"],
	"SnowyPeak": ["rescue_crown_run", "rescue_crown_roost", "crown_sanctum", "new_snow_descent"],
	"PackTraverse": ["pack_yard", "pack_basin", "pack_col"],
	"NorthTraverse": ["north_col", "north_fan", "north_foot"]
}
var distance := [0, 0, 0, 0]
var doors := 0
var cases := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	for area: String in Journey.ROOMS:
		var map = load("res://scenes/maps/" + area + ".tscn").instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		var ridge: Array = Paper.APPROACH.get(area, []) + CONTINUATION.get(area, [])
		_check_network(map, ridge)
		if area == "TestMap":
			await _withdraw(map, "LastPost/BagReturn", "post_cutting")
			await _withdraw(map, "LastPost/ClockReturn", "bell_hill")
		elif area == "BlizzardHighlands":
			await _withdraw(map, "SummitWorkshop/SailReturn", "gauge_basin")
		get_tree().current_scene = self
		map.free()
		await get_tree().process_frame
	_expect(distance[0] == 58 and distance[1] + distance[2] + distance[3] >= 95, "lost a side trail")
	_expect(doors >= 115, "lost a physical passage")
	print("OUTER_RETURNS doors=", doors, " minimal approaches=", cases, " worst per room=", distance)
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("OUTER_RETURNS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_network(map: Node, ridge: Array) -> void:
	var mouths := []
	for node in map.find_children("*", "Area2D", true, false):
		if node is ShortDoor or node is Cage or node is Well or node is RoomShortcut:
			mouths.append(node)
	var graph := {}
	for room in map._rooms:
		var row: Dictionary = room.get_room_data()
		graph[row.id] = []
		for exit: Dictionary in row.exits:
			if exit.kind == "portal":
				continue
			var keys: Array = []
			for flag: String in Array(exit.get("required_flags", [])) + [exit.unlock_flag, exit.requirement]:
				if not flag.is_empty():
					keys.append(flag)
			if exit.has("passage_peer"):
				_check_door(map, mouths, row.id, exit, keys)
			if exit.id in ["balloon_flight", "cloud_return"]:
				keys = ["cirque_burner_lit"]
			# The express sling crosses the viaduct in the middle.
			var cost := 2 if exit.id in ["post_express_in", "post_express_out"] else 1
			graph[row.id].append({"id": exit.target_room, "keys": keys, "cost": cost})
	for door in mouths:
		failures.append("unmapped door " + str(door.get_path()))
	var approaches := _arrivals(graph, ridge)
	for id: String in graph:
		if id in ridge:
			distance[0] += 1
			continue
		var worst := 0
		for keys in approaches.get(id, []):
			var cost := _retreat(graph, ridge, id, keys, 3)
			cases += 1
			_expect(cost <= 3, "%s needs a detour with only %s" % [id, keys])
			worst = maxi(worst, cost)
		_expect(worst > 0, "unreachable " + id)
		if worst in [1, 2, 3]:
			distance[worst] += 1


func _check_door(map: Node, mouths: Array, id: String, exit: Dictionary, keys: Array) -> void:
	for door in mouths:
		if door.global_position.distance_to(exit.position) >= 2.0:
			continue
		doors += 1
		mouths.erase(door)
		var foot: Vector2
		var height := 24.5
		if door is RoomShortcut:
			foot = door.destination + Vector2.DOWN * height
			if door.can_unlock_here:
				keys.erase(door.shortcut_flag)
			else:
				_expect(door.shortcut_flag in keys, exit.id + " missing latch")
		elif door is Well:
			foot = door.peer.global_position
			height = 36.0
		else:
			foot = door.other.global_position
			if door is Cage:
				_expect((door.key in keys) != door.rising, exit.id + " cage direction")
			else:
				if not door.into_wall:
					height = 33.0
				if door.opens_from_here or door.name == "RunFinish":
					keys.erase(door.unlock_flag)
		var departure := MapRoom.at_point(map._rooms, door.global_position + Vector2.UP * 24.5)
		var arrival := MapRoom.at_point(map._rooms, foot + Vector2.UP * height)
		_expect(departure != null and departure.room_id == id, exit.id + " wrong departure")
		_expect(arrival != null and arrival.room_id == exit.target_room, exit.id + " wrong arrival")
		_expect(foot.distance_to(exit.passage_peer) < 2.0, exit.id + " detached from landing")
		return
	failures.append("no such door " + exit.id)


# Propagate minimal sets only. A superset cannot make a free return harder.
func _arrivals(graph: Dictionary, ridge: Array) -> Dictionary:
	var minimal := {}
	var work := []
	for id in ridge:
		work.append([id, []])
	while not work.is_empty():
		var step: Array = work.pop_back()
		var id: String = step[0]
		var keys: Array = step[1]
		var choices: Array = minimal.get(id, [])
		if choices.any(func(old): return old.all(keys.has)):
			continue
		choices = choices.filter(func(old): return not keys.all(old.has))
		choices.append(keys)
		minimal[id] = choices
		for edge in graph[id]:
			work.append([edge.id, keys + edge.keys.filter(func(k): return k not in keys)])
	return minimal


func _retreat(graph: Dictionary, ridge: Array, id: String, keys: Array, left: int) -> int:
	if id in ridge:
		return 0
	var best := 4
	for edge in graph[id]:
		if edge.cost <= left and edge.keys.all(keys.has):
			best = mini(best, edge.cost + _retreat(graph, ridge, edge.id, keys, left - edge.cost))
	return best


func _withdraw(map: Node, path: String, target: String) -> void:
	var door: Area2D = map.get_node(path)
	var rider: CharacterBody2D = map.get_node("Player")
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	var rooms: Array[Dictionary] = []
	for room in map._rooms:
		rooms.append(room.get_room_data())
	survey.collect(map, rooms)
	var out: Vector2 = door.global_position
	var back: Vector2 = door.other.global_position
	_expect(not door.locked() and not door.other.has_method("can_focus"), path + " is one-way")
	var stamps := 0
	for site in preload("res://scripts/ui/ChartPlaces.gd").collect(map, survey):
		if site.node == door:
			stamps += 1
			_expect(site.pos.distance_to(out) < 3 and site.kind == "cave", path + " exit stamp")
		else:
			_expect(site.pos.distance_to(out) > 78, path + " crowded exit")
		_expect(site.pos.distance_to(back) > 78, path + " false entrance")
	_expect(stamps == 1, path + " only mark the real entrance")
	for at in [out, back]:
		_expect(absf(survey.nearest_floor(at + Vector2.UP * 12, 32) - at.y) < 0.1, path + " grounded sill")
	for steering in [false, true]:
		rider.travel_rescue_passage(out + Vector2.UP * 33)
		Input.action_press("brake")
		await _frames(18)
		_expect(InteractionFocus.focused == door, path + " usable")
		var hp := GameManager.player_hp
		_press_interact()
		await _frames(5)
		_expect(rider.is_traversing_depth(), path + " accepted")
		Input.action_release("brake")
		if steering:
			Input.action_press("move_right")
		for tick in 90:
			if not rider.is_traversing_depth():
				break
			await _frames(1)
		await _frames(8)
		_expect(rider.is_on_floor() and GameManager.current_room_id == target, path + " wrong landing")
		if not steering:
			_press_interact()
			await _frames(120)
			_expect(not rider.is_traversing_depth() and absf(rider.global_position.x - back.x) < 2.0,
					path + " slipped or entered another passage " + str(rider.global_position))
			Input.action_press("move_right")
		await _frames(18)
		Input.action_release("move_right")
		_expect(rider.global_position.x > back.x + 4, path + " stuck at exit")
		_expect(GameManager.player_hp == hp, path + " hurt rider")
