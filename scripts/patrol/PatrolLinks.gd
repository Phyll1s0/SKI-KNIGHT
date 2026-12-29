extends RefCounted

# The latch belongs to the original door. The pass is beyond it, not
# a second way around the balloon, pennants, or any keeper.
const FRESH := "winter_patrol"
const RETURN := "SurveyLinkReturn"
const FROM_POST := "FromForestPost"
const STATION := preload("res://scenes/systems/TraverseStation.tscn")
const SPAWN := preload("res://scripts/systems/SpawnPoint.gd")
const STOPS := {
	"TestMap":
	{
		"gate": "PortalToGlacier",
		"scene": "ForestPost",
		"room": "east_post",
		"first": "fir_line",
		"land": Vector2(7705, 687),
		"post": Vector2(7491, 748)
	},
	"GlacierMaze":
	{
		"gate": "SledHatch",
		"scene": "RimeWorks",
		"room": "cirque_pass",
		"first": "rime_tail",
		"land": Vector2(7852, 688),
		"post": Vector2(7618, 754)
	},
	"BlizzardHighlands":
	{
		"gate": "RunMouth",
		"scene": "WindAbbey",
		"room": "wind_spur",
		"first": "nunatak",
		"land": Vector2(9303, 416),
		"post": Vector2(9194, 416)
	},
	"IceCave":
	{
		"gate": "CourtMouth",
		"scene": "ChimeFault",
		"room": "giant_lock_room",
		"first": "chime_shore",
		"land": Vector2(3804, 780),
		"post": Vector2(4298, 780)
	},
	"SnowyPeak":
	{
		"gate": "RunMouth",
		"scene": "MoonTraverse",
		"room": "snow_king_arena",
		"first": "eastern_halo",
		"land": Vector2(3014, 320),
		"post": Vector2(2805, 320)
	}
}


static func needs_pass(scene: String) -> bool:
	return GameManager.has_story_flag(FRESH) and not GameManager.has_story_flag(scene.to_snake_case() + "_passed")


static func enter(gate: Node2D) -> bool:
	var world := gate.get_tree().current_scene
	if not is_instance_valid(world) or gate.get_parent() != world:
		return false
	var port: Dictionary = STOPS.get(String(world.name), {})
	if port.is_empty() or gate.name != port.gate or not needs_pass(port.scene):
		return false
	SceneManager.go_to(_file(port.scene))
	return true


static func _file(scene: String) -> String:
	return "res://scenes/maps/" + scene + ".tscn"


static func return_position(stage: String) -> Vector2:
	return STOPS[stage].land + Vector2.UP * 26


static func _berth(map: Node2D, point: String, at: Vector2) -> void:
	var berth := SPAWN.new()
	berth.name = point
	berth.point_name = point
	berth.position = at
	map.add_child(berth)
	if SceneManager.get_spawn_point_name() == point:
		# Do not leave a future death/load pointing behind the pass just exited.
		GameManager.respawn_scene = map.scene_file_path
		GameManager.respawn_position = berth.position
		SaveSystem.save.call_deferred()


static func install(map: Node2D) -> void:
	var stage := map.scene_file_path.get_file().get_basename()
	if not STOPS.has(stage):
		return
	var port: Dictionary = STOPS[stage]
	_berth(map, RETURN, return_position(stage))
	# The first circuit enters the next chapter at its western camp. Keep
	# the eastern mail coach and unrelated DefaultSpawn visits independent.
	if stage == "GlacierMaze" and SceneManager.get_spawn_point_name() == FROM_POST:
		_berth(map, FROM_POST, map.get_node("DefaultSpawn").position)
	if needs_pass(port.scene):
		return
	# Once through, the original route remains clear. Older saves get the
	# same optional trailhead without acquiring a lock retroactively.
	var sign = STATION.instantiate()
	if GameManager.has_story_flag(port.scene.to_snake_case() + "_passed"):
		sign.set_script(preload("res://scripts/patrol/ReturnPost.gd"))
	sign.name = "PatrolPost"
	sign.position = port.post
	sign.rider = map.get_node("Player")
	sign.destination = _file(port.scene)
	sign.destination_name = GameManager.AREA_NAMES[port.scene]
	sign.landing = "DefaultSpawn"
	sign.from_home = true
	sign.latch = "patrol_again_" + stage.to_snake_case()
	map.add_child(sign)


static func append_exits(map: Node2D, definitions: Array[Dictionary]) -> void:
	var stage := map.scene_file_path.get_file().get_basename()
	if not STOPS.has(stage):
		return
	var port: Dictionary = STOPS[stage]
	var original := map.get_node(port.gate) as Node2D
	var transit := needs_pass(port.scene)
	var pos: Vector2 = original.global_position if transit else port.post
	var target: String = port.room
	for room in definitions:
		if not transit and room.rect.has_point(pos) and not room.get("hidden", false):
			target = room.id
			break
	for room in definitions:
		if room.id != target:
			continue
		if transit:
			for edge in room.exits:
				if (
					edge.position.distance_to(pos) <= 36
					and edge.kind in ["portal", "branch", "main", "boss", "shortcut"]
				):
					edge.target_room = port.first
					edge.kind = "portal"
					edge.erase("passage_peer")
					edge.destination_scene = _file(port.scene)
					edge.destination_name = GameManager.AREA_NAMES[port.scene]
					return
		var link: Dictionary = map.make_room_exit(target + "_patrol", pos, "up", port.first, "portal")
		link.destination_name = GameManager.AREA_NAMES[port.scene]
		link.destination_scene = _file(port.scene)
		room.exits.append(link)
		return
