extends Node2D

# Load one real hillside at a time. This inspects scenery and footprints;
# GrandTour covers progression and reaches the same platforms on skis.
const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
var errors := 0
var ports := 0
var plates := {}
var fitted := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("BAD_THRESHOLD ", what)
		errors += 1


func _outside(hill, at: Vector2, clearance: Vector2, label: String) -> void:
	for item in hill.activities:
		if item.kind == "gust":
			continue
		var gap: Vector2 = (at - item.pos).abs()
		_check(gap.x >= clearance.x or gap.y >= clearance.y, label + " covered by " + item.kind)


func _threshold(map, lane: Dictionary, gate: Dictionary) -> void:
	var hill = map.active
	var door = hill.gates[gate.target]
	var label: String = lane.id + " to " + gate.target
	ports += 1
	_outside(hill, gate.place, Vector2(178, 134), label)
	if gate.has("trailhead"):
		plates[gate.trailhead] = 1 + plates.get(gate.trailhead, 0)
		if gate.deep and not GameManager.chart_has_room(map.scene_file_path, gate.target):
			_check(not door.mouth is Wayside, label + " undiscovered")
		else:
			_check(door.mouth is Wayside and door.mouth.plate == gate.trailhead, label + " portrait")
	if gate.get("spine", false):
		_check(door.mouth is Wayside and door.mouth.plate.is_empty(), label + " main")
	if gate.has("tram"):
		_check(door.locked() and is_instance_valid(door.carriage), "mail car waits for the bag")
		var car = door.carriage
		var start: Vector2 = car.global_position
		car.board(map.get_node("Player"), start, gate.peer)
		car.advance(true, 0.92, map.get_node("Player/Sprite2D"))
		car.release(false)
		map.get_node("Player")._finish_depth_passage()
		_check(not car.is_queued_for_deletion() and car.get_parent() == door, "interrupted ride")
		_check(car.global_position.is_equal_approx(start), "return car to platform")
	if gate.has("vent"):
		_check(not door.visible and not door.can_focus(), label + " closed valve")
	if not door.mouth is Wayside:
		return
	var mesh: PackedVector2Array = door.mouth.arch.polygon
	var roll: PackedVector2Array = hill._support(gate.place)
	fitted += 1
	_check(door.mouth.barrier.visible == door.locked(), label + " barrier")
	for j in range(2, mesh.size(), 3):
		var foot: Vector2 = mesh[j] + gate.place
		var sink := foot.y - Land.foot(roll, foot.x).y
		_check(absf(sink - 7.0) < 0.1, label + " foundation")
		_check(mesh[j].y - mesh[j-1].y > 12, label + " folded masonry")


func _relief_valve(map) -> void:
	var pair: Array[Dictionary] = [map.book.routes.high_court, map.book.routes.stop_box]
	for room in pair:
		var edge: Dictionary = room.exits.filter(func(e): return e.has("concealed_valve")).front()
		_check(Chart.unseen_secret(map.scene_file_path, edge), "a silent vent has no ink")
		_check(Chart.route(pair, room.id, edge.target_room).is_empty(), "no inverted route")
		GameManager.set_story_flag("pipe_relief")
		_check(Chart.route(pair, room.id, edge.target_room).size() == 2, "two-way recovery")
		_check(not GameManager.has_story_flag("reed_stopper"), "valve is not a free reed")
		GameManager.set_story_flag("pipe_relief", false)


func _run() -> void:
	TrailOptions.values.titles = false
	for chapter in ["ForestPost", "RimeWorks", "WindAbbey", "ChimeFault", "MoonTraverse"]:
		var map = load("res://scenes/maps/" + chapter + ".tscn").instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		var player := map.get_node("Player") as CharacterBody2D
		player.set_physics_process(false)
		await get_tree().physics_frame
		for lane in map.book.routes.values():
			player.global_position = lane.origin + Land.foot(lane.ground, 429) + Vector2.UP * 24
			map._refresh_room_membership()
			await get_tree().physics_frame
			_check(map.active.route.id == lane.id, lane.id)
			if lane.id == "high_court":
				var console = map.active.marks.whistle_free.main
				GameManager.set_story_flag("bronze_four_0")
				_check(is_equal_approx(console.valves[3], 0.44), "one live fourth stroke")
				GameManager.set_story_flag("bronze_four")
				_check(console.valves[3] == 1.0, "fourth pipe in tune")
				GameManager.set_story_flag("bronze_four", false)
				GameManager.set_story_flag("bronze_four_0", false)
				_check(console.valves[3] == 0.0, "clearing fourth stroke")
			for port in lane.ports:
				_threshold(map, lane, port)
			for key in map.active.marks:
				_outside(map.active, map.active.marks[key].position, Vector2(130, 103), key)
		if chapter == "ChimeFault":
			_relief_valve(map)
		get_tree().current_scene = null
		map.queue_free()
		for i in 3:
			await get_tree().physics_frame
	_check(plates.size() == Prints.PLATES.size(), "all assignments")
	for key in Prints.PLATES:
		_check(plates.get(key, 0) == 2, key + " has a matched entrance and exit")
	print("PASSAGES ", ports, " FITTED ", fitted, " PAIRED ", plates.size())
	if errors == 0:
		print("WAYSTONE_AUDIT_OK")
	get_tree().quit(int(errors > 0))
