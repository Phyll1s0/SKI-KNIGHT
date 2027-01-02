extends "res://tests/RidgeRide.gd"

const Duet := preload("res://scripts/patrol/RoofDuet.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Tour := preload("res://scripts/systems/AscentGuide.gd")
var pair: Duet


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	for key in ["abbey_vane", "wind_pivot_free", "abbey_veered"]:
		GameManager.set_story_flag(key)
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("WindAbbey")
	await _start_bridge()
	_old_arch()
	# Keep the normal route on the snow. Missing a cut must leave both
	# bells unplayed and the lift usable.
	await _coast(18100, true)
	_expect(not pair._line and not pair._lit.has(true), "clear underneath")
	var goal := Tour.ridge(_map, _rider.global_position)
	_expect(goal.get("key") == "wake_bell_moving" and goal.get("boarding") == "升降台", "the ordinary lift")
	await _on_snow(_room.ground, pair.position.x + pair._beds[0].x - 63)
	await _swing(1)
	_expect(pair._lit == [true, false] and not pair._line, "blade catches only the near bell")
	await _leave_hill()
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	SaveSystem.apply_progress(saved, true)
	await _load_hill("WindAbbey")
	await _start_bridge()
	_expect(pair._lit == [true, false], "retained a single note")
	await _on_snow(_room.ground, pair.position.x + pair._beds[1].x - 64)
	await _swing(1)
	_expect(pair._line != null and not GameManager.has_story_flag("wake_bell_moving"), "no free story credit")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("WindAbbey")
	await _start_bridge()
	_expect(pair._line != null, "line returns on loading")
	await _on_snow(_room.ground, Duet.SPOOL)
	Input.action_press("jump")
	await _frames(25)
	if pair._line: _expect(pair._line._held, "a held jump takes the line")
	_release()
	await _land()
	if pair._line: _expect(not pair._line._held and _foot().x < 19000, "released jump drops to the lower path")
	await _leave_hill()
	for path in ["upper", "under", "gift"]:
		SaveSystem.apply_progress(initial.duplicate(true), true)
		if path == "gift":
			GameManager.set_story_flag(Gifts.KITE.part)
			GameManager.set_story_flag(Gifts.KITE.service)
		await _load_hill("WindAbbey")
		await _start_bridge()
		await _cross(path)
		await _leave_hill()
	for trial in [[false, false, 0], [false, true, 37], [true, true, 0], [true, false, 30]]:
		SaveSystem.apply_progress(initial.duplicate(true), true)
		TrailOptions.values.input_hints = true
		EquipmentManager.ensure_departure_goggles()
		for turn in SkillManager.KEEPER_TURNS.slice(0, 2): SkillManager.unlock(turn)
		GameManager.set_story_flag("winter_patrol")
		await _load_hill("WindAbbey")
		await _start_bridge()
		await _from_hints(trial[0], trial[1], trial[2])
		await _leave_hill()
	for failure in failures: print("ROOF_DUET_FAIL ", failure)
	if failures.is_empty(): print("ROOF_DUET_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _start_bridge() -> void:
	await _arrive("singing_roof", 14580)
	pair = _map.active.get_node("RoofDuet")


func _cross(path: String) -> void:
	var jumps := 0
	var cuts := 0
	var swing := 0
	var lifted := false
	var carried := false
	var sunlight := false
	var press := path == "upper"
	Input.action_press("move_right")
	for tick in 990:
		await get_tree().physics_frame
		var foot := _foot()
		if swing > 0:
			swing -= 1
			if swing == 0:
				Input.action_release("jump" if press else "attack")
		if press and jumps < 2 and foot.x > [14910, 15860][jumps]:
			Input.action_press("jump")
			swing = [37, 43][jumps]
			jumps += 1
		elif not press and cuts < (1 if path == "gift" else 2) and foot.x > pair.position.x + pair._beds[cuts].x - 183:
			Input.action_press("attack")
			swing = 6
			cuts += 1
		if not lifted and foot.x > Duet.SPOOL - 53:
			Input.action_press("jump")
			lifted = true
		if pair._line and pair._line._held:
			carried = true
			if path == "gift" and not Input.is_action_pressed("brake"):
				Input.action_press("brake")
			sunlight = sunlight or pair._line._hit
		if foot.x > 19600 and _rider.is_on_floor(): break
	_release()
	var target = _map.active.marks.wake_bell_moving
	_expect(pair._lit[0] and pair._lit[1] == (path != "gift"), path + " distinct bells")
	_expect(carried and sunlight == (path == "gift"), path + " control the flying line")
	_expect(_rider.is_on_floor() and absf(_rider.global_position.y - target.global_position.y) < 62 \
			and absf(_rider.global_position.x - target.global_position.x) < 200, path + " actual bell landing")
	_expect(not GameManager.has_story_flag("wake_bell_moving"), path + " still have to pull the rope")


# A tiny change in the bridge height can put a loaded slot underneath
# the lip. Preserve the upper route as well as the road below it.
func _old_arch() -> void:
	var checked := 0
	for bank in _room.decks:
		if not bank.has("former_surface") or bank.surface[0] not in [_room.sections[4].bridge[0], _room.sections[4].bridge[3]]:
			continue
		checked += 1
		var rail: PackedVector2Array = bank.surface
		var before: PackedVector2Array = bank.former_surface
		for x in [rail[0].x + 18, rail[1].x, rail[-1].x - 18]:
			var bed: Vector2 = _room.origin + Land.foot(_room.ground, x) + Vector2.UP * 26
			var old: Vector2 = _room.origin + Land.foot(before, x) + Vector2.UP * 26
			var here: Vector2 = _room.origin + Land.foot(rail, x)
			var back: Vector2 = _map.book.settle_position(old)
			_expect(_map.book.settle_position(bed) == bed, "reopening below the eaves stays below")
			_expect(back.x == old.x and absf(back.y + 28 - here.y) <= 3, "saved upper footing on bell bridge")
			_expect(bed.y + 26 - here.y > 92, "headroom under both eaves")
	_expect(checked == 2, "both old half arches")


# Play from the words actually displayed. A direction alone must never
# ring the bells below or catch the line at the end of either approach.
func _from_hints(high: bool, pad: bool, delay: int) -> void:
	var steps := [Duet.HIGH, Duet.CROSS, Duet.TAKE] if high else [Duet.LOW, Duet.LOW, Duet.TAKE]
	var heard := 0
	var start := -1
	var released := -1
	var boarding := false
	var carried := false
	var key := KEY_SPACE if high else KEY_J
	_ski_input(KEY_D, true, pad)
	for tick in 985:
		await _frames(1)
		if tick == released: _ski_input(key, false, pad)
		if start < 0 and heard < steps.size() and (heard != 1 or pair._lit[0]) \
				and InteractionFocus.caption.text == steps[heard]:
			start = tick
			var route := Tour.ridge(_map, _rider.global_position, true)
			if heard == 2:
				boarding = route.has("arc") and route.get("boarding") == pair.approach_name
			elif high and heard == 1:
				_expect(route.has("arc") and route.get("action") == "jump" and not route.has("approach"), "second jump on top")
			elif not high:
				_expect(not route.has("arc") and pair.bearing(_rider.global_position + BOOTS).get("kind") == "chime",
						"show the remaining clapper below")
		if start >= 0 and tick == start + delay:
			_ski_input(KEY_SPACE if heard == 2 else key, true, pad)
			if heard < 2: released = tick + (36 if high else 5)
			heard += 1
			start = -1
		if pair._line and pair._line._held and not carried:
			carried = true
			var mini = _map.get_node("HUD/Minimap")
			mini.open_full_map()
			await _frames(4)
			var flight: Dictionary = mini.full_map._nearby.step
			_expect(get_tree().paused and flight.has("arc") and not flight.has("approach")
					and "松开" in flight.tip, "in flight the map follows the paper dragon")
			mini.full_map.close_map()
		if _foot().x > (19562 if carried else 18500) and _rider.is_on_floor(): break
	_ski_input(KEY_D, false, pad)
	_ski_input(KEY_SPACE, false, pad)
	if not high: _ski_input(KEY_J, false, pad)
	var where := " keys " if not pad else " pad "
	_expect(heard == 3 and boarding and carried and pair._lit == [true, true], "three prompts" + where + str(delay))
	_expect(_rider.is_on_floor() and absf(_rider.global_position.y - _map.active.marks.wake_bell_moving.global_position.y) < 59 \
			and not GameManager.has_story_flag("wake_bell_moving"), "reach flag rope and still need to pull it" + where)
