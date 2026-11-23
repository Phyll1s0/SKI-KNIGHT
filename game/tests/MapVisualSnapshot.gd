extends Node2D

const CASES: Array[Dictionary] = [
	{"name": "01_training", "path": "res://scenes/maps/TestMap.tscn", "position": Vector2(1500, 580)},
	{"name": "02_glacier", "path": "res://scenes/maps/GlacierMaze.tscn", "position": Vector2(1900, 820)},
	{"name": "03_blizzard", "path": "res://scenes/maps/BlizzardHighlands.tscn", "position": Vector2(1900, 760)},
	{"name": "04_ice_cave", "path": "res://scenes/maps/IceCave.tscn", "position": Vector2(2700, 700)},
	{"name": "05_summit", "path": "res://scenes/maps/SnowyPeak.tscn", "position": Vector2(3500, 300)},
]


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var output_dir := OS.get_environment("SKIKNIGHT_SNAPSHOT_DIR")
	if output_dir.is_empty():
		output_dir = OS.get_user_data_dir().path_join("visual_snapshots")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var previous_flags := GameManager.story_flags.duplicate(true)
	GameManager.story_flags = {
		"boss1_defeated": true,
		"boss2_defeated": true,
		"boss3_defeated": true,
		"final_boss_defeated": true,
	}
	for definition in CASES:
		var packed := load(String(definition.get("path", ""))) as PackedScene
		var map := packed.instantiate()
		map.area_title_duration = 0.01
		add_child(map)
		var player := map.get_node_or_null("Player") as CharacterBody2D
		if player != null:
			player.set_physics_process(false)
			player.global_position = definition.get("position", Vector2.ZERO)
			var camera := player.get_node_or_null("Camera2D") as Camera2D
			if camera != null:
				camera.position_smoothing_enabled = false
				camera.enabled = true
				camera.reset_smoothing()
		await get_tree().process_frame
		await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_png(output_dir.path_join("%s.png" % String(definition.get("name", "map"))))
		map.free()
		await get_tree().process_frame
	GameManager.story_flags = previous_flags
	SoundManager._release_all_audio_for_shutdown()
	print("MAP_VISUAL_SNAPSHOTS_OK %s" % output_dir)
	get_tree().quit(0)
