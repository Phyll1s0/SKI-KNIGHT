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


func _longest_world_segment(line: Line2D) -> float:
	var longest := 0.0
	for index in range(line.points.size() - 1):
		longest = maxf(longest, line.to_global(line.points[index]).distance_to(line.to_global(line.points[index + 1])))
	return longest
