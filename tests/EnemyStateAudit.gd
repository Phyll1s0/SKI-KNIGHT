extends Node2D

const COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")

const ENEMY_SCENES := {
	"snowman": "res://scenes/enemies/SnowmanSoldier.tscn",
	"cat": "res://scenes/enemies/IceCat.tscn",
	"turret": "res://scenes/enemies/IceTurret.tscn",
	"bear": "res://scenes/enemies/ArmoredIceBear.tscn",
	"lynx": "res://scenes/enemies/IceLynx.tscn",
	"guard": "res://scenes/enemies/FrozenGuard.tscn",
	"giant": "res://scenes/enemies/AvalancheGiant.tscn",
	"king": "res://scenes/enemies/SnowKing.tscn",
}

const ENEMY_SOURCES := [
	"res://scripts/enemies/SnowmanSoldier.gd",
	"res://scripts/enemies/IceCat.gd",
	"res://scripts/enemies/IceTurret.gd",
	"res://scripts/enemies/ArmoredIceBear.gd",
	"res://scripts/enemies/IceLynx.gd",
	"res://scripts/enemies/FrozenGuard.gd",
	"res://scripts/enemies/AvalancheGiant.gd",
	"res://scripts/enemies/SnowKing.gd",
]

var _failures: Array[String] = []


class MockPlayer:
	extends CharacterBody2D

	var hit_count := 0
	var total_damage := 0

	func _ready() -> void:
		add_to_group("player")

	func take_damage(
		amount: int,
		_source_position: Vector2 = Vector2.ZERO,
		_source_name: String = "",
		_weight: int = RiderImpact.LIGHT,
		_contact_body: Node = null
	) -> void:
		hit_count += 1
		total_damage += amount

	func reset_hits() -> void:
		hit_count = 0
		total_damage = 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var player := MockPlayer.new()
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)

	_test_source_contracts()
	var snowman = _test_snowman(player)
	_test_room_and_safe_node_rules(snowman, player)
	_test_ice_cat(player)
	_test_turret(player)
	_test_armored_bear(player)
	await _test_trail_cover(player)
	_test_bosses(player)
	await _test_keeper_footwork(player)
	await _test_sentry_grade(player)
	await _test_cut(player)
	for child in get_children():
		child.free()
	SoundManager._release_all_audio_for_shutdown()
	await get_tree().process_frame

	if _failures.is_empty():
		print("ENEMY_STATE_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("ENEMY_STATE_AUDIT: %s" % failure)
	get_tree().quit(1)


func _test_cut(player: MockPlayer) -> void:
	var floor_node := StaticBody2D.new()
	var tile := CollisionShape2D.new()
	var snow := RectangleShape2D.new()
	snow.size = Vector2(570,18)
	tile.shape = snow
	floor_node.add_child(tile)
	floor_node.position = Vector2(-7800,1110)
	floor_node.rotation = -0.24
	add_child(floor_node)
	var cat = _spawn_enemy("cat",floor_node.position+Vector2.UP*42)
	cat._player = player
	player.velocity = Vector2.LEFT*260
	for i in 15:
		await get_tree().physics_frame
		cat.velocity = Vector2.DOWN*210
		cat.move_and_slide()
		if cat.is_on_floor(): break
	player.position = cat.position+Vector2.RIGHT.rotated(-0.24)*133
	cat._change_state(cat.State.CHASE)
	cat._do_chase(1.0/60)
	_expect(cat.state==cat.State.EDGE_DRAW,"a fast downhill approach triggers a grounded response")
	var seen := {}
	var active := false
	var start: Vector2 = cat.position
	for frame in 68:
		if frame==13: player.position.x -= 260
		await get_tree().physics_frame
		cat._physics_process(1.0/60)
		if cat.sprite.texture == cat.EDGE_SHEET: seen[cat.sprite.frame] = true
		_expect(cat.is_on_floor() and not cat.pounce_area.monitoring,"a low cut never leaves this slope")
		if cat.attack_area.monitoring:
			_expect(cat.state==cat.State.EDGE_SKIM and not cat.sprite.flip_h, "cut keeps its first heading")
			active = true
		if cat.state==cat.State.CHASE: break
	_expect(active and seen.size()>=44 and cat.sprite.texture!=cat.EDGE_SHEET and cat.position.x-start.x>80,
		"low intercept plays through braking and restores the walking page")
	player.velocity = Vector2.ZERO
	cat.free()
	floor_node.free()

func _test_sentry_grade(player: MockPlayer) -> void:
	var slab := StaticBody2D.new()
	var face := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(240,8)
	face.shape = box
	slab.add_child(face)
	slab.position = Vector2(-3400,1800)
	slab.rotation = 0.49
	add_child(slab)
	var g = _spawn_enemy("snowman",slab.position+Vector2.UP*54)
	g._player = player
	for i in 16:
		await get_tree().physics_frame
		g.velocity = Vector2.DOWN*200
		g.move_and_slide()
		if g.is_on_floor(): break
	_expect(g.is_on_floor() and absf(g.get_floor_normal().x)>0.35,"sentry fixture lands on a real graded surface")
	player.position = g.position + Vector2.RIGHT.rotated(slab.rotation) * 29
	g.state = g.State.CHASE
	g._attack_timer = 1.0
	g.velocity = Vector2.ZERO
	g._physics_process(1.0 / 60.0)
	_expect(g.velocity.x < 0 and not g.sprite.flip_h, "a backstep keeps the guard facing the rider")
	_expect(g._stance.stride > 0.0, "a downhill backstep counts actual travel")
	g._attack_timer = 0.0
	for dir in [-1,1]:
		g._set_facing(dir)
		player.position = g.position+Vector2.RIGHT.rotated(slab.rotation)*dir*48
		_expect(g._is_player_in_attack_cone(),"blade follows the snow grade in both directions")
		g._start_slide_step()
		g._do_slide_windup(1.0 / 60.0)
		_expect(absf(g._telegraph.rotation - slab.rotation) < 0.02, "braking powder follows the actual grade")
	player.position = g.position+Vector2.DOWN*39
	_expect(not g._clear_blade_line() and not g._is_player_in_attack_cone(),"the same blade cannot hit through the support below its feet")
	player.position = g.position + Vector2.RIGHT.rotated(slab.rotation) * 100
	player.velocity.x = -235
	g.allow_slide_step = false
	g._slide_cooldown = 0.0
	g._do_chase(1.0/60)
	_expect(g.state==g.State.BRACE and not g.attack_area.monitoring, "a rushing skier meets the shield, not an attack")
	g._do_brace(0.18)
	var before: int = g.hp
	g.take_damage(9,player.position)
	_expect(g.hp == before-7 and g.state==g.State.HURT,"a frontal block only softens the first hit")
	g._start_brace()
	g._do_brace(0.18)
	g.take_damage(9,g.position+Vector2.LEFT*18)
	_expect(g.hp == before-16,"crossing the shield earns the full hit")
	player.velocity = Vector2.ZERO
	g.free()
	slab.free()

func _test_source_contracts() -> void:
	var text_telegraph := RegEx.new()
	text_telegraph.compile("show_(forward|zone)\\([^\\n]*,\\s*\"[^\"]+\"")
	for path in ENEMY_SOURCES:
		var source := FileAccess.get_file_as_string(path)
		_expect(not source.is_empty(), "%s source is readable" % path)
		_expect(not source.contains("_check_contact_damage"), "%s has no contact-damage polling" % path)
		_expect(not source.contains("contact_damage"), "%s has no contact-damage stat" % path)
		_expect(text_telegraph.search(source) == null, "%s telegraphs contain no attack text" % path)
		_expect(source.contains("EnemyAnimationTimeline.gd"), "%s uses the shared attack animation timeline" % path)
		if path in ENEMY_SOURCES.slice(4):
			_expect(source.contains("choose_attack"), "%s rotates available boss attacks" % path)
			_expect(source.contains("get_spacing_velocity"), "%s maintains a preferred combat distance" % path)
	var snowman_source := FileAccess.get_file_as_string(ENEMY_SOURCES[0])
	_expect(
		snowman_source.contains('ends_with("/TestMap.tscn")')
			and snowman_source.contains("allow_slide_step = false"),
		"the tutorial map disables the snowman slide step"
	)


func _test_snowman(player: MockPlayer):
	var snowman = _spawn_enemy("snowman", Vector2.ZERO)
	if snowman == null:
		return null
	var states := _states(snowman)
	player.global_position = Vector2(32.0, 0.0)
	snowman._player = player
	_expect_close(snowman.slash_windup, 0.28, "snowman slash windup")
	_expect_close(snowman.slash_active, 0.12, "snowman slash active")
	_expect_close(snowman.slash_recovery, 0.42, "snowman slash recovery")

	player.reset_hits()
	snowman.sprite.frame = 1
	snowman._start_attack()
	_expect(snowman.state == states.ATTACK_WINDUP, "snowman enters slash windup")
	_expect(not snowman.attack_area.monitoring and player.hit_count == 0, "snowman windup has no damage")
	snowman._do_attack_windup(0.0)
	_expect(snowman.sprite.frame == 1, "sentry keeps the planted stride instead of resetting to idle")
	snowman._attack_action_timer = snowman.slash_windup * 0.1
	snowman._do_attack_windup(0.0)
	_expect(snowman.sprite.frame == 14, "snowman windup holds its raised sabre")
	snowman._attack_action_timer = snowman.slash_windup
	snowman._do_attack_windup(snowman.slash_windup + 0.01)
	_expect(snowman.state == states.ATTACK_ACTIVE and not snowman.attack_area.monitoring, "raised sabre does not hit before the blade comes forward")
	snowman._attack_action_timer = snowman.slash_active * 0.18
	snowman._do_attack_active(0.0)
	_expect(snowman.sprite.frame == 3, "snowman shows the extended blade throughout contact")
	snowman._try_apply_slash_hit()
	snowman._try_apply_slash_hit()
	_expect(player.hit_count == 1, "snowman slash can hit only once")
	snowman._do_attack_active(snowman.slash_active + 0.01)
	_expect(snowman.state == states.ATTACK_RECOVERY and not snowman.attack_area.monitoring, "snowman closes damage before recovery")
	var hp_before: int = snowman.hp
	snowman.take_damage(1)
	_expect(snowman.hp == hp_before - 1 and snowman.state == states.ATTACK_RECOVERY, "snowman recovery remains punishable")

	snowman.allow_slide_step = true
	snowman._start_slide_step()
	_expect(snowman.state == states.SLIDE_WINDUP and not snowman.attack_area.monitoring, "snowman slide windup is harmless")
	snowman._do_slide_windup(snowman.slide_windup + 0.01)
	_expect(snowman.state == states.SLIDE_MOVE and not snowman.attack_area.monitoring, "snowman slide movement is harmless")
	snowman._do_slide_move(snowman.slide_duration + 0.01)
	_expect(snowman.state == states.SLIDE_RECOVERY and not snowman.attack_area.monitoring, "snowman slide ends in recovery")

	snowman.state = states.CHASE
	snowman._chase_elapsed = 2.19
	snowman._attack_timer = 1.0
	snowman._slide_cooldown = 1.0
	player.global_position = snowman.global_position + Vector2(180.0, 90.0)
	snowman._do_chase(0.02)
	_expect(snowman.state == states.OBSERVE and snowman._attack_action_timer >= 0.35, "snowman pauses after 2.2 seconds of chase")
	return snowman


func _test_room_and_safe_node_rules(snowman, player: MockPlayer) -> void:
	if snowman == null:
		return
	var old_room_id: String = GameManager.current_room_id
	var room_a := MapRoom.new()
	room_a.room_id = "audit_room_a"
	room_a.room_rect = Rect2(-120.0, -100.0, 240.0, 200.0)
	add_child(room_a)
	var room_b := MapRoom.new()
	room_b.room_id = "audit_room_b"
	room_b.room_rect = Rect2(120.0, -100.0, 240.0, 200.0)
	add_child(room_b)

	snowman.global_position = Vector2.ZERO
	snowman.set_meta("combat_spawn_position", Vector2.ZERO)
	if snowman.has_meta("combat_spawn_room_id"):
		snowman.remove_meta("combat_spawn_room_id")
	player.global_position = Vector2(60.0, 0.0)
	GameManager.current_room_id = "audit_room_a"
	_expect(COMBAT_RULES.can_chase(snowman, player, snowman.patrol_range), "enemy can chase inside its spawn room")
	GameManager.current_room_id = "audit_room_b"
	_expect(not COMBAT_RULES.can_chase(snowman, player, snowman.patrol_range), "enemy cannot chase across a MapRoom boundary")
	GameManager.current_room_id = "audit_room_a"
	snowman.global_position.x = snowman.patrol_range * 1.26
	_expect(not COMBAT_RULES.can_chase(snowman, player, snowman.patrol_range), "enemy leashes at 1.25 patrol ranges")
	snowman.global_position = Vector2.ZERO

	var safe_node := Node2D.new()
	add_child(safe_node)
	safe_node.add_to_group("savepoint")
	safe_node.global_position = player.global_position
	_expect(not COMBAT_RULES.can_chase(snowman, player, snowman.patrol_range), "enemy does not chase into a rest-node safety radius")
	safe_node.remove_from_group("savepoint")
	safe_node.free()
	room_a.free()
	room_b.free()
	GameManager.current_room_id = old_room_id


func _test_ice_cat(player: MockPlayer) -> void:
	var cat = _spawn_enemy("cat", Vector2(500.0, 0.0))
	if cat == null:
		return
	var states := _states(cat)
	cat._player = player
	player.global_position = cat.global_position + Vector2(120.0, 0.0)
	_expect_close(cat.pounce_windup, 0.42, "ice cat pounce windup")
	_expect_close(cat.pounce_active, 0.24, "ice cat pounce active")
	_expect_close(cat.pounce_recovery, 0.55, "ice cat pounce recovery")
	_expect_close(cat.melee_windup, 0.22, "ice cat melee windup")
	_expect_close(cat.melee_active, 0.12, "ice cat melee active")
	_expect_close(cat.melee_recovery, 0.38, "ice cat melee recovery")
	for planted in [1, 7, 6, 5, 0]:
		cat.sprite.frame = planted
		cat._change_state(states.POUNCE_WINDUP)
		cat._update_visual(0.0)
		_expect(cat.sprite.frame == planted, "pounce gathers without skipping stride " + str(planted))
	cat._change_state(states.MELEE_WINDUP)
	cat._state_timer = 0.0
	cat._update_visual(0.0)
	_expect(cat.sprite.frame == 0, "ice cat melee starts from its grounded pose")
	cat._state_timer = cat.melee_windup * 0.9
	cat._update_visual(0.0)
	_expect(cat.sprite.frame == 2, "ice cat melee reaches the crouched anticipation pose")
	cat._change_state(states.MELEE)
	cat._state_timer = cat.melee_active * 0.9
	cat._update_visual(0.0)
	_expect(cat.sprite.frame == 3, "ice cat melee reaches the extended forepaw, not the hurt pose")
	cat._change_state(states.CHASE)

	cat._locked_attack_dir = 1.0
	cat._change_state(states.POUNCE_WINDUP)
	cat._state_timer = cat.pounce_windup
	player.reset_hits()
	cat._physics_process(0.01)
	_expect(cat.state == states.POUNCE_AIR and cat.pounce_area.monitoring, "ice cat pounce starts after its windup")
	var locked_velocity: float = cat.velocity.x
	player.global_position = cat.global_position - Vector2(120.0, 0.0)
	cat._physics_process(0.10)
	_expect(locked_velocity > 0.0 and cat.velocity.x > 0.0, "ice cat keeps its takeoff direction")
	cat._physics_process(0.15)
	_expect(not cat.pounce_area.monitoring, "ice cat closes pounce damage after 0.24 seconds")

	cat._change_state(states.POUNCE_AIR)
	cat._state_timer = 0.10
	cat._attack_hit_done = false
	player.global_position = cat.global_position + Vector2(20.0, 0.0)
	player.reset_hits()
	cat._on_pounce_area_body_entered(player)
	cat._on_pounce_area_body_entered(player)
	_expect(player.hit_count == 1, "ice cat pounce can hit only once")
	cat._change_state(states.RECOVER)
	cat.pounce_area.monitoring = false
	var hp_before: int = cat.hp
	cat.take_damage(1)
	_expect(cat.hp == hp_before - 1 and cat.state == states.RECOVER, "ice cat recovery remains punishable")


func _test_turret(player: MockPlayer) -> void:
	var turret = _spawn_enemy("turret", Vector2(1000.0, 0.0))
	if turret == null:
		return
	var states := _states(turret)
	turret.require_clear_shot = false
	turret._player = player
	player.global_position = turret.global_position + Vector2(120.0, 0.0)
	_expect_close(turret.CHARGE_DURATION, 0.65, "turret charge duration")
	_expect_close(turret.AIM_LOCK_DURATION, 0.25, "turret aim-lock duration")
	_expect_close(turret.FIRE_DURATION, 0.18, "turret fire active duration")
	_expect_close(turret.RECOVERY_DURATION, 1.20, "turret recovery duration")

	turret._start_charge()
	_expect(turret.state == states.CHARGE_TRACK, "turret enters tracking charge")
	turret._physics_process(0.41)
	_expect(turret.state == states.CHARGE_LOCKED, "turret locks aim for the final 0.25 seconds")
	var locked_direction: Vector2 = turret._locked_aim_direction
	player.global_position = turret.global_position - Vector2(120.0, 0.0)
	turret._physics_process(0.20)
	_expect(turret._locked_aim_direction.is_equal_approx(locked_direction), "turret aim stays locked before firing")
	var child_count_before := get_child_count()
	turret._physics_process(0.06)
	_expect(turret.state == states.FIRE_ACTIVE and get_child_count() == child_count_before + 1, "turret fires once after the aim lock")
	turret._physics_process(0.19)
	_expect(turret.state == states.RECOVERY, "turret enters recovery after firing")
	turret._physics_process(1.21)
	_expect(turret.state == states.IDLE, "turret completes its 1.20-second recovery")
	_expect(not turret.has_method("_check_contact_damage"), "turret has no contact damage method")


func _test_trail_cover(player: MockPlayer) -> void:
	var wall := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10, 260)
	col.shape = shape
	wall.add_child(col)
	wall.position = Vector2(-5200, 700)
	add_child(wall)
	var turret = _spawn_enemy("turret", wall.position - Vector2(108, 0))
	var bear = _spawn_enemy("bear", wall.position - Vector2(22, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	turret._player = player
	player.position = wall.position + Vector2(12, 0)
	turret._start_charge()
	_expect(turret.state == turret.State.IDLE, "terrain blocks the turret from acquiring a rider")
	var rock: Dictionary = turret._terrain_hit(player.global_position)
	_expect(not rock.is_empty() and absf(rock.position.x - (wall.position.x - 5)) < 1, "first rock face still blocks a shot")
	_expect(not turret.has_node("AimTelegraph"), "tracking turns the barrel without drawing the shot")
	bear._player = player
	bear._set_facing(1)
	_expect(not bear._is_body_in_front(player, 80, 60), "bear claws cannot reach through thin rock")
	var cat = _spawn_enemy("cat", bear.position)
	cat._player = player
	cat._set_facing(1)
	_expect(not cat._is_body_in_front(player, 50, 36), "a ledge blocks a bite through its back")
	cat._change_state(cat.State.POUNCE_WINDUP)
	cat._state_timer = cat.pounce_windup * 0.65
	cat._physics_process(1.0/60)
	_expect(cat._telegraph.visible and cat._telegraph.position.length() < 18 and cat._telegraph.get_child_count() == 0,
		"a crouching cat stirs snow at the paws without drawing its arc")
	cat._state_timer = cat.pounce_windup
	cat._physics_process(1.0/60)
	cat._on_detect_area_body_exited(player)
	_expect(cat.state==cat.State.POUNCE_AIR and not cat._telegraph.visible, "flight hides powder and cannot restart patrol")
	cat.free()
	wall.position += Vector2.DOWN * 500
	await get_tree().physics_frame
	await get_tree().physics_frame
	_expect(bear._is_body_in_front(player, 80, 60), "same-lane rider remains vulnerable without cover")
	player.position = bear.position + Vector2(130, -100)
	bear._charge_timer = 0.0
	bear._change_state(bear.State.CHASE)
	bear._do_chase()
	_expect(bear.state == bear.State.CHASE, "bear does not rush a rider on the upper gallery")
	player.position = bear.position + Vector2(84, 0)
	bear.velocity = Vector2.ZERO
	bear._do_chase()
	_expect(bear.velocity.x > 0.0, "bear closes the gap between swipe and rush distances")
	player.position = bear.position + Vector2(130, 0)
	bear._do_chase()
	_expect(bear.state == bear.State.CHARGE_WINDUP, "the same approach opens a rush on the bear's trail")
	wall.free()


func _test_armored_bear(player: MockPlayer) -> void:
	var bear = _spawn_enemy("bear", Vector2(1500.0, 0.0))
	if bear == null:
		return
	var states := _states(bear)
	bear._player = player
	player.global_position = bear.global_position + Vector2(160.0, 0.0)
	_expect_close(bear.charge_windup, 0.65, "armored bear charge windup")
	_expect_close(bear.charge_max_duration, 1.10, "armored bear maximum charge duration")
	_expect_close(bear.charge_recovery, 0.55, "armored bear charge recovery")
	_expect_close(bear.wall_stagger, 0.90, "armored bear wall stagger")
	_expect_close(bear.swipe_windup, 0.35, "armored bear swipe windup")
	_expect_close(bear.swipe_active, 0.16, "armored bear swipe active")
	_expect_close(bear.swipe_recovery, 0.55, "armored bear swipe recovery")

	bear._change_state(states.CHARGE_WINDUP)
	bear._state_timer = bear.charge_windup
	_expect(not bear.charge_area.monitoring, "armored bear charge windup is harmless")
	bear._physics_process(0.01)
	_expect(bear.state == states.CHARGING and bear.charge_area.monitoring, "armored bear enables damage only while charging")
	bear._state_timer = bear.charge_max_duration
	bear._physics_process(0.01)
	_expect(bear.state == states.CHARGE_STOP and not bear.charge_area.monitoring, "armored bear charge ends in recovery")

	bear._change_state(states.SWIPE_WINDUP)
	bear._state_timer = bear.swipe_windup
	bear._physics_process(0.01)
	_expect(bear.state == states.SWIPE and bear.attack_area.monitoring, "armored bear opens its swipe active frame")
	player.global_position = bear.global_position + Vector2(24.0, 0.0)
	player.reset_hits()
	bear._on_attack_area_body_entered(player)
	bear._on_attack_area_body_entered(player)
	_expect(player.hit_count == 1, "armored bear swipe can hit only once")
	bear._state_timer = bear.swipe_active
	bear._physics_process(0.01)
	_expect(bear.state == states.SWIPE_RECOVERY and not bear.attack_area.monitoring, "armored bear closes damage before recovery")
	var hp_before: int = bear.hp
	bear.take_damage(1)
	_expect(bear.hp == hp_before - 1 and bear.state == states.SWIPE_RECOVERY, "armored bear recovery remains punishable")


func _test_bosses(player: MockPlayer) -> void:
	_test_ice_lynx_boss(player)
	_test_frozen_guard_boss(player)
	_test_avalanche_giant_boss(player)
	_test_snow_king_boss(player)


func _test_ice_lynx_boss(player: MockPlayer) -> void:
	var boss = _spawn_enemy("lynx", Vector2(2100.0, 0.0))
	if boss == null:
		return
	var states := _states(boss)
	boss._player = player
	player.global_position = boss.global_position + Vector2(24.0, 0.0)
	_expect(boss.get_phase_attack_set().size() <= 3, "ice lynx phase has no more than three base attacks")
	var opening_hp := GameManager.BASE_PLAYER_MAX_HP
	var weakest := mini(boss._get_melee_damage(), boss._get_pounce_damage())
	_expect(weakest * 3 >= opening_hp, "three consecutive mistakes defeat a fresh skier")
	_expect(not boss.attack_area.monitoring and not boss.pounce_area.monitoring, "ice lynx starts with damage areas disabled")
	player.global_position = boss.global_position + Vector2(95.0, 0.0)
	_verify_body_touch(boss,player)
	boss._change_state(states.APPROACH)
	boss._physics_process(0.016)
	_expect(boss.velocity.x > 0.0, "first-phase lynx advances in the former dead band")
	boss.arena_half_width = 609.0
	boss._arena_max_x = boss.position.x + boss.arena_half_width
	boss._commit_pass(405.0)
	_expect(boss._rush and boss._travel>300,"long separation draws a grounded sprint")
	boss._step_origin = boss.position.x
	var first_speed: float = boss._pass_velocity(0.016,0.016)
	var middle_speed: float = boss._pass_velocity(boss._flight_time*0.5,boss._flight_time*0.5)
	_expect(first_speed>0 and middle_speed>first_speed*3,"rush builds speed rather than snapping to full speed")
	boss._physics_process(0.016)
	var trace = boss._telegraph
	_expect(trace.visible and trace.position.x == 0 and trace.get_child_count() == 0,
		"the rush builds at the keeper, not along the projected route")
	boss._state_timer = boss.RUSH_TELL
	boss._update_visual()
	_expect(boss.sprite.frame == 96, "rush compresses fully before pushing off")
	boss._change_state(states.POUNCE_AIR)
	for sample in [[0.23,100],[0.60,104],[1.0,109]]:
		boss._state_timer = boss._flight_time*sample[0]
		boss._update_visual()
		_expect(boss.sprite.frame==sample[1],"grounded push, stride and brake follow the eased crossing")
	boss._finish_pounce()
	_expect(boss.sprite.frame==109 and not boss.pounce_area.monitoring,"brake and harmless recovery share their first planted frame")
	_expect(boss.counter_open and not trace.visible, "a missed rush clears the ice for the counter window")
	boss._commit_pass(185.0)
	_expect(not boss._rush and boss._travel==185,"short pounce fixes its landing before takeoff")
	boss._physics_process(0.016)
	var committed: float = boss._landing_x
	_expect(trace.visible and trace.position.x == 0 and absf(trace.global_position.x - committed) > 100,
		"the target is not revealed by the pounce")
	boss._state_timer = boss.LEAP_TELL
	for tick in 10: boss._physics_process(0.016)
	_expect(boss.state==states.POUNCE_AIR and boss.velocity.y<0 and not trace.visible and
		is_equal_approx(committed,boss._landing_x),"takeoff retains the commitment without a landing marker")
	boss.velocity.y = 10.0
	boss._on_pounce_area_body_entered(player)
	boss._finish_pounce()
	_expect(not boss.counter_open and not trace.visible, "a landed pounce ends the warning and does not reward trading")
	_expect(boss.state == states.RECOVER and boss._recovery_duration >= 1.0, "first pounce offers a full second to punish")
	_expect(boss.sprite.frame == 77, "descent and recovery share the landing pose")
	var landing_dir: float = boss._facing
	player.global_position = boss.global_position - Vector2(42.0*landing_dir,0.0)
	boss._state_timer = 0.67
	boss._physics_process(0.016)
	_expect(boss._facing == landing_dir and boss.sprite.frame in range(81,90), "the rear feet settle without mirroring toward a rider who dodged through")
	player.global_position = boss.global_position + Vector2(24.0, 0.0)
	boss._change_state(states.MELEE_WINDUP)
	boss._physics_process(0.016)
	_expect(trace.visible and trace.position.x == 0, "a claw does not paint its reach")
	boss._change_state(states.MELEE)
	_expect(not trace.visible,"the claw tell clears on the active swing")
	player.reset_hits()
	boss._on_attack_area_body_entered(player)
	_expect(player.hit_count==0,"claw wind-through cannot hit before the paw extends")
	boss._state_timer = boss.CLAW_SWING*0.52
	boss._on_attack_area_body_entered(player)
	boss._on_attack_area_body_entered(player)
	_expect(player.hit_count == 1, "ice lynx active frame can hit only once")
	boss._recovery_duration = 0.55
	boss._change_state(states.RECOVER)
	var hp_before: int = boss.hp
	var original_hp := GameManager.player_hp
	GameManager.player_hp = 50
	boss.take_damage(8)
	_expect(not boss.counter_open and boss.hp == hp_before - 8 and GameManager.player_hp == 50, "trading with a swipe grants neither bonus nor healing")
	boss._change_state(states.MELEE)
	boss._change_state(states.RECOVER)
	hp_before = boss.hp
	_expect(boss.counter_open,"the first hit after a missed swipe is a counter")
	boss.take_damage(8)
	boss.take_damage(8)
	_expect(boss.hp == hp_before - 18 and not boss.counter_open and boss.state == states.RECOVER, "only one counter bonus per recovery")
	_expect(GameManager.player_hp == 53, "a clean counter heals only once")
	GameManager.player_hp = original_hp
	for tell in [states.MELEE_WINDUP,states.POUNCE_WINDUP]:
		boss._change_state(tell)
		boss.take_damage(1)
		_expect(boss.state==tell and not boss.counter_open, "ordinary hits cannot cancel a tell")
	boss._enter_phase2()
	_expect(boss.state == states.RECOVER and boss._combat_grace_timer >= 1.0, "ice lynx phase change grants one safe second")
	_expect(maxi(boss._get_melee_damage(), boss._get_pounce_damage()) * 2 < opening_hp, "two clean hits alone cannot kill a full-health skier")
	_expect(not boss.has_method("_check_contact_damage"), "ice lynx has no contact damage method")
	for side in [-1,1]:
		boss._melee_timer = 0
		boss._finish_pounce()
		player.global_position = boss.global_position + Vector2(54*side*boss._facing,0)
		boss._state_timer = boss._recovery_duration
		boss._physics_process(0.016)
		_expect(boss.state==(states.MELEE_WINDUP if side==1 else states.APPROACH),"lynx never flips its follow-up through the rider")

	boss._change_state(states.MELEE)
	_expect(not boss.take_posture_damage(1) and not boss.take_posture_damage(22), "claws keep swinging below threshold")
	_expect(boss.take_posture_damage(1) and not boss.counter_open and not boss.take_damage(1), "breaking a claw is not a dodge")
	boss._change_state(states.MELEE)
	_expect(not boss.take_posture_damage(24) and boss._posture == 0, "a break cannot bank a second break")
	boss._break_cooldown = 0.0
	_expect(boss.take_posture_damage(24), "claw can break again after cooldown")

	# A fresh skier can pin the keeper a few pixels short of a backstep.
	# Preserve the entire missed-claw opening and test both walls.
	boss._pounce_timer = 0.0
	boss._arena_min_x = 1500.0
	boss._arena_max_x = 2700.0
	for side in [-1.0, 1.0]:
		boss.global_position = Vector2(2100.0 - side*499.0, 0)
		boss._set_facing(side)
		boss._claws = 2
		player.global_position = boss.global_position - Vector2(14*side,0)
		_expect(not boss._try_bound(), "a clean dodge behind the keeper still earns the opening")
		player.global_position = boss.global_position + Vector2(12*side,0)
		boss._braking_frame = 65
		boss._change_state(states.RECOVER)
		boss._state_timer = boss._recovery_duration - 0.05
		boss._physics_process(0.016)
		_expect(boss.state == states.RECOVER, "no escape during the counter window")
		boss._state_timer = boss._recovery_duration
		boss._physics_process(0.016)
		_expect(boss.state == states.BOUND and boss._corner_bound and
			(boss._bound_goal - player.position.x)*side > 120.0, "the keeper has a route out of either corner")
		var steps := {}
		for tick in range(69):
			boss._state_timer = tick / 60.0
			boss._update_visual()
			steps[boss.sprite.frame] = true
		_expect(steps.size() >= 19 and not boss.attack_area.monitoring and not boss.pounce_area.monitoring and
			not trace.visible and not boss.counter_open, "the vault has takeoff, flight and landing but no attack")
		boss._change_state(states.APPROACH)
		boss._set_facing(-side)
		var turn_frames := {}
		for tick in 10:
			boss._update_visual(1.0 / 60.0)
			if boss._pivot.visible:
				turn_frames[boss._pivot.frame] = true
				_expect(boss.sprite.self_modulate.a == 0.0, "only one silhouette during a turn")
		_expect(turn_frames.size() == 5 and turn_frames.has(5) and not boss._pivot.visible and
			boss.sprite.self_modulate.a == 1.0, "the keeper passes through a front view in either direction")
	boss._set_facing(-boss._facing)
	boss._update_visual(1.0 / 60.0)
	boss._change_state(states.HURT)
	_expect(not boss._pivot.visible and boss.sprite.self_modulate.a == 1.0, "a flinch interrupts a turn immediately")


func _verify_stride_entry(boss, walk: int, tell: int, target: int, stride := 0.0) -> void:
	boss._change_state(walk)
	if stride > 0.0: boss._stride = stride
	boss._state_timer = 0.21
	boss._update_visual()
	var entry: int = boss.sprite.frame
	boss._change_state(tell)
	_expect(entry != 0 and boss.sprite.frame == entry, boss.name + " carries the planted step into the tell")
	boss._state_timer = 0.78
	boss._update_visual()
	_expect(boss.sprite.frame == target, boss.name + " reaches full anticipation without extending the tell")

func _verify_pivot(boss, poses: int) -> void:
	var pivot = boss._pivot
	boss._set_facing(1)
	pivot.turn(boss.sprite,false,217,0)
	for side in [-1,1]:
		boss._set_facing(side)
		var seen := {}
		var planted := true
		for tick in poses*2:
			pivot.turn(boss.sprite,true,217,1.0/60)
			if pivot.visible:
				seen[pivot.frame] = true
				var contact: float = pivot.position.y + (pivot._soles[pivot.frame].y+pivot.get_rect().position.y)*pivot.scale.y
				planted = planted and absf(contact-boss.sprite.get_rect().position.y-217) < 0.5
		_expect(planted and seen.size() == poses and not pivot.visible and boss.sprite.self_modulate.a == 1,
			boss.name+" turns on the boot through every pose, without drawing the body twice")
	boss._set_facing(-1)
	pivot.turn(boss.sprite,true,217,1.0/60)
	boss._change_state(boss.State.HURT)
	_expect(not pivot.visible and boss.sprite.self_modulate.a == 1, boss.name+" flinch takes priority over the turn")
	boss._set_facing(1)

func _verify_body_touch(boss: Node, player: MockPlayer) -> void:
	var core = boss.get_node("ArmoredBody")
	boss._combat_grace_timer = 0
	player.reset_hits()
	core._touch(player)
	core._leave(player)
	core._touch(player)
	_expect(player.hit_count==1 and player.total_damage==core.damage,"touch damages once even after immediate re-entry")
	boss._narrative_intro_active = true
	core._pulse()
	_expect(player.hit_count==1,"story poses cannot hurt the rider")
	boss._narrative_intro_active = false
	core._leave(player)
	core._pulse()
	player.reset_hits()

func _test_frozen_guard_boss(player: MockPlayer) -> void:
	var boss = _spawn_enemy("guard", Vector2(2600,0))
	if boss == null: return
	var states := _states(boss)
	boss._player = player
	boss.gravity = 0
	boss.velocity = Vector2.ZERO
	boss.arena_min_x = 1800
	boss.arena_max_x = 3400
	_verify_body_touch(boss,player)
	_verify_pivot(boss,6)
	_verify_stride_entry(boss,states.MARCH,states.FROST_DRAW,8,0.43)
	_verify_stride_entry(boss,states.MARCH,states.BLIZZARD,6,0.24)
	_verify_stride_entry(boss,states.MARCH,states.GALE_WINDUP,4,0.35)
	_expect(not boss.has_node("SpinArea") and not boss.has_node("MarchArea") and not boss.has_node("SlamArea"),
			"no old moving damage shapes in the chapel")
	_expect(boss.get_phase_attack_set() == ["volley","frost","ward"],"three opening spells")
	_expect(not boss._open_veil(), "no blink off a missing floor")
	boss._set_facing(1)
	player.position = boss.position+Vector2(126,0)
	boss._change_state(states.GUARD)
	var hp: int = boss.hp
	for i in 16: boss._physics_process(1.0/60)
	boss.take_damage(20,player.position)
	_expect(boss.hp == hp-3 and boss._deflected,"the bronze ward absorbs a frontal hit")
	boss.take_damage(20,boss.position-Vector2(40,0))
	_expect(boss.hp == hp-23 and boss.state == states.STAGGER,"slipping behind the ward breaks it")
	boss._change_state(states.GUARD)
	for i in 54: boss._physics_process(1.0/60)
	_expect(boss.state == states.RECOVERY and boss.counter_open, "waiting out the ward opens a counter")
	_expect(boss.sprite.frame == 63, "the arm stays extended until the rider can counter")
	var release := []
	for i in 42:
		boss._physics_process(1.0/60)
		if boss.sprite.frame in [65,60,0] and not release.has(boss.sprite.frame):
			release.append(boss.sprite.frame)
	_expect(release == [65,60,0] and boss.sprite.frame == 0,
			"an untouched shield lowers to the knee before settling")
	_expect(boss.take_damage(1) and not boss.take_damage(1), "one reward per answer")
	boss._change_state(states.GUARD)
	var block := {}
	for i in 54:
		if i == 19: boss.take_damage(20,player.position)
		boss._physics_process(1.0/60)
		block[boss.sprite.frame] = true
		if boss.state != states.GUARD: break
	_expect(boss.state == states.GALE_WINDUP,"striking the plate draws a wave")
	_expect(block.has(63) and block.has(64) and block.size() >= 16 and boss.sprite.frame == 64,
			"the raised shield recoils before the wizard sends the wave back")
	for i in 44: boss._physics_process(1.0/60)
	_expect(boss.state == states.GALE_CAST and boss.sprite.frame == 4,
			"the riposte starts with the same horizontal grip as an independent gust")
	for i in 17: boss._physics_process(1.0/60)
	_expect(boss.state == states.RECOVERY and boss.sprite.frame == 5,
			"the low thrust keeps its stance through the first recovery frame")
	boss._gale.cancel()
	# Let the normal selector remember this follow-up, not the earlier riposte.
	player.position = boss.position + Vector2(320,0)
	boss._change_state(states.MARCH)
	boss._state_timer = 0.45
	boss._do_march(1.0/60)
	_expect(boss.state == states.BLIZZARD, "backing out after the riposte invites a ranged reply")
	var path: Vector2 = boss._aim
	player.position.x -= 460
	var poses := {}
	for i in 47:
		boss._physics_process(1.0/60)
		poses[boss.sprite.frame] = true
	_expect(boss.state == states.VOLLEY and boss._shards.size() == 3 and poses.size() >= 12,
			"a full staff lift releases a three-way volley")
	_expect(boss.sprite.frame == 6,"the angled staff releases the fan without jumping to a different pose")
	var middle = boss._shards[1]
	_expect(middle.direction.is_equal_approx(path) and path.x > 0,"crossing the staff cannot bend a shot")
	_expect(absf(middle.position.y-player.position.y)<20,"a grounded sword can reach the centre")
	for shard in boss._shards:
		_expect(shard.sprite.region_enabled and shard.direction.y<=0.046 and shard.direction.x>0,
				"all three seals clear the floor and stay on the committed side")
	_expect(boss._shards[0].direction.y < path.y and boss._shards[2].direction.y < boss._shards[0].direction.y,
			"two different angles above the sword-height return")
	boss.returned_frost()
	_expect(boss.state == states.STAGGER and boss.counter_open and middle.is_queued_for_deletion()
			and boss._shards.is_empty(), "a return interrupts the caster and clears the entire fan")
	boss._enter_phase2()
	_expect(boss.state == states.STAGGER and boss._stun >= 2.0,"the broken ward leaves a long opening")
	_expect(boss.get_phase_attack_set() == ["volley","frost","gale"], "the low wind replaces the ward")
	player.position = boss.position+Vector2(125,0)
	boss._change_state(states.FROST_DRAW)
	var origin: float = boss._pillars[0]
	player.position.x -= 246
	player.reset_hits()
	for i in 53: boss._physics_process(1.0/60)
	_expect(boss.state == states.FROST_BREAK and boss._pillars.size() == 2 and boss._pillars[0] == origin and
			player.hit_count == 0,"neither spire follows a skier who has left the snow")
	_expect(boss.sprite.frame == 45,"the staff starts to drop before the first pillar is live")
	player.position.x = origin
	for i in 13: boss._physics_process(1.0/60)
	player.position.x = boss._pillars[1]
	for i in 27: boss._physics_process(1.0/60)
	_expect(player.hit_count == 1 and boss.state == states.RECOVERY and boss.counter_open,
			"two staggered spires cannot hit twice")
	_guard_wind(boss,player)
	_late_block(boss,player)
	boss._change_state(states.MARCH)
	_expect(not boss.take_posture_damage(25) and boss.take_posture_damage(3),
		"one tempered combo cannot stun the mage on its own")

func _late_block(boss, player: MockPlayer) -> void:
	boss._set_facing(1)
	player.position = boss.position + Vector2(112,0)
	boss._change_state(boss.State.GUARD)
	for i in 52: boss._physics_process(1.0/60)
	boss.take_damage(20,player.position)
	boss._physics_process(1.0/60)
	_expect(boss.state == boss.State.GALE_WINDUP and boss.sprite.frame == 63,
			"last-tick contact cannot jump straight to a recoiled plate")
	var seen := {}
	for i in 44:
		boss._physics_process(1.0/60)
		seen[boss.sprite.frame] = true
	_expect(seen.has(64) and seen.has(65) and boss.state == boss.State.GALE_CAST,
			"a late block still recoils and releases on the same beat")
	boss._gale.cancel()

func _guard_wind(boss, player: MockPlayer) -> void:
	boss.arena_min_x = 1800
	boss.arena_max_x = 3400
	boss._combat_grace_timer = 0.0
	boss._change_state(boss.State.MARCH)
	boss._state_timer = 0.45
	player.position = boss.position + Vector2(320, 0)
	player.reset_hits()
	boss._do_march(1.0 / 60)
	_expect(boss.state == boss.State.GALE_WINDUP, "after the shield breaks, retreat draws the blade")
	boss._physics_process(0.2)
	var blade = boss._gale
	_expect(blade.visible and not blade._out, "the wind gathers without a live edge")
	boss._change_state(boss.State.STAGGER)
	_expect(not blade.visible and not blade.is_physics_processing(), "a cancelled wind leaves no loose hit")
	boss._change_state(boss.State.GALE_WINDUP)
	for i in 45:
		boss.velocity.y = 0
		boss._physics_process(1.0 / 60)
		if blade._out: break
	var origin: Vector2 = blade.global_position
	_expect(blade._out and player.hit_count == 0, "first release is in front of the guard")
	player.position = origin + Vector2(-42, 0)
	blade._physics_process(0.12)
	_expect(blade.global_position.x > origin.x and player.hit_count == 0, "a cross-up never reverses a released blade")
	player.position = blade.global_position + Vector2(62, -85)
	blade._physics_process(0.14)
	_expect(player.hit_count == 0, "a high jump clears the edge")
	player.position = blade.global_position + Vector2(66, 0)
	blade._physics_process(0.15)
	blade._physics_process(0.15)
	_expect(player.hit_count == 1 and not blade.visible, "a long step sweeps a single hit, not the trailing spray")

func _guard_crossing(player: MockPlayer, side: int) -> void:
	var mage = _spawn_enemy("guard",Vector2(12000+side*520,1472))
	mage.arena_min_x = 11200
	mage.arena_max_x = 12800
	mage._player = player
	mage._combat_grace_timer = 0.0
	mage.velocity.y = 320.0
	mage.move_and_slide()
	player.position = mage.position+Vector2(184*side,4)
	mage._set_facing(side)
	mage._stride = 0.44
	mage._update_visual()
	var planted: int = mage.sprite.frame
	_expect(mage._open_veil(), "a cornered mage has a retreat on either bank")
	_expect(planted != 0 and mage.sprite.frame == planted,"the side step begins on the planted foot")
	var start: Vector2 = mage.position
	var finish: Vector2 = mage._veil_to
	_expect(absf(finish.x-12000)<708.1 and absf(finish.x-player.position.x)>240,
			"the landing leaves a path behind the mage")
	player.position.x -= 428*side
	var vanished := 0
	var poses := {}
	var hp: int = mage.hp
	for tick in 60:
		mage._physics_process(1.0/60)
		poses[mage.sprite.frame] = true
		_expect(mage.position.is_equal_approx(start) or mage.position.is_equal_approx(finish),
				"only flakes move across the court")
		if not mage.has_solid_body():
			vanished += 1
			mage.take_damage(30)
			_expect(not mage.take_posture_damage(2) and mage.sprite.modulate.a<0.55, "no impact on an absent target")
		if mage.state != mage.State.VEIL: break
	_expect(vanished > 6 and poses.size() >= 10 and mage.position.is_equal_approx(finish),
			"the caster completes one legible crossing at the chosen position")
	_expect(mage.hp == hp and mage.has_solid_body() and mage.state == mage.State.MARCH and mage._combat_grace_timer>0,
			"solid and punishable before the landing can hurt")
	player.position = mage.position + Vector2(220*side,0)
	mage._set_facing(side)
	mage._change_state(mage.State.BLIZZARD)
	mage._volley()
	for shard in mage._shards:
		_expect(shard.direction.x * side > 0.8 and shard.direction.y <= 0.046, "the fan mirrors on both banks")
	mage._clear_shards()
	# Reproduce the next two calls after the rider closes on the door.
	mage.position.x = 12000+side*222
	player.position.x = 12000+side*344
	mage._set_facing(side)
	_expect(mage._open_veil() and (mage._veil_to.x-12000)*side<0
			and absf(player.position.x-mage._veil_to.x)>410,"the long step draws pursuit away from either door")
	mage._change_state(mage.State.MARCH)
	mage.position.x = 12000-side*131
	player.position.x = 12000-side*9
	_expect(mage._open_veil() and (mage._veil_to.x-12000)*side>0
			and absf(player.position.x-mage._veil_to.x)<300,"the next short step crosses the skier")
	mage.free()


func _test_avalanche_giant_boss(player: MockPlayer) -> void:
	var boss = _spawn_enemy("giant", Vector2(3200.0, 0.0))
	if boss == null:
		return
	var states := _states(boss)
	boss._player = player
	player.global_position = boss.global_position + Vector2(36.0, 0.0)
	_expect(boss.get_phase_attack_set().size() <= 3, "avalanche giant phase has no more than three base attacks")
	_expect(not boss.punch_area.monitoring and not boss.slam_area.monitoring and not boss.avalanche_area.monitoring, "avalanche giant starts with damage areas disabled")
	player.global_position = boss.global_position + Vector2(120,0)
	_verify_body_touch(boss,player)
	_verify_pivot(boss,5)
	_verify_stride_entry(boss, states.ROAM, states.PUNCH_WINDUP, 3)
	# This isolated actor has no court floor. Don't drop its origin between samples.
	boss.gravity = 0.0
	boss.velocity = Vector2.ZERO
	boss._change_state(states.SLAM_WINDUP)
	boss._physics_process(0.1)
	var landing: Vector2 = boss._slam_mark
	player.position.x -= 270
	boss._physics_process(0.1)
	_expect(boss._telegraph.visible and boss._telegraph.position == boss._RUSH_FOOT, "gather at the giant's foot")
	_expect(boss._slam_mark.is_equal_approx(landing) and landing.x > player.position.x+200, "crossing cannot drag a slam")
	boss._change_state(states.SLAM_AIR)
	_expect(not boss._telegraph.visible, "no advance warning over the landing site")
	var planted: float = boss.position.x
	var lift: float = boss._stamp_tip().y
	var samples := {}
	for i in 48:
		boss._physics_process(1.0/60)
		samples[boss._stamp_tip()] = true
		lift = minf(lift,boss._stamp_tip().y)
		if boss.state == states.SLAM_LAND: break
		_expect(not boss.slam_area.monitoring and boss.velocity.y >= 0, "only the chain weight flies")
	var tip: Vector2 = boss.to_global(boss._stamp_tip()*Vector2(boss._facing,1))
	_expect(samples.size()>14 and lift < -105 and is_equal_approx(boss.position.x,planted),
		"standing chain cast traces a continuous high arc")
	_expect(boss.slam_area.monitoring and tip.distance_to(boss.slam_area.global_position) < 2 and
		absf(tip.x-landing.x)<1 and not boss._telegraph.visible, "the hammer touches its own damage centre")
	boss._physics_process(0.18)
	_expect(not boss.slam_area.monitoring, "the pullback cannot hit again")
	boss._change_state(states.PUNCH)
	boss._attack_hit_done = false
	player.reset_hits()
	boss._on_punch_area_body_entered(player)
	boss._on_punch_area_body_entered(player)
	_expect(player.hit_count == 1, "avalanche giant active frame can hit only once")
	boss._change_state(states.RECOVERY)
	var hp_before: int = boss.hp
	boss.take_damage(1)
	_expect(boss.hp == hp_before - 1 and boss.state == states.RECOVERY, "avalanche giant recovery remains punishable")
	boss._enter_phase2()
	_expect(boss.state == states.ENRAGE and boss.get_phase_skill() == "enrage", "avalanche giant phase skill starts with a safe enrage pose")
	_expect(boss.get_phase_attack_set().size() <= 3, "avalanche giant phase two keeps three base attacks")
	_expect(not boss.has_method("_check_contact_damage"), "avalanche giant has no contact damage method")
	boss._change_state(states.SWEEP)
	boss._state_timer = boss._SWEEP_TIME
	boss._physics_process(0.016)
	_expect(boss.state==states.TENSION and boss._stamp_tip()==boss._EXTENDED_TIP,"chain pauses at full extension")
	boss._state_timer = boss._TENSION
	boss._physics_process(0.016)
	_expect(boss.state==states.REEL,"telegraphed chain returns along the floor")
	boss._state_timer = boss._REEL*0.5
	player.reset_hits()
	var marker: Vector2 = boss._stamp_tip()*Vector2(boss._facing,1)
	player.global_position = boss.global_position+marker+Vector2.UP*88
	boss._sweep_contact(0.016)
	_expect(player.hit_count==0,"jump clears returning weight")
	player.global_position.y += 88
	boss._sweep_contact(0.016)
	boss._sweep_contact(0.016)
	_expect(player.hit_count==1,"only the painted returning weight hits once")
	_test_foundry_links(boss, player)


func _test_foundry_links(boss, player: MockPlayer) -> void:
	var s := _states(boss)
	var center := Vector2(3200, 0)
	boss.position = center
	boss.arena_min_x = center.x - 520
	boss.arena_max_x = center.x + 520
	boss._set_facing(1)
	var dt := 1.0 / 60.0
	boss._last_attack = "avalanche"
	boss._change_state(s.AVALANCHE_CAST)
	player.reset_hits()
	var frames := {}
	var active_ticks := 0
	for tick in 64:
		boss._physics_process(dt)
		frames[boss.sprite.frame] = true
		boss._on_avalanche_area_body_entered(player)
		if boss.avalanche_area.monitoring:
			active_ticks += 1
			_expect(boss.sprite.frame == 44 and boss._stamp_tip().y == 25, "avalanche strikes only with grounded weight")
		elif tick < 44:
			_expect(player.hit_count == 0, "powder rises before damage")
	_expect(frames.size() > 36 and active_ticks in [4,5] and player.hit_count == 1 and boss.state == s.RECOVERY,
		"avalanche has one brief impact and a full follow-through" + str([frames.size(),active_ticks,player.hit_count,boss.state]))
	for side in [-1, 1]:
		boss._set_facing(side)
		for distance in [60, 165]:
			player.position = boss.position + Vector2(side * distance, 18)
			player.reset_hits()
			boss._change_state(s.AVALANCHE_CAST)
			boss._state_timer = 0.77
			boss._on_avalanche_area_body_entered(player)
			boss._on_avalanche_area_body_entered(player)
			var expected: int = boss.avalanche_damage + (6 if distance == 60 else 0)
			_expect(player.hit_count == 1 and player.total_damage == expected, "one hit, heavier only under the hammer")
	boss._change_state(s.ROAM)
	boss._set_facing(1)
	player.position = center + Vector2(-125, 18)
	boss._change_state(s.RUSH_RECOVER)
	boss._state_timer = 0.54
	boss._physics_process(dt)
	_expect(boss.state == s.ROAM and boss._facing == 1, "slipping behind the skid cancels the chain")
	boss._slam_mark = center + Vector2(160,46)
	boss._change_state(s.SLAM_LAND)
	_expect(boss._rake_armed, "open ice allows a rake")
	player.position.x = center.x + 485
	for tick in 35: boss._physics_process(dt)
	_expect(boss.state == s.RECOVERY, "running out of space after impact cancels the rake")
	boss.position = center
	boss._change_state(s.ROAM)
	# A successful previous swing must not silently disable the shoulder.
	player.position = center + Vector2(100, 20)
	player.reset_hits()
	boss._attack_hit_done = true
	boss._change_state(s.RUSHING)
	for tick in 17: boss._physics_process(dt)
	_expect(player.hit_count == 1 and player.total_damage == boss.rush_damage,
		"shoulder has its own single contact after a damaging reel")
	var skid: Vector2 = boss._stamp_tip()
	boss._change_state(s.RUSH_RECOVER)
	_expect(skid.is_equal_approx(boss._stamp_tip()), "early stop keeps the weight on the same link")

	boss.position = center
	boss.velocity = Vector2.ZERO
	boss._change_state(s.ROAM)
	boss._attack_hit_done = false
	boss._sweep_timer = 0.0
	boss._change_state(s.RUSH_RECOVER)
	_expect(boss.take_damage(1) and not boss._link_after_rush(), "counter cancels the turn")
	boss._change_state(s.ROAM)
	boss._change_state(s.RUSH_RECOVER)
	_expect(boss._link_after_rush() and boss.state == s.SWEEP_WINDUP, "unanswered skid leads into a sweep")
	boss._rush_timer = 0.0
	_expect(not boss._link_after_reel(), "a linked sweep cannot start a second shoulder")

	boss._change_state(s.ROAM)
	player.position = center + Vector2(230, 22)
	player.reset_hits()
	boss._change_state(s.TENSION)
	for tick in 25: boss._physics_process(dt)
	_expect(boss._telegraph.visible and boss._telegraph.position.y < boss._stamp_tip().y - 40,
		"the payout tell is above the weight")
	boss._physics_process(dt)
	_expect(boss.state == s.PAYOUT and player.hit_count == 0, "hold the bright weight before releasing more chain")
	var previous: Vector2 = boss._stamp_tip()
	var smooth := true
	for tick in 52:
		boss._physics_process(dt)
		var tip: Vector2 = boss._stamp_tip()
		smooth = smooth and previous.distance_to(tip) < 19.0
		previous = tip
	_expect(smooth and boss.state == s.RECOVERY and player.hit_count == 1,
		"long chain returns to its socket with no second hit or shoulder")
	boss._change_state(s.ROAM)
	boss._attack_hit_done = false
	boss._change_state(s.TENSION)
	_expect(not boss._feed_chain, "a long payout must alternate with a short throw")

	boss._change_state(s.ROAM)
	boss._slam_mark = center + Vector2(160,46)
	boss._change_state(s.SLAM_LAND)
	player.reset_hits()
	player.position = center + Vector2(184,-90)
	for tick in 35: boss._physics_process(dt)
	_expect(boss.state == s.RAKE and not boss.slam_area.monitoring and
		boss.to_global(boss._stamp_tip()).distance_to(boss._slam_mark + Vector2.UP * 21) < 1,
		"the rake picks up the planted weight without snapping back to idle")
	for tick in 47: boss._physics_process(dt)
	_expect(player.hit_count == 0 and boss.counter_open, "airborne rider clears both directions and can punish")
	for side in [-1,1]:
		boss._change_state(s.ROAM)
		player.position = center + Vector2(side * 475, 22)
		boss._change_state(s.SLAM_LAND)
		_expect(not boss._rake_armed and not boss._link_after_reel() and not boss._link_after_rush(),
			"no follow-ups against a wall")


func _test_snow_king_boss(player: MockPlayer) -> void:
	var boss = _spawn_enemy("king", Vector2(3900.0, 0.0))
	if boss == null:
		return
	var states := _states(boss)
	boss._player = player
	player.global_position = boss.global_position + Vector2(36.0, 0.0)
	_verify_body_touch(boss, player)
	_verify_pivot(boss,6)
	_verify_stride_entry(boss, states.ROAM, states.CHARGE_WINDUP, 4)
	_expect(boss.get_phase_attack_set().size() <= 3, "snow king phase has no more than three base attacks")
	_expect(not boss.charge_area.monitoring and not boss.slam_area.monitoring and not boss.wind_area.monitoring, "snow king starts with damage areas disabled")
	boss._change_state(states.CHARGING)
	boss._state_timer = 0.10
	boss._attack_hit_done = false
	player.reset_hits()
	boss._on_charge_area_body_entered(player)
	boss._on_charge_area_body_entered(player)
	_expect(player.hit_count == 1, "snow king active frame can hit only once")
	boss._change_state(states.RECOVERY)
	var hp_before: int = boss.hp
	boss.take_damage(1)
	_expect(boss.hp == hp_before - 1 and boss.state == states.RECOVERY, "snow king recovery remains punishable")
	boss.hp = int(round(float(boss.max_hp) * 0.5))
	boss._physics_process(0.01)
	_expect(boss.state == states.PHASE2_RAGE and boss._phase2, "snow king phase change grants a 1.5-second safe pose")
	_expect(not boss.charge_area.monitoring and not boss.slam_area.monitoring and not boss.wind_area.monitoring, "snow king phase change disables all damage areas")
	_expect(boss.get_phase_attack_set().size() <= 3 and boss.get_phase_skill() == "wind", "snow king phase two has three base attacks and one phase skill")
	boss._attack_hit_done = false
	boss._change_state(states.WIND_BURST)
	boss._physics_process(0.08)
	var side: float = boss._facing
	boss._state_timer = 0.22
	player.global_position.x = boss.global_position.x - 120 * side
	boss._physics_process(0.016)
	_expect(boss._facing == side, "crossing behind the committed wind is safe")
	boss._state_timer = 0.39
	boss._physics_process(0.02)
	_expect(boss.wind_area.monitoring, "wind opens with the spray")
	boss._physics_process(0.06)
	boss._on_wind_area_body_entered(player)
	_expect(not boss.wind_area.monitoring and not boss._attack_hit_done, "late wind contact cannot damage the skier")
	boss._change_state(states.BLIZZARD_CAST)
	player.position = boss.position+Vector2(128,-5)
	boss._physics_process(0.48)
	var fan: Array = boss._blizzard_rays()
	player.position.x -= 303
	boss._physics_process(0.11)
	_expect(fan.size()==3 and fan==boss._blizzard_rays() and fan[0].y < fan[1].y and fan[2].y > fan[1].y,
		"the blizzard keeps all three trajectories when the player crosses")
	_expect(boss._telegraph.global_position.is_equal_approx(boss.muzzle.global_position),
		"the warning starts at the casting hand")
	player.global_position = boss.global_position + Vector2(36,0)
	boss._change_state(states.SLAM_WINDUP)
	var target: Vector2 = boss._slam_target
	player.global_position.x -= 180
	boss._physics_process(0.016)
	_expect(boss._slam_target.is_equal_approx(target) and absf(boss._telegraph.position.x) < 32,
		"the crown gathers frost above its own body")
	var rooted: float = boss.position.x
	boss._state_timer = boss.RAISE
	boss._physics_process(0.016)
	_expect(boss.state == states.SLAM_AIR and boss.velocity.y >= 0 and not boss.slam_area.monitoring, "frost flies, the king stays on his feet")
	boss._state_timer = boss.FALL_TIME
	boss._physics_process(0.016)
	_expect(boss.slam_area.monitoring and absf(boss.slam_area.global_position.x-target.x)<1, "first frost breaks on the committed patch")
	boss._physics_process(0.16)
	_expect(not boss.slam_area.monitoring, "a clear interval separates the two falls")
	boss._physics_process(0.14)
	_expect(is_equal_approx(rooted,boss.position.x) and boss.slam_area.monitoring and
		absf(boss.slam_area.global_position.x-target.x) > 120, "second frost moves outward")
	boss._physics_process(0.30)
	boss._set_facing(-1)
	boss._change_state(states.CLEAVE)
	boss._state_timer = 0.20
	boss._physics_process(0.016)
	_expect(boss.state==states.FROST_DRAW,"second-phase cleave gathers frost")
	player.reset_hits()
	boss._state_timer = boss.FROST_TELL
	boss._physics_process(0.016)
	_expect(boss.state==states.FROST_BREAK and player.hit_count==0,"ice wake is harmless until release")
	boss._state_timer = boss.FROST_TIME*0.5
	player.global_position = boss.global_position + Vector2(-206,-75)
	boss._frost_contact(0.016)
	_expect(player.hit_count==0,"a jump clears the ice wake")
	player.global_position.y += 86
	boss._frost_contact(0.016)
	boss._frost_contact(0.016)
	_expect(player.hit_count==1,"a single crest contact in the committed direction")
	boss._state_timer = boss.FROST_TIME
	boss._physics_process(0.016)
	_expect(boss.state==states.RECOVERY and boss._recovery_duration>=0.75,"king leaves a punish window after the wake")
	for attempt in 2:
		player.global_position = boss.global_position - Vector2(244,0)
		boss._charge_dir = 1.0
		boss._set_facing(1)
		boss._change_state(states.CHARGE_STOP)
		boss._state_timer = 0.5
		boss._physics_process(0.016)
		if attempt == 0:
			_expect(boss.state == states.FROST_DRAW and boss._facing < 0, "a clean crossing winds up the backhand")
			_expect(boss.sprite.frame == 0, "the backhand rises from the planted stop, not a cleave")
			player.global_position = boss.global_position + Vector2(200,0)
			boss._physics_process(0.016)
			_expect(boss._facing < 0, "the backhand cannot track a second crossing")
		else:
			_expect(boss.state == states.ROAM, "the next crossing leaves the ordinary recovery")


# Flat court with both walls: use slide physics rather than moving the stamp itself.
func _test_keeper_footwork(player: MockPlayer) -> void:
	var ground := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var plate := RectangleShape2D.new()
	plate.size = Vector2(1900,40)
	collider.shape = plate
	ground.add_child(collider)
	ground.position = Vector2(12000, 1520)
	add_child(ground)
	await get_tree().physics_frame
	for side in [-1, 1]:
		_guard_crossing(player,side)
		var edge: float = 12000.0 - 800.0 * side
		var giant = _spawn_enemy("giant",Vector2(edge+side*8,1452))
		_prepare_court(giant,player)
		for reply in [[140, -190, giant.State.SWEEP_WINDUP], [218, 0, giant.State.SLAM_WINDUP], [236, 195, giant.State.RUSH_WINDUP]]:
			giant._change_state(giant.State.ROAM)
			player.position = giant.position + Vector2(side * reply[0], 22)
			player.velocity.x = side * reply[1]
			giant._rush_timer = 0.0
			giant._sweep_timer = 0.0
			giant._slam_timer = 0.0
			giant._last_attack = ""
			giant._do_roam(1.0 / 60)
			_expect(giant.state == reply[2], "sweep an approach, cast on a stop, charge a retreat")
		player.velocity.x = 0
		giant._change_state(giant.State.ROAM)
		player.position = giant.position+Vector2(side*102,22)
		giant._last_attack = "reel"
		giant._rush_timer = 0.0
		giant._sweep_timer = 0.0
		giant._do_roam(0.016)
		_expect(giant.state == giant.State.RUSH_WINDUP, "sword reach after reel permits a charge")
		giant._physics_process(1.0/60)
		var end_x: float = giant._brace_x + side * (132.0 + giant.rush_speed * 1.38 * (giant._RUSH_ACTIVE - 0.05))
		player.position.x -= 260*side
		var held: bool = giant._run.visible
		var steps := {}
		var brace_ticks := 1
		for tick in 90:
			if giant.state == giant.State.RUSH_WINDUP: brace_ticks += 1
			giant._physics_process(1.0/60)
			steps[giant.sprite.frame] = true
			if giant._run.visible:
				held = held and giant._run.position == giant._RUSH_FOOT
			if giant.state == giant.State.RUSH_RECOVER: break
		# At 60 Hz, a rider reacting 18 ticks in needs 20 more to get above the shoulder.
		_expect(brace_ticks >= 38, "leave room for a late first jump before the shoulder moves")
		_expect(held and giant._facing == side and steps.size() >= 12, "spray follows the charging shoulder")
		_expect((giant.position.x-end_x)*side > -32, "rush covers its full active distance")
		_expect(not giant._run.visible and giant.counter_open and (giant.position.x-edge)*side > 180,
			"the slide opens a punish window beyond the rider")
		giant._change_state(giant.State.RUSH_WINDUP)
		giant._physics_process(1.0/60)
		_expect(not giant.take_posture_damage(31) and giant.take_posture_damage(5), "one tempered combo cannot stop the hammer")
		_expect(not giant._run.visible, "interrupting the shoulder clears its print")
		giant._change_state(giant.State.PUNCH)
		giant.punch_area.monitoring = true
		_expect(not giant.take_posture_damage(36), "a second break needs a cooldown")
		giant._physics_process(0.016)
		giant._stagger_lockout_timer = 0
		_expect(giant.take_posture_damage(36), "new posture cycle after cooldown")
		await get_tree().physics_frame
		_expect(not giant.punch_area.monitoring, "a broken punch leaves no live area")
		giant.free()
		for where in [-1,1]:
			var king = _spawn_enemy("king",Vector2(edge+side*140,1462))
			_prepare_court(king,player)
			player.position = king.position+Vector2(where*side*102,12)
			king._last_attack = "blizzard"
			king._charge_timer = 1.0
			_expect(not king._open_crown_pass(), "wind crossing respects the charge cooldown")
			king._charge_timer = 0.0
			_expect(king._open_crown_pass(), "the crown can retreat or cross at either wall")
			var target: Vector2 = king._pass_to
			player.position.x += side * 30
			var clear := true
			var vanished := 0
			var poses := {}
			for tick in 84:
				king._physics_process(1.0/60)
				poses[king.sprite.frame] = true
				if tick == 28:
					_expect(not king.take_posture_damage(30) and king._posture == 0, "no posture on a vanished crown")
				clear = clear and (is_equal_approx(king.position.x,king._pass_from.x) or is_equal_approx(king.position.x,target.x))
				if not king.has_solid_body():
					var before: int = king.hp
					king.take_damage(1)
					_expect(before==king.hp and king.sprite.modulate.a<0.55, "a vanished crown cannot trade hits")
					vanished += 1
				if king.state != king.State.CROWN_PASS: break
			_expect(clear and vanished > 6 and king.has_solid_body() and not king.charge_area.monitoring and not king.slam_area.monitoring,
				"the body dissolves without sweeping a contact area across the rider")
			_expect(king.state == king.State.ROAM and king.position.distance_to(target) < 1,
				"the destination does not follow the rider, landing precedes any attack")
			_expect(poses.size() >= 14 and not poses.has(9), "turn under the crown without a false eruption")
			king._change_state(king.State.CHARGE_WINDUP)
			king._physics_process(1.0/60)
			king._change_state(king.State.CHARGING)
			king.charge_area.monitoring = true
			_expect(not king.take_posture_damage(1) and king.take_posture_damage(29), "a full posture bar stops the charge")
			await get_tree().physics_frame
			king._change_state(king.State.CHARGE_WINDUP)
			_expect(not king.take_posture_damage(30) and king._posture == 0, "crown resists immediate repeat breaks")
			_expect(not king.charge_area.monitoring and not king._run.visible, "a parried charge ends its mark and active window")
			king.free()
	ground.free()

func _prepare_court(actor, player: MockPlayer) -> void:
	actor.arena_min_x = 11200
	actor.arena_max_x = 12800
	actor._player = player
	actor._phase2 = true
	actor._combat_grace_timer = 0.0
	actor.velocity.y = 320.0
	actor.move_and_slide()
	actor._change_state(actor.State.ROAM)
	_expect(actor.is_on_floor(), "keeper has footing")

func _spawn_enemy(key: String, spawn_position: Vector2):
	var scene := load(String(ENEMY_SCENES.get(key, ""))) as PackedScene
	if scene == null:
		_expect(false, "%s enemy scene loads" % key)
		return null
	var instance = scene.instantiate()
	instance.position = spawn_position
	add_child(instance)
	instance.set_process(false)
	instance.set_physics_process(false)
	return instance


func _states(instance) -> Dictionary:
	var constants: Dictionary = instance.get_script().get_script_constant_map()
	return constants.get("State", {})


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _expect_close(actual: float, expected: float, label: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s expected %.2f, got %.2f" % [label, expected, actual])
