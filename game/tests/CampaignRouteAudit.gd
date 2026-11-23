extends Node2D

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("Campaign QA user dir: ", OS.get_user_data_dir())
	# Map entry can autosave. Never run a traversal over an existing player's file.
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or FileAccess.file_exists(SaveSystem.SAVE_PATH):
		push_error("CampaignRouteAudit requires an empty disposable user directory")
		get_tree().quit(2)
		return
	var yard = _load_map("TestMap")
	await _slide_to(yard, 1190)
	_check(GameManager.player_hp == GameManager.player_max_hp, "first trough crosses without damage")
	yard.free()
	await get_tree().physics_frame

	var glacier = _load_map("GlacierMaze")
	await _slide_to(glacier, 810)
	var beacon = glacier.get_node("LightMeltCampBeacon")
	_check(glacier._player.position.distance_to(beacon.position) < beacon.interaction_radius, "beacon reachable from camp floor")
	_check(glacier.get_node("IceSpikeTrapA").visible and glacier.get_node("IceSpikeTrapB").monitoring, "low route starts frozen")
	beacon.interact(false, false)
	await get_tree().process_frame
	_check(not glacier.get_node("IceSpikeTrapA").visible and not glacier.get_node("IceSpikeTrapB").monitoring, "beacon melts both hazards")
	_check(glacier.get_node("IceSpikeTrapC").visible and glacier.get_node("IceSpikeTrapC").monitoring, "speed route keeps its hazard")
	glacier.free()
	await get_tree().physics_frame
	glacier = _load_map("GlacierMaze")
	await get_tree().process_frame
	_check(not glacier.get_node("IceSpikeTrapA").monitoring, "melt persists on revisit")
	glacier.free()
	await get_tree().physics_frame

	var ridge = _load_map("BlizzardHighlands")
	var soldier = ridge.get_node("Snowman1")
	var base_soldier = load("res://scenes/enemies/SnowmanSoldier.tscn").instantiate()
	_check(soldier.max_hp == roundi(base_soldier.max_hp * 1.18) and soldier.attack_damage == roundi(base_soldier.attack_damage * 1.10), "actual highland soldier receives separate chapter curves")
	base_soldier.free()
	var gate = ridge.get_node("PortalToIceCave")
	_check(not gate._is_unlocked(), "guardian still gates cave")
	GameManager.set_story_flag("boss2_defeated", true)
	_check(gate._is_unlocked(), "guardian alone opens cave on a no-purchase run")
	_check(not ridge._is_cold_exposed(Vector2(1700, 800)) and ridge._is_cold_exposed(Vector2(1700, 540)), "altitude distinguishes cold route")
	ridge._wind_timer = 2.8
	ridge._update_wind(0.0)
	_check(not ridge._tailwind_active, "normal gust ends at two seconds")
	ridge.get_node("CalibrateWatchtowerWindVane").interact(false, false)
	ridge._update_wind(0.0)
	_check(ridge._tailwind_active, "wind station extends the actual gust")
	ridge.free()
	await get_tree().physics_frame
	var cave = _load_map("IceCave")
	await _slide_to(cave, 746)
	var lantern = cave.get_node("RelightBlueEntranceLantern")
	_check(cave._player.position.distance_to(lantern.position) < lantern.interaction_radius, "entrance lamp reachable from the shelf")
	lantern.interact(false, false)
	Input.action_press("brake")
	for i in range(90):
		await get_tree().physics_frame
	var still: Vector2 = cave._darkness_material.get_shader_parameter("half_size")
	Input.action_release("brake")
	for i in range(40):
		await get_tree().physics_frame
	var moving: Vector2 = cave._darkness_material.get_shader_parameter("half_size")
	_check(still.x > moving.x + 70.0, "braking actually opens the cave shader aperture")
	cave.free()
	await get_tree().physics_frame
	var peak = _load_map("SnowyPeak")
	_check(not peak._is_cold_exposed(Vector2(3500, 260)), "no ambient damage in final duel")
	GameManager.set_story_flag("final_boss_defeated", true)
	_check(not peak._is_cold_exposed(Vector2(1450, 400)), "storm stays calm on return")
	peak.free()
	await get_tree().physics_frame
	GameManager.set_story_flag("ending_village_intro_seen", true)
	var village = _load_map("EndingVillage")
	var lamps = village.get_node("VillageSignalWire").get_children()
	_check(lamps.size() == 5 and lamps[1].lit and lamps[2].lit and not lamps[0].lit and lamps[3].lit and not lamps[4].lit, "partial run lights exactly its own stations")
	_check(village.get_node("ChildNpc").get_resolved_dialogue().contains("营地、风门、矿井"), "village remembers specific repairs")
	village.free()
	await get_tree().create_timer(3.0).timeout
	SoundManager._release_all_audio_for_shutdown()
	if FileAccess.file_exists(SaveSystem.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.SAVE_PATH))
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("CAMPAIGN_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _load_map(map_name: String):
	var map = load("res://scenes/maps/%s.tscn" % map_name).instantiate()
	map.area_title = ""
	add_child(map)
	return map

func _slide_to(map, goal_x: float) -> void:
	var player := map.get_node("Player") as CharacterBody2D
	Input.action_press("move_right")
	for frame in range(600):
		await get_tree().physics_frame
		if player.position.x >= goal_x:
			break
	Input.action_release("move_right")
	_check(player.position.x >= goal_x, "%s: plain right input reaches %.0f, stopped at %s" % [map.name, goal_x, player.position])

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures.append(reason)
