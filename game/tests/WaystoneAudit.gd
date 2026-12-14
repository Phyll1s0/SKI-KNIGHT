extends Node2D

# Load one real hillside at a time. This inspects scenery and footprints;
# GrandTour covers progression and reaches the same platforms on skis.
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Drive := preload("res://scripts/patrol/RidgeDrive.gd")
const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
var errors := 0
var ports := 0
var plates := {}
var fitted := 0
var recoveries := 0
var instruments := 0
var drives := {}
var parked := false
var piers := 0
var bays := 0
var lamps := 0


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
		_relief_valve(map, lane, gate)
	if gate.has("skylight"):
		var collectible: String = "abbey_prism" if lane.id == "blue_transom" else "plate_lune"
		var latch := collectible if collectible == "abbey_prism" else StoryLogManager.get_read_flag(collectible)
		var prize: Vector2 = hill.marks[collectible].position
		var span: float = gate.place.x - prize.x
		_check(span >= 220 and span <= 300, label + " visible from the landing")
		_check(not door.can_focus() and gate.lock == latch and door.locked(), label + " waits for the keepsake")
		_check(door.mouth is Wayside and door.mouth.arch.texture == Wayside.SKYLIGHTS, label + " painted gable")
		GameManager.set_story_flag(latch)
		_check(not door.locked() and door.mouth._shutter != null, label + " the pickup moves the shutter")
		GameManager.set_story_flag(latch, false)
	if not door.mouth is Wayside:
		return
	fitted += 1
	_check(door.mouth.barrier.visible == door.locked(), label + " barrier")
	_foundation(hill, gate.place, door.mouth.arch.polygon, label)


func _foundation(hill, at: Vector2, mesh: PackedVector2Array, label: String) -> void:
	var roll: PackedVector2Array = hill._support(at)
	_check(mesh.size() >= 6 and mesh.size() % 3 == 0, label + " no footing")
	for j in range(2, mesh.size(), 3):
		var foot: Vector2 = mesh[j] + at
		var sink := foot.y - Land.foot(roll, foot.x).y
		_check(absf(sink - Land.SINK) < 0.1, label + " foundation")
		_check(mesh[j].y - mesh[j-1].y > 12, label + " folded masonry")


func _supports(hill) -> void:
	var id: String = hill.route.id
	for part in hill.get_children():
		if part is MeshInstance2D and part.texture in Span.SOURCES:
			bays += 1
			var vertices := part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector2Array
			for i in range(0, vertices.size(), 4):
				var foot: Vector2 = hill._strut(vertices[i])
				_check(vertices[i + 3].y >= foot.y - 0.5, id + " arch over air")
		elif part is Polygon2D and part.texture == Span.PIERS:
			piers += 1
			var mesh: PackedVector2Array = part.polygon
			for i in range(0, mesh.size(), 4):
				for j in 3:
					_check(mesh[i + j + 1].y > mesh[i + j].y, id + " folded pier")
				var top := mesh[i] - Vector2.DOWN * 10.0
				var low: Vector2 = hill._strut(top)
				_check(absf(low.y + 15.0 - mesh[i + 3].y) < 1, id + " pier off bank")
		elif part is Sprite2D and part.texture == Timber.SHEET and part.region_rect == Timber.CUTS[Timber.LANTERN]:
			# Sample the opaque foot in the atlas, not the bottom of its transparent rectangle.
			lamps += 1
			var x: float = part.position.x + (41.0 if part.flip_h else -41.0) * part.scale.x
			for dx in [-68, 0, 68]:
				var edge := Land.foot(hill.ground, x + dx * part.scale.x)
				_check(part.position.y - 16 * part.scale.y >= edge.y and part.z_index < -3, id + " hanging lamp")


func _relief_valve(map, lane: Dictionary, gate: Dictionary) -> void:
	var edge: Dictionary = lane.exits.filter(func(e): return e.target_room == gate.target).front()
	var pair: Array[Dictionary] = [lane, map.book.routes[gate.target]]
	var door = map.active.gates[gate.target]
	var key: String = gate.lock
	var file: String = map.scene_file_path
	var owners: Array = lane.stops.filter(func(s): return s.get("opens", "") == key)
	_check(edge.has("concealed_valve") and Chart.unseen_secret(file, edge), "a closed return has no ink")
	_check(Chart.route(pair, lane.id, gate.target).is_empty(), "no inverted route")
	if owners.is_empty():
		GameManager.set_story_flag(key)
	else:
		recoveries += 1
		var task: Dictionary = owners.front()
		var station = map.active.marks[task.flag]
		var part: String = task.get("recall", {}).get("missing", "reed_stopper")
		if task.has("recall"):
			_check(gate.place.distance_to(task.place) < 325.0, key + " in sight from the bench")
			var ground: Dictionary = GameManager.charted_tracks.get(file, {})
			var saved: Dictionary = ground.get(gate.target, {})
			ground.erase(gate.target)
			_check(not station._open_relief(false) and not door.visible, "no hint of unvisited " + gate.target)
			if not saved.is_empty():
				ground[gate.target] = saved
			GameManager.discover_room(file, gate.target)
			GameManager.chart_ground(file, gate.target, gate.peer)
			GameManager.set_story_flag(part)
			_check(not station._open_relief(station._fits()), "no extra gate after picking up " + part)
			GameManager.set_story_flag(part, false)
		_check(station._open_relief(station._fits()), "first attempt opens " + key)
		_check(not station._open_relief(false), "cannot repeat " + key)
		var state: Dictionary = SaveSystem._read_slot().get("story_flags", {})
		_check(state.get(key, false) and not state.get(part, false), "saved return is not a free " + part)
		_check(not station._fits() and not GameManager.has_story_flag(task.flag), "no free completion")
	_check(door.visible and not door.locked(), "open return " + key)
	_check(Chart.route(pair, lane.id, gate.target).size() == 2, "two-way recovery " + key)
	_check(Chart.route(pair, gate.target, lane.id).size() == 2, "recovery lead-in " + key)
	GameManager.set_story_flag(key, false)
	_check(not door.visible, "reset " + key)


func _drive(id: String, bench) -> void:
	var meter := bench.main as Drive
	_check(meter != null, id + " main drive")
	if not meter:
		return
	drives[id] = true
	_foundation(bench.get_parent(), bench.position, meter.plinth.polygon, id)
	_check(meter.assembly == Drive.STATIONS.find(id), id + " drive type")
	var rest := meter.gear.rotation
	meter.touch()
	meter._process(0.12)
	_check(meter.socket.visible and not meter.running and not is_equal_approx(rest, meter.gear.rotation), id + " stuck")
	meter._process(0.8)
	_check(is_equal_approx(rest, meter.gear.rotation), id + " returns to rest")
	meter.refresh(true, true)
	meter._process(0.38)
	var fitting := meter.gear.rotation
	_check(meter.socket.visible and not is_equal_approx(fitting, rest), id + " insertion")
	meter._process(0.27)
	_check(not meter.socket.visible and not is_equal_approx(meter.gear.rotation, fitting), id + " active")
	meter.refresh(false, false)
	_check(meter.socket.visible and is_equal_approx(meter.gear.rotation, rest), id + " reset")


func _sled(bench) -> void:
	var hill = bench.get_parent()
	hill.release_sled(bench.position)
	for i in 1600:
		if hill.freight_velocity == 0:
			break
		hill._roll_sled(1.0 / 60)
	var at: Vector2 = hill.dispatch.position
	_check(is_zero_approx(hill.freight_velocity) and is_equal_approx(at.x, hill.loading_bay), "stops by the pass")
	_check(is_equal_approx(at.y, Land.foot(hill.ground, at.x).y + 3.0), "runners on the snow")
	_outside(hill, at, Vector2(106, 80), "bay")
	hill._park_sled()
	_check(hill.dispatch.position.is_equal_approx(at), "same bay on re-entry")
	parked = true


func _instrument(id: String, bench) -> void:
	if id in Drive.STATIONS:
		_drive(id, bench)
		return
	if id == "post_sled_away":
		_sled(bench)
		return
	var inputs: Array = {
		"clock_hour": ["fast_catch", "slow_catch"], "twin_vanes": ["west_wheel", "east_wheel"],
		"waxing_dial": ["dawn_light", "dusk_light"], "earthshine": ["sky_east", "sky_west"],
	}.get(id, [])
	if inputs.is_empty():
		return
	var meter = bench.main
	instruments += 1
	_check(meter.drive == Vector2.ZERO, id + " at rest")
	GameManager.set_story_flag(inputs[1])
	meter._process(1.0)
	_check(meter.drive == Vector2.DOWN, id + " right before left")
	GameManager.set_story_flag(inputs[0])
	meter._process(1.0)
	_check(meter.drive == Vector2.ONE and meter.focus == 0.0, id + " waiting for the rider")
	if meter.optical:
		_check(not bench._fits(), "other half of the optics is still needed")
		for flag in bench.data.requires:
			GameManager.set_story_flag(flag)
		_check(meter.optical.get_shader_parameter("alignment") == 1.0, id + " aligned")
	_check(bench._fits(), id + " ready")
	GameManager.set_story_flag(id)
	meter._process(0.25)
	_check(meter.focus > 0 and meter.focus < 1, id + " eased fitting")
	meter.refresh(true)
	_check(meter.focus == 1 and meter.drive == Vector2.ONE, id + " re-entry")
	GameManager.set_story_flag(id, false)
	for flag in bench.data.requires:
		GameManager.set_story_flag(flag, false)
	meter.refresh(true)
	_check(meter.drive == Vector2.ZERO and meter.focus == 0.0, id + " cleared")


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
			_supports(map.active)
			for port in lane.ports:
				_threshold(map, lane, port)
			for key in map.active.marks:
				_outside(map.active, map.active.marks[key].position, Vector2(130, 103), key)
				_instrument(key, map.active.marks[key])
		get_tree().current_scene = null
		map.queue_free()
		for i in 3:
			await get_tree().physics_frame
	_check(drives.size() == Drive.STATIONS.size() and parked, "all four drives and the delivery")
	_check(recoveries == 4 and instruments == 4, "all relief passages and instruments")
	_check(plates.size() == Prints.PLATES.size(), "all assignments")
	for key in Prints.PLATES:
		_check(plates.get(key, 0) == 2, key + " has a matched entrance and exit")
	_check(bays > 0 and piers > 0 and lamps > 0, "support survey")
	print("BAYS ", bays, " PIERS ", piers, " LAMPS ", lamps)
	print("PASSAGES ", ports, " FITTED ", fitted, " PAIRED ", plates.size())
	if errors == 0:
		print("WAYSTONE_AUDIT_OK")
	get_tree().quit(int(errors > 0))
