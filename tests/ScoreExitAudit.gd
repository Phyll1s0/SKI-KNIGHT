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
	if not _check_sample_holds():
		push_error("A repeated pause skipped part of the closing phrase")
		tree.quit(1)
		return
	var menu := preload("res://scenes/ui/MainMenu.tscn").instantiate()
	tree.root.add_child(menu)
	tree.current_scene = menu
	await tree.process_frame
	await tree.process_frame
	var music := SoundManager._music
	music.play()
	await tree.create_timer(0.45).timeout
	# The second player still has a trail duet when the title fades back in.
	# Starting it explicitly exercises the real mixer even without a display.
	var trail := SoundManager._other_music
	trail.begin_trail("TestMap", load(SoundManager.MUSIC_MAP.TestMap), load(SoundManager.TRAIL_SCORES.TestMap))
	trail.follow_trail(true, trail.FORK_SECONDS * 0.5)
	trail.apply_mix(0.2, trail.phase)
	trail.play()
	# Exercise the tails of two simultaneous bells on the real audio clock.
	var home: AudioStreamPlayer = SoundManager.get_node("HomeBell")
	var reply: AudioStreamPlayer = SoundManager.get_node("ReplyBell")
	home.play()
	reply.play()
	await tree.create_timer(0.11).timeout
	if not home.playing or not reply.playing or not trail.playing or trail.get_playback_position() <= 0:
		push_error("The bell tails and the trail variations must overlap at exit")
		tree.quit(1)
		return
	if not music.playing or music.get_playback_position() <= 0.0 or tree.auto_accept_quit:
		push_error("Menu audio or the close handler never started")
		tree.quit(1)
		return
	tree.paused = true
	Engine.time_scale = 0.0
	menu._on_quit_pressed()
	quitting = SoundManager._quitting and tree.root.close_requested.is_connected(SoundManager.request_quit)
	tree.root.close_requested.emit()


func _check_sample_holds() -> bool:
	# Exercise the browser transport with the dummy mixer. The headless
	# guard skips play(), so start each resumed segment explicitly.
	var part := SoundManager.ScorePlayer.new()
	add_child(part)
	part.stream = SoundManager.DAYBREAK
	part.volume_db = -80.0
	for span: float in [0.1,1.25,1.3166667,0.3]:
		part.play(part._playhead)
		part._process(span)
		part._hold_samples(true,-1.0)
		part._process(1.0)
		part._hold_samples(false,-1.0)
	var ok := is_equal_approx(part._playhead,2.9666667)
	part.play()
	part._hold_samples(true,0.73)
	ok = ok and is_equal_approx(part._playhead,0.73)
	part.release()
	part.queue_free()
	return ok and not part._held and not part.playing


func _exit_tree() -> void:
	if not quitting or not SoundManager._score_shutdown:
		return
	for node in SoundManager.get_children():
		if node is AudioStreamPlayer and node.stream != null:
			push_error("Still retained at shutdown: %s" % node.name)
			return
	print("SCORE_EXIT_AUDIT_OK")
