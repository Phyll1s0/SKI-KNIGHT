extends Node

const MAPS: Array[String] = [
	"res://scenes/maps/TestMap.tscn",
	"res://scenes/maps/GlacierMaze.tscn",
	"res://scenes/maps/BlizzardHighlands.tscn",
	"res://scenes/maps/IceCave.tscn",
	"res://scenes/maps/SnowyPeak.tscn",
]
const LONG_LINE_THRESHOLD := 220.0

var _failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	for scene_path in MAPS:
		var packed := load(scene_path) as PackedScene
		var map := packed.instantiate()
		map.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(map)
		await get_tree().process_frame
		print("VISUAL_CLUTTER_MAP %s" % scene_path.get_file())
		_check_surface_crossings(map)
		_check_survey_pennants(map)
		_check_sight(map, MAPS.find(scene_path))
		for candidate in map.find_children("*", "Line2D", true, false):
			var line := candidate as Line2D
			if line == null or not line.visible or line.default_color.a < 0.06:
				continue
			var longest := _longest_world_segment(line)
			var node_path := String(map.get_path_to(line))
			var visible_alpha := line.default_color.a * line.modulate.a
			if node_path.contains("EdgeHighlight"):
				_failures.append("%s still contains duplicate collision edge %s" % [scene_path.get_file(), node_path])
			if node_path.contains("RidgeLight") and visible_alpha > 0.14:
				_failures.append("%s background ridge is too prominent: %s alpha %.2f" % [scene_path.get_file(), node_path, visible_alpha])
			if longest >= LONG_LINE_THRESHOLD:
				print("  %.1fpx alpha=%.2f width=%.1f %s" % [
					longest,
					visible_alpha,
					line.width,
					node_path,
				])
		map.free()
		await get_tree().process_frame
	SoundManager._release_all_audio_for_shutdown()
	if _failures.is_empty():
		print("MAP_VISUAL_CLUTTER_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("MAP_VISUAL_CLUTTER_AUDIT: %s" % failure)
	get_tree().quit(1)


func _check_sight(map: Node2D, pass_id: int) -> void:
	const Traces := preload("res://scripts/systems/EarlyTracks.gd")
	const APPROACHES := [
		[Vector2(5840, 790), Vector2(5840, 336)], [Vector2(780, 760)],
		[Vector2(1180, 760), Vector2(1180, 310)], [Vector2(3344, 780)],
	]
	if pass_id >= APPROACHES.size():
		return
	var rider := map.get_node("Player")
	var start: Vector2 = rider.position
	var key: String = Traces.MEMORY[pass_id]
	for approach: Vector2 in APPROACHES[pass_id]:
		var trace := map.get_node_or_null("EarlyTracks") as Traces
		if not trace or trace._pass != pass_id:
			_failures.append("Missing trace on " + map.name)
			return
		rider.position = approach
		rider._depth_elapsed = 0.1
		trace._physics_process(0.1)
		rider._depth_elapsed = -1.0
		if GameManager.has_story_flag(key):
			_failures.append("Spent " + key + " inside a depth transition")
		trace._physics_process(0.3)
		if not GameManager.has_story_flag(key) or not trace.visible or trace.modulate.a < 0.9:
			_failures.append("Invisible trace on approach %s to %s" % [approach, map.name])
		if trace._skier:
			var boot := trace._skier.position
			if absf(boot.y - trace._height(boot.x)) > 1.0:
				_failures.append("Distant skis detached at %s on %s" % [boot, map.name])
		trace.free()
		Traces.install(map, pass_id)
		GameManager.set_story_flag(key, false)
		GameManager.set_story_flag("mentor_unmasked")
		Traces.install(map, pass_id)
		if map.has_node("EarlyTracks"):
			_failures.append("Trace repeated on " + map.name)
		GameManager.set_story_flag("mentor_unmasked", false)
		if approach != APPROACHES[pass_id].back():
			Traces.install(map, pass_id)
	rider.position = start


func _check_survey_pennants(map: Node) -> void:
	const Pass := preload("res://scripts/systems/PlatePass.gd")
	for shaft in get_tree().get_nodes_in_group("wind_column"):
		if not map.is_ancestor_of(shaft) or not shaft.get_parent() is Pass: continue
		var flag := shaft.get_node_or_null("WindSilk") as Sprite2D
		var foot: Vector2 = shaft.survey_draft()[0]
		if not flag or flag.global_position.distance_to(foot) > 24.0:
			_failures.append("%s has a pennant outside its own launch" % map.get_path_to(shaft))


func _check_surface_crossings(map: Node) -> void:
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	# Survey before room clipping so a cut at a room edge cannot mask an X.
	survey.collect(map,[])
	var runs: Array = survey.runs.get("",[])
	if runs.is_empty():
		_failures.append("No ski surfaces found on "+map.name)
	for i in runs.size():
		var a: Array = runs[i]
		if a[2]: continue # Moving lift track
		for j in i:
			var b: Array = runs[j]
			if b[2] or a[0].x>=b[1].x or b[0].x>=a[1].x: continue
			var hit = Geometry2D.segment_intersects_segment(a[0],a[1],b[0],b[1])
			if hit==null: continue
			var joint := false
			for end: Vector2 in [a[0],a[1],b[0],b[1]]:
				if end.distance_to(hit)<=2:
					joint = true
			if not joint:
				_failures.append("%s: crossed ski surfaces at %s" % [map.name,hit])

func _longest_world_segment(line: Line2D) -> float:
	var longest := 0.0
	for index in range(line.points.size() - 1):
		longest = maxf(longest, line.to_global(line.points[index]).distance_to(line.to_global(line.points[index + 1])))
	return longest
