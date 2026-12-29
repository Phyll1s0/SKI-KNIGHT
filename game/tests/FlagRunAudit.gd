extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	for chapter in ["TestMap","GlacierMaze","BlizzardHighlands","SnowyPeak"]:
		var m = load("res://scenes/maps/"+chapter+".tscn").instantiate()
		m.area_title = ""
		get_tree().root.add_child(m)
		get_tree().current_scene = m
		await _frames(45)
		if chapter == "TestMap":
			var guard = m.get_node("Enemy5")
			_expect(absf(guard.position.x-3400)<100 and guard.slash_windup>0.4,"tutorial patrol stays clear of the pass supply")
			_expect(guard._telegraph.boss_audio and guard._telegraph.warning_pitch > 1.4,
				"the first lesson sounds while the soldier draws back")
			var damage: int = guard.attack_damage
			m.respawn_delay = 0.04
			guard.queue_free()
			await _frames(13)
			var replacement = m.get_node("Enemy5")

			_expect(replacement.attack_damage == damage and replacement.slash_windup>0.4 and replacement.patrol_range==78,"respawn keeps encounter timing and scales damage only once")
		elif chapter == "GlacierMaze":
			var trap = m.get_node("IceSpikeTrapB")
			for enemy in m.get_children():
				if enemy.is_in_group("enemy") and enemy.is_visible_in_tree():
					_expect(enemy.position.distance_to(trap.position)>155, "melt lever blocked by "+str(enemy.name))
			# Check the downhill overshoot as well as the spawn. A patrol that
			# reverses at the lever still slides on the grade while braking.
			var cat = m.get_node("WeighhouseCat")
			var clearance := INF
			for tick in 240:
				clearance = minf(clearance,cat.global_position.distance_to(trap.global_position))
				await _frames(1)
			_expect(clearance>155, "melt lever stays clear over a full patrol: "+str(clearance))
			await _first_counter(m)
		elif chapter == "BlizzardHighlands":
			var prev := 860.0
			for x in range(1850,2251,10):
				var start := Vector2(x,825)
				var hit = m.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(start,start+Vector2.DOWN*300,1))
				_expect(not hit.is_empty() and absf(hit.position.y-prev)<10,"continuous wind trench at "+str(x))
				if hit: prev = hit.position.y
		if m.has_node("FlagRun"):
			await _trial(m)
			if chapter == "BlizzardHighlands":
				await _wind_lines(m)
		get_tree().current_scene = self
		m.free()
		await _frames(5)
	for f in failures: push_error("FLAG_RUN_AUDIT: "+f)
	if failures.is_empty(): print("FLAG_RUN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _first_counter(m) -> void:
	GameManager.set_story_flag("boss1_intro_seen", true)
	var keeper = m.get_node("IceLynxBoss")
	var skier = m._player
	skier.travel_rescue_passage(keeper.global_position - Vector2(82, 5))
	await _frames(14)
	keeper.set_physics_process(false)
	keeper._change_state(keeper.State.MELEE)
	keeper._attack_hit_done = true
	keeper._change_state(keeper.State.RECOVER)
	await _frames(3)
	_expect(InteractionFocus.idle_caption.is_empty(), "taking a hit is not a counter")
	keeper._change_state(keeper.State.MELEE)
	keeper._change_state(keeper.State.RECOVER)
	skier.face_passage_exit(true)
	await _frames(3)
	_expect(InteractionFocus.idle_caption.is_empty(), "no cut behind the skier")
	skier.face_passage_exit(false)
	await _frames(4)
	_expect(InteractionFocus.caption.text == "挥剑" and InteractionFocus.caption.binding == KeybindManager.get_prompt_text("attack"),
			"one reachable cut after a miss")
	var hp: int = keeper.hp
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	await _frames(42)
	_expect(keeper.hp < hp and not keeper.counter_open, "the offered cut lands")
	keeper._change_state(keeper.State.MELEE)
	keeper._change_state(keeper.State.RECOVER)
	await _frames(4)
	_expect(InteractionFocus.idle_caption.is_empty(), "one answer finishes the lesson")

func _wind_lines(m) -> void:
	# Isolate the lift from attacks and exposure. Passing under it must never launch the rider.
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if m.is_ancestor_of(enemy): enemy.process_mode = Node.PROCESS_MODE_DISABLED
	m.cold_zone = false
	var p = m._player
	p.travel_rescue_passage(Vector2(1020,795))
	await _frames(45)
	var before := GameManager.player_hp
	for target in [1390,1830,2280,2840]:
		await _ski(p,target)
		_expect(p.is_on_floor() and absf(p.position.x-target)<24,"wind runout "+str(target))
	_expect(GameManager.player_hp==before,"passing the second updraft does not cause fall damage")
	p.travel_rescue_passage(Vector2(2250,535))
	await _frames(35)
	await _ski(p,2900)
	_expect(p.is_on_floor() and absf(p.position.x-2900)<24 and p.position.y<560,"continuous mid gallery")

func _crown_art(run) -> void:
	for i in run.course.size():
		var d: Vector3 = run.course[i]
		if run._moving(i):
			var lift = run.get_node("Saddle%d" % i)
			var deck := lift.get_node("Visual") as Sprite2D
			var wheel := lift.get_node("LiftTrack/Capstan") as Sprite2D
			var top := deck.to_global(Vector2(0, deck.offset.y + 11))
			_expect(absf(top.y - lift.global_position.y + 10) < 0.1 and wheel.get_parent().top_level,
					"moving snow meets the collision edge under a fixed wheel")
			var raised: float = lift._start.y - lift.global_position.y
			_expect(absf(wheel.rotation * lift.WHEEL_RADIUS - raised) < 2.0,
					"the wheel follows actual deck travel")
		else:
			var ledge = run.get_node("Landing%d" % i)
			var face := ledge.get_node("Outcrop") as Polygon2D
			_expect(ledge.externally_skinned and face.polygon[0].y == 0.0
					and face.polygon[0].x <= 0.0 and face.polygon[1].x >= d.z,
					"stone meets the full width of landing %d" % i)
			_expect(run._flags[i].size() == (2 if i in run.HIGH_JUMPS else 1),
					"twin pennants stay on the high jumps")

func _trial(m) -> void:
	var run = m.get_node("FlagRun")
	var p = m._player
	var mouth = m.get_node("RunMouth")
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	GameManager.set_story_flag("boss1_defeated")
	if run.advanced:
		SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
		SkillManager.unlock(SkillManager.Skill.CARVING)
	var save_at := GameManager.respawn_position
	p.travel_rescue_passage(mouth.position+Vector2.UP*32)
	Input.action_press("brake")
	await _frames(24)
	print("door ",p.position," ",m._active_map_room_id)
	_press_interact()
	await _frames(80)
	Input.action_release("brake")
	_expect(m._active_map_room_id == run.room_id,"enter "+run.room_id)
	if m._active_map_room_id != run.room_id: return
	if run.advanced: _crown_art(run)
	var bypass = m.get_node("RunBypass")
	var start: ShaderMaterial = mouth.mouth._window
	var finish: ShaderMaterial = bypass.mouth._window
	_expect(start != null and finish != null and start.get_shader_parameter("destination") == run.backdrop.texture
			and finish.get_shader_parameter("destination") == run.backdrop.texture
			and start.get_shader_parameter("sight") != finish.get_shader_parameter("sight"),
			"gates overlook different landmarks on the same ridge")
	if not run.advanced:
		var camp: ShaderMaterial = m.get_node("RunFinish").mouth._window
		var court: ShaderMaterial = m.get_node("CourtMouth").mouth._window
		_expect(camp != null and court != null and camp.get_shader_parameter("destination") != court.get_shader_parameter("destination"),
				"the wind landing distinguishes the shelter from the hall")
	_expect(not bypass.visible and not bypass.can_focus() and m.get_node("CourtMouth").locked(),
		"no shortcuts lead straight to an unearned keeper")
	var missed := false
	for i in [0,1]+range(run.course.size()-1):
		var d: Vector3 = run.course[i]
		if i == 1 and not missed:
			Input.action_press("move_right")
			await _frames(12)
			Input.action_release("move_right")
			await _ski(p,run.position.x+d.x+d.z-30)
			Input.action_press("move_right")
			await _frames(14)
			Input.action_release("move_right")
			await _frames(78)
			missed = true
			_expect(run.lit==0 and p.is_on_floor() and absf(p.position.x-run.position.x-run.course[0].z*0.5)<12,
				"a miss at the second flag restarts the entire crossing")
			_expect(not GameManager.has_story_flag(run.room_id+"_crossed"),"a miss unlocks nothing")
			continue
		await _ski(p,run.position.x+d.x+d.z-55)
		Input.action_press("move_right")
		await _frames(17 if run.advanced else 16)
		if run.advanced and i in run.HIGH_JUMPS:
			Input.action_press("jump")
			await _frames(28)
			Input.action_release("jump")
			await _frames(3)
			await _hop_toward("move_right",38)
		else:
			await _hop_toward("move_right",48)
		Input.action_press("brake")
		await _frames(46)
		Input.action_release("brake")
		var where: Vector2 = run.to_local(p.global_position)
		var next: Vector3 = run.course[i+1]
		print("jump ",i," ",where," lit ",run.lit)
		var landed: bool = p.is_on_floor() and where.x >= next.x and where.x <= next.x+next.z
		_expect(landed,run.room_id+" jump "+str(i))
		if not landed: return
	_expect(GameManager.has_story_flag(run.room_id+"_crossed") and bypass.visible and not m.get_node("CourtMouth").locked(),
		"the finish, not the optional compass, grants court access")
	var journal = m._get_pause_menu()
	_expect(journal._get_current_objective().contains("罗盘"),"compass clue is available in the journal")
	var prize = run.get_node("Prize")
	var limit := GameManager.player_max_hp
	GameManager.player_hp = 12
	GameManager.on_boss_hit()
	_expect(GameManager.player_hp == 12+ceili(limit*0.02),"late fights limit healing without the compass")
	await _ski(p,prize.global_position.x)
	_press_interact()
	await _frames(25)
	_expect(GameManager.has_story_flag(prize.cache_id) and not prize.can_focus(),"prize "+run.room_id)
	_expect(save_at == GameManager.respawn_position,"trial must preserve checkpoint")
	if run.advanced:
		var hp := GameManager.player_hp
		GameManager.on_boss_hit()
		_expect(GameManager.player_hp == hp+ceili(limit*0.03),"home compass restores boss sustain")
	else:
		GameManager.set_story_flag(GameManager.GUIDE_COMPASS)
		_expect(GameManager.player_max_hp==limit+12 and GameManager.expected_max_hp_for_level(GameManager.player_level+1)==limit+24,"guide compass stacks with levels but not itself")
	journal.open_menu()
	journal._show_journal(true)
	var kit = journal.get_node("Journal/Page/Kit")
	_expect(kit.visible and kit.text.contains("领滑罗盘") and kit.text.contains("归途罗盘")==run.advanced,"only earned compasses appear in the journal")
	journal.close_menu()
	GameManager.heal(999)
	Input.action_press("move_right")
	for tick in 180:
		await _frames(1)
		if p.is_traversing_depth(): break
	Input.action_release("move_right")
	_expect(p.is_traversing_depth(), "slide past the far edge of "+run.room_id)
	await _frames(78)
	_expect(InteractionFocus.focused == m.get_node("CourtMouth") and p.is_on_floor(),
			"an overshoot returns to the bell, not the first flag")
	_expect(save_at == GameManager.respawn_position, "a run-out is not a new checkpoint")
	await _ski(p,m.get_node("RunFinish").position.x)
	_press_interact()
	await _frames(80)
	_expect(p.global_position.distance_to(bypass.position)<84,"leave "+run.room_id)
