extends "res://tests/FirstAscentAudit.gd"

# Full, input-only run. The default pad route takes the high line; passing
# -- keyboard checks the ordinary valley descent with the same four fights.
# -- retry takes one real loss per chamber before playing to win.
const BUTTONS := {
	KEY_D: JOY_BUTTON_DPAD_RIGHT, KEY_A: JOY_BUTTON_DPAD_LEFT, KEY_S: JOY_BUTTON_LEFT_STICK,
	KEY_SPACE: JOY_BUTTON_A, KEY_ENTER: JOY_BUTTON_A, KEY_ESCAPE: JOY_BUTTON_START,
	KEY_J: JOY_BUTTON_X, KEY_F: JOY_BUTTON_B,
}
const REACTION_FRAMES := {
	"BASH_WINDUP": 11, "SPIN_WINDUP": 24, "PUNCH_WINDUP": 9, "AVALANCHE_CAST": 30,
	"SWEEP_WINDUP": 14, "RUSH_WINDUP": 12, "CLEAVE_WINDUP": 9, "FROST_DRAW": 21,
	"CHARGE_WINDUP": 26, "WIND_BURST": 10, "BLIZZARD_CAST": 33,
}
var pad := not OS.get_cmdline_user_args().has("keyboard")
var _crossings := {}

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(rider) or not rider.is_inside_tree() or rider.position.y < 0:
		return
	var track := String(rider.get_parent().name)
	var seam := 5360.0 if track == "TestMap" else (3400.0 if track == "GlacierMaze" else -1000.0)
	if absf(rider.position.x - seam) > 75.0:
		return
	var camera := rider.get_node("Camera2D") as Camera2D
	var offset := rider.global_position.x - camera.get_screen_center_position().x
	var across := 0.5 + offset * camera.zoom.x / get_viewport().get_visible_rect().size.x
	_crossings[track] = maxf(_crossings.get(track, 0.0), across)

func _key(key: Key, down: bool) -> void:
	if not pad:
		super._key(key, down)
		return
	var event := InputEventJoypadButton.new()
	event.button_index = BUTTONS[key]
	event.pressed = down
	Input.parse_input_event(event)

func _run() -> void:
	if not await _start_journey(): return
	_expect(GameManager.current_room_id == "intro_cabin", "the hut is its own location")
	if not await _cross_pass("TestMap"): return
	if not await _approach_glacier(): return
	if not await _court(3315, "star_vault", "IceLynxBoss", "boss1_defeated", 800, 400): return

	if not await _cross_pass("BlizzardHighlands"): return
	var glacier := "res://scenes/maps/GlacierMaze.tscn"
	_expect(GameManager.is_room_discovered(glacier,"cirque_pass") and not GameManager.is_room_discovered(glacier,"cirque_ascent"),
		"the high ridge reaches the saddle without charting the lower approach")
	await _rest(300)
	await _cross_highlands()
	await _rest(3000)
	if not await _court(3280, "wind_chapel", "FrozenGuardBoss", "boss2_defeated", 540, 460): return

	if not await _cross_pass("IceCave"): return
	await _rest(250)
	await _cross_cave()
	await _rest(3528)
	if not await _court(3860, "chain_crucible", "AvalancheGiantBoss", "boss3_defeated", 545, 450): return

	if not await _cross_pass("SnowyPeak"): return
	await _rest(300)
	# Pad: read the interception. Keyboard: hold the same line through it.
	if pad: await _bait_wing()
	await _rest(2500)
	if not await _court(3230, "crown_sanctum", "SnowKingBoss", "final_boss_defeated", 628, 920): return
	await _descend()

func _approach_glacier() -> bool:
	if not await _cross_pass("GlacierMaze", [3200, 4410, 6630]): return false
	await _rest(250)
	await _stop_at(824)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("glacier_melt_beacon_lit"), "lower basin beacon responds")
	await _rest(2820)
	await _stop_at(3250)
	await _frames(279)
	_expect(rider.is_on_floor() and rider.position.y < 158, "walk-on lift reaches the vault")
	return true

func _cross_highlands() -> void:
	await _stop_at(3038)
	await _tap(KEY_SPACE)
	await _frames(110)
	_expect(rider.is_on_floor() and rider.position.y < 300, "wind carries the rider to the chapel camp")

func _reach_drumhouse() -> void:
	# Brake at the foot of the ramp, then clear the resonator and take the lower walk.
	await _stop_at(1670)
	_hold([KEY_D])
	for i in 600:
		if rider.position.x >= 1780: break
		await _frames(1)
	_hold([KEY_D, KEY_SPACE])
	await _frames(24)
	await _stop_at(3286)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "the missed jump lands on the inspection walk")

func _cross_cave() -> void:
	await _reach_drumhouse()
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("ice_cave_drum_coupled"), "the clutch is reachable on foot")
	await _stop_at(3344)
	_hold([KEY_S])
	for i in 600:
		if rider.position.y <= 760: break
		await _frames(1)
	_expect(rider.position.y <= 760 and GameManager.player_hp == GameManager.player_max_hp,
		"no forced damage aboard the skip")
	await _stop_at(3442)

func _bait_wing() -> void:
	var wing = rider.get_parent().get_node("StairFalcon")
	_hold([KEY_D])
	for i in 660:
		if wing.state == wing.Beat.FOLD: break
		await _frames(1)
	_expect(wing.state == wing.Beat.FOLD, "summit harrier intercepts a grounded run")
	var before_cut := GameManager.player_hp
	var fixed_end: Vector2 = wing.finish
	await _frames(10)
	_hold([KEY_S])
	for i in 65:
		if wing.state == wing.Beat.LOW: break
		await _frames(1)
	_expect(wing.state == wing.Beat.LOW and wing.finish == fixed_end \
		and GameManager.player_hp == before_cut, "braking after the fold avoids the cut")

func _court(x: int, room: String, actor: String, flag: String, intro: int, outro: int) -> bool:
	await _stop_at(x)
	await _tap(KEY_F)
	if room == "star_vault":
		if not await _watch_lynx(intro): return false
	else:
		await _frames(intro)
	if GameManager.current_room_id != room or GameManager.has_story_flag(flag):
		_fail("missing live court: " + room)
		return false
	if OS.get_cmdline_user_args().has("retry") and not await _retry_entrance(room, actor):
		return false
	var purse := GameManager.gold
	var reward: int = {"star_vault":100, "wind_chapel":150, "chain_crucible":220, "crown_sanctum":200}[room]
	if room == "star_vault":
		await _duel()
	else:
		await _fight(get_tree().current_scene.get_node(actor), actor)
	if not is_instance_valid(rider) or rider._is_dead or GameManager.player_hp <= 0:
		_fail("lost duel: " + room)
		return false
	await _frames(outro)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	if not saved is Dictionary or not saved.story_flags.get(flag, false):
		_fail("unsaved victory: " + room)
		return false
	_expect(saved.gold == purse + reward and GameManager.gold == saved.gold,
		room + " deposits the full purse before saving, without a second payout")
	await _stop_at(2580 if room == "star_vault" else 2950)
	await _tap(KEY_F)
	await _frames(70 if room == "wind_chapel" else 75)
	_expect(GameManager.current_room_id != room, "the defeated keeper releases " + room)
	return true

# No fixture damage or teleport: approach without dodging, wait for the
# real death transition, then press interact at the automatic retry spawn.
func _retry_entrance(room: String, actor: String) -> bool:
	var camp := GameManager.respawn_position
	var scene := GameManager.respawn_scene
	var boss := get_tree().current_scene.get_node(actor) as CharacterBody2D
	var remaining := GameManager.player_hp
	var entry_hp := remaining
	var hits := 0
	for frame in 3600:
		if GameManager.player_hp < remaining:
			hits += 1
			remaining = GameManager.player_hp
		if rider._is_dead:
			break
		var dx := boss.position.x - rider.position.x
		_hold([KEY_D if dx > 0 else KEY_A] if absf(dx) > 60 else [KEY_S])
		await _frames(1)
	_hold([])
	if not rider._is_dead:
		_fail("refusing to dodge must cost a life: " + room)
		return false
	var start := Engine.get_physics_frames()
	_expect(hits == (3 if room == "star_vault" else 4), "unarmored contact budget in " + room)
	for frame in 600:
		await _frames(1)
		if not is_instance_valid(rider): break
	if is_instance_valid(rider):
		_fail("retry never reloaded " + room)
		return false
	if not await _arrive(scene.get_file().get_basename()): return false
	for frame in 250:
		await _frames(1)
		if is_instance_valid(InteractionFocus.focused) and rider.is_on_floor(): break
	await _tap(KEY_F)
	for frame in 480:
		await _frames(1)
		if GameManager.current_room_id == room and not rider.is_traversing_depth() \
				and rider.is_on_floor() and not SceneManager.is_world_input_blocked():
			break
	var seconds := (Engine.get_physics_frames() - start) / 60.0
	print("RETRY ", room, " hp=", entry_hp, " hits=", hits, " seconds=", seconds)
	_expect(camp == GameManager.respawn_position and scene == GameManager.respawn_scene, room + " retry keeps the camp")
	if GameManager.current_room_id != room or seconds > 8 or GameManager.player_hp < GameManager.player_max_hp:
		_fail("unable to retry " + room)
		return false
	return true

func _fight(boss, actor: String) -> void:
	var shield := actor == "FrozenGuardBoss"
	var king := actor == "SnowKingBoss"
	var dodge := -100
	var leap := -100
	var forward := KEY_D
	var move := ""
	var counts := {}
	var low := GameManager.player_hp
	for frame in 9800:
		if not is_instance_valid(boss) or boss.hp <= 0 or not is_instance_valid(rider) or rider._is_dead:
			break
		var gap: float = boss.position.x - rider.position.x
		var dx := absf(gap)
		var toward := KEY_D if gap > 0 else KEY_A
		var away := KEY_A if gap > 0 else KEY_D
		var state: String = boss.State.keys()[boss.state]
		if move != state:
			move = state
			counts[move] = counts.get(move, 0) + 1
			if move in REACTION_FRAMES:
				dodge = frame + REACTION_FRAMES[move]
				forward = toward
			if move == "SLAM_AIR":
				leap = frame
				forward = toward
		var keys := [toward] if dx > (84 if shield else 101) or gap * rider._facing < 0 else [KEY_S]
		if move == "SLAM_AIR":
			keys = [forward] if frame - leap >= 9 and frame - leap < 59 else [KEY_S]
		var shoulder := move in ["RUSH_WINDUP", "RUSHING"]
		var since := frame - dodge
		if since >= 0 and since < 65:
			var reverse := KEY_A if forward == KEY_D else KEY_D
			if shield:
				keys = [forward] if since < 30 else ([reverse] if since < 55 else [KEY_S])
			elif shoulder:
				# Stay on the snow on pad. Keyboard uses the previous keeper's double jump.
				if pad:
					keys = [reverse] if since < 45 else [forward]
				else:
					keys = [forward] if since >= 28 and since <= 45 else [KEY_S]
			elif not rider.is_on_floor() or dx < 104:
				keys = [KEY_S]
			if shoulder:
				if not pad and (since < 23 or since >= 26):
					keys.append(KEY_SPACE)
			elif since < (12 if king and move.begins_with("CLEAVE") else 36):
				keys.append(KEY_SPACE)
		if move in ["SWEEP_WINDUP", "SWEEP", "TENSION", "REEL"]:
			keys = [toward] if move == "REEL" else ([away] if dx < 231 else [KEY_S])
		if frame % 17 == 0 and rider.is_on_floor() and not shoulder:
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
		low = mini(low, GameManager.player_hp)
	_hold([])
	print(actor, " low HP: ", low, " actions: ", counts)
	_expect(counts.get("SLAM_LAND", 0) > 0, actor + " finishes its jump")
	if actor == "AvalancheGiantBoss":
		_expect(counts.has("REEL") and counts.get("RUSH_RECOVER", 0) >= 2,
			"the giant can shoulder through pressure instead of repeating the chain forever")
	if king:
		_expect(counts.get("CROWN_PASS", 0) >= 1, "a cornered crown can take the other side")
		_expect(counts.get("CHARGE_STOP", 0) >= 2 and counts.get("IDLE", 0) <= 2,
			"an exit from the local detection circle cannot cancel the charge")
		_expect(counts.has("PHASE2_RAGE"), "the crown enters its second phase")

func _descend() -> void:
	var before := GameManager.player_hp
	var lips := [4060, 5520] if pad else []
	var release := -1
	_hold([KEY_D])
	for frame in 1200:
		await _frames(1)
		if get_tree().paused or rider._is_dead: break
		if GameManager.player_hp < before:
			_fail("unavoidable damage on the homeward run at " + str(rider.position))
			return
		if not lips.is_empty() and rider.position.x >= lips[0]:
			lips.pop_front()
			_hold([KEY_D, KEY_SPACE])
			release = frame + 22
		elif frame == release:
			_hold([KEY_D])
	_hold([])
	await _frames(90)
	if not get_tree().current_scene.get_node("HUD/VictoryOverlay").visible:
		_fail("the unbroken descent must end at the victory screen")
		return
	_expect(rider.position.x < 7810.0 and is_zero_approx(rider.velocity.x), "the rider brakes before the village wall even with the direction held")
	_expect(GameManager.has_story_flag("summit_high_snow_line_complete") == pad,
		"only crossing both ridges awards the high line")
	await _tap(KEY_ENTER)
	if not await _arrive("EndingVillage"): return
	_expect(GameManager.current_room_scene == rider.get_parent().scene_file_path and GameManager.current_room_id == "ending_village",
		"the village never inherits a summit room")
	await _frames(112)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	for flag in ["descent_homecoming_complete", "ending_village_intro_seen"]:
		_expect(saved.story_flags.get(flag, false), "missing village flag: " + flag)
	_expect(saved.respawn_scene.ends_with("EndingVillage.tscn"), "resume in the village")
	for trail in ["TestMap", "GlacierMaze"]:
		var across: float = _crossings.get(trail, 0.0)
		_expect(across > 0.0 and across < 0.78, trail + " shows the next slope before the boundary: " + str(across))
	if StoryLogManager.is_read("under_lake_signal"):
		await _ring_home_bell()
	_expect(not GameManager.developer_mode_enabled and not get_tree().paused, "normal play resumes")
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("HOMECOMING_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _ring_home_bell() -> void:
	var village := rider.get_parent()
	await _stop_at(824)
	_hold([KEY_D,KEY_SPACE])
	await _frames(27)
	await _stop_at(905)
	_hold([KEY_A,KEY_SPACE])
	await _frames(27)
	await _stop_at(622)
	_expect(rider.is_on_floor() and rider.position.y < 510, "climb the balcony without entering a menu")
	var ledger = village.get_node("ReplyLedger")
	_expect(ledger.is_unread(), "no letter is added by the village intro")
	await _tap(KEY_F)
	_expect(not ledger.is_unread() and get_tree().paused, "read the reply before sounding the bell")
	await _tap(KEY_F)
	_hold([KEY_A,KEY_J])
	await _frames(3)
	_hold([KEY_S])
	await _frames(9)
	_expect(absf(village.get_node("AnswerBell").swing) > 0.1, "the village bell moves on contact")
	await _frames(63)
	_expect(village._lamps[2].modulate.r > 1.0 and village._lamps[3].modulate.r == 1.0, "first reply from the wind pass")
	await _frames(33)
	_expect(village._lamps[2].modulate.r == 1.0 and village._lamps[3].modulate.r > 1.0, "second reply from the mine")
	await _frames(45)
	_hold([])
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved.story_flags.get("home_bell_answered", false) and saved.respawn_scene.ends_with("EndingVillage.tscn"),
		"the completed signal is saved without moving the homecoming checkpoint")
	_expect(ledger.note_text.contains("两盏灯"), "the letter reflects the reply")
	_expect(StoryLogManager.get_entry(ledger.entry_id).get("body", "").contains("两盏灯"),
		"the previously read letter also updates in the journal")
