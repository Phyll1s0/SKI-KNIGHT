extends "res://tests/TwinSailsAudit.gd"

# Take the optional high route back to the same tower as the lower road.
# Only the two real landings persist. The grip is local to this flight.
const Cable := preload("res://scripts/patrol/TowerLine.gd")
const ROOM := "weather_tower"
const Guide := preload("res://scripts/systems/AscentGuide.gd")
const Gate := preload("res://scripts/patrol/SailPost.gd")
var _rig: Cable
var _using_pad := false


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	EquipmentManager.ensure_departure_goggles()
	var original := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag("abbey_vane")
	await _load_hill("WindAbbey")
	await _below(ROOM, -125)
	_rig = _pair.get_node("TowerLine")
	_expect(not _rig.visible and not _rig.can_focus(), "no cable on the first trip")
	GameManager.set_story_flag(Cable.PIVOT)
	SaveSystem.save()
	await _steer(1)
	_expect(not _rig.powered() and not _rig.can_focus(), "one spindle cannot tow a skier")
	await _steer(-1)
	_expect(_rig.can_focus(), "time to take the handle even when holding left")
	_grab(true)
	await _frames(40)
	_release()
	var mini = _map.get_node("HUD/Minimap")
	mini.open_full_map()
	await _frames(4)
	var tow: Dictionary = mini.full_map._nearby.step
	_expect(get_tree().paused and _rig._held and "松手" in tow.tip and tow.has("arc")
			and (tow.arc[-1] as Vector2).is_equal_approx(_rig.to_global(_rig.kite.finish)),
			"opening the map in flight keeps the grip and follows the line to the tower")
	_grab(false)
	mini.full_map.close_map()
	await _frames(3)
	_expect(not _rig._held and not _rider.is_on_floor(), "let go in the air")
	await _land()
	_expect(_rider.is_on_floor() and _rider.hp == GameManager.player_max_hp, "a soft early landing")
	await _cuts()
	await _start_ride()
	_grab(true)
	await _frames(48)
	_expect(_rig._held, "save while in flight")
	var data := SaveSystem.read_slot(SaveSystem.active_slot)
	_grab(false)
	await _leave_hill()
	SaveSystem.apply_progress(data, true)
	await _load_hill("WindAbbey")
	await _below(ROOM)
	_rig = _pair.get_node("TowerLine")
	_expect(_rig.powered() and not _rig._held and not GameManager.has_story_flag(Cable.TOWER),
			"both spindles persist without any grip or valve action")
	await _start_ride()
	Input.action_press("brake")
	_grab(true, true)
	await _frames(75)
	_expect(_rig._held and _rig._pace < 490, "the brake trims travel speed")
	_release()
	for i in 330:
		await _frames(1)
		if not _rig._held and _rider.is_on_floor(): break
	var tower = _map.active.marks[Cable.TOWER]
	_expect(not _rig._held and _rider.is_on_floor() and tower.can_focus(), "land at the tower")
	_expect(_rider.hp == GameManager.player_max_hp and not tower.taken, "the cable bears the drop and leaves the valve alone")
	_grab(false, true)
	await _frames(10)
	_grab(true, true)
	await _frames(6)
	_grab(false, true)
	await _frames(10)
	_expect(GameManager.has_story_flag(Cable.TOWER), "turn the valve with a separate press")
	await _leave_hill()
	await _return_road(original)
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("TOWER_LINE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _steer(side: int) -> void:
	_release()
	Input.action_press("move_right" if side == 1 else "move_left")
	Input.action_press("jump")
	await _frames(4)
	Input.action_release("jump")
	for i in 115:
		await _frames(1)
		if _rider.is_on_floor(): break
	await _frames(44)
	_expect(_on(_pair._decks[int(side > 0)]) and GameManager.has_story_flag(Sails.mark(ROOM, int(side > 0))),
			"reach the windmill with direction held")


func _start_ride() -> void:
	await _on_snow(_pair._decks[0], _pair._posts[0].x)
	_expect(_rig.can_focus(), "back at the left windmill")


func _cuts() -> void:
	for action in ["pause", "turn", "warp", "hit"]:
		await _start_ride()
		_grab(true)
		await _frames(2 if action == "pause" else 39)
		_expect(_rig._held == (action != "pause"), action + " grip")
		match action:
			"pause":
				get_tree().paused = true
				await _frames(3)
				get_tree().paused = false
			"turn": Input.action_press("move_right")
			"warp": _rider.travel_rescue_passage(_rider.global_position + Vector2.LEFT * 5)
			"hit": _rider.take_damage(3, _rider.global_position + Vector2.LEFT * 40)
		await _frames(10)
		_expect(not _rig._held and _rig._catch < 0 and not GameManager.has_story_flag(Cable.TOWER),
				action + " cancels without turning the tower")
		_grab(false)
		_release()
		await _frames(98)
		GameManager.heal(999)


func _grab(down: bool, pad := false) -> void:
	_ski_input(KEY_F, down, pad)


func _input_edge(code: Key, down: bool) -> void:
	_ski_input(code, down, _using_pad)


func _return_road(original: Dictionary) -> void:
	SaveSystem.apply_progress(original, true)
	for turn in SkillManager.KEEPER_TURNS.slice(0, 2):
		SkillManager.unlock(turn)
	GameManager.set_story_flag("winter_patrol")
	GameManager.set_story_flag("abbey_vane")
	GameManager.set_story_flag(Cable.PIVOT)
	var base := SaveSystem.capture_progress().duplicate(true)
	for trial in ["low", "one", "warp", "keys", "pad", "vane"]:
		SaveSystem.apply_progress(base.duplicate(true), true)
		_using_pad = trial in ["pad", "one", "warp"]
		TrailOptions.values.input_hints = _using_pad
		if trial == "vane": GameManager.set_story_flag("well_vane_part")
		await _load_hill("WindAbbey")
		await _arrive(ROOM, 18450)
		_pair = _map.active.get_node("TwinSails")
		_rig = _pair.get_node("TowerLine")
		if trial == "low": _old_footing()
		await _east_gate(trial)
		await _leave_hill()


func _old_footing() -> void:
	var banks := 0
	for edge in _room.decks:
		if not edge.has("former_surface") or not edge.get("fast", false): continue
		banks += 1
		var bank: PackedVector2Array = edge.surface
		var old: PackedVector2Array = edge.former_surface
		for x in [bank[0].x + 52, bank[-1].x - 52]:
			var high: Vector2 = _room.origin + Land.foot(old, x) + Vector2.UP * 27
			var ground: Vector2 = _room.origin + Land.foot(_room.ground, x) + Vector2.UP * 27
			var moved: Vector2 = _map.book.settle_position(high)
			_expect(absf(moved.y + 27 - _room.origin.y - Land.foot(bank, x).y) < 5, "keep the old upper bank")
			_expect(_map.book.settle_position(ground) == ground, "keep the lower road")
	_expect(banks == 2, "recognise the two former banks")


func _east_gate(trial: String) -> void:
	var entry := 18270 if trial == "keys" else 17630
	var first := -1
	var cue := -1
	var second := -1
	var red := false
	var high := false
	var face := false
	var first_mill := false
	var post: Gate = _pair.get_node("SailPost")
	_input_edge(KEY_A, true)
	for tick in 630:
		await _frames(1)
		var at := _foot()
		if at.x < 15820 or _rig.can_focus(): break
		var line := InteractionFocus.caption.text
		if not red and line == Gate.RIM:
			red = true
			var sign := Guide.ridge(_map, _rider.global_position, true)
			_expect(post.bearing().get("kind") == "wind_reel" and "红绸" in sign.tip and not sign.has("arc"),
					"red silk at the entrance, no false crossing below the bridge")
		if trial == "low":
			_expect(line != "看接风帆", "passing the spar keeps the jump prompt")
			continue
		if first < 0 and at.x < entry:
			first = tick
			_input_edge(KEY_SPACE, true)
		if tick == first + 7 and first >= 0: _input_edge(KEY_SPACE, false)
		if trial == "warp" and first >= 0 and tick == first + 5:
			_rider.travel_rescue_passage(_room.origin + Land.foot(_room.ground, 17070) + Vector2.UP * 28)
		high = high or _on(_pair._decks[1])
		if not face and high and post.bearing().get("kind") == "bridge_mill":
			face = true
			var gap := Guide.ridge(_map, _rider.global_position, true)
			_expect(gap.get("action") == "jump" and gap.has("arc")
					and gap.arc[-1].distance_to(_pair.to_global(_pair._posts[0])) < 1, "jump to the western mill")
		if cue < 0 and "在风车旁向左跳" in line:
			cue = tick
			first_mill = GameManager.has_story_flag(Sails.mark(ROOM, 1))
		if cue >= 0 and second < 0 and trial not in ["one", "warp"] and tick - cue >= 49:
			second = tick
			_input_edge(KEY_SPACE, true)
		if second >= 0 and tick == second + 6: _input_edge(KEY_SPACE, false)
	_input_edge(KEY_SPACE, false)
	_input_edge(KEY_A, false)
	_expect(red, trial + " see the first jump")
	if trial in ["low", "warp"]:
		_expect(not high and not GameManager.has_story_flag(Sails.mark(ROOM, 1)), trial + " no east knot")
	elif trial == "one":
		_expect(first_mill and not _rig.powered(), "one stop leaves the bridge loose")
	else:
		_expect(first_mill and high and face and _rig.can_focus(), trial + " two jumps connect the line")
		_input_edge(KEY_F, true)
		await _frames(17)
		_expect(_rig._held and _rig.powered(), trial + " grip the real cable")
		_input_edge(KEY_F, false)
		await _frames(3)
	_expect(not GameManager.has_story_flag(Cable.TOWER), trial + " no automatic tower action")
