extends "res://tests/SkiTraversalAudit.gd"

const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Spark := preload("res://scripts/effects/SteelContact.gd")
const Ice := preload("res://scenes/enemies/IceBall.tscn")
var rider


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	var ground := StaticBody2D.new()
	var floor_line := CollisionPolygon2D.new()
	floor_line.polygon = PackedVector2Array([Vector2(0,400), Vector2(1200,400), Vector2(1200,500), Vector2(0,500)])
	ground.add_child(floor_line)
	add_child(ground)
	rider = preload("res://scenes/player/Player.tscn").instantiate()
	rider.position = Vector2(370,365)
	add_child(rider)
	await _frames(16)
	_check_keepers()
	await _check_frost_follow_up()
	await _check_opening()
	await _check_keeper_releases()
	await _check_plant()
	await _check_cut()
	await _check_ice()
	await _check_return()
	await _check_keeper_releases(true)
	await _frames(30)
	rider.free()
	ground.free()
	await _check_practice_bell()
	for reason in failures: push_error(reason)
	if failures.is_empty(): print("BLADE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _actor(id: String, offset: float):
	var foe = load("res://scenes/enemies/" + id + ".tscn").instantiate()
	foe.position = rider.position + Vector2(offset, 0)
	add_child(foe)
	foe.set_physics_process(false)
	return foe


func _check_keepers() -> void:
	var guard = _actor("FrozenGuard", 100)
	guard._set_facing(-1.0)
	guard._change_state(guard.State.GUARD)
	var early := Impact.new()
	early.land(guard,rider.position,Vector2.RIGHT,20,0.0)
	_expect(early.kind == Impact.Kind.CUT and early.damage == 20 and not guard._deflected,
			"the plate cannot block a sword while still behind the cloak")
	guard._state_timer = guard.BRACE
	guard._update_visual()
	var shield := Impact.new()
	_expect(shield.land(guard,rider.position,Vector2.RIGHT,20,0.0), "shield chip is real damage")
	_expect(shield.kind == Impact.Kind.ARMOUR and shield.damage == 3 and shield.point.x < guard.position.x,
		"front edge hits the plate, not the body's centre")
	var back := Impact.new()
	back.land(guard,guard.position + Vector2(65,0),Vector2.LEFT,20,0.0)
	_expect(back.counter and back.kind == Impact.Kind.ANSWER and guard.state == guard.State.STAGGER,
		"going behind the same guard spends one real opening")
	var other := Impact.new()
	other.land(guard,guard.position + Vector2(60,0),Vector2.LEFT,20)
	_expect(not other.counter and other.kind == Impact.Kind.CUT, "no second answer during the same opening")
	guard.free()
	var king = _actor("SnowKing", 72)
	king.state = king.State.CROWN_PASS
	king._state_timer = king.CROWN_LIFT + king.CROWN_AIR * 0.5
	var hp: int = king.hp
	var hidden := Impact.new()
	_expect(not hidden.land(king,rider.position,Vector2.RIGHT,20,0.0) and king.hp == hp,
		"in transit the king has no body")
	_expect(not king.take_posture_damage(5) and hidden.kind == Impact.Kind.MISS, "no false posture break in transit")
	king.free()
	var kite = _actor("KiteHerald",75)
	kite.state = kite.Beat.REEF
	var cut := Impact.new()
	cut.land(kite,rider.position,Vector2.RIGHT,5,0.6)
	_expect(cut.kind == Impact.Kind.BREAK and kite.caught, "catching a sail interrupts the actual move")
	kite.free()


func _return_from_rest() -> void:
	rider.travel_rescue_passage(Vector2(420, 370))
	rider.face_passage_exit(false)
	await _frames(44)
	var shot = _shot(102, Vector2.LEFT)
	Input.action_press("attack")
	await _frames(7)
	Input.action_release("attack")
	_expect(shot.returned and rider.edge_time > 0.0 and rider.velocity.is_zero_approx(),
		"returning ice banks a choice without moving the skis")
	shot.free()


func _check_frost_follow_up() -> void:
	# The first blade must clear before a fresh press can answer a close
	# threat. This is a real hit, but no downhill speed or brake was earned.
	var ordinary: int = rider._get_attack_damage_value()
	await _return_from_rest()
	await _frames(9)
	var turret = _actor("IceTurret", 72)
	var start: int = turret.hp
	_expect(not rider._is_attacking, "the returning cut is over")
	Input.action_press("attack")
	await _frames(11)
	Input.action_release("attack")
	_expect(start - turret.hp > ordinary and rider.edge_time == 0.0, "spend one return on a faster, stronger cut")
	_expect(turret.allows_patrol_contact(), "a sword hit alone cannot freeze a turret")
	_expect(not Achievements.earned.has("edge") and not Achievements.earned.has("return_ice"),
		"neither a brake nor a projectile hit")
	var after: int = turret.hp
	await _frames(24)
	_expect(turret.hp == after and rider._get_attack_damage_value() == ordinary, "one hit, no permanent damage bonus")
	turret.free()
	var carving := SkillManager.has_skill(SkillManager.Skill.CARVING)
	for steer in ["move_left", "move_right"]:
		SkillManager.unlocked_skills[SkillManager.Skill.CARVING] = steer == "move_right"
		await _return_from_rest()
		await _frames(10)
		for action in ["brake", steer, "jump"]:
			Input.action_press(action)
		await _frames(2)
		for action in ["brake", steer, "jump"]:
			Input.action_release(action)
		var side := -1 if steer == "move_left" else 1
		_expect(rider._spring_jump and rider.velocity.x * side > rider.walk_speed and rider.velocity.y < 0
			and rider._carving_dash_timer == 0.0, "spring takes priority over a dash " + steer)
		_expect(rider.edge_time == 0.0 and rider._invincible_timer <= 0, "no second use or free protection")
		_expect(rider._cut_recovery() == rider._attack_timer and rider._attack_timer > 0.0,
			"a spring cannot also shorten the next cut")
	SkillManager.unlocked_skills[SkillManager.Skill.CARVING] = carving
	await _return_from_rest()
	await _frames(80)
	_expect(rider.edge_time == 0.0 and rider._get_attack_damage_value() == ordinary, "a missed opportunity expires")
	rider.travel_rescue_passage(Vector2(370,365))
	await _frames(16)


func _check_practice_bell() -> void:
	var road = load("res://scenes/maps/TestMap.tscn").instantiate()
	get_tree().root.add_child(road)
	get_tree().current_scene = road
	rider = road.get_node("Player")
	Input.action_press("brake")
	rider.travel_rescue_passage(Vector2(2416,635))
	rider.face_passage_exit(false)
	await _frames(45)
	var before := [rider.hp, GameManager.gold, GameManager.player_exp]
	for choice in ["miss", "riposte", "spring"]:
		_expect(InteractionFocus.idle_caption == "敲铃", "ready for another attempt within reach")
		Input.action_press("attack")
		await _frames(7)
		Input.action_release("attack")
		var shot = road.get_node_or_null("BellSnowball")
		if not is_instance_valid(shot):
			_expect(false, "a slow strike releases a practice ball")
			break
		_expect(not shot.area.monitoring, "practice cannot harm the skier or hit a passing enemy")
		if choice != "miss":
			for tick in 72:
				if InteractionFocus.idle_caption == "击回": break
				await _frames(1)
			_expect(InteractionFocus.idle_caption == "击回", "signal the returning arc")
			await _frames(12)
			Input.action_press("attack")
			await _frames(8)
			Input.action_release("attack")
			_expect(is_instance_valid(shot) and shot.returned, "catch the practice shot on the blade")
			await _frames(11)
		if choice == "riposte":
			_expect(InteractionFocus.idle_caption == "追斩", "offer the follow-up while it can land")
			Input.action_press("attack")
			await _frames(9)
			Input.action_release("attack")
			_expect(rider._riposte, "the same follow-up works at the bell")
		elif choice == "spring":
			_expect(InteractionFocus.idle_caption == "借力跳" and InteractionFocus.idle_keys ==
				KeybindManager.get_prompt_text("move_left") + " + " + KeybindManager.get_prompt_text("jump"),
				"the next return teaches the jump back to the shelf")
			Input.action_press("move_left")
			Input.action_press("jump")
			await _frames(10)
			Input.action_release("jump")
			Input.action_release("move_left")
			_expect(rider._spring_jump and rider.velocity.x < 0, "take off toward the upper shelf")
		await _frames(125)
		_expect(not is_instance_valid(shot) and [rider.hp, GameManager.gold, GameManager.player_exp] == before,
			"practice leaves health and rewards alone")
		_expect(not GameManager.has_story_flag("training_snowflow_strike_complete"), "the moving challenge still awaits")
	Input.action_release("brake")
	get_tree().current_scene = self
	road.free()
	await _frames(5)


func _check_opening() -> void:
	SnowOathManager.unlock_oath("ember_knot", false)
	SnowOathManager.set_loadout(["ember_knot"])
	GameManager.take_damage(15)
	var wounded := GameManager.player_hp
	var guard = _actor("FrozenGuard", 98)
	guard._set_facing(-1.0)
	guard._change_state(guard.State.GUARD)
	guard._state_timer = guard.BRACE
	guard._update_visual()
	var start: int = guard.hp
	Input.action_press("attack")
	await _frames(8)
	Input.action_release("attack")
	var loss: int = start - guard.hp
	_expect(loss > 0 and rider._impact_lean < 0.0 and not Achievements.earned.has("answer"),
		"the front plate turns the sword back and is not an opening")
	_expect(rider._reply == RiderImpact.Reply.REBOUND, "front contact pushes the hand back")
	_expect(GameManager.player_hp == wounded and rider._ember_cooldown <= 0, "chip damage neither heals nor spends the knot")
	await _frames(35)
	guard._facing = 1.0
	rider.velocity.x = rider.max_ski_speed * 0.9
	Input.action_press("brake")
	await _frames(3)
	Input.action_release("brake")
	_expect(rider.edge_time > 0.0 and not Achievements.earned.has("edge"), "braking alone does not spend the edge")
	Input.action_press("attack")
	await _frames(8)
	Input.action_release("attack")
	_expect(guard.hp < start - loss * 2 and rider._impact_lean > 0.0 and guard.state == guard.State.STAGGER,
		"the reverse angle carries the same sword past the shield")
	_expect(rider._reply == RiderImpact.Reply.LIFT, "an open flank does not play a shield rebound")
	_expect(rider._ember_cooldown > 0 and GameManager.player_hp >= wounded + 3, "a clean flank can immediately use the knot")
	SnowOathManager.set_loadout([])
	GameManager.heal(15)
	_expect(Achievements.earned.has("answer") and Achievements.earned.has("edge"),
		"one opening can carry both a stored edge and a reply")
	guard.free()
	await _frames(36)


func _check_keeper_releases(gliding := false) -> void:
	var tracks := []
	var replies := {"IceLynx": RiderImpact.Reply.LOW_CUT, "AvalancheGiant": RiderImpact.Reply.DRIVE,
		"SnowKing": RiderImpact.Reply.LIFT}
	for id in replies:
		if gliding:
			rider.travel_rescue_passage(Vector2(300,376))
			await _frames(10)
			rider.velocity.x = 260
		var foe = _actor(id, 98)
		var start: int = foe.hp
		var release := []
		Input.action_press("attack")
		await _frames(8)
		Input.action_release("attack")
		_expect(foe.hp < start and rider._reply == replies[id], id+" registers a real cut")
		var after: int = foe.hp
		for tick in 14:
			await _frames(1)
			if not rider._is_attacking and rider._current_anim_name == "attack":
				release.append(rider.sprite.frame)
		if gliding:
			_expect(release.all(func(f): return f >= 66), id+" keeps a low stance after a gliding hit")
		_expect(foe.hp == after and release.size() >= 5 and not tracks.has(release), id+" unique recovery and one impact")
		tracks.append(release)
		foe.free()
		await _frames(25)


func _check_plant() -> void:
	for path in ["hold", "release", "miss"]:
		var before := rider.position as Vector2
		var foe = _actor("IceTurret", 285 if path == "miss" else 128)
		rider.velocity.x = rider.max_ski_speed
		Input.action_press("brake")
		await _frames(3)
		if path == "release":
			Input.action_release("brake")
		Input.action_press("attack")
		await _frames(7)
		Input.action_release("attack")
		_expect(rider._attack_hit_bodies.has(foe) == (path != "miss"), "banked contact: " + path)
		_expect((rider.velocity.x < 135.0) == (path == "hold"), "press the edge only on a held hit: " + path)
		_expect(rider._invincible_timer <= 0.0 and rider.position.x > before.x, "no protection or teleport")
		var edge: Vector2 = rider.attack_collision.shape.get_rect().position
		var near_x: float = rider.attack_area.position.x + edge.x
		_expect(absf(near_x) < 0.1, "the forward swipe cannot cut a body wholly behind the boots")
		foe.free()
		Input.action_press("brake")
		await _frames(33)
		Input.action_release("brake")
		await _frames(3)


func _check_cut() -> void:
	SnowOathManager.unlock_oath("frost_break_spike",false)
	SnowOathManager.unlock_oath("ember_knot", false)
	GameManager.player_level = 5
	_expect(SnowOathManager.set_loadout(["frost_break_spike", "ember_knot"]), "combine posture and recovery")
	GameManager.take_damage(20)
	var wounded := GameManager.player_hp
	var mole = _actor("CinderMole",58)
	mole.state = mole.Beat.TUNNEL
	var hp: int = mole.hp
	Input.action_press("attack")
	await _frames(6)
	Input.action_release("attack")
	_expect(rider._blade_draw == rider.BladeDraw.WIDE, "an underground target does not telegraph itself through the animation")
	_expect(mole.hp == hp and rider._attack_hit_bodies.is_empty() and rider._impact_at < 0.0
		and rider._melee_chain_count == 0 and _sparks() == 0, "a buried target grants no chain, sound, hold or spark")
	mole.free()
	_expect(GameManager.player_hp == wounded, "no healing from an unconfirmed swing")
	await _frames(35)
	var a = _actor("IceTurret",64)
	var b = _actor("IceTurret",78)
	hp = a.hp
	var plain: int = rider._get_attack_damage_value()
	GameManager.set_story_flag("refit_sword_1")
	var damage: int = rider._get_attack_damage_value()
	_expect(damage == plain + 2 and damage == EquipmentManager.standing_cut(), "tempered cut matches the kit")
	Input.action_press("attack")
	await _frames(7)
	Input.action_release("attack")
	_expect(rider._attack_hit_bodies.size() == 2 and _sparks() == 2, "one near-face contact per body in a shared swing")
	_expect(GameManager.player_hp == wounded + 3, "one heal even when two cuts land on the same tick")
	_expect(Achievements.earned.has("double_cut"), "one cut through two sentries earns a secret")
	_expect(rider.sprite.frame in [13, 59] and rider._blade_draw == rider.BladeDraw.CLOSE, "first spark must land with an extended blade")
	await _frames(1)
	_expect(rider._swing_pose_time() < rider._ATTACK_POSE_DURATION - rider._attack_visual_timer, "the wrist loads briefly")
	await _frames(6)
	_expect(a.hp == hp - damage and b.hp == hp - damage and not rider.attack_area.monitoring,
		"strike lag cannot extend damage or tick twice: " + str([a.hp,b.hp,hp,damage,rider.attack_area.monitoring]))
	GameManager.set_story_flag("refit_sword_1", false)
	await _frames(24)
	Input.action_press("attack")
	await _frames(8)
	Input.action_release("attack")
	_expect(a.state == a.State.RECOVERY or b.state == b.State.RECOVERY,
		"the third confirmed contact interrupts a live turret")
	_expect(Achievements.earned.has("break"), "a successful interruption earns its seal")
	_expect(GameManager.player_hp == wounded + 3, "a follow-up during the cooldown cannot siphon again")
	a.free()
	b.free()
	await _frames(120)
	var target = _actor("IceTurret", 65)
	Input.action_press("attack")
	await _frames(8)
	Input.action_release("attack")
	_expect(GameManager.player_hp == wounded + 6, "the next clean cut after two seconds restores health")
	target.free()
	SnowOathManager.set_loadout([])
	await _frames(35)


func _sparks() -> int:
	var count := 0
	for n in get_children():
		if n is Spark: count += 1
	return count


func _check_ice() -> void:
	# Two bodies in one flush cannot both consume a non-piercing throw.
	var a = _actor("IceTurret", 102)
	var b = _actor("IceTurret", 102)
	var hp: int = a.hp + b.hp
	var ice := preload("res://scenes/player/IceBlade.tscn").instantiate()
	add_child(ice)
	ice.global_position = rider.global_position
	ice.init(Vector2.RIGHT, 7)
	await _frames(21)
	_expect(not is_instance_valid(ice) and a.hp + b.hp == hp - 7, "one shard, one recipient")
	a.free()
	b.free()
	var wall := StaticBody2D.new()
	var box := CollisionShape2D.new()
	box.shape = RectangleShape2D.new()
	box.shape.size = Vector2(12, 120)
	wall.add_child(box)
	wall.position = rider.position + Vector2(41, 0)
	add_child(wall)
	var shot = _shot(80, Vector2.LEFT)
	shot.speed = 50.0
	Input.action_press("attack")
	await _frames(8)
	Input.action_release("attack")
	_expect(not shot.returned and not rider._returned_ice and rider._blade_draw == rider.BladeDraw.WIDE, "a parry cannot reach through a wall")
	shot.free()
	wall.free()
	await _frames(34)


func _shot(x: float, dir: Vector2):
	var shot := Ice.instantiate()
	add_child(shot)
	shot.global_position = rider.global_position + Vector2(x,0)
	shot.init(dir)
	return shot


func _check_return() -> void:
	var turret = _actor("IceTurret",228)
	var hp: int = turret.hp
	var health: int = rider.hp
	var shot = _shot(102,Vector2.LEFT)
	Input.action_press("attack")
	await _frames(7)
	Input.action_release("attack")
	_expect(shot.returned and shot.direction.x > 0.99 and rider._returned_ice, "a frontal cut reverses the actual ice ball")
	_expect(turret.allows_patrol_contact(), "the path is unsafe until the shot arrives")
	_expect(not Achievements.earned.has("return_ice"), "batting a ball away is not a return hit")
	_expect(rider.sprite.frame == 13 and rider._blade_draw == rider.BladeDraw.HIGH,
		"the parry is held in front, never overhead: " + str([rider.sprite.frame, rider._blade_draw]))
	var second = _shot(70,Vector2.LEFT)
	await _frames(3)
	_expect(not second.returned, "only one shot per blade")
	second.free()
	await _frames(31)
	_expect(not is_instance_valid(shot) and turret.hp == hp - 10 and rider.hp == health,
		"the returned ball must reach a real target, without hurting its rider")
	_expect(Achievements.earned.has("return_ice"), "the returning ball reached a real target")
	_expect(turret.state == turret.State.FROZEN and not turret.allows_patrol_contact(),
		"the returning hit opens a path past the turret")
	_expect(not turret.take_posture_damage(1, rider.position), "a stagger cannot shorten the freeze")
	turret._physics_process(turret.FREEZE_DURATION - 0.3)
	_expect(not turret.allows_patrol_contact(), "the lens begins to open before contact damage returns")
	turret._physics_process(0.31)
	_expect(turret.allows_patrol_contact() and turret.state == turret.State.IDLE and turret._fire_timer > 0.0
		and turret.sprite.self_modulate == Color.WHITE, "thaw into a fresh reload, without firing a stored shot")
	turret.free()

	# A diagonal shot enters high and later than a flat one. Catch it
	# before the follow-through; the glint leaves along the actual rebound.
	var high = _shot(100, Vector2(-1, 0.24))
	high.reply = RiderImpact.Reply.RETURN
	high.position.y -= 35
	Input.action_press("attack")
	await _frames(5)
	Input.action_release("attack")
	_expect(not high.returned and rider._blade_draw == rider.BladeDraw.HIGH, "no early return on a high shot")
	await _frames(6)
	_expect(high.returned and rider.sprite.frame == 13, "the high cut meets the ice before lowering")
	var glint := false
	for node in get_children():
		if node is Spark and node.hit.direction.is_equal_approx(high.direction):
			glint = true
	_expect(glint, "a parry spark follows the outgoing shot, not the ground")
	high.free()
	var follow := []
	for tick in 28:
		await _frames(1)
		if not rider._is_attacking and rider._current_anim_name == "attack":
			_expect(not rider.attack_area.monitoring, "the rising wrist cannot hit twice")
			follow.append(rider.sprite.frame)
	_expect(follow.has(12) and follow.has(13), "return the high edge with a rising guard")

	var rear = _shot(-89,Vector2.RIGHT)
	Input.action_press("attack")
	await _frames(7)
	Input.action_release("attack")
	_expect(not rear.returned, "cannot catch a ball from behind")
	_expect(rider._reply == RiderImpact.Reply.NORMAL, "a miss cannot repeat the last reply")
	await _frames(16)
	_expect(rider.hp < health, "a failed return still deals contact damage")
