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
	await _frames(98)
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
	var lost_floor := 0
	for i in 230:
		await get_tree().physics_frame
		if p.position.x>987 and p.position.x<1330:
			_expect(previous-p.velocity.x<48,"the uphill transition cannot dump riding speed in one tick")
			if not p.is_on_floor(): lost_floor+=1
			entered = true
		previous = p.velocity.x
		if p.position.x>1420: break
	Input.action_release("move_right")
	_expect(entered and p.position.x>1420 and lost_floor==0,"the board rides the incline and crosses its crest without a false jump")
	p.travel_rescue_passage(Vector2(1550,130))
	await _frames(7)
	var falling: float = p.velocity.y
	p.take_damage(1,p.position-Vector2(25,0),"pellet",RiderImpact.GRAZE)
	_expect(p._stagger_timer==0 and p.velocity.y>=0 and p.velocity.y<=falling,"airborne projectiles do not reverse a fall or lock steering")
	p.free()
	await _frames(130)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("RIDER_RECOVERY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
