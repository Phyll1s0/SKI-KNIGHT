extends "res://tests/FirstAscentAudit.gd"

const Voice := preload("res://scripts/ui/TrailVoice.gd")
# Full, input-only run. The default pad route takes the high line; passing
# -- keyboard checks the ordinary valley descent with the same four fights.
# -- retry takes one real loss per chamber before playing to win.
# -- lifts stops to power the winch and takes both summit lifts.
const BUTTONS := {
	KEY_D: JOY_BUTTON_DPAD_RIGHT, KEY_A: JOY_BUTTON_DPAD_LEFT, KEY_S: JOY_BUTTON_LEFT_STICK,
	KEY_SPACE: JOY_BUTTON_A, KEY_ENTER: JOY_BUTTON_A, KEY_ESCAPE: JOY_BUTTON_START,
	KEY_J: JOY_BUTTON_X, KEY_F: JOY_BUTTON_B,
	KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT, KEY_LEFT: JOY_BUTTON_DPAD_LEFT,
	KEY_UP: JOY_BUTTON_DPAD_UP, KEY_DOWN: JOY_BUTTON_DPAD_DOWN, KEY_M: JOY_BUTTON_BACK,
}
const REACTION_FRAMES := {
	"BASH_WINDUP": 11, "SPIN_WINDUP": 24, "PUNCH_WINDUP": 9, "AVALANCHE_CAST": 30,
	"SWEEP_WINDUP": 14, "RUSH_WINDUP": 12, "CLEAVE_WINDUP": 9, "FROST_DRAW": 21,
	"CHARGE_WINDUP": 26, "WIND_BURST": 10, "BLIZZARD_CAST": 33,
}
var pad := not OS.get_cmdline_user_args().has("keyboard")
var _crossings := {}
var _key_presses := 0
var _pad_presses := 0

# Same clock for the straight, alternate and collection runs. Count start/finish
# on scene arrival, never count menu time or idle waits as movement.
var cabin_frame := -1
var play_ticks := 0
var moving_ticks := 0
var arrival_ticks: Array[int] = []
var _clock_map := 0
var _clock_point := Vector2.ZERO

# The lake is now exposed above the windbreak. Check every drop during a
# clean detour so a patrol hit cannot hide behind weather or a later heal.
func _watch_weather() -> Dictionary:
	var trace := {"hp":GameManager.player_hp,"cold":0,"impacts":[]}
	var note := func(value: int, _maximum: int):
		var loss: int = trace.hp-value
		trace.hp = value
		if loss<=0: return
		if rider._last_damage_source=="寒冷区域" and loss==rider.get_parent().cold_damage_per_sec:
			trace.cold += loss
		else:
			trace.impacts.append(rider._last_damage_source)
	trace.observe = note
	GameManager.hp_changed.connect(note)
	return trace

func _check_weather(trace: Dictionary, limit: int) -> void:
	GameManager.hp_changed.disconnect(trace.observe)
	_expect(trace.impacts.is_empty(),"no stray hits in the wind: "+str(trace.impacts))
	_expect(trace.cold<=limit,"unexpected exposure: %d > %d" % [trace.cold,limit])

func _observe_ride() -> void:
	if not is_instance_valid(rider) or not rider.is_inside_tree() or not arrival_ticks.is_empty(): return
	var map := rider.get_parent()
	if cabin_frame < 0:
		if map.name != &"IntroCabin": return
		cabin_frame = Engine.get_physics_frames()
	if GameManager.developer_mode_enabled:
		_fail("developer mode during journey")
		return
	if map.name == &"EndingVillage" and GameManager.has_story_flag("descent_homecoming_complete"):
		arrival_ticks = [Engine.get_physics_frames()-cabin_frame, play_ticks, moving_ticks]
		print("TOUR_CLOCK ", JSON.stringify(arrival_ticks))
		return
	var stride := rider.position.distance_to(_clock_point) if _clock_map == map.get_instance_id() else 0.0
	_clock_map = map.get_instance_id()
	_clock_point = rider.position
	if SceneManager.is_world_input_blocked() or get_tree().paused or rider._is_dead: return
	play_ticks += 1
	if (stride > 0.15 and stride < 28.0) or rider._is_attacking \
			or rider._attack_visual_timer > 0 or rider._stagger_timer > 0:
		moving_ticks += 1

func _physics_process(_delta: float) -> void:
	_observe_ride()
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

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_key_presses += 1
	elif event is InputEventJoypadButton and event.pressed:
		_pad_presses += 1


func _check_device() -> void:
	print("TOUR_INPUTS keyboard=", _key_presses, " controller=", _pad_presses)
	if pad:
		_expect(_pad_presses > 0 and _key_presses == 0, "the controller route never needs a keyboard")
	else:
		_expect(_key_presses > 0 and _pad_presses == 0, "the keyboard route never needs a controller")


func _key(key: Key, down: bool) -> void:
	if not pad:
		super._key(key, down)
		return
	var event := InputEventJoypadButton.new()
	event.button_index = BUTTONS[key]
	event.pressed = down
	Input.parse_input_event(event)

func _lower_cirque() -> String:
	return "cirque_ascent"


func _run() -> void:
	if not await _start_journey(): return
	_expect(GameManager.current_room_id == "intro_cabin", "the hut is its own location")
	if not await _cross_pass("TestMap"): return
	if not await _approach_glacier(): return
	if not await _climb_haul(): return
	if not await _court(696, "star_vault", "IceLynxBoss", "boss1_defeated"): return

	await _leave_haul()
	if not await _cross_pass("BlizzardHighlands"): return
	var glacier := "res://scenes/maps/GlacierMaze.tscn"
	_expect(GameManager.is_room_discovered(glacier,"cirque_cloud") and GameManager.is_room_discovered(glacier, _lower_cirque()),
		"both the lower route and the aerie belong to the main journey")
	await _rest(300)
	await _cross_highlands()
	await _rest(3000)
	await _reach_wind_spur()
	if not await _run_to_keeper(): return
	if not await _court(7423, "wind_chapel", "FrozenGuardBoss", "boss2_defeated"): return

	await _ride_bypass()
	if not await _cross_pass("IceCave"): return
	await _rest(250)
	await _cross_cave()
	await _rest(3528)
	if not await _court(3860, "chain_crucible", "AvalancheGiantBoss", "boss3_defeated"): return

	if not await _cross_pass("SnowyPeak"): return
	await _rest(300)
	# Pad: read the interception. Keyboard: hold the same line through it.
	if pad: await _bait_wing()
	await _rest(2500)
	if not await _run_to_keeper(): return
	if not await _court(10307, "crown_sanctum", "SnowKingBoss", "final_boss_defeated"): return
	await _ride_bypass()
	await _descend()

func _approach_glacier() -> bool:
	if not await _cross_pass("GlacierMaze", LOW_ROAD_JUMPS): return false
	_expect(GameManager.gold >= preload("res://scripts/systems/Shop.gd").HELMET_COST,
			"the post run pays for a helmet even without detours")
	await _rest(250)
	await _stop_at(824)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("glacier_melt_beacon_lit"), "lower basin beacon responds")
	await _stop_at(1455)
	await _hop(KEY_S,24)
	await _stop_at(1455)
	await _tap(KEY_F)
	await _frames(95)
	_expect(GameManager.has_story_flag("glacier_weighbridge_lowered"), "latch the upper beam")
	return await _guarded_gallery()

func _clear(unit: CharacterBody2D, direction: Key) -> void:
	_hold([direction])
	for i in 360:
		var dx := (unit.global_position.x - rider.global_position.x) * (1 if direction == KEY_D else -1)
		if rider.is_on_floor() and dx < clampf(absf(rider.velocity.x) * 0.34 + 36, 100, 203):
			_hold([direction, KEY_SPACE])
			await _frames(24)
			_hold([direction])
			return
		await _frames(1)
	_fail("missed takeoff near " + unit.name)

func _reach_wind_spur() -> void:
	await _stop_at(5460)
	if GameManager.player_hp < GameManager.player_max_hp: await _tap(KEY_F)
	await _frames(9)
	await _stop_at(7790)
	var lake := rider.get_parent().get_node("SurveyLake")
	await _clear(lake.get_node("ShoreReel"),KEY_D)
	await _clear(lake.get_node("ReedReel"),KEY_D)
	await _stop_at(9730)
	await _tap(KEY_SPACE)
	for i in 80:
		if rider.position.y < 456: break
		await _frames(1)
	_expect(GameManager.current_room_id=="wind_spur","reach the east draft before the keeper")

func _ride_bypass() -> void:
	var finish := rider.get_parent().get_node("RunFinish") as Area2D
	await _stop_at(roundi(finish.position.x))
	_expect(InteractionFocus.focused == finish, "timber return after the court")
	await _tap(KEY_F)
	await _frames(89)
	_expect(InteractionFocus.focused == rider.get_parent().get_node("RunBypass"),
			"arrive at the shortcut on the surface")

func _run_to_keeper() -> bool:
	if not await _flag_course():
		return false
	var map := rider.get_parent()
	if map.name == &"BlizzardHighlands" and GameManager.player_hp * 4 < GameManager.player_max_hp * 3:
		# The completed run unlocks a round trip to the old fire, even
		# without picking up the compass. No rest during the jumps.
		await _ride_bypass()
		await _rest(3000)
		var hatch := map.get_node("RunBypass")
		await _stop_at(roundi(hatch.position.x))
		if InteractionFocus.focused != hatch:
			_fail("return to the open timber hatch from the wind camp")
			return false
		await _tap(KEY_F)
		await _frames(72)
		_expect(InteractionFocus.focused == map.get_node("RunFinish"), "wind camp leads back to the court landing")
	return true

func _reach_course() -> bool:
	var late := rider.get_parent().name == &"SnowyPeak"
	var detour := "MoonTraverse" if late else "WindAbbey"
	if not GameManager.has_story_flag(detour.to_snake_case()+"_passed"):
		return await _ride_patrol(detour,3070 if late else 9484)
	return true

func _flag_course(collect := false, miss := false) -> bool:
	if not await _reach_course(): return false
	var map := rider.get_parent()
	var run = map.get_node("FlagRun")
	var door = map.get_node("RunMouth")
	await _stop_at(roundi(door.position.x))
	var hp := GameManager.player_hp
	var camp := GameManager.respawn_position
	if InteractionFocus.focused != door:
		_fail("missed the pennant at "+str(rider.position))
		return false
	await _tap(KEY_F)
	await _frames(72)
	if GameManager.current_room_id != run.room_id:
		_fail("cannot enter " + run.room_id)
		return false
	var attempt := range(run.course.size() - 1)
	if miss: attempt = [0,1]+attempt
	var slipped := false
	for i in attempt:
		var d: Vector3 = run.course[i]
		if miss and not slipped and i==1:
			slipped = true
			await _stop_at(roundi(run.position.x + d.x + d.z - 30))
			_hold([KEY_D])
			await _frames(14)
			_hold([])
			var false_takeoff := false
			for tick in 93:
				await _frames(1)
				if rider._current_anim_name.begins_with("jump"): false_takeoff = true
			_expect(not false_takeoff, "a slip and return do not play the jump pose")
			_expect(run.lit == 0 and rider.is_on_floor() and not GameManager.has_story_flag(run.room_id+"_crossed"),
					"return to the start without exposing the far door")
			continue
		await _stop_at(roundi(run.position.x + d.x + d.z - 55))
		_hold([KEY_D])
		await _frames(17 if run.advanced else 16)
		var high: bool = run.advanced and i in run.HIGH_JUMPS
		if high:
			_hold([KEY_D, KEY_SPACE])
			await _frames(28)
			_hold([KEY_D])
			await _frames(3)
		_hold([KEY_D, KEY_SPACE])
		await _frames(38 if high else 48)
		_hold([KEY_S])
		await _frames(46)
		var point: Vector2 = run.to_local(rider.position)
		var next: Vector3 = run.course[i + 1]
		if not rider.is_on_floor() or point.x < next.x or point.x > next.x + next.z:
			_fail("%s gap %d: landed at %s" % [run.room_id, i, point])
			return false
	_expect(hp == GameManager.player_hp, "no forced damage in " + run.room_id)
	_expect(GameManager.has_story_flag(run.room_id+"_crossed") and not map.get_node("CourtMouth").locked(),
		"the summit, not the entrance, opens the keeper's hall")
	if collect:
		var prize = run.get_node("Prize")
		await _stop_at(roundi(prize.global_position.x))
		await _tap(KEY_F)
		await _frames(24)
		var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
		_expect(save.story_flags.get(prize.cache_id,false) and Vector2(save.respawn_x,save.respawn_y).is_equal_approx(camp),
			"collecting the compass autosaves it without moving the camp")
		_expect(not prize.can_focus(), "no duplicate compass")
	_expect(GameManager.respawn_position == camp, "no camp between jumps")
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

func _court(x: int, room: String, actor: String, flag: String) -> bool:
	if room == "chain_crucible" and not GameManager.has_story_flag("chime_fault_passed"):
		if not await _ride_patrol("ChimeFault",x): return false
		# The bell route loops back uphill of the last fire. Return to it
		# before facing the hammer if the long detour depleted the rider.
		if GameManager.player_hp * 4 < GameManager.player_max_hp * 3:
			await _rest(3528)
	await _stop_at(x)
	await _tap(KEY_F)
	if room == "star_vault":
		if not await _watch_lynx(): return false
	else:
		var boss := get_tree().current_scene.get_node(actor)
		for tick in 240:
			if SceneManager.is_world_input_blocked() or get_tree().paused:
				_fail("forced opening dialogue in " + room)
				return false
			if GameManager.current_room_id == room and not rider.is_traversing_depth() \
					and rider.is_on_floor() and not boss._narrative_intro_active:
				break
			await _frames(1)
	if GameManager.current_room_id != room or GameManager.has_story_flag(flag):
		_fail("missing live court: " + room)
		return false
	if OS.get_cmdline_user_args().has("retry") and not await _retry_entrance(room, actor):
		return false
	var purse := GameManager.gold
	var reward: int = {"star_vault":33, "wind_chapel":56, "chain_crucible":80, "crown_sanctum":110}[room]
	# Only the first three keepers teach a technique. Resolve the reward
	# before the optional second duel and the asynchronous room change.
	var lesson: String = {"star_vault":"平行式", "wind_chapel":"后空翻",
		"chain_crucible":"卡宾", "crown_sanctum":""}[room]
	if room == "star_vault":
		await _duel()
	else:
		await _fight(get_tree().current_scene.get_node(actor), actor)
	if not is_instance_valid(rider) or rider._is_dead or GameManager.player_hp <= 0:
		_fail("lost duel: " + room)
		return false
	for tick in 160:
		if GameManager.has_story_flag(flag) and rider.is_on_floor(): break
		await _frames(1)
	_expect(not get_tree().paused and not SceneManager.is_world_input_blocked(), "no forced page after " + room)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	if not saved is Dictionary or not saved.story_flags.get(flag, false):
		_fail("unsaved victory: " + room)
		return false
	_check_keeper_memory(room, saved)
	var released = rider.get_parent().get_node_or_null(actor)
	if room != "crown_sanctum":
		_expect(released != null and released.has_node("KeeperThaw") and not released.is_in_group("enemy")
				and not released.is_physics_processing(), "a living keeper, out of combat: " + room)
	var entries: Dictionary = saved.story_log.entries
	var line: String = {"star_vault":"整星" if saved.story_flags.get(StoryLogManager.LENS_FLAG, false) else "松了口",
		"wind_chapel":"门帘添了绒" if entries.has("woven_shelter") else "铁梯",
		"chain_crucible":"抢了半拍" if entries.has("organ_stop") else "横梁",
		"crown_sanctum":"他们叫我王。其实，我只是最后一扇门。"}[room]
	var echo := rider.get_parent().get_node_or_null("HUD/Echo") as Voice
	var keeper: String = {"star_vault":"岚爪", "wind_chapel":"赫尔岑", "chain_crucible":"奥尔玛",
		"crown_sanctum":"雪王"}[room]
	_expect(echo != null and line in echo.line.text and echo.speaker.text == keeper
		and echo.speaker.get_theme_font("font") == Voice.Ink.PRINT_FACE
		and echo.line.get_theme_font("font") == Voice.Ink.PRINT_FACE,
		"the open door leaves one signed, readable echo in " + room)
	var postscript: String = {"整星":"boss_identity_first_lock", "门帘添了绒":"boss_identity_second_lock",
		"抢了半拍":"boss_identity_third_lock"}.get(line, "")
	if not postscript.is_empty():
		_expect(echo != null and echo.line.text in entries[postscript].body, "the special echo matches the saved line in " + room)
	_expect(saved.gold == purse + reward and GameManager.gold == saved.gold,
		room + " deposits the full purse before saving, without a second payout")
	if room == "crown_sanctum" and not await _after_crown():
		return false
	await _stop_at(2580 if room == "star_vault" else 2950)
	await _tap(KEY_F)
	await _frames(20)
	if not lesson.is_empty():
		await _watch_upgrade(lesson)
	await _frames(50 if room == "wind_chapel" else 55)
	_expect(GameManager.current_room_id != room, "the defeated keeper releases " + room)
	_expect(not get_tree().has_group("story_echo"), "the keeper's voice does not follow through the door")
	return true

func _after_crown() -> bool:
	_expect(not GameManager.has_story_flag("crown_rift_open"), "a first-line ascent doesn't need the hidden duel")
	return true


# Inspect the victory save itself. The ordinary and complete routes reach
# each lock with different pages; neither route should unlock a memory early.
func _check_keeper_memory(room: String, saved: Dictionary) -> void:
	var entries: Dictionary = saved.story_log.entries
	match room:
		"star_vault":
			var note: String = entries.boss_identity_first_lock.body
			_expect("牵绳" in note and ("整星" in note) == bool(saved.story_flags.get(StoryLogManager.LENS_FLAG, false)),
					"the lynx remembers only a reunited receipt")
		"wind_chapel":
			var note: String = entries.boss_identity_second_lock.body
			_expect("冰杖" in note and "铜盾" not in note and ("门帘添了绒" in note) == entries.has("woven_shelter") and "西窗" not in note,
					"the guard remembers mending the shelter")
		"chain_crucible":
			var note: String = entries.boss_identity_third_lock.body
			_expect("石槽" in note and ("抢了半拍" in note) == entries.has("organ_stop"),
					"the keeper returns the half beat")
		"crown_sanctum":
			_expect("最后一扇门" in entries.snow_king_last_gate_identity.body, "the last keeper's own words")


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
	# Health carried in from the pass varies. Validate the damage budget, not
	# a fixed hit count that assumes the same mistakes on every approach.
	var lethal_floor := ceili(entry_hp / 62.0)
	var lethal_ceiling := mini(4, ceili(entry_hp / 21.0))
	_expect(hits >= lethal_floor and hits <= lethal_ceiling, "unarmored contact budget in " + room)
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

func _guard_drill(boss) -> void:
	# Keyboard holds a cut for the centre shard. The pad route vaults the fan.
	var move := ""
	var t := 0
	var low := GameManager.player_hp
	var counts := {}
	var strike := -80
	for frame in 10800:
		if not is_instance_valid(boss) or boss.hp <= 0 or not is_instance_valid(rider) or rider._is_dead: break
		var state: String = boss.State.keys()[boss.state]
		var gap: float = boss.position.x-rider.position.x
		var dx := absf(gap)
		var toward := KEY_D if gap>0 else KEY_A
		var away := KEY_A if gap>0 else KEY_D
		if move != state:
			move = state
			t = 0
			counts[move] = counts.get(move,0)+1
		var keys := [toward] if dx>118 or gap*rider._facing < 0 else [KEY_S]
		if dx<78:
			keys=[away]
		elif rider.is_on_floor() and rider.velocity.x*gap>0 and rider.velocity.x*rider.velocity.x/1550.0 > dx-105 and gap*rider._facing>0:
			keys=[KEY_S]
		var swing := dx<145 and rider.is_on_floor()
		if move == "VEIL": keys = [KEY_S]
		match move:
			"GUARD":
				swing = false
			"FROST_DRAW","FROST_BREAK":
				if move == "FROST_BREAK" or t >= 31: keys = [KEY_S,KEY_SPACE]
			"GALE_WINDUP","GALE_CAST":
				if move == "GALE_CAST" or t >= 27: keys = [KEY_S,KEY_SPACE]
			"BLIZZARD","VOLLEY":
				if pad:
					if move == "VOLLEY" or t >= 28: keys = [KEY_S,KEY_SPACE]
				else:
					swing = dx < 247 if move == "VOLLEY" else t >= 42
		if swing and frame-strike>=15:
			keys.append(KEY_J)
			strike=frame
		_hold(keys)
		t+=1
		await _frames(1)
		low=mini(low,GameManager.player_hp)
	_hold([])
	print("FrozenGuardBoss low HP: ",low," actions: ",counts)
	_expect(counts.has("VEIL") and counts.has("VOLLEY") and counts.has("FROST_BREAK"),
			"the wizard changes sides and casts both ice spells")
	_expect(counts.has("STAGGER") and counts.has("GALE_CAST"),"the broken ward releases the west wind")

func _fight(boss, actor: String) -> void:
	if actor == "FrozenGuardBoss":
		await _guard_drill(boss)
		return
	var king := actor == "SnowKingBoss"
	var dodge := -100
	var leap := -100
	var charge := -200
	var forward := KEY_D
	var move := ""
	var counts := {}
	var low := GameManager.player_hp
	for frame in 16800:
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
			if move == "CHARGE_WINDUP":charge=frame
			if move == "SLAM_AIR":
				leap = frame
				forward = toward
		var keys := [toward] if dx > 101 or gap * rider._facing < 0 else [KEY_S]
		if not king:
			if dx < 110.0:keys=[away]
			elif rider.is_on_floor() and gap*rider.velocity.x>0 and rider.velocity.x*rider.velocity.x/1480.0>dx-136:keys=[KEY_S]
			elif dx < 142 and rider.is_on_floor() and gap*rider._facing>0:keys=[KEY_S]
		if move in ["SLAM_AIR","SLAM_LAND"]:
			keys = [away] if dx<132 else [KEY_S]
			if frame-leap>=7 and frame-leap<=41:keys.append(KEY_SPACE)
		var shoulder := move in ["RUSH_WINDUP", "RUSHING"]
		var since := frame - dodge
		if since >= 0 and since < 65:
			var reverse := KEY_A if forward == KEY_D else KEY_D
			if shoulder:
				# Stay on the snow on pad. Keyboard uses the previous keeper's double jump.
				if pad:
					keys = [reverse] if since < 45 else [forward]
				else:
					keys = [forward] if since >= 28 and since <= 45 else [KEY_S]
			elif not rider.is_on_floor() or dx < 158:
				keys = [KEY_S]
			if shoulder:
				if not pad and (since < 23 or since >= 26):
					keys.append(KEY_SPACE)
			elif since < (12 if king and move.begins_with("CLEAVE") else 36):
				keys.append(KEY_SPACE)
		if move in ["SWEEP_WINDUP", "SWEEP", "TENSION", "REEL"]:
			keys = [toward] if move == "REEL" else ([away] if dx < 231 else [KEY_S])
		# Wait for the light on the stationary weight, not the spray by the boots.
		if move == "TENSION" and boss._telegraph.visible and boss._telegraph.position.y < 0 and boss._state_timer >= 0.24:
			keys = [KEY_S, KEY_SPACE]
		if move == "PAYOUT" or (move == "RAKE" and boss._state_timer >= 0.29):
			keys = [KEY_S, KEY_SPACE]
		if move in ["CHARGE_WINDUP","CHARGING"]:
			var age:=frame-charge
			keys=[KEY_S] if age<23 or age>=59 else [forward]
			if (age>=15 and age<40) or age>=44 and age<84: keys.append(KEY_SPACE)
		if king and move == "FROST_DRAW" and gap * rider.velocity.x > 0:
			# Bleed speed before jumping; braking in the air cannot stop the crossing.
			if rider.velocity.x * rider.velocity.x / 1500.0 > dx - 90:
				keys = [KEY_S]
				if since >= 0 and since < 36: keys.append(KEY_SPACE)
		if frame % 17 == 0 and rider.is_on_floor() and not shoulder:
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
		low = mini(low, GameManager.player_hp)
	_hold([])
	print(actor, " low HP: ", low, " actions: ", counts)
	_expect(counts.get("SLAM_LAND", 0) > 0, actor + " finishes its cast")
	if actor == "AvalancheGiantBoss":
		_expect(counts.has("REEL") and counts.get("RUSH_RECOVER", 0) >= 2,
			"the giant can shoulder through pressure instead of repeating the chain forever")
		_expect(counts.has("RAKE"), "the keeper drags a missed cast across the ice")
	if king:
		_expect(counts.get("CROWN_PASS", 0) >= 1, "a cornered crown can take the other side")
		_expect(counts.get("CHARGE_STOP", 0) >= 2 and counts.get("IDLE", 0) <= 2,
			"an exit from the local detection circle cannot cancel the charge")
		_expect(counts.has("PHASE2_RAGE"), "the crown enters its second phase")

func _ride_summit_lifts() -> bool:
	var map := rider.get_parent()
	var west := map.get_node("CableCar1") as AnimatableBody2D
	var east := map.get_node("CableCar2") as AnimatableBody2D
	await _stop_at(3650)
	for lift in [west, east]:
		var rig := lift.get_node("LiftTrack") as Node2D
		var arm := rig.find_child("Windlass",true,false) as Sprite2D
		var axle: Vector2 = lift._end + (lift._hook.global_position - lift.global_position)
		_expect(arm != null and arm.global_position.is_equal_approx(axle) and lift._shaft == rig,
			"the fixed crane takes up the line above the basket")
		_expect(not lift.get_node("Hanger/BoardingLamp/ReflectedLight").enabled and not lift._dock_light.enabled
			and lift._mooring.material != null, "no power before the winch")
	await _tap(KEY_F)
	if not GameManager.has_story_flag("summit_cable_winch_started"):
		_fail("the winch cannot be reached on skis")
		return false
	for lift in [west, east]:
		_expect(lift.get_node("Hanger/BoardingLamp/ReflectedLight").enabled and lift._dock_light.enabled
			and lift._mooring.material == null, "the winch lights the dock and moving lamps together")
		var stop: Vector2 = lift.position + lift.travel_offset
		await _stop_at(roundi(lift.position.x))
		for frame in 360:
			await _frames(1)
			if lift.position.is_equal_approx(stop): break
		if not lift.position.is_equal_approx(stop) or not rider.is_on_floor() or rider.position.y > stop.y:
			_fail("lost a rider at " + str(lift.name))
			return false
		_hold([KEY_D])
		for frame in 180:
			await _frames(1)
			if rider.position.x > stop.x + 145: break
		if rider.position.x <= stop.x + 145 or rider.position.y > 435 or not rider.is_on_floor():
			_fail("cannot ski off " + str(lift.name))
			return false
	return true

func _descend() -> void:
	var before := GameManager.player_hp
	var lifts := OS.get_cmdline_user_args().has("lifts")
	if lifts and not await _ride_summit_lifts(): return
	var lips := [4060, 5520] if pad and not lifts else []
	var tested_pause := false
	var release := -1
	_hold([KEY_D])
	for frame in 1200:
		await _frames(1)
		if get_tree().paused or rider._is_dead: break
		if not tested_pause and get_tree().has_group("victory_sequence"):
			tested_pause = true
			# Keep the skis moving. Test Start on the controller and Esc on the keyboard.
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
			Input.flush_buffered_events()
			_expect(not get_tree().paused, "the last glide ignores the pause command")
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
	_expect(tested_pause and SoundManager._score_key == "Hearth", "the victory overlay owns the score")
	_expect(GameManager.has_story_flag("summit_high_snow_line_complete") == (pad and not lifts),
		"only crossing both ridges awards the high line")
	await _tap(KEY_ENTER)
	if not await _arrive("EndingVillage"): return
	_expect(GameManager.current_room_scene == rider.get_parent().scene_file_path and GameManager.current_room_id == "ending_village",
		"the village never inherits a summit room")
	await _frames(112)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	for flag in ["descent_homecoming_complete", "ending_village_intro_seen"]:
		_expect(saved.story_flags.get(flag, false), "missing village flag: " + flag)
	for clue in preload("res://scripts/systems/EarlyTracks.gd").MEMORY:
		_expect(saved.story_flags.get(clue, false), "unseen mountain trace: " + clue)
	_expect(saved.respawn_scene.ends_with("EndingVillage.tscn"), "resume in the village")
	var echo := rider.get_parent().get_node_or_null("HUD/Echo") as Voice
	_expect(echo != null and echo.is_visible_in_tree() and echo.line.text in saved.story_log.entries.firelight_home.body,
		"the first line at home is visible without opening the journal")
	for trail in ["TestMap", "GlacierMaze"]:
		var across: float = _crossings.get(trail, 0.0)
		_expect(across > 0.0 and across < 0.78, trail + " shows the next slope before the boundary: " + str(across))
	if StoryLogManager.is_read("under_lake_signal"):
		await _ring_home_bell()
	if not await _visit_home(): return
	_expect(not GameManager.developer_mode_enabled and not get_tree().paused, "normal play resumes")
	_check_device()
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("HOMECOMING_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _visit_home() -> bool:
	var street = rider.get_parent().get_node("Foothills")
	_expect(street.homeward and street.snow_color() != street.DAY, "the descent ends in a twilight or moonlit village")
	var before := StoryLogManager.get_read_count()
	var echo := GameManager.has_story_flag("home_bell_answered")
	await _stop_at(roundi(rider.get_parent().get_node("HomeDoor").position.x))
	_expect(InteractionFocus.focused == rider.get_parent().get_node("HomeDoor"), "return to the lit door")
	await _tap(KEY_F)
	if not await _arrive("IntroCabin"): return false
	var cabin := rider.get_parent()
	_expect(cabin.has_node("Joinery") and not cabin.has_node("PaperNote/TrailProp/SnowContact"),
		"the table stays dry after the descent")
	_expect(cabin.has_node("Supper") and not cabin.has_node("CabinControls"), "the two bowls replace the tutorial on return")
	await _stop_at(318)
	_expect(InteractionFocus.focused == cabin.get_node("PaperNote"), "the first letter can still be collected")
	if not await _cross_pass("EndingVillage"): return false
	await _frames(42)
	_expect(not rider.get_parent().has_node("HUD/Echo") and StoryLogManager.get_read_count() == before
		and GameManager.has_story_flag("home_bell_answered") == echo, "the reunion and chimes do not replay")
	return true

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
