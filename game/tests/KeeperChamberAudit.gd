extends "res://tests/SkiTraversalAudit.gd"

const Hall := preload("res://scripts/systems/KeeperChamber.gd")

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_test_arrangements()
	_check_trail_duets()
	for chapter: String in Hall.HALLS:
		var info: Array = Hall.HALLS[chapter]
		GameManager.set_story_flag(info[4],false)
		GameManager.set_story_flag(String(info[4]).replace("_defeated","_intro_seen"),chapter!="IceCave")
		if chapter in ["BlizzardHighlands","SnowyPeak"]:
			GameManager.set_story_flag("rescue_flag_run_crossed" if chapter == "BlizzardHighlands" else "rescue_crown_run_crossed")
		var map = load("res://scenes/maps/"+chapter+".tscn").instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		var rider: CharacterBody2D = map._player
		var camera := rider.get_node("Camera2D") as Camera2D
		var trail_zoom := camera.zoom
		var gate = map.get_node("CourtMouth")
		var back = map.get_node("CourtReturn")
		rider.travel_rescue_passage(gate.position+Vector2.UP*29)
		await _frames(40)
		_expect(InteractionFocus.focused==gate and gate.can_focus(),chapter+" accessible door at "+str(rider.position))
		_expect(SoundManager._score_key==chapter,chapter+" no exterior encounter")
		_press_interact()
		await _frames(520 if chapter=="IceCave" else 65)
		_expect(camera.zoom.x<trail_zoom.x and not get_tree().paused, chapter+" frames the whole duel after its intro")
		_expect(GameManager.current_room_id==info[0] and rider.is_on_floor(),chapter+" lands inside at "+str(rider.position))
		var cue: String = {"BlizzardHighlands":"Guard","IceCave":"Giant","SnowyPeak":"King"}[chapter]
		KeybindManager.prompt_changed.emit()
		_expect(back.locked() and back.rider == null and back.mouth.barrier.visible,
			chapter + " keeps the painted threshold shut when prompts refresh")
		var window: ShaderMaterial = back.mouth._window
		var surface = back.mouth.rock if back.mouth.rock != null else back.mouth
		_expect(window != null and window == surface.material and window.get_shader_parameter("boarded"),
			chapter + " sealed door hides the other side")
		_expect(not back.can_focus() and SoundManager._score_key==cue,chapter+" seals and scores the duel")
		var boss = map.get_node({"BlizzardHighlands":"FrozenGuardBoss","IceCave":"AvalancheGiantBoss","SnowyPeak":"SnowKingBoss"}[chapter])
		_expect(not map.get_node("HUD").has_method("_draw_keeper") and boss.hp > 0, chapter+" does not expose the active keeper gauge")
		if chapter == "IceCave":
			map._dark_ambush_active = true
			map._update_cave_darkness_overlay()
			var lit: Vector2 = map._darkness_material.get_shader_parameter("half_size")
			_expect(lit.x > map.get_viewport_rect().size.x*0.44, "the hammer lane remains visible beyond the ambush")
			map._dark_ambush_active = false
		_expect(Hall.BOUNDS.has_point(boss.position) and boss.is_on_floor(),chapter+" guardian stands on the inner floor")
		if chapter == "SnowyPeak":
			_expect(not map.get_node("StorySteleNoCrown").is_visible_in_tree(), "no broken crown before the duel")
			boss.hp = ceili(boss.max_hp*0.5)+1
			await _frames(4)
			_expect(SoundManager._score_key==cue,"the crown holds its first arrangement above half health")
		boss.hp = roundi(boss.max_hp*(0.5 if chapter=="SnowyPeak" else 0.32))
		await _frames(6)
		_expect(boss._phase2 and SoundManager._score_key==cue+"Rise",chapter+" escalates on the actual phase change")
		var pair := SoundManager._music.stream as AudioStreamSynchronized
		_expect(pair != null and pair.get_sync_stream_volume(0) < 0.0 and pair.get_sync_stream_volume(1) > -70.0,
			chapter + " blends rather than cutting on the first frame of phase two")
		var purse := GameManager.gold
		var reward: int = {"BlizzardHighlands":56, "IceCave":80, "SnowyPeak":110}[chapter]
		boss._die()
		boss._die()
		_expect(boss.has_node("KeeperThaw") and not boss.is_in_group("enemy"),
			chapter + " uses the struck pose, not a second living hitbox")
		if chapter == "SnowyPeak":
			_expect(map.get_node("StorySteleNoCrown").is_visible_in_tree(), "the crown becomes a waymark")
			_expect(map.get_node("HUD/Echo").speaker.text == "雪王", "the last gate speaks before the goggles lift")
		var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
		_expect(disk.gold == purse + reward, chapter + " saves the full reward before any coin can touch the rider")
		_expect(disk.story_flags.get(info[4],false),chapter+" saves before the victory sequence")
		await _frames(150)
		if chapter == "SnowyPeak":
			_expect(map.get_node("HUD/Echo").speaker.text == "师父" and map.has_node("HomewardMentor"),
					"unmask on the same line without asking the rider to descend")
		else:
			_expect(is_instance_valid(boss) and boss.get_node("KeeperThaw").is_visible_in_tree()
					and boss.collision_layer == 0 and not boss.is_physics_processing(), chapter + " leaves a peaceful keeper")
			for area: Area2D in boss.find_children("*","Area2D",true,false):
				_expect(not area.monitoring and not area.monitorable, "no contact after the thaw: " + str(area.name))
		await _frames(800 if chapter == "SnowyPeak" else 300)
		_expect(GameManager.has_story_flag(info[4]) and back.can_focus() and SoundManager._score_key==chapter,chapter+" restores the exit and chapter score")
		_expect(not back.locked() and not back.mouth.barrier.visible, chapter + " clears the seal with the collision")
		if window != null:
			_expect(not window.get_shader_parameter("boarded"), chapter + " sees through the open door")
		_expect(InteractionFocus.focused==back,chapter+" return door has input focus")
		_press_interact()
		await _frames(30)
		await _watch_upgrade()
		await _frames(35)
		_expect(camera.zoom==trail_zoom and rider.position.distance_to(gate.position)<100,chapter+" returns to the original trail")
		_expect(not map.get_node("HUD").has_node("BossGauge"),chapter+" leaves no keeper gauge on the trail")
		get_tree().current_scene = self
		map.queue_free()
		await _frames(5)
	SoundManager._release_all_audio_for_shutdown()
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("KEEPER_CHAMBER_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _test_arrangements() -> void:
	var paths := {}
	for key in SoundManager.MUSIC_MAP:
		var path := String(SoundManager.MUSIC_MAP[key])
		_expect(not paths.has(path), key + " has its own arrangement")
		paths[path] = true
		var audio := load(path) as AudioStreamOggVorbis
		var minimum := 28.0
		if key == "MainMenu":
			minimum = 110.0
		elif key == "Hearth" or key in SoundManager.TRAIL_SCORES:
			minimum = 90.0
		_expect(audio != null and audio.get_length() > minimum, key + " has a full score")
		if key.ends_with("Rise") and audio:
			var first := load(String(SoundManager.MUSIC_MAP[key.trim_suffix("Rise")])) as AudioStreamOggVorbis
			_expect(first != null and is_equal_approx(first.get_length(),audio.get_length()),key+" matches the first loop bar for bar")
	for key in ["Lynx", "Guard", "Giant", "King"]:
		SoundManager.play_music_for_scene(key)
		var voice := SoundManager._music
		var duet := voice.stream as AudioStreamSynchronized
		_expect(duet != null and duet.stream_count == 2, key + " starts both phases on one clock")
		if duet == null:
			continue
		_expect(duet.get_sync_stream(0).resource_path == SoundManager.MUSIC_MAP[key]
			and duet.get_sync_stream(1).resource_path == SoundManager.MUSIC_MAP[key + "Rise"],
			key + " keeps the correct arrangement pair")
		_expect(is_zero_approx(duet.get_sync_stream_volume(0)) and duet.get_sync_stream_volume(1) <= -79.9,
			key + " starts with the second arrangement silent")
		SoundManager.play_music_for_scene(key + "Rise")
		_expect(SoundManager._music == voice and voice.stream == duet, key + " never seeks or restarts on a hit")
		voice.advance(true, voice.PHASE_SECONDS)
		_expect(duet.get_sync_stream_volume(0) <= -79.9 and duet.get_sync_stream_volume(1) < -1.0
			and duet.get_sync_stream_volume(1) > -3.0, key + " keeps its second arrangement audible below unity")
	SoundManager.stop_music()


func _check_trail_duets() -> void:
	for key in SoundManager.TRAIL_SCORES:
		SoundManager.play_music_for_scene(key)
		var voice := SoundManager._music
		var pair := voice.stream as AudioStreamSynchronized
		_expect(pair != null and pair.stream_count == 2, key + " loads the fork on one clock")
		if pair == null:
			continue
		var road := pair.get_sync_stream(0) as AudioStreamOggVorbis
		var side := pair.get_sync_stream(1) as AudioStreamOggVorbis
		_expect(road.resource_path == SoundManager.MUSIC_MAP[key]
			and side.resource_path == SoundManager.TRAIL_SCORES[key], key + " has a distinct reply")
		_expect(road.loop and side.loop and road.get_length() == side.get_length(),
			key + " returns to the same downbeat")
		voice.follow_trail(true, voice.FORK_SECONDS * 0.5)
		voice.apply_mix(1.0, voice.phase)
		_expect(pair.get_sync_stream_volume(0) > -4.0 and pair.get_sync_stream_volume(0) < -3.5
			and is_equal_approx(pair.get_sync_stream_volume(0), pair.get_sync_stream_volume(1)),
			key + " keeps both leads below unity at the fork")
		voice.follow_trail(false, voice.FORK_SECONDS * 0.25)
		_expect(is_equal_approx(voice.phase, 0.25), key + " can turn around during a blend")
		SoundManager.play_music_for_scene(key)
		voice.follow_trail(true, voice.FORK_SECONDS)
		voice.apply_mix(0.64, voice.phase)
		_expect(SoundManager._music == voice and voice.stream == pair and is_zero_approx(pair.get_sync_stream_volume(1))
			and pair.get_sync_stream_volume(0) <= -79.9, key + " can stay off the main road without restarting")
	SoundManager.stop_music()
