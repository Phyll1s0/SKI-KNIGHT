extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	var samples := {"IntroCabin": ["PaperNote", 0], "TestMap": ["SupplyPointTraining", 5],
			"IceCave": ["SupplyPointEntrance", 6], "SnowyPeak": ["PortalExit", 7]}
	for map_name: String in samples:
		var map = load("res://scenes/maps/%s.tscn" % map_name).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(12)
		var target = map.get_node(samples[map_name][0]) if map_name != "SnowyPeak" else get_tree().get_first_node_in_group("supply_point")
		var prop = target.get_node("TrailProp")
		if map_name == "SnowyPeak":
			var mouth = map.get_node("PortalBack")
			_expect(not map.has_node("CarvingGate/Blocker/BlockCollisionVisual"), "invisible gate collider never acquires a snow platform")
			_expect(absf(mouth.position.y - 880) < 5 and mouth.get_node("CollisionShape2D").global_position.y > 815,
					"return mouth and its trigger both meet the summit track")
			_expect(map.get_node("StorySteleSummitEntry/TrailProp").frame == 2, "summit memorial uses carved rock")
		_expect(prop.texture != null and prop.frame == samples[map_name][1], "%s uses correct station art" % map_name)
		var p: CharacterBody2D = map.get_node("Player")
		if map_name == "IntroCabin":
			_expect(absf(prop.global_position.y - 712.0) < 5.0, "letter rests on cabin tabletop")
			p.travel_rescue_passage(target.global_position + Vector2(-32,-2))
			await _frames(12)
			_expect(InteractionFocus.focused == target and InteractionFocus.caption.visible and not target.prompt_label.visible, "letter prompt is only on the HUD")
			_press_interact()
			await _frames(3)
			_expect(target.has_open_panel() and not InteractionFocus.caption.visible, "reading hides the prompt")
			_press_interact()
			p.travel_rescue_passage(Vector2(730,765))
			await _frames(12)
			_expect(InteractionFocus.focused != target, "leaving the letter dismisses its prompt")
		elif map_name == "TestMap":
			GameManager.player_hp = 1
			target.cooldown_seconds = 2.0
			p.travel_rescue_passage(target.global_position + Vector2(-20,-8))
			await _frames(12)
			_expect(InteractionFocus.focused == target, "injured player focuses the rescue box")
			_press_interact()
			await _frames(2)
			_expect(GameManager.player_hp == GameManager.player_max_hp and prop.self_modulate != Color.WHITE, "refill heals and dims the box")
			GameManager.player_hp -= 2
			_press_interact()
			_expect(GameManager.player_hp != GameManager.player_max_hp, "empty box cannot heal twice")
			await _frames(135)
			_expect(prop.self_modulate == Color.WHITE, "replenished station regains its warm light")
		get_tree().current_scene = self
		map.queue_free()
		await _frames(180)
	SoundManager._release_all_audio_for_shutdown()
	await _frames(160)
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("TRAIL_STATION_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))
