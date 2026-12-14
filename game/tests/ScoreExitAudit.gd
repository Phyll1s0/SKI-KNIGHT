extends Node
## Exercise real mixer retirement. Normal headless route tests skip playback.

var quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or DisplayServer.get_name() != "headless":
		tree.quit(2)
		return
	var menu := preload("res://scenes/ui/MainMenu.tscn").instantiate()
	tree.root.add_child(menu)
	tree.current_scene = menu
	await tree.process_frame
	await tree.process_frame
	var music := SoundManager._music
	music.play()
	await tree.create_timer(0.56).timeout
	if not music.playing or music.get_playback_position() <= 0.0 or tree.auto_accept_quit:
		push_error("Menu audio or the close handler never started")
		tree.quit(1)
		return
	tree.paused = true
	Engine.time_scale = 0.0
	menu._on_quit_pressed()
	quitting = SoundManager._quitting and tree.root.close_requested.is_connected(SoundManager.request_quit)
	tree.root.close_requested.emit()


func _exit_tree() -> void:
	if quitting and SoundManager._score_shutdown and SoundManager._music.stream == null:
		print("SCORE_EXIT_AUDIT_OK")
