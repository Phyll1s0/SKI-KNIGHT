extends Node2D
class_name MapRoom

@export var room_id: String = ""
@export var display_name: String = "未命名房间"
@export var landmark_name: String = ""
@export var challenge_name: String = ""
@export var challenge_flag: String = ""
@export var room_rect: Rect2 = Rect2()
@export var camera_rect: Rect2 = Rect2()
@export var exits: Array[Dictionary] = []
@export var show_title_on_discovery: bool = true

var _scene_path: String = ""
func _ready() -> void:
	add_to_group("map_room")
	_scene_path = _resolve_scene_path()

func contains_world_position(world_position: Vector2) -> bool:
	return room_rect.has_point(world_position)

func activate_for_player(player: Node) -> void:
	var first_discovery := GameManager.discover_room(_scene_path, room_id)
	GameManager.enter_room(_scene_path, room_id, display_name)
	if player is Node2D:
		SnowOathManager.register_room_entry(_scene_path, room_id, (player as Node2D).global_position)
	_apply_camera_bounds(player)
	if first_discovery:
		if show_title_on_discovery:
			_show_discovery_title()
		SaveSystem.save_room_progress_only()

func _apply_camera_bounds(player: Node) -> void:
	if not player is Node:
		return
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var target := camera_rect if camera_rect.size.x > 0.0 and camera_rect.size.y > 0.0 else room_rect
	if target.size.x <= 0.0 or target.size.y <= 0.0:
		return
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.5
	camera.limit_smoothed = true
	camera.limit_left = int(round(target.position.x))
	camera.limit_top = int(round(target.position.y))
	camera.limit_right = int(round(target.end.x))
	camera.limit_bottom = int(round(target.end.y))

func _show_discovery_title() -> void:
	var scene := get_tree().current_scene
	if scene == null or not scene.has_method("show_room_title"):
		return
	scene.call("show_room_title", display_name, landmark_name)

func get_room_data() -> Dictionary:
	return {
		"id": room_id,
		"name": display_name,
		"landmark": landmark_name,
		"challenge": challenge_name,
		"challenge_flag": challenge_flag,
		"rect": room_rect,
		"camera_rect": camera_rect,
		"exits": exits.duplicate(true),
		"scene_path": _scene_path,
	}

func _resolve_scene_path() -> String:
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_method("setup_map_rooms") and not ancestor.scene_file_path.is_empty():
			return ancestor.scene_file_path
		ancestor = ancestor.get_parent()
	var scene := get_tree().current_scene
	if scene != null and not scene.scene_file_path.is_empty():
		return scene.scene_file_path
	return "res://scenes/maps/Unknown.tscn"
