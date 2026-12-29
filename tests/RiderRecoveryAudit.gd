extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("RiderRecoveryAudit requires a disposable profile")
		get_tree().quit(2)
		return
	var floor_body := StaticBody2D.new()
	var shape := CollisionPolygon2D.new()
	shape.polygon = PackedVector2Array([Vector2(0,400),Vector2(1000,400),Vector2(1290,318),Vector2(1370,318),Vector2(1640,400),Vector2(2500,400),Vector2(2500,600),Vector2(0,600)])
	floor_body.add_child(shape)
	add_child(floor_body)
	var p = preload("res://scenes/player/Player.tscn").instantiate()
	p.position = Vector2(370,370)
	add_child(p)
	await _frames(12)
	var hit_from: Vector2 = p.position + Vector2(75,0)
	var hp: int = p.hp
	p.take_damage(2, hit_from, "tap", RiderImpact.LIGHT)
	var light_speed: float = p.velocity.x
	var light_lock: float = p._stagger_timer
	_expect(p.hp==hp-2 and light_speed<0 and p.is_on_floor(), "light melee pushes away on the floor")
	p.take_damage(16, hit_from, "blocked", RiderImpact.HEAVY)
	_expect(p.hp==hp-2 and p.velocity.x==light_speed and p._stagger_timer==light_lock, "overlap cannot add damage, stun or impulse")
	var recoil_poses := {}
	for i in 12:
		await _frames(1)
		if p._current_anim_name == "hurt":
			recoil_poses[p.sprite.frame] = true
	_expect(recoil_poses.size() >= 4, "a hit folds the knees before the rider recovers")
	await _frames(86)
	_expect(p._invincible_timer==0 and p.sprite.self_modulate.is_equal_approx(Color.WHITE), "the frost tint expires with protection")
	p.velocity = Vector2.ZERO
	p.take_damage(3, hit_from, "hammer", RiderImpact.HEAVY)
	_expect(p.velocity.x<light_speed and p._stagger_timer>light_lock, "a heavy strike is stronger and holds the reaction longer")
	var recoil: float = p.velocity.x
	Input.action_press("brake")
	await _frames(3)
	Input.action_release("brake")
	_expect(p.velocity.x>recoil and p.is_on_floor(), "braking is available during grounded hitstun")
	Input.action_press("jump")
	Input.action_press("attack")
	await _frames(2)
	_expect(p.is_on_floor() and not p._is_attacking, "jump and sword cannot start mid-stagger")
	await _frames(5)
	_expect(not p.is_on_floor() and p.velocity.y<0 and p._is_attacking and p._invincible_timer>0, "both buffered actions start while protected, immediately after stagger")
	Input.action_release("jump")
	Input.action_release("attack")
	await _frames(100)
	p.travel_rescue_passage(Vector2(690,376))
	await _frames(8)
	Input.action_press("move_right")
	var previous := 0.0
	var entered := false
	var tested_grade := false
	var lost_floor := 0
	for i in 230:
		await get_tree().physics_frame
		if p.position.x>987 and p.position.x<1330:
			_expect(previous-p.velocity.x<48,"the uphill transition cannot dump riding speed in one tick")
			if not p.is_on_floor(): lost_floor+=1
			entered = true
		if not tested_grade and p.position.x>1110 and p.position.x<1220:
			p._update_attack_hitbox()
			var normal: Vector2 = p.get_floor_normal()
			var board = p.get_node("Sprite2D/TwinSkis")
			var tangent: Vector2 = p.sprite.transform.basis_xform(Vector2.RIGHT.rotated(board.pitch))
			_expect(absf(tangent.normalized().dot(normal))<0.01, "skis align with the grade while the rider leans")
			_expect(absf(p.attack_area.position.dot(normal))<0.05, "swing reaches forward along the slope")
			tested_grade = true
		previous = p.velocity.x
		if p.position.x>1420: break
	Input.action_release("move_right")
	_expect(entered and p.position.x>1420 and lost_floor==0,"the board rides the incline and crosses its crest without a false jump")
	_expect(tested_grade,"the run reaches the graded strike fixture")
	p.travel_rescue_passage(Vector2(1840,376))
	await _frames(5)
	p.velocity.x = -95
	await _frames(3)
	_expect(p._facing == 1 and not p.sprite.flip_h, "a small rollback does not reverse a neutral swing")
	p.velocity.x = -p.walk_speed - 40
	await _frames(3)
	_expect(p._facing == -1 and p.sprite.flip_h, "a sustained downhill reversal updates the rider and the next strike together")
	Input.action_press("attack")
	await _frames(6)
	Input.action_release("attack")
	_expect(p._strike_facing == -1 and p.attack_area.position.x < 0, "neutral swing follows the downhill facing")
	await _frames(40)
	p.travel_rescue_passage(Vector2(1840,376))
	await _frames(5)
	SkillManager.unlocked_skills[SkillManager.Skill.CARVING] = true
	var base_damage: int = p._get_attack_damage_value()
	_expect(base_damage == 13 and p._get_ice_blade_damage_value() == 13, "unfitted melee and ranged damage share the opening stat")
	EquipmentManager.equip(EquipmentManager.Slot.GOGGLES)
	_expect(p._get_attack_damage_value() == 14, "training goggles keep the opening hit below 15")
	p.velocity.x = p.max_ski_speed
	_expect(p._get_attack_damage_value() == 34, "full-speed opening retains its snowflow advantage")
	EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
	p.velocity.x = p.max_ski_speed*0.9
	Input.action_press("brake")
	await _frames(3)
	_expect(p._current_anim_name == "brake", "the ski edge stays planted after velocity reaches zero")
	_expect(is_zero_approx(p.velocity.x) and p.edge_time>0 and p.get_snowflow_ratio()==0,"neutral brake stops and saves the edge, not movement speed")
	Input.action_release("brake")
	Input.action_press("attack")
	await _frames(6)
	Input.action_release("attack")
	_expect(p.attack_area.monitoring and p.edge_time==0 and p._get_attack_damage_value()>base_damage,"stored flow is spent by one strike")
	await _frames(36)
	_expect(p._get_attack_damage_value()==base_damage,"edge bonus ends after the strike")
	p.velocity.x = p.max_ski_speed*0.7
	Input.action_press("brake")
	var poses: Array[int] = []
	for i in 52:
		await get_tree().physics_frame
		if poses.is_empty() or poses[-1] != p.sprite.frame:
			poses.append(p.sprite.frame)
	_expect(poses.has(5) and poses.has(54) and poses.has(24) and poses[-1] == 0,
		"held brake releases through the upright poses: " + str(poses))
	_expect(p.edge_speed==0 and p.edge_time==0,"holding the brake cannot refill an expired edge")
	Input.action_release("brake")
	await _frames(2)
	await _brake_release_trials(p)
	await _spring_trials(p)
	Input.action_press("move_right")
	Input.action_press("brake")
	await _frames(3)
	_expect(p._carving_dash_timer>0 and p.velocity.x>0 and p.edge_time==0,"directional carving still launches without a stored strike")
	Input.action_release("move_right")
	Input.action_release("brake")
	p.travel_rescue_passage(Vector2(1550,130))
	await _frames(7)
	var falling: float = p.velocity.y
	p.take_damage(1,p.position-Vector2(25,0),"pellet",RiderImpact.GRAZE)
	_expect(p._stagger_timer==0 and p.velocity.y>=0 and p.velocity.y<=falling,"airborne projectiles do not reverse a fall or lock steering")
	await _air_trials(p)
	await _work_trials(p)
	await _link_trials(p)
	p.free()
	await _frames(130)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("RIDER_RECOVERY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _link_trials(p: CharacterBody2D) -> void:
	for action in ["pivot", "attack", "jump"]:
		p.travel_rescue_passage(Vector2(220,376))
		Input.action_press("move_right")
		await _frames(10)
		p.velocity.x = 400
		await _frames(3)
		if action == "pivot":
			Input.action_release("move_right")
			Input.action_press("move_left")
		else:
			Input.action_press(action)
		var frames := {}
		for tick in (75 if action == "jump" else 23):
			await _frames(1)
			if action == "attack" and tick == 2: Input.action_release(action)
			if action == "jump" and tick == 16: Input.action_release(action)
			if p.sprite.frame >= 60: frames[p.sprite.frame] = true
		Input.action_release("move_left")
		Input.action_release("move_right")
		var expected := [60,61,62,63,64,65]
		if action == "attack": expected = [66,67,68,78,79,80,81,69,82,70,83,71]
		if action == "jump": expected = [72,73,74,75,76,77]
		for key in expected:
			_expect(frames.has(key), action + " missed " + str(key) + " in " + str(frames.keys()))
		await _frames(32)


func _work_trials(p: CharacterBody2D) -> void:
	p.travel_rescue_passage(Vector2(440,376))
	await _frames(25)
	var tracks := []
	for clip in ["fit", "haul", "turn", "gather"]:
		var poses := []
		var x := p.position.x
		p.reach_for_keepsake(p.global_position + Vector2.LEFT * 31, clip)
		for i in 48:
			await _frames(1)
			if p._current_anim_name != clip: continue
			poses.append(p.sprite.frame)
			_expect(p.sprite.flip_h and is_equal_approx(x, p.position.x), "face the fitting without moving")
			_expect(p.sprite.frame not in [4, 42, 48], "work on both bindings")
			_expect(absf(p.sprite.position.y + p._skis.contact().y - p._skis.foot_y) < 0.02, "work stays on the snow")
		_expect(poses.size() >= 16 and not tracks.has(poses) and p._current_anim_name == "idle", clip+" has a distinct release")
		tracks.append(poses)
	p.reach_for_keepsake(p.global_position, "turn")
	await _frames(8)
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	_expect(p._current_anim_name == "attack" and p._fieldwork_remaining == 0, "the sword cancels the crank immediately")
	await _frames(22)
	_expect(p._current_anim_name != "turn", "the crank does not resume after a cut")


func _brake_release_trials(p: CharacterBody2D) -> void:
	for duration in [1,4,8]:
		p.travel_rescue_passage(Vector2(440,376))
		await _frames(8)
		p.velocity.x = p.max_ski_speed*0.8
		Input.action_press("brake")
		await _frames(duration)
		var from: int = p.sprite.frame
		Input.action_release("brake")
		Input.action_press("move_right")
		var poses: Array[int] = []
		for i in 9:
			await _frames(1)
			if not poses.has(p.sprite.frame): poses.append(p.sprite.frame)
		Input.action_release("move_right")
		print("UNBRACE ",duration," from=",from," frames=",poses)
		_expect(p.velocity.x > 0,"releasing the edge never delays steering")
		if duration < 6:
			_expect(not poses.has(5) and poses.has(1),"a light brake cannot deepen on release")
		else:
			_expect(from==5 and poses.has(54) and poses.has(1),"a hard stop opens the stance before gliding")

func _air_trials(p: CharacterBody2D) -> void:
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	for delay in [14, 47, 21]:
		p.travel_rescue_passage(Vector2(480,376))
		await _frames(6)
		Input.action_press("jump")
		await _frames(delay)
		Input.action_release("jump")
		await _frames(2)
		_expect(not p.is_on_floor() and (p.velocity.y > 0.0)==(delay==47),"rebound from both sides of the apex")
		Input.action_press("jump")
		var poses: Array[int] = []
		var spread := 0.0
		for frame in 22:
			if delay==21 and frame==6: Input.action_press("attack")
			await _frames(1)
			spread = maxf(spread,p._skis.bank)
			if p._current_anim_name=="jump_again" and p.sprite.frame not in poses: poses.append(p.sprite.frame)
			if frame==2:
				_expect(p._current_anim_name=="jump_again" and p.velocity.y < -404,"second impulse starts a fresh gesture")
		if delay==21:
			_expect(p._current_anim_name=="attack" and p._air_kick==0,"a slash interrupts the tuck without replaying it")
			Input.action_release("attack")
		else:
			_expect(poses.size()==7 and spread > 0.16,"both early and late kicks cross seven poses and open the skis")
			_expect(not poses.has(4) and not poses.has(5),"the mid-air gesture never takes a running step or sits into a stop")
		print("REBOUND ",delay," poses=",poses," bank=",spread)
		Input.action_release("jump")
		await _frames(66)
		_expect(p.is_on_floor() and p._air_kick==0.0 and absf(p._skis.bank)<0.01,"rebound settles without a second landing")

func _spring_trials(p: CharacterBody2D) -> void:
	for side in [-1,1]:
		p.travel_rescue_passage(Vector2(497,376))
		await _frames(4)
		p.velocity.x = p.max_ski_speed
		Input.action_press("brake")
		await _frames(8)
		var stem := p.position
		var steer := "move_left" if side<0 else "move_right"
		Input.action_press(steer)
		Input.action_press("jump")
		for tick in 4:
			await _frames(1)
			if not p.is_on_floor(): break
		_expect(p._current_anim_name=="jump_edge" and not p.is_on_floor() and p.edge_speed==0 and p.edge_time==0,
			"commit one stored edge to the takeoff")
		_expect(p.velocity.x * side > 400 and p.velocity.y == p.jump_force and p._invincible_timer==0,
			"spring gives distance, not extra height or protection")
		Input.action_release("brake")
		Input.action_release(steer)
		Input.action_press(steer, 0.72)
		var poses: Array[int] = []
		var top := stem.y
		for frame in 85:
			if p.is_on_floor(): break
			top=minf(top,p.position.y)
			if p._current_anim_name=="jump_edge" and p.sprite.frame not in poses: poses.append(p.sprite.frame)
			await _frames(1)
		Input.action_release(steer)
		Input.action_release("jump")
		print("SPRING ",side," span=",absf(p.position.x-stem.x)," lift=",stem.y-top," frames=",poses)
		_expect(p.is_on_floor() and absf(p.position.x-stem.x)>440 and stem.y-top<159 and poses.size()==7,
			"the two launch directions share a complete seven-pose push")
	p.travel_rescue_passage(Vector2(420,376))
	await _frames(3)
	p.velocity.x=p.max_ski_speed
	Input.action_press("brake")
	await _frames(8)
	Input.action_press("jump")
	await _frames(2)
	_expect(is_zero_approx(p.velocity.x) and p.edge_time>0, "neutral hop keeps the stored strike")
	Input.action_release("brake")
	Input.action_release("jump")
	await _frames(3)
	_expect(p.velocity.y > -300, "a light tap still cuts the ascent")
	Input.action_press("move_left", 0.25)
	await _frames(10)
	Input.action_release("move_left")
	_expect(not p.is_on_floor() and p.velocity.x < 0 and absf(p.velocity.x) < p.walk_speed * 0.3,
		"a small tilt after a neutral takeoff only trims the landing")
	Input.action_press("move_right", 0.4)
	await _frames(10)
	Input.action_release("move_right")
	_expect(p.velocity.x > 0 and not p.is_on_floor(), "leaning against the glide still reverses it")
	p.travel_rescue_passage(Vector2(440,376))
	await _frames(4)
	p.velocity.x=p.max_ski_speed
	Input.action_press("brake")
	await _frames(8)
	for action in ["move_right","jump","attack"]: Input.action_press(action)
	await _frames(3)
	_expect(p._is_attacking and p._strike_speed>400 and absf(p.velocity.x)<15 and p.edge_time==0,
		"a simultaneous slash takes priority, without a second movement bonus")
	for action in ["brake","move_right","jump","attack"]: Input.action_release(action)
	await _frames(42)
	p.travel_rescue_passage(Vector2(460,345))
	p.velocity.y=270
	await _frames(2)
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("jump")
	await _frames(6)
	_expect(p.velocity.y>-290 and p.velocity.y<0 and not p.is_on_floor(),"a released buffered jump stays short")
	await _frames(45)
	p.travel_rescue_passage(Vector2(1890,376))
	await _frames(4)
