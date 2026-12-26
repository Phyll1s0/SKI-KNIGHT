extends "res://tests/SkiTraversalAudit.gd"

# Each duel starts on its authored slope. Traversal to/from these rooms is
# tested separately by Homecoming; no attacks or state changes are forced here.
const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const PLACES := {
	"CrestFalcon": ["SnowyPeak", Vector2(1940,326)],
	"StairFalcon": ["SnowyPeak", Vector2(1555,724)],
	"FlumeScout": ["GlacierMaze", Vector2(2080,531)],
	"PassScout": ["GlacierMaze", Vector2(7420,513)],
	"CrystalShell": ["IceCave", Vector2(1785,973)],
	"RiverShell": ["IceCave", Vector2(2660,1567)],
	"StepOracle": ["SnowyPeak", Vector2(1850,695)],
	"VigilOracle": ["SnowyPeak", Vector2(1380,-1130)],
	"WellListener": ["IceCave", Vector2(3750,-2628)],
}
const DUELS := {
	"Falcon": ["FOLD", "CUT", "LOW"],
	"Scout": ["BRACE", "DASH", "BRAKE"],
	"Shell": ["RAISE", "FIRST", "RING"],
	"Oracle": ["TRACE", "FALL", "SECOND"],
}
var world
var rider
var foe
var label: String

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	for id: String in PLACES:
		for kind: String in DUELS:
			if not id.ends_with(kind): continue
			await _open(id)
			await _hold_ground(DUELS[kind])
			await _close()
			await _open(id)
			await _counter(kind)
			await _close()
			await _open(id)
			await _evade(kind)
			await _close()
		if id.ends_with("Falcon"):
			await _open(id)
			await _airborne()
			await _close()
	await _catch_bed()
	await _cover()
	await _listener()
	await _shelves()
	for message in failures: push_error(message)
	if failures.is_empty(): print("LATE_PATROL_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _open(id: String, site: Array = []) -> void:
	if site.is_empty(): site = PLACES[id]
	label = id + ": "
	world = load("res://scenes/maps/" + site[0] + ".tscn").instantiate()
	world.area_title = ""
	world.cold_zone = false
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await _frames(22)
	rider = world._player
	foe = world.get_node(id)
	for other in get_tree().get_nodes_in_group("enemy"):
		if other != foe:
			other.set_physics_process(false)
			other.collision_layer = 0
	GameManager.heal(999)
	Input.action_press("brake")
	rider.travel_rescue_passage(site[1])
	rider._invincible_timer = 0
	world._refresh_room_membership()
	_expect(RULES.get_spawn_room_id(foe) == GameManager.current_room_id, label + "correct room")
	_expect(not world._is_enemy_overlapping_terrain(foe, foe.get_node("CollisionShape2D")), label + "clear of scenery")

func _close() -> void:
	for action in ["jump", "attack", "brake", "move_left", "move_right"]:
		Input.action_release(action)
	get_tree().current_scene = self
	world.free()
	await _frames(4)

func _beat() -> String:
	return foe.Beat.keys()[foe.state]

func _wait(next: String, limit := 100) -> void:
	for i in limit:
		if _beat() == next: return
		await _frames(1)
	_expect(false, label + "expected " + next + ", got " + _beat())

func _jump() -> void:
	Input.action_press("jump")
	await _frames(22)
	Input.action_release("jump")

func _slash() -> void:
	Input.action_press("attack")
	await _frames(4)
	Input.action_release("attack")

func _hold_ground(beats: Array) -> void:
	await _wait(beats[0])
	var hp := GameManager.player_hp
	_expect(hp == GameManager.player_max_hp, label + "safe approach")
	await _wait(beats[1])
	_expect(GameManager.player_hp == hp, label + "harmless windup")
	if beats[1] == "CUT":
		_expect(foe.allows_patrol_contact(), label + "a visible diving body remains solid")
		_expect(foe.finish.distance_to(rider.position) < 40, label + "cuts into melee range")
	if beats[1] == "FIRST":
		_expect(foe.waves.size() == 2, label + "samples both slopes")
		for side in foe.waves:
			for i in range(1, side.size()):
				_expect(absf(side[i].y - side[i-1].y) <= 10, label + "no leaps between floors")
	await _wait(beats[2])
	_expect(hp - GameManager.player_hp == foe.attack_damage, label + "one authored hit")
	await _frames(12)
	_expect(hp - GameManager.player_hp == foe.attack_damage, label + "no repeated contact")
	if beats[1] == "CUT":
		_expect(foe.position.distance_to(rider.position) < 55, label + "low punish window")
		await _wait("WATCH", 152)
		_expect(foe.position.distance_to(foe.home) < 4, label + "returns to roost")

func _counter(kind: String) -> void:
	var hp := GameManager.player_hp
	var before: int = foe.hp
	await _wait(DUELS[kind][0])
	match kind:
		"Falcon":
			await _frames(1)
			Input.action_press("jump")
			await _frames(1)
			await _slash()
			await _wait("LOW", 14)
			Input.action_release("jump")
			_expect(not foe.struck, label + "jump slash interrupts the fold")
		"Scout", "Shell":
			await _frames(15)
			await _jump()
			await _wait(DUELS[kind][2])
			Input.action_release("brake")
			Input.action_press("move_left" if kind == "Scout" else "move_right")
			await _frames(9 if kind == "Scout" else 8)
			await _slash()
			await _wait("RECOVER", 14)
			_expect(not foe.struck, label + "no hit before counter")
		"Oracle":
			var first: Vector2 = foe.mark
			Input.action_release("brake")
			Input.action_press("move_right")
			for i in 45:
				if foe.position.x - rider.position.x < 108: break
				await _frames(1)
			Input.action_release("move_right")
			Input.action_press("brake")
			await _wait("FALL")
			_expect(foe.mark == first, label + "mark stays on snow")
			await _wait("SECOND")
			_expect(foe.mark.distance_to(first) > 37, label + "only retargets between casts")
			await _frames(8)
			await _slash()
			await _wait("EXHAUSTED", 14)
			_expect(not foe.mark.is_finite(), label + "second cast dispelled")
	_expect(foe.hp < before and GameManager.player_hp == hp, label + "clean counter")

func _evade(kind: String) -> void:
	await _wait(DUELS[kind][0])
	var hp := GameManager.player_hp
	if kind == "Falcon":
		var target: Vector2 = foe.finish
		await _frames(15)
		await _jump()
		await _wait("LOW")
		_expect(foe.finish == target and not foe.struck, label + "no mid-cut steering")
		for i in 44:
			if rider.is_on_floor(): break
			await _frames(1)
		var before: int = foe.hp
		Input.action_release("brake")
		Input.action_press("move_left" if foe.position.x < rider.position.x else "move_right")
		await _frames(3)
		await _slash()
		await _frames(8)
		_expect(foe.hp < before and _beat() == "LOW", label + "can slash after landing")
	else:
		await _frames(15)
		await _jump()
		if kind == "Scout":
			await _wait("REVERSE")
			await _frames(3)
			await _jump()
			await _wait("RECOVER")
		elif kind == "Shell":
			await _wait("FIRST")
			await _frames(6)
			world._update_cave_darkness_overlay()
			var light: Vector4 = world._darkness_material.get_shader_parameter("chime")
			_expect(not rider.is_on_floor() and light.w > 0.75, label + "crest lit during jump")
			await _wait("RING")
			await _frames(12)
			await _jump()
			await _wait("RECOVER")
		else:
			await _wait("SECOND")
			if absf(rider.velocity.x) < 50:
				await _frames(12)
				await _jump()
			await _wait("EXHAUSTED")
		_expect(not foe.struck, label + "avoided the follow-up")
	_expect(GameManager.player_hp == hp, label + "clean evasion")

func _airborne() -> void:
	# Lifting off early draws a real mid-air strike. Jumping after the fold
	# instead is covered in _evade; in both cases the cut stays committed.
	await _wait("FLANK")
	await _frames(3)
	Input.action_press("jump")
	await _wait("FOLD")
	var hp := GameManager.player_hp
	var high: Vector2 = foe.finish
	_expect(not rider.is_on_floor() and high.y < foe.position.y, label + "read a rising skier")
	await _wait("CUT")
	Input.action_release("jump")
	for i in 17:
		if GameManager.player_hp < hp: break
		await _frames(1)
	_expect(foe.finish == high and not rider.is_on_floor(), label + "locked aerial pass")
	_expect(hp - GameManager.player_hp == foe.attack_damage, label + "air-to-air cut")
	_expect(foe.position.distance_to(rider.position) < 68, label + "wing must reach the rider")

# Above and below the last stretch of the sling, a few pixels separate
# a legal pounce from a blocked lane. The old lip trapped a returning cat.
func _catch_bed() -> void:
	for site: Vector2 in [Vector2(1812,764),Vector2(1750,764),Vector2(1750,778)]:
		await _open("WeighhouseCat",["GlacierMaze",site])
		var facing: bool = foe.sprite.flip_h
		var turns := 0
		var pounced := false
		var skimmed := false
		var swiped := false
		var returned := false
		var lowest_x := INF
		var hp := GameManager.player_hp
		for tick in 453:
			await _frames(1)
			if facing != foe.sprite.flip_h:
				turns += 1
				facing = foe.sprite.flip_h
			if foe.state == foe.State.POUNCE_AIR: pounced = true
			if foe.state == foe.State.EDGE_SKIM: skimmed = true
			if foe.state == foe.State.MELEE: swiped = true
			lowest_x = minf(lowest_x,foe.global_position.x)
			if lowest_x < 1810 and foe.global_position.x > 1870: returned = true
		_expect(turns <= 6,label+"no facing chatter on the lip "+str(site))
		if site.x > 1800:
			_expect(skimmed and swiped and hp > GameManager.player_hp,label+"banked approach into close combat")
		else:
			_expect(returned and not swiped and hp == GameManager.player_hp,label+"returns past the sling without biting through it")
			if site.y > 770: _expect(not pounced and not skimmed,label+"no aggro through a solid deck")
		await _close()

func _cover() -> void:
	await _open("CrestFalcon")
	await _wait("FOLD")
	var wall := StaticBody2D.new()
	var barrier := CollisionShape2D.new()
	barrier.shape = RectangleShape2D.new()
	barrier.shape.size = Vector2(12, 170)
	wall.add_child(barrier)
	wall.position = Vector2(1985, 296)
	world.add_child(wall)
	await _wait("WATCH", 105)
	await _frames(55)
	_expect(_beat() == "WATCH" and foe.position.x > 1991, "cannot attack through a wall")
	_expect(GameManager.player_hp == GameManager.player_max_hp, "blocked wing is harmless")
	await _close()

	await _open("CrystalShell")
	await _wait("FIRST")
	_expect(foe.waves[1].size() < 24, "fault stops the wave at the shaft")
	rider.travel_rescue_passage(world.get_node("SavePoint3").position + Vector2(77, -38))
	world._refresh_room_membership()
	await _frames(135)
	_expect(_beat() == "LISTEN" and not foe.struck, "retreat to the camp clears both pulses")
	_expect(GameManager.player_hp == GameManager.player_max_hp, "safe at the camp")
	await _close()

	await _open("StepOracle")
	var shutter = world.get_node("RescuePassage/Shutter")
	var latch = shutter.other
	rider.travel_rescue_passage(latch.global_position + Vector2.UP * 34)
	world._refresh_room_membership()
	await _frames(45)
	_expect(latch.can_focus(), "inside latch in reach")
	latch.use_focused()
	await _frames(132)
	_expect(rider.global_position.distance_to(shutter.global_position) < 42 and not rider.is_traversing_depth(),
		"emerged from the summit shortcut")
	Input.action_release("brake")
	Input.action_press("move_left")
	await _frames(92)
	_expect(rider.position.y < 460 and _beat() == "VIGIL" and not RULES.share_lane(foe, rider),
		"lower oracle cannot mark the upper return ramp")
	_expect(GameManager.player_hp == GameManager.player_max_hp, "safe at the shutter and on its ramp")
	await _close()

func _listener() -> void:
	await _open("WellListener")
	await _frames(25)
	var peak := 0.0
	for i in 32:
		if rider.position.x > foe.home.x + 60: break
		Input.action_release("brake")
		Input.action_press("move_right")
		await _frames(7)
		peak = maxf(peak, absf(rider.velocity.x))
		Input.action_release("move_right")
		Input.action_press("brake")
		await _frames(9)
	_expect(rider.position.x > foe.home.x + 60 and peak < 275 and _beat() == "LISTEN",
		"quiet edging passes under the bell")
	_expect(world._active_resonance() == Vector4.ZERO, "a listening bell does not reveal the gallery")
	await _slash()
	await _wait("RING", 10)
	await _frames(12)
	world._update_cave_darkness_overlay()
	var cone: Vector4 = world._darkness_material.get_shader_parameter("chime")
	_expect(cone.w > 0.95 and cone.z > 90.0, "chime reveals the wing span before the dive")
	await _wait("WHIRL")
	var hp := GameManager.player_hp
	await _wait("REST")
	_expect(hp - GameManager.player_hp == foe.attack_damage, "arm's reach chime hits once")
	await _close()

	await _open("WellListener")
	await _frames(32)
	await _jump()
	await _wait("RING")
	var fixed: Vector2 = foe.mark
	Input.action_release("brake")
	Input.action_press("move_left")
	await _wait("REST")
	_expect(foe.mark == fixed and not foe.struck, "bell hits the sound, not the moving rider")
	await _close()

	await _open("WellListener")
	rider.travel_rescue_passage(Vector2(3430,-2620))
	await _frames(30)
	Input.action_release("brake")
	Input.action_press("move_right")
	await _wait("RING", 132)
	_expect(absf(rider.velocity.x) > 275.0, "running skis wake the bell")
	await _close()

	await _open("WellListener")
	var cache = world.get_node("RescuePassage/BackMountain/Keepsake")
	rider.travel_rescue_passage(cache.global_position + Vector2.UP * 12)
	await _frames(33)
	await _slash()
	await _frames(32)
	_expect(_beat() == "LISTEN" and GameManager.current_room_id == "rescue_echo_back_ledge",
		"upper rack is acoustically sheltered")
	world._update_cave_darkness_overlay()
	_expect(world._darkness_material.get_shader_parameter("chime") == Vector4.ZERO, "no glow through the rack")
	_press_interact()
	await _frames(38)
	_expect(GameManager.has_story_flag("back_mountain_echo"), "gathered the paired forks")
	rider.travel_rescue_passage(PLACES.WellListener[1])
	world._refresh_room_membership()
	await _frames(28)
	await _jump()
	await _frames(54)
	_expect(_beat() == "LISTEN" and foe.quiet_until > foe.clock, "paired forks damp landing noise")
	await _slash()
	await _wait("RING", 9)
	await _close()

func _shelves() -> void:
	await _open("StairFalcon")
	rider.travel_rescue_passage(Vector2(1650, 306))
	world._refresh_room_membership()
	var guard = world.get_node("ArmoredIceBear1")
	var guard_hp: int = guard.max_hp
	var patrol_hp: int = foe.max_hp
	await _frames(100)
	_expect(guard.position.y < 435 and foe.position.y > 545, "separate upper and lower patrols")
	_expect(_beat() == "WATCH" and not RULES.share_lane(foe, rider), "upper trail cannot pull lower wings")
	world.respawn_delay = 0.10
	guard.queue_free()
	foe.take_damage(foe.max_hp, rider.position)
	await _frames(42)
	guard = world.get_node_or_null("ArmoredIceBear1")
	foe = world.get_node_or_null("StairFalcon")
	_expect(guard != null and foe != null, "patrol pair respawned")
	if guard != null and foe != null:
		_expect(guard.position.y < 435 and guard.is_on_floor(), "respawns on runtime shelf")
		_expect(foe.position.distance_to(Vector2(1650, 584)) < 36, "airborne respawn")
		_expect(foe.max_hp == patrol_hp and guard.max_hp == guard_hp, "no double scaling")
		_expect(foe.approach_range == 184.0 and foe.reads_speed, "preserves the shorter summit approach")
		rider.travel_rescue_passage(Vector2(1310, 410))
		world._refresh_room_membership()
		var charged := false
		var stopped := false
		for frame in 198:
			await _frames(1)
			if guard.state == guard.State.CHARGING: charged = true
			if charged and guard.state == guard.State.CHARGE_STOP and guard.position.x < 1320:
				stopped = not guard.charge_area.monitoring
		_expect(stopped and guard.is_on_floor() and guard.position.y < 440,
			"charge brakes on the upper lip instead of falling into the lower lane")
	await _close()
