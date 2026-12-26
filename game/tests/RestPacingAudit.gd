extends Node

const MAP_EXPECTATIONS := [
	{"scene": "res://scenes/maps/TestMap.tscn", "count": 3},
	{"scene": "res://scenes/maps/GlacierMaze.tscn", "count": 3},
	{"scene": "res://scenes/maps/BlizzardHighlands.tscn", "count": 3},
	{"scene": "res://scenes/maps/IceCave.tscn", "count": 5},
	{"scene": "res://scenes/maps/SnowyPeak.tscn", "count": 2},
]

var _failures: Array[String] = []
var _old_respawn_position := Vector2.ZERO
var _old_respawn_scene := ""
var _old_samples: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or GameManager.developer_mode_enabled:
		push_error("RestPacingAudit needs a disposable profile and normal controls")
		get_tree().quit(2)
		return
	_old_respawn_position = GameManager.respawn_position
	_old_respawn_scene = GameManager.respawn_scene
	_old_samples = GameManager.rest_pacing_samples.duplicate(true)
	_test_counts_and_plans()
	_test_runtime_sample()
	_test_removed_save_migration()
	await _test_rest_footing()
	GameManager.respawn_position = _old_respawn_position
	GameManager.respawn_scene = _old_respawn_scene
	GameManager.rest_pacing_samples = _old_samples.duplicate(true)
	if _failures.is_empty():
		print("REST_PACING_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("REST_PACING_AUDIT: %s" % failure)
	get_tree().quit(1)


func _test_counts_and_plans() -> void:
	for expected in MAP_EXPECTATIONS:
		var scene_path := String(expected["scene"])
		var scene := load(scene_path) as PackedScene
		_expect(scene != null, "%s loads" % scene_path.get_file())
		if scene == null:
			continue
		var map = scene.instantiate()
		var save_ids := _find_savepoint_ids(map)
		_expect(save_ids.size() == int(expected["count"]), "%s keeps %d main rest nodes" % [scene_path.get_file(), int(expected["count"])])
		_expect(save_ids.size() >= 2 and save_ids.size() - int(save_ids.has("CastRest")) <= 4, "%s stays inside the two-to-four rest-node rule" % scene_path.get_file())
		var covered: Dictionary = {}
		var plan: Array[Dictionary] = map.get_rest_pacing_plan()
		_expect(not plan.is_empty(), "%s declares a main-route rest pacing plan" % scene_path.get_file())
		for interval in plan:
			var from_id := String(interval.get("from", ""))
			var to_id := String(interval.get("to", ""))
			var target := float(interval.get("target_seconds", 0.0))
			_expect(from_id in save_ids and to_id in save_ids, "%s pacing interval references existing rest nodes" % scene_path.get_file())
			_expect(target >= 90.0 and target <= 180.0, "%s %s→%s target stays within 90-180 seconds" % [scene_path.get_file(), from_id, to_id])
			covered[from_id] = true
			covered[to_id] = true
		for save_id in save_ids:
			_expect(covered.has(save_id), "%s %s belongs to a measured route interval" % [scene_path.get_file(), save_id])
		map.free()


func _find_savepoint_ids(root: Node) -> Array[String]:
	var ids: Array[String] = []
	for child in root.get_children():
		if String(child.scene_file_path) == "res://scenes/systems/SavePoint.tscn":
			ids.append(String(child.name))
	return ids


func _test_runtime_sample() -> void:
	GameManager.rest_pacing_samples.clear()
	var map = (load("res://scenes/maps/TestMap.tscn") as PackedScene).instantiate()
	map._map_elapsed = 10.0
	map._on_rest_pacing_activated("SavePoint1")
	map._map_elapsed = 125.0
	map._on_rest_pacing_activated("SavePointBellShelter")
	_expect(GameManager.rest_pacing_samples.size() == 1, "runtime telemetry records one interval between distinct rest nodes")
	if not GameManager.rest_pacing_samples.is_empty():
		var sample: Dictionary = GameManager.rest_pacing_samples[0]
		_expect(is_equal_approx(float(sample.get("seconds", 0.0)), 115.0), "runtime telemetry stores the actual 115-second traversal")
		_expect(is_equal_approx(float(sample.get("target_seconds", 0.0)), 115.0), "runtime telemetry attaches the route target")
		_expect(bool(sample.get("within_target", false)), "runtime telemetry marks a 115-second traversal in range")
	map.free()


func _test_removed_save_migration() -> void:
	var glacier = (load("res://scenes/maps/GlacierMaze.tscn") as PackedScene).instantiate()
	GameManager.respawn_scene = glacier.scene_file_path
	GameManager.respawn_position = Vector2(1510.0, 860.0)
	_expect(glacier.migrate_removed_rest_respawn([Vector2(1510.0, 860.0)], ["SavePoint1", "SavePoint3"]), "removed glacier midpoint migrates")
	_expect(GameManager.respawn_position.x > 2500.0, "glacier midpoint migrates to the nearest retained node")
	glacier.free()

	var highland = (load("res://scenes/maps/BlizzardHighlands.tscn") as PackedScene).instantiate()
	GameManager.respawn_scene = highland.scene_file_path
	GameManager.respawn_position = Vector2(3040.0, 840.0)
	_expect(highland.migrate_removed_rest_respawn([Vector2(1760.0, 840.0), Vector2(3040.0, 840.0)], ["SavePoint1", "SavePointBossApproach"]), "removed highland forecourt node migrates")
	_expect(GameManager.respawn_position.x >= 2900.0 and GameManager.respawn_position.y < 400.0, "highland forecourt migrates to the boss approach")
	GameManager.respawn_scene = "res://scenes/maps/IceCave.tscn"
	GameManager.respawn_position = Vector2(3040.0, 840.0)
	_expect(not highland.migrate_removed_rest_respawn([Vector2(3040.0, 840.0)], ["SavePoint1"]), "migration never rewrites another map's respawn")
	highland.free()

	var cave = (load("res://scenes/maps/IceCave.tscn") as PackedScene).instantiate()
	var old_lips := [Vector2(1760,1026), Vector2(3300,646)]
	var stops := ["SavePoint3", "SavePoint4"]
	for i in old_lips.size():
		GameManager.respawn_position = old_lips[i]
		_expect(cave.migrate_removed_rest_respawn(old_lips, stops, 82.0), "old ice route moves to solid ground")
		_expect(GameManager.respawn_position == cave.get_node(stops[i]).position, "migration does not skip an ice junction")
		_expect(not cave.migrate_removed_rest_respawn(old_lips, stops, 82.0), "a repaired save stays put")
	cave.free()


func _test_rest_footing() -> void:
	var paths: Array[String] = []
	for expected in MAP_EXPECTATIONS:
		paths.append(expected.scene)
	paths.append_array(["res://scenes/maps/PackTraverse.tscn", "res://scenes/maps/NorthTraverse.tscn"])
	for path in paths:
		var map = load(path).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		for i in 6:
			await get_tree().physics_frame
		var player := map.get_node("Player") as CharacterBody2D
		var stops := get_tree().get_nodes_in_group("savepoint")
		_expect(not stops.is_empty(), path + " has a live camp")
		for stop in stops:
			var site: Vector2 = stop.global_position
			var hp := GameManager.player_hp
			player.travel_rescue_passage(site)
			# A station can overlap the slope even when its marker sits on snow.
			# Keep the skis unbraked long enough to roll all the way to a patrol.
			for tick in 360:
				await get_tree().physics_frame
				if absf(player.global_position.x - site.x) > 4.0:
					break
			_expect(stop.has_nearby_player() and GameManager.player_hp == hp
					and absf(player.global_position.x - site.x) <= 4.0 and absf(player.velocity.x) < 1.0,
					"%s/%s should stand on its own: %s -> %s" % [map.name, stop.name, site, player.global_position])
		get_tree().current_scene = self
		map.free()
		await get_tree().physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
