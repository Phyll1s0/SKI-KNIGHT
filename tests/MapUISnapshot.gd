extends Node

const MAP_SCENE := preload("res://scenes/maps/GlacierMaze.tscn")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func _run() -> void:
	var output_dir := OS.get_environment("SKIKNIGHT_SNAPSHOT_DIR")
	if output_dir.is_empty():
		output_dir = OS.get_user_data_dir().path_join("map_ui_snapshots")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var previous_chart := GameManager.charted_tracks.duplicate(true)
	var previous_rooms := GameManager.discovered_rooms.duplicate(true)
	var previous_room_scene := GameManager.current_room_scene
	var previous_room_id := GameManager.current_room_id
	var previous_room_name := GameManager.current_room_name
	var previous_current_scene := get_tree().current_scene

	var map := MAP_SCENE.instantiate()
	map.area_title_duration = 0.01
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var scene_path := String(map.scene_file_path)
	var first_room_id := ""
	var first_room_name := ""
	for room in get_tree().get_nodes_in_group("map_room"):
		if not map.is_ancestor_of(room) or not room.has_method("get_room_data"):
			continue
		var data: Dictionary = room.call("get_room_data")
		var room_id := String(data.get("id", ""))
		GameManager.discover_room(scene_path, room_id)
		if first_room_id.is_empty():
			first_room_id = room_id
			first_room_name = String(data.get("name", room_id))
	GameManager.restore_chart(null)
	GameManager.enter_room(scene_path, first_room_id, first_room_name)

	var player := map.get_node_or_null("Player") as CharacterBody2D
	if player != null:
		player.set_physics_process(false)
		player.global_position = Vector2(1900, 820)
	var minimap := map.get_node_or_null("HUD/Minimap")
	if minimap != null:
		minimap.call("_find_nodes")
		minimap.panel.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save_viewport(output_dir.path_join("minimap_glacier.png"))

	if minimap != null and minimap.full_map != null:
		minimap.full_map.open_map()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_viewport(output_dir.path_join("full_map_glacier.png"))
		minimap.full_map.close_map()

	get_tree().current_scene = previous_current_scene
	map.queue_free()
	GameManager.discovered_rooms = previous_rooms
	GameManager.charted_tracks = previous_chart
	GameManager.current_room_scene = previous_room_scene
	GameManager.current_room_id = previous_room_id
	GameManager.current_room_name = previous_room_name
	SoundManager._release_all_audio_for_shutdown()
	await get_tree().process_frame
	SoundManager._release_all_audio_for_shutdown()
	await get_tree().create_timer(0.15, true, false, true).timeout
	print("MAP_UI_SNAPSHOTS_OK %s" % output_dir)
	get_tree().quit(0)

func _save_viewport(path: String) -> void:
	var image := get_viewport().get_texture().get_image()
	image.save_png(path)
