extends "res://tests/SkiTraversalAudit.gd"

const Dial := preload("res://scripts/patrol/IceDial.gd")
const Home := preload("res://scripts/patrol/KiteHome.gd")
const Moon := preload("res://scripts/patrol/MoonSteps.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Sled := preload("res://scripts/patrol/WoodSled.gd")
const Shutters := preload("res://scripts/patrol/WindShutters.gd")
const BOOTS := Vector2.DOWN * 24
var _map: Node2D
var _rider: CharacterBody2D
var _room: Dictionary


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or SaveSystem.has_save() or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _load_hill(zone: String) -> void:
	_map = load("res://scenes/maps/" + zone + ".tscn").instantiate()
	_map.area_title = ""
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(8)
	_rider = _map.get_node("Player")


func _leave_hill() -> void:
	_release()
	get_tree().current_scene = self
	_map.free()
	await _frames(5)


func _release() -> void:
	for action in ["brake", "move_left", "move_right", "jump", "attack"]:
		Input.action_release(action)


func _arrive(key: String, x: float) -> void:
	_release()
	GameManager.heal(999)
	_room = _map.book.routes[key]
	Input.action_press("brake")
	_rider.travel_rescue_passage(_room.origin + Land.foot(_room.ground, x) + Vector2.UP * 28)
	await _frames(12)
	Input.action_release("brake")
	_expect(_rider.is_on_floor() and _map.active.route.id == key, key + " enter on snow")


func _foot() -> Vector2:
	return _map.active.to_local(_rider.global_position + BOOTS)


func _on(rail: PackedVector2Array) -> bool:
	var foot := _foot()
	return _rider.is_on_floor() and foot.x >= rail[0].x - 8 and foot.x <= rail[-1].x + 8 \
			and absf(foot.y - Land.foot(rail, foot.x).y) < 9


func _jump(rail: PackedVector2Array, way: int) -> void:
	var start := _foot()
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right" if way > 0 else "move_left")
	await _land()
	_expect(_on(rail), _room.id + " wrong landing from " + str(start) + " to " + str(_foot()))


func _swing(way: int, repeats := 1) -> void:
	_rider.face_passage_exit(way < 0)
	for i in repeats:
		Input.action_press("attack")
		await _frames(5)
		Input.action_release("attack")
		await _frames(35)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _approaches()
	SaveSystem.apply_progress(start.duplicate(true))
	await _wood_run()
	SaveSystem.apply_progress(start.duplicate(true))
	await _water_lines()
	SaveSystem.apply_progress(start.duplicate(true))
	await _sightings()
	SaveSystem.apply_progress(start.duplicate(true))
	await _moon_tracks()
	SaveSystem.apply_progress(start)
	await _shutters()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("MOUNTAIN_LINES_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


# Start at the first flag with the original skis. Even a small backward
# drift before this push can turn it into a skid on the ice. Test the other
# landings with wax, including the return jump through the live vent.
func _approaches() -> void:
	await _load_hill("RimeWorks")
	await _crest("standpipe", 2375, 1, false)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 2)
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	await _crest("standpipe", 2375, 1)
	await _crest("tube_neck", 2450, -1)
	await _crest("press_gate", 1430, 1)
	await _leave_hill()
	await _load_hill("ChimeFault")
	await _crest("stop_box", 2160, -1)
	await _leave_hill()
	await _load_hill("MoonTraverse")
	await _crest("copper_arc", 2920, 1)
	await _leave_hill()


func _crest(key: String, takeoff: int, way: int, wax := true) -> void:
	# Return after clearing the watch so only the landing can hurt the rider.
	for item in _map.book.routes[key].stops:
		if item.kind in ["patrol", "guard"]:
			GameManager.set_story_flag(item.flag)
	await _arrive(key, takeoff - way * 840)
	var hp := GameManager.player_hp
	if wax:
		_rider.warm_runners()
	Input.action_press("move_right" if way > 0 else "move_left")
	for i in 270:
		if (_foot().x - takeoff) * way >= 0:
			break
		await get_tree().physics_frame
	_expect(absf(_foot().x - takeoff) < 16, key + " push off and reach the lip")
	Input.action_press("jump")
	await _frames(3)
	_expect(not _rider.is_on_floor(), key + " leave the snow")
	await _land()
	_expect(_on(_room.ground) and GameManager.player_hp == hp and (_foot().x - takeoff) * way > 300,
		key + " land safely beyond the crest")


func _wood_run() -> void:
	await _load_hill("ForestPost")
	await _arrive("timber_cut", Sled.LOAD - 245)
	var gold := GameManager.gold
	var hp := GameManager.player_hp
	var sled := _map.active.get_node("WoodSled") as Sled
	var vent: Vector2 = _room.drafts.back()[0]
	await _ski(_rider, _room.origin.x + vent.x)
	_expect(sled.position.x == Sled.LOAD and GameManager.player_hp == hp, "coast past with no delivery")
	await _flue(false)

	await _arrive("timber_cut", Sled.LOAD - 50)
	_expect(sled.can_focus(), "face the loaded sled")
	_press_interact()
	await _frames(215)
	var stopped := sled.position.x
	_expect(stopped > Sled.LOAD + 230 and stopped < 17800 and is_zero_approx(sled._speed),
		"an unattended load comes to rest on the first climb")
	await _arrive("timber_cut", stopped - 55)
	await _swing(1)
	_expect(sled.position.x > stopped + 225, "strike the rear binding to send a stalled load uphill")
	await _ski(_rider, _room.origin.x + vent.x)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get(Sled.STACKED, false) and saved.gold == gold,
		"delivery saves the chimney without paying through the roof")
	await _leave_hill()

	SaveSystem.apply_progress(saved, true)
	await _load_hill("ForestPost")
	await _arrive("timber_cut", vent.x)
	await _flue(true)
	var paid := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(paid.story_flags.get(Sled.WARMED, false) and paid.gold == gold + Sled.PURSE
		and _rider.wax_remaining > 0, "ride the chimney to the hearth after Continue")
	await _arrive("timber_cut", vent.x)
	await _flue(true)
	_expect(GameManager.gold == gold + Sled.PURSE, "only the wax renews")
	await _cellar(false)
	await _leave_hill()
	GameManager.set_story_flag("winter_wax")
	await _load_hill("ForestPost")
	await _cellar(true)
	await _leave_hill()


func _flue(lit: bool) -> void:
	Input.action_press("jump")
	await _frames(3)
	await _land()
	var landing: PackedVector2Array = _room.sections[5].landing_deck.surface if lit else _room.ground
	_expect(_on(landing), "only the working flue lifts a jump to the top shelf")


func _cellar(hot: bool) -> void:
	await _arrive("pine_cellar", 1940)
	_rider.wax_remaining = 0
	var hearth := _map.active.get_node("WoodSled") as Sled
	_rider.travel_rescue_passage(hearth.global_position + Vector2.UP * 28)
	await _frames(12)
	_expect((_rider.wax_remaining > 0) == hot and GameManager.has_story_flag("winter_wax") == hot,
		"the cellar stack uses the existing stove without bypassing its quest")


func _water_lines() -> void:
	await _load_hill("RimeWorks")
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	GameManager.set_story_flag("coals_glow")
	for key: String in ["head_pool", "sluice_house"]:
		var west := key == "head_pool"
		var start := 3515 if west else 4980
		var takeoff := 3310 if west else 5400
		await _arrive(key, start)
		var bank: PackedVector2Array = _room.water_steps[0]
		var bridge: PackedVector2Array = _room.sections[0 if west else 1].bridge
		var wet := bank if west else bridge
		var high := bridge if west else bank
		# The dry side is accessible to the first pair of skis.
		await _on_snow(wet, 2790 if west else 4790)
		await _jump(high, -1 if west else 1)
		for trained in [false, true]:
			GameManager.set_story_flag("sled_float", trained)
			await _on_snow(wet, start)
			Input.action_press("move_left" if west else "move_right")
			for i in 180:
				if (_foot().x - takeoff) * (-1 if west else 1) >= 0:
					break
				await get_tree().physics_frame
			_expect(absf(_foot().x - takeoff) < 12 and _on(wet), "reach the melt " + key)
			Input.action_press("jump")
			await _frames(3)
			await _land()
			_expect(_on(high if trained else wet), "only a trained water jump takes the high line " + key)
		GameManager.set_story_flag("sled_float", false)
	await _leave_hill()


func _on_snow(rail: PackedVector2Array, x: float) -> void:
	_release()
	Input.action_press("brake")
	_rider.travel_rescue_passage(_room.origin + Land.foot(rail, x) + Vector2.UP * 28)
	await _frames(12)
	Input.action_release("brake")
	_expect(_on(rail), "start on the intended shelf at " + str(x))


func _land() -> void:
	for i in 130:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_release()
	await _frames(2)


func _moon_tracks() -> void:
	var first := SaveSystem.capture_progress().duplicate(true)
	const KEY := "twin_shadow_box"
	const TUNE := KEY + "_tuned"
	for fast in [false, true]:
		SaveSystem.apply_progress(first.duplicate(true))
		if fast:
			EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD)
			SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
		await _load_hill("MoonTraverse")
		var gold := GameManager.gold
		for jumps in [0, 1, 2]:
			await _arrive("shadow_box", 360)
			var track := _map.active.get_node("MoonSteps") as Moon
			var box = _map.active.marks[KEY]
			_expect(track._notes == box.data.tune, "the actual high and low banks match the letter")
			var hp := GameManager.player_hp
			if fast:
				_rider.warm_runners()
			var pressed := 0
			Input.action_press("move_right")
			for i in 650:
				await get_tree().physics_frame
				var x := _foot().x
				if pressed < jumps and x > [840, 2510][pressed]:
					Input.action_press("jump")
					pressed += 1
				if x > 1570 and x < 2130:
					Input.action_release("jump")
				if x > 3500:
					break
			_release()
			_expect(_foot().x > 3500 and hp == GameManager.player_hp and GameManager.gold == gold,
				"a safe return with no remote payout")
			_expect(box._unlatched() == (jumps == 2) and not box._opened and box._heard.is_empty(),
				"one missed note preserves the hand-played bells")
		var saved := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(saved.story_flags.get(TUNE, false) and not saved.story_flags.has(KEY) and saved.gold == gold,
			"answer from the snow survives a restart before opening")
		await _leave_hill()
		SaveSystem.apply_progress(saved, true)
		await _load_hill("MoonTraverse")
		await _arrive("shadow_box", 5051)
		_expect(not _map.active.has_node("MoonSteps"), "completed tracks retire")
		_press_interact()
		await _frames(6)
		var opened := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(opened.story_flags.get(KEY, false) and opened.gold == gold + 45, "claim the original purse in person")
		await _leave_hill()

	# The original four sword strikes remain playable below the snow line.
	for way in [-1, 1]:
		SaveSystem.apply_progress(first.duplicate(true))
		await _load_hill("MoonTraverse")
		await _arrive("shadow_box", 530 if way > 0 else 4930)
		var box = _map.active.marks[KEY]
		var gold := GameManager.gold
		var stops := PackedFloat32Array()
		for bell in box.chorus:
			var center: Vector2 = bell.bronze.to_global(bell.bronze.get_child(0).position)
			stops.append(center.x - _room.origin.x)
		if way < 0:
			stops.reverse()
		var hit := 0
		Input.action_press("move_right" if way > 0 else "move_left")
		for i in 820:
			await get_tree().physics_frame
			Input.action_release("attack")
			if hit < stops.size() and (stops[hit] - _foot().x) * way < 114:
				Input.action_press("attack")
				hit += 1
			if box._opened:
				break
		_release()
		_expect(hit == 4 and box._opened and GameManager.gold == gold + 45, "four running cuts from either end")
		await _leave_hill()


func _sightings() -> void:
	var first := SaveSystem.capture_progress().duplicate(true)
	for west_first in [true, false]:
		SaveSystem.apply_progress(first.duplicate(true))
		SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
		await _load_hill("MoonTraverse")
		var lead := Dial.WEST if west_first else Dial.EAST
		var other := Dial.EAST if west_first else Dial.WEST
		await _arrive("mercury_bowl", 8275)
		Input.action_press("brake")
		await _frames(42)
		_release()
		_expect(not GameManager.has_story_flag(Dial.WEST), "braking without the tube cannot sight a star")
		await _fetch_glass(west_first)
		await _arrive("mercury_bowl", 7760)
		Input.action_press("move_right")
		for frame in 450:
			await get_tree().physics_frame
			if _foot().x > 9900:
				break
		_release()
		_expect(_foot().x > 9900 and not GameManager.has_story_flag(lead), "a fly-by never aligns a glass")
		await _brake_at(lead)
		var saved := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(saved.story_flags.get(lead, false) and not saved.story_flags.has(other)
			and _map.active.gates.morning_glass.locked(), "save the first sighting, keep the passage cold")
		await _leave_hill()
		SaveSystem.apply_progress(saved, true)
		await _load_hill("MoonTraverse")
		await _fetch_glass(not west_first)
		await _arrive("mercury_bowl", 8680)
		_expect(_map.active.get_node(lead)._aligned, "the first star is still seated after Continue")
		await _brake_at(other)
		var complete := SaveSystem.read_slot(SaveSystem.active_slot)
		var arch = _map.active.gates.morning_glass
		_expect(complete.story_flags.get(Dial.OPEN, false) and not arch.locked() and arch.reflected.enabled,
			"both real lenses light the shortcut in either order")
		_expect(not GameManager.has_story_flag("waxing_dial") and not GameManager.has_story_flag("dawn_light")
			and not GameManager.has_story_flag("dusk_light"), "the shortcut does not observe either sky for the rider")
		await _leave_hill()


func _fetch_glass(west: bool) -> void:
	var key := "gather_brass" if west else "night_lens"
	await _arrive("star_lobby" if west else "broken_eye", 860)
	var stop: Node2D = _map.active.marks[key]
	_rider.travel_rescue_passage(stop.global_position + Vector2.UP * 29)
	await _frames(10)
	_press_interact()
	await _frames(5)
	_expect(GameManager.has_story_flag(key), "take " + key)


func _brake_at(key: String) -> void:
	var dial := _map.active.get_node(key) as Dial
	_rider.travel_rescue_passage(dial.global_position + Vector2.UP * 30)
	await _frames(12)
	Input.action_press("brake")
	await _frames(9)
	_expect(not GameManager.has_story_flag(key), "a brake tap cannot seat " + key)
	await _frames(28)
	_release()
	_expect(dial._aligned and not dial.can_focus(), "align " + key)


func _shutters() -> void:
	var original := SaveSystem.capture_progress().duplicate(true)
	for roof_first in [true, false]:
		SaveSystem.apply_progress(original.duplicate(true))
		await _load_hill("WindAbbey")
		var gold := GameManager.gold
		var first := Shutters.UPPER if roof_first else Shutters.LOWER
		var last := Shutters.LOWER if roof_first else Shutters.UPPER
		await _unwind(first)
		var record := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(record.story_flags.get(first, false) and not record.story_flags.has(last)
			and record.gold == gold, "one knot saved, no early reward")
		await _leave_hill()
		SaveSystem.apply_progress(record, true)
		await _load_hill("WindAbbey")
		await _unwind(last)
		record = SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(record.gold == gold + Shutters.PURSE and record.story_flags.get(first, false)
			and record.story_flags.get(last, false), "both shutters pay once, in either order")
		await _leave_hill()
		SaveSystem.apply_progress(record, true)
		await _load_hill("WindAbbey")
		await _arrive("window_return", 10903)
		for key in [first, last]:
			var wheel := _mill(key)
			_expect(wheel.is_physics_processing() and not wheel.has_node("FrostKnot"), "open on return " + key)
		await _swing(-1, 2)
		_expect(GameManager.gold == gold + Shutters.PURSE, "no second payment")
		await _leave_hill()

	await _load_hill("WindAbbey")
	await _arrive("sky_stair", 13475)
	var drive := _mill("cut_frost")
	_expect(not drive.is_physics_processing(), "no borrowed current before untying the flag")
	await _cross(false)
	var post: Node2D = _map.active.marks.cut_frost
	_rider.travel_rescue_passage(post.global_position + Vector2.UP * 28)
	await _frames(8)
	_expect(post.can_focus(), "reach the pennant on its own stair")
	post.use_focused()
	await _frames(6)
	_expect(drive.is_physics_processing(), "the vane responds to the pennant without a reload")
	await _cross(true)
	await _arrive("lee_breach", 950)
	var gust: Dictionary = _map.active.activities.filter(func(item): return item.kind == "gust")[0]
	_expect(gust.heading < 0 and not _mill("west_wheel").is_physics_processing(), "headwind before the side quest")
	GameManager.set_story_flag("west_wheel")
	_expect(gust.heading > 0 and _mill("west_wheel").is_physics_processing(), "the west wheel assists the main road")
	await _follow_kite()
	await _runouts()
	await _leave_hill()


func _mill(flag: String) -> Node2D:
	return _map.active.get_node("Mill_" + flag)


func _unwind(key: String) -> void:
	await _arrive("window_return", 11710)
	var wheel := _mill(key)
	_expect(not wheel.is_physics_processing(), "tied wheel " + key)
	var hp := GameManager.player_hp
	if key == Shutters.UPPER:
		await _ski(_rider, 11567)
		await _jump(_room.sections[2].bridge, -1)
		await _ski(_rider, 9300)
		await _jump(_room.vanes[0], 1)
		await _ski(_rider, 10700)
		await _jump(_room.vanes[1], -1)
	await _ski(_rider, wheel.position.x + 60)
	await _swing(-1)
	_expect(not GameManager.has_story_flag(key), "an ordinary first hit only frays the rope")
	await _swing(-1)
	_expect(wheel.is_physics_processing() and hp == GameManager.player_hp, "open the " + key + " mill")


func _cross(powered: bool) -> void:
	var ramp: PackedVector2Array = _room.vanes[0]
	var lip := ramp[-1].x
	_rider.travel_rescue_passage(_room.origin + Land.foot(ramp, lip - 708) + Vector2.UP * 28)
	await _frames(10)
	var hp := GameManager.player_hp
	Input.action_press("move_right")
	for i in 230:
		await get_tree().physics_frame
		if _foot().x >= lip - 65:
			break
	Input.action_press("jump")
	await _frames(10)
	Input.action_release("jump")
	for i in 120:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_release()
	_expect(_on(_room.vanes[1 if powered else 2]) and GameManager.player_hp == hp,
		"the same short jump lands on the high lip with wind or the catch shelf without it")


func _follow_kite() -> void:
	GameManager.set_story_flag("rescue_kite")
	# A normal jump from the light lands on the sheltered roof. The kite
	# reaches the high line, or a late jump can do it without the lesson.
	for run in [[0, false], [1880, false], [2120, false], [1880, true]]:
		var takeoff: int = run[0]
		var trained: bool = run[1]
		GameManager.set_story_flag("sled_kite", trained)
		var high: bool = trained or takeoff == 2120
		await _arrive("kite_run", 540)
		var guide := _map.active.get_node("KiteHome") as Home
		_rider.wax_remaining = 0
		var hp := GameManager.player_hp
		var jumped := false
		var gliding := false
		var touched := false
		Input.action_press("move_right")
		for i in 625:
			await get_tree().physics_frame
			if takeoff and not jumped and _foot().x >= takeoff:
				jumped = true
				Input.action_press("jump")
			if trained and jumped and not gliding and _rider.velocity.y > 0 and not _rider.is_on_floor():
				gliding = true
				Input.action_press("brake")
			if _on(_room.kite_ridge if high else _room.lean_to):
				touched = true
				Input.action_release("brake")
			if _foot().x > 4300:
				break
		_release()
		_expect(guide._lit == 3 and _foot().x > 4300 and GameManager.player_hp == hp,
			"all three descending lights and a safe return")
		_expect(touched == (takeoff > 0) and (_rider.wax_remaining > 0) == high,
			"only a high crossing warms the run to the arch")


func _runouts() -> void:
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD)
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	await _arrive("window_return", 11870)
	var roof: PackedVector2Array = _room.vanes[1]
	for way in [-1, 1]:
		_rider.travel_rescue_passage(_room.origin + Land.foot(roof, 10100) + Vector2.UP * 28)
		await _frames(10)
		var hp := GameManager.player_hp
		var caught := false
		_rider.warm_runners()
		Input.action_press("move_right" if way == 1 else "move_left")
		for i in 340:
			await get_tree().physics_frame
			caught = caught or _on(_room.vanes[0])
			if (_foot().x - 10100) * way > 2030:
				break
		_release()
		_expect(caught and _on(_room.ground) and GameManager.player_hp == hp,
			"both eaves catch a waxed board before the valley")
