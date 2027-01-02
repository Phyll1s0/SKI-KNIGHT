extends "res://tests/SkiTraversalAudit.gd"

# Start at the real menu. After that, only keyboard events may move the skier,
# select a save, use a device or fight. No fixture spawns or progress grants.
# Patrol, ice gully, and the uphill roller after the bridge landing.
const LOW_ROAD_JUMPS := [3200, 4410, 7100]

var rider: CharacterBody2D
var held := []
var miss_vane := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _start_journey() -> bool:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		push_error("First ascent requires an empty disposable profile")
		get_tree().quit(2)
		return false
	var menu := preload("res://scenes/ui/MainMenu.tscn").instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await _frames(59)
	await _tap(KEY_ENTER)
	if not menu.picker.slots.get_child(0).has_focus() or SceneManager.is_transitioning():
		_fail("Start opens the first empty journey")
		return false
	await _tap(KEY_ENTER)
	return await _arrive("IntroCabin")

func _collect_patrol() -> bool:
	return false

func _ride_patrol(scene: String, entry_x := 0) -> bool:
	var destination := "GlacierMaze"
	if entry_x > 0:
		destination = str(rider.get_parent().name)
		await _stop_at(entry_x)
		await _tap(KEY_F)
	if not await _arrive(scene): return false
	var travel := preload("res://tests/PatrolRider.gd").new()
	travel.attach(self, _collect_patrol())
	match scene:
		"ForestPost": await travel.pine()
		"RimeWorks": await travel.rime()
		"WindAbbey": await travel.abbey(miss_vane)
		"ChimeFault": await travel.fault()
		"MoonTraverse": await travel.lune()
		_:
			_fail("missing route "+scene)
			return false
	if travel.failed:
		_fail("blocked in "+scene)
		return false
	var hill := rider.get_parent()
	for record in hill.book.routes.values():
		if _collect_patrol() or record.category == hill.book.MAIN:
			_expect(GameManager.is_room_discovered(hill.scene_file_path,record.id),"survey "+record.id)
	await travel.door("east")
	if not await _arrive(destination): return false
	_expect(GameManager.has_story_flag(scene.to_snake_case()+"_passed"),"passed "+scene)
	return true

func _cross_pass(destination: String, jumps: Array = []) -> bool:
	var next_jump := 0
	if destination == "TestMap" and rider.get_parent().name == &"IntroCabin":
		if not await _cross_pass("EndingVillage"):
			return false
		_expect(GameManager.current_room_id == "ending_village" and not StoryLogManager.is_read("firelight_home"),
			"leave through the village without claiming the ending")
	var forest := destination == "GlacierMaze" and rider.get_parent().name == &"TestMap" and not GameManager.has_story_flag("forest_post_passed")
	_hold([KEY_D])
	var release := -1
	for frame in 4500:
		await _frames(1)
		if SceneManager.is_transitioning() or not is_instance_valid(rider): break
		if rider._is_dead:
			_hold([])
			_fail("death before " + destination)
			return false
		if next_jump < jumps.size() and rider.position.x > jumps[next_jump] and rider.is_on_floor():
			next_jump += 1
			_hold([KEY_D, KEY_SPACE])
			release = frame + 19
		elif frame == release:
			_hold([KEY_D])
	_hold([])
	if forest: return await _ride_patrol("ForestPost")
	return await _arrive(destination)

func _run() -> void:
	if not await _start_journey(): return
	if not await _cross_pass("TestMap"): return
	if not await _cross_pass("GlacierMaze"): return

	await _rest(250)
	await _stop_at(320)
	_hold([KEY_D, KEY_SPACE])
	await _frames(24)
	_hold([])
	await _stop_at(620)
	await _stop_at(1455)
	var before := GameManager.player_hp
	await _tap(KEY_F)
	await _frames(95)
	_expect(GameManager.has_story_flag("glacier_weighbridge_lowered"), "catch pan opens the crossing")
	_expect(GameManager.player_hp == before, "the winch is outside patrol reach")
	if not await _guarded_gallery(): return
	if not await _climb_haul(): return
	if not await _beat_lock(): return
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("FIRST_ASCENT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _beat_lock() -> bool:
	await _stop_at(696)
	await _tap(KEY_F)
	if not await _watch_lynx(): return false
	# The two mandatory patrol crossings alone award 145 + 165 XP.
	var entry_xp := GameManager.player_exp
	if GameManager.current_room_id != "star_vault" or GameManager.player_level != 2 \
			or entry_xp < 310 or entry_xp >= GameManager.EXP_TABLE[2]:
		_fail("expected the first duel at level 2, got %d with %d XP in %s" % [
			GameManager.player_level, entry_xp, GameManager.current_room_id])
		return false
	await _duel()
	if not GameManager.has_story_flag("boss1_defeated"):
		_fail("first ascent failed in the vault")
		return false
	for tick in 160:
		if GameManager.has_story_flag("boss1_defeated") and rider.is_on_floor(): break
		await _frames(1)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved is Dictionary and saved.story_flags.get("boss1_defeated", false), "victory autosaved")
	_expect(GameManager.player_exp == entry_xp + 480 and saved.player_exp == GameManager.player_exp
		and saved.player_level == GameManager.player_level, "the first lock banks exactly one 480 XP reward")
	await _stop_at(2580)
	await _tap(KEY_F)
	await _frames(20)
	await _watch_upgrade("平行式")
	await _frames(55)
	await _leave_haul()
	_expect(not rider.get_parent().has_node("EastCirque/PassBuffer"), "the eastern road opens with the first lock")
	await _stop_at(8140)
	await _tap(KEY_F)
	await _frames(72)
	await _ride_glacier_lift()
	_hold([])
	await _frames(112)
	return true

# A rendered intro can end between physics ticks. Wait for the actual tell,
# not a fixed movie duration that sometimes drops us into an active hit.
func _watch_lynx(limit := 800) -> bool:
	var boss = get_tree().current_scene.get_node("IceLynxBoss")
	for tick in limit:
		if GameManager.current_room_id == "star_vault" and not SceneManager.is_world_input_blocked() \
				and not boss._narrative_intro_active and boss.state == boss.State.POUNCE_WINDUP:
			return true
		await _frames(1)
	_fail("no opening tell in the vault")
	return false

func _duel() -> void:
	var boss = get_tree().current_scene.get_node("IceLynxBoss")
	var previous := -1
	var jump_at := -1
	var retreat := false
	var planted := 0.0
	var pass_dir := 0
	var push_at := -1
	var jump_ticks := 1
	var low := GameManager.player_hp
	for frame in 3600:
		if not is_instance_valid(boss) or boss.hp <= 0 or not is_instance_valid(rider) or rider._is_dead: break
		low = mini(low, GameManager.player_hp)
		if previous != boss.state:
			previous = boss.state
			if previous == boss.State.BOUND: retreat = true
			if previous == boss.State.MELEE_WINDUP:
				jump_at = frame + 10
				jump_ticks = 22
			elif previous == boss.State.POUNCE_WINDUP:
				if boss._rush:
					jump_at = frame + 23
					jump_ticks = 33
				else:
					planted = rider.position.x
					pass_dir = 1 if boss.position.x > planted else -1
					push_at = frame + 27
		var gap: float = boss.position.x - rider.position.x
		var move := []
		# Pass under the leap, then brake beyond the body.
		if not boss._rush and previous in [boss.State.POUNCE_WINDUP, boss.State.POUNCE_AIR]:
			if frame >= push_at and (rider.position.x - planted) * pass_dir < 160:
				move.append(KEY_D if pass_dir == 1 else KEY_A)
			else:
				move.append(KEY_S)
		elif previous == boss.State.MELEE_WINDUP and frame >= jump_at - 3:
			move.append(KEY_S)
		elif previous == boss.State.MELEE and frame - jump_at < 24:
			move.append(KEY_A if gap > 0 else KEY_D)
		elif previous == boss.State.MELEE or previous == boss.State.BOUND:
			move.append(KEY_S)
		elif absf(gap) < 77 and rider.is_on_floor():
			move.append(KEY_A if gap > 0 else KEY_D)
		elif gap * rider.velocity.x > 0 and rider.is_on_floor() and rider.velocity.x * rider.velocity.x / 1550.0 >= absf(gap) - 106.0:
			move.append(KEY_S)
		elif absf(gap) > 124 or gap * rider._facing < 0:
			move.append(KEY_D if gap > 0 else KEY_A)
		else:
			move.append(KEY_S)
		if frame >= jump_at and frame < jump_at + jump_ticks: move.append(KEY_SPACE)
		if frame % 17 == 0 and rider.is_on_floor(): move.append(KEY_J)
		_hold(move)
		await _frames(1)
	_hold([])
	print("FIRST ASCENT duel low HP: ", low)
	_expect(retreat, "the guardian regains space against a close attacker")

func _guarded_gallery() -> bool:
	await _hop(KEY_A, 26)
	await _stop_at(1290)
	await _stop_at(1720)
	await _hop(KEY_D, 13)
	await _stop_at(1730)
	await _hop(KEY_A, 28)
	await _stop_at(1550)
	await _hop(KEY_D, 24)
	_hold([KEY_D])
	for step in 110:
		if rider.position.x > 1720 and rider.is_on_floor(): break
		await _frames(1)
	_expect(GameManager.current_room_id == "nightwatch_gallery", "clock, loft, then patrol gallery")
	await _stop_at(2080)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "maintaining speed evades the gallery dive")
	if not await _skirmish("GlacierGuard"): return false
	var before := GameManager.player_hp
	await _stop_at(2315)
	await _hop(KEY_D, 26)
	_hold([KEY_D])
	for step in 160:
		if rider.position.x >= 2562 and rider.is_on_floor(): break
		await _frames(1)
	_expect(rider.position.y < 300 and rider.is_on_floor(), "clear the ice keel and land before the tower")
	await _hop(KEY_D, 26)
	await _stop_at(2802)
	_expect(rider.position.y < 230 and GameManager.player_hp == before, "a running jump clears the tower")
	_expect(not GameManager.is_room_discovered(get_tree().current_scene.scene_file_path, "sealed_ice_archive"),
		"crossing below the archive must not reveal it")
	await _hop(KEY_D, 26)
	await _stop_at(3005)
	return true

func _hop(direction: Key, n: int) -> void:
	_hold([direction, KEY_SPACE])
	await _frames(n)

func _skirmish(actor: String) -> bool:
	var enemy = get_tree().current_scene.get_node(actor)
	var flag: String = enemy.victory_flag
	var last_hit := -50
	var first_hp := GameManager.player_hp
	var low := first_hp
	var evaded := false
	var charging: bool = enemy.scene_file_path.ends_with("/RedSailCaptain.tscn")
	var lunar: bool = enemy.scene_file_path.ends_with("/AstralPriestess.tscn")
	var wheel: bool = enemy.scene_file_path.ends_with("/MillOverseer.tscn")
	var guard: bool = enemy.scene_file_path.ends_with("/GlacierGuard.tscn") and enemy.side_duel
	var clearing_charge := false
	for i in (3200 if lunar else (1350 if charging else 950)):
		low = mini(low, GameManager.player_hp)
		if not is_instance_valid(rider) or rider._is_dead:
			_fail("lost to " + actor)
			return false
		if not is_instance_valid(enemy) or enemy._is_dead: break
		var gap := float(enemy.position.x - rider.position.x)
		var keys := [KEY_S]
		var toward := KEY_D if gap > 0 else KEY_A
		var away := KEY_A if gap > 0 else KEY_D
		var dx := absf(gap)
		if not rider.is_on_floor() and dx < 145 and rider.velocity.x * gap > 0 and absf(rider.velocity.x) > 46:
			keys = [away]
		elif dx < 77:
			keys = [away]
		elif gap * rider._facing < 0 or (dx > 105 and (rider.velocity.x * gap <= 0
				or rider.velocity.x * rider.velocity.x / 1700 < dx - 92)):
			keys = [toward]
		# At one blade's reach the second bell comes back late. Let it leave before jumping.
		var echo: bool = enemy.scene_file_path.ends_with("/BellCourier.tscn") and enemy.enraged
		if charging and enemy.state == enemy.Beat.TELL:
			clearing_charge = enemy.warning - enemy.age < 0.29
		# Three columns 124 apart. Slide into the interval, not up into the second fall.
		if echo and enemy.side_duel and enemy.state == enemy.Beat.COMMIT:
			# The returning crest reaches sword range just before the bell stops.
			keys = [KEY_S] if enemy.age < 0.075 else [KEY_S, KEY_SPACE]
			evaded = true
		elif lunar:
			if enemy.enraged and enemy.state == enemy.Beat.COMMIT and enemy.age >= 0.56 and enemy.age < 1.1:
				keys = [KEY_S, KEY_SPACE]
			elif enemy.state==enemy.Beat.TELL or enemy.state==enemy.Beat.COMMIT and enemy.age<0.58:
				var lane: float = enemy.aim.x - signf(gap)*62 - rider.position.x
				var v := rider.velocity.x
				if (absf(lane)<4 and absf(v)<36) or (lane*v>0 and v*v/1750>absf(lane)-3):
					keys = [KEY_S]
				else:
					keys = [KEY_D if lane>0 else KEY_A]
				evaded = true
		# Bleed speed before jumping the first tooth. Braking in midair
		# would carry the skis into the raised shoulder on the way down.
		elif (wheel or guard) and enemy.state == enemy.Beat.TELL and enemy.warning - enemy.age > 0.17 and dx < 235:
			keys = [KEY_S]
		elif wheel and enemy.state == enemy.Beat.COMMIT and enemy.chain == 1:
			# Land after the outgoing wave before jumping the returning rim.
			keys = [KEY_S, KEY_SPACE] if enemy.age >= 0.99 else [KEY_S]
		elif charging and enemy.state == enemy.Beat.TELL and dx < 284 and absf(rider.velocity.x) > 40 and not clearing_charge:
			keys=[KEY_S]
		elif charging and clearing_charge and enemy.state in [enemy.Beat.TELL,enemy.Beat.COMMIT]:
			keys = [KEY_SPACE] if enemy.state==enemy.Beat.TELL or enemy.age<0.31 else [KEY_S]
			evaded = true
		elif (enemy.state == enemy.Beat.TELL and not echo and not charging and enemy.warning - enemy.age < 0.17
				or enemy.state == enemy.Beat.COMMIT and enemy.age < 0.33):
			keys = [KEY_S]
			keys.append(KEY_SPACE)
			evaded = true
		if charging and enemy.state == enemy.Beat.RECOVER: clearing_charge = false
		if absf(gap) < 118 and i - last_hit >= 20:
			last_hit = i
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
	_hold([])
	await _frames(30)
	_expect(evaded and low == first_hp, "read and evade " + actor)
	_expect(GameManager.has_story_flag(flag), "won " + actor)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved.story_flags.get(flag, false), "saved " + actor)
	return true

func _balloon() -> void:
	# No letter, coat or optional grip wax is required for this crossing.
	await _stop_at(7020)
	await _tap(KEY_F)
	await _frames(40)
	_expect(not GameManager.has_story_flag("cirque_burner_lit"), "no ignition without a spark")
	await _stop_at(7908)
	await _tap(KEY_F)
	await _frames(50)
	_expect(GameManager.current_room_id == "cirque_pass","empty socket cannot open the shaft")
	await _stop_at(5195)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("cirque_matches"), "red tent yields matches")
	await _ride_balloon()

func _reach_balloon() -> void:
	await _stop_at(6440)
	await _tap(KEY_SPACE)
	for frame in 150:
		if rider.position.y < 350: break
		await _frames(1)
	await _stop_at(7020)

func _ride_balloon() -> void:
	await _reach_balloon()
	await _tap(KEY_F)
	await _frames(40)
	await _tap(KEY_F)
	await _frames(493)
	if GameManager.current_room_id != "cirque_cloud":
		failures.append("did not reach the cloud station")
		return
	await _stop_at(10454)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("cirque_haul_pin"), "wind station releases its spare pin")
	_expect(not GameManager.has_story_flag("cirque_cloud_spurs"), "wax is optional")
	await _stop_at(10040)
	await _tap(KEY_F)
	await _frames(483)
	_expect(GameManager.current_room_id == "cirque_balloon", "pin returns with the rider")

func _ride_glacier_lift() -> void:
	await _stop_at(3250)
	# On the return journey it may have been left at the other station.
	for i in 630:
		if rider.is_on_floor() and rider.position.y < 150: break
		await _frames(1)
	_expect(rider.is_on_floor() and rider.position.y < 158, "lift serves this skier in both directions")

func _carry(direction: Key, until: int, steps := 400) -> void:
	_hold([direction])
	for frame in steps:
		if (rider.position.x >= until if direction == KEY_D else rider.position.x <= until): return
		await _frames(1)
	_fail("missed takeoff at %d: %s" % [until,rider.position])

func _take_hatch() -> bool:
	if not GameManager.has_story_flag("rime_works_passed"):
		if not await _ride_patrol("RimeWorks",7908): return false
	await _stop_at(7908)
	if InteractionFocus.focused != rider.get_parent().get_node("SledHatch"):
		_fail("no sled hatch at eastern pass: "+str(rider.position))
		return false
	await _tap(KEY_F)
	await _frames(72)
	_expect(GameManager.current_room_id == "rescue_haul_bed","east pass enters the sled rut")
	return true

func _climb_haul() -> bool:
	await _balloon()
	if not await _take_hatch(): return false
	return await _ride_haul()

func _ride_haul() -> bool:
	await _stop_at(3778)
	await _tap(KEY_F)
	await _frames(9)
	_expect(GameManager.has_story_flag("haul_brake_released"),"release the winch from the snow")
	await _stop_at(4000)
	for i in 540:
		if rider.is_on_floor() and rider.position.y < -17120: break
		await _frames(1)
	if rider.position.y >= -17120:
		_fail("station did not take the rider upstairs")
		return false
	await _stop_at(2730)
	await _carry(KEY_A,2630)
	_hold([KEY_A,KEY_SPACE])
	await _frames(28)
	await _stop_at(1630)
	await _carry(KEY_A,1570)
	_hold([KEY_A,KEY_SPACE])
	await _frames(28)
	await _stop_at(840)
	if GameManager.current_room_id != "rescue_haul_vestibule":
		_fail("failed to reach the western head of the return")
		return false
	return true

func _leave_haul() -> void:
	var hp := GameManager.player_hp
	await _stop_at(203)
	await _stop_at(482)
	await _stop_at(266)
	await _tap(KEY_F)
	await _frames(69)
	_expect(GameManager.current_room_id=="cirque_pass" and GameManager.player_hp==hp,
		"safe two-step descent returns to the saddle without fall damage")

func _rest(x: int) -> void:
	await _stop_at(x)
	await _tap(KEY_F)
	await _frames(30)
	await _tap(KEY_ESCAPE)
	_expect(GameManager.player_hp == GameManager.player_max_hp and SaveSystem.has_save(), "camp restores and saves at %d" % x)

func _arrive(id: String) -> bool:
	for frame in 1200:
		var world := get_tree().current_scene
		if is_instance_valid(world) and world.name == id and not SceneManager.is_world_input_blocked() and not get_tree().paused:
			rider = world.get_node("Player")
			print("FIRST ASCENT ", id, " HP: ", GameManager.player_hp)
			return true
		await _frames(1)
	_fail("missing scene " + id)
	return false

func _stop_at(x: int) -> void:
	for frame in 1150:
		var dx := x - rider.position.x
		var vx := rider.velocity.x
		if absf(dx) < 12 and absf(vx) < 45 and rider.is_on_floor(): break
		if rider.is_on_floor() and dx * vx > 0 and vx * vx / 1600 > absf(dx) - 8:
			_hold([KEY_S])
		else:
			_hold([KEY_D if dx > 0 else KEY_A])
		await _frames(1)
	_hold([KEY_S])
	await _frames(15)
	_expect(absf(rider.position.x - x) < 35, "approach %d on skis: %s" % [x, rider.position])

func _tap(key: Key) -> void:
	_hold([key])
	await _frames(2)
	_hold([])
	await _frames(5)
	if get_tree().has_group("gear_reveal"):
		await _watch_upgrade()

func _hold(next: Array) -> void:
	if GameManager.developer_mode_enabled:
		_fail("developer mode enabled")
		return
	for key in held:
		if key not in next: _key(key, false)
	for key in next:
		if key not in held: _key(key, true)
	Input.flush_buffered_events()
	held = next

func _key(key: Key, down: bool) -> void:
	var input := InputEventKey.new()
	input.keycode = key
	input.physical_keycode = key
	input.pressed = down
	Input.parse_input_event(input)

func _fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)
