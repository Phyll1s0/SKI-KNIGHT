extends "res://tests/SpineWeaveAudit.gd"

# A single camp berth per trial, then only live inputs. Record the first
# layer touched so a lucky recovery in the valley cannot hide a missed step.
const Lune := preload("res://scripts/patrol/LuneBook.gd")
const Buttons := preload("res://tests/HomecomingAudit.gd").BUTTONS
const Strip := preload("res://scripts/patrol/SnowPatch.gd")
const STOPS := {"direct":0, "centre":136, "early":184, "near":88, "turn":48}
const PLAN := {"return_glow":-1, "crossbeam":1}
var _baseline := OS.get_cmdline_user_args().has("baseline")
var _pad := OS.get_cmdline_user_args().has("controller")
var _seed := {}
var _drop := -1.0
var _rides := 0
var _climbs := 0
var _events := 0


func _key(key: Key, down: bool) -> void:
	if _pad:
		var event := InputEventJoypadButton.new()
		event.button_index = Buttons[key]
		event.pressed = down
		Input.parse_input_event(event)
	else:
		super._key(key, down)
	_events += 1


func _isolated() -> bool:
	var profile := OS.get_user_data_dir().get_file()
	if not profile.begins_with("Skiknight-Campaign-QA-") or profile == "Skiknight-Campaign-QA-" \
			or DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or Engine.physics_ticks_per_second != 60:
		return false
	for index in range(1, SaveSystem.SLOT_COUNT + 1):
		if FileAccess.file_exists(SaveSystem.slot_path(index)):
			return false
	return get_tree().current_scene == self and not SaveSystem.has_save()


func _run() -> void:
	if not _isolated():
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	_seed = SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	var book := Lune.new()
	for room in book.routes.values():
		_expect(room.has("snow_fan") == (not _baseline and PLAN.has(room.id)), "wrong fan " + room.id)
	for id in PLAN:
		var room: Dictionary = book.routes[id]
		for cap in [580, 700, 730, 850]:
			for line in STOPS:
				if line != "direct" and cap != 850:
					continue
				await _ride(room, cap, line)
			if not _baseline and cap in [700, 850]:
				# Brake on each of the final two grounded ticks after
				# passing the first cut, then set off again from rest.
				await _ride(room, cap, "late", 14 if cap == 850 else 15)
				await _ride(room, cap, "last", 15 if cap == 850 else 16)
		if not _baseline:
			await _wind_checks(room)
	_hold([])
	if not _baseline:
		_expect(_climbs == 16, "missing ascent or shelf check")
		print("FAN_TURNS ", _climbs)
	print("FAN_TOTAL ", JSON.stringify({"controller":_pad, "baseline":_baseline, "rides":_rides, "inputs":_events, "errors":failures}))
	for problem in failures:
		push_error(problem)
	if _rides == (16 if _baseline else 24) and _events > 0 and failures.is_empty():
		print("MOON_FAN_AUDIT_OK")
		get_tree().quit(0)
	else:
		get_tree().quit(1)


func _loadout(cap: int) -> void:
	_hold([])
	SaveSystem.apply_progress(_seed.duplicate(true))
	if cap in [700, 850]:
		SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	if cap == 850:
		SkillManager.unlock(SkillManager.Skill.CARVING)
	if cap in [730, 850]:
		EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	EquipmentManager.equip(EquipmentManager.Slot.HELMET, 1)


func _aligned(p: Vector2, rail: PackedVector2Array) -> bool:
	if rail.is_empty():
		return false
	var x := clampf(p.x, rail[0].x, rail[-1].x)
	return absf(p.x - x) <= 16 and absf(Book.Land.foot(rail, x).y - p.y) < 10


func _rail_at(room: Dictionary, p: Vector2) -> PackedVector2Array:
	for deck in room.decks:
		if _aligned(p, deck.surface):
			return deck.surface
	return PackedVector2Array()


func _landed(descent: float) -> void:
	_drop = snappedf(descent, 0.001)


func _ride(room: Dictionary, cap: int, line: String, delay := 0) -> void:
	label = "%s/%s/%s" % [room.id, cap, line]
	var way: int = PLAN[room.id]
	var source: Vector2 = room.ports.filter(func(p): return p.target == "drift_quiet")[0].place if way < 0 \
			else room.stops.filter(func(s): return s.flag == "star_station")[0].place
	var top := _rail_at(room, source)
	if top.is_empty():
		_miss("upper rail missing under door or letter")
		return
	var lip := top[0 if way < 0 else -1]
	var mid := _rail_at(room, lip + Vector2(315 * way, 232))
	var outer: PackedVector2Array = room.get("snow_fan", {}).get("outer", PackedVector2Array())
	if mid.is_empty() or (not _baseline and outer.is_empty()):
		_miss("missing receiving ledge")
		return
	_loadout(cap)
	if delay:
		SkillManager.unlock(SkillManager.Skill.CARVING)
	if way < 0:
		GameManager.set_story_flag("earthshine")
	var start := source.x + (11.5 if way > 0 else 0.0)
	if not await _camp("MoonTraverse", room, start, top):
		return
	_hold([KEY_S])
	await _frames(15)
	for tick in 132:
		if rider._invincible_timer <= 0:
			break
		await _frames(1)
	if rider._invincible_timer > 0 or rider.trail_speed() != cap:
		_miss("wrong gear or protected")
		return
	var hill = rider.get_parent().active
	var report := {"id":label, "falls":[], "takeoffs":[], "stops":[], "layers":[], "powder_ticks":0}
	if not _baseline:
		var marks := hill.get_node_or_null("BrakeMarks") as Node2D
		if not marks or not marks.visible or absf((lip.x - marks.position.x) * way - 128) > 1:
			_miss("missing brake cuts")
			return
		_expect(marks.get_child_count() == 0 and marks.z_index == -2
				and marks.position.distance_to(Book.Land.foot(top, marks.position.x)) < 0.1,
				label + " floating or interactive cuts")
		if line == "direct" and cap == 580:
			_check_banks(hill, room, mid, outer)
		var pixels := hill.get_global_transform_with_canvas() as Transform2D
		var pin := pixels * marks.position
		report.mark = [pin.x, pin.y]
		_expect(get_viewport().get_visible_rect().grow(-20).has_point(pin), label + " marks out of view")
	var hp := GameManager.player_hp
	var previous := ""
	var last := []
	var phase := "run" if line == "direct" else "approach"
	var brake_at := -1
	var until := -1
	var command := 0
	var frame := Engine.get_physics_frames()
	_drop = -1
	rider.landed.connect(_landed)
	for t in 481:
		if t:
			await _frames(1)
		if GameManager.current_room_id != room.id or rider._is_dead or get_tree().paused \
				or Engine.get_physics_frames() != frame + t or not rider.is_physics_processing() \
				or Input.get_axis("move_left","move_right") != command or Input.is_action_pressed("brake") != (command == 0):
			_miss("lost input or wrong room")
			return
		var foot: Vector2 = rider.global_position + BOOTS - room.origin
		var layer := "air"
		if rider.is_on_floor():
			if _aligned(foot, top): layer = "top"
			elif _aligned(foot, mid): layer = "mid"
			elif _aligned(foot, outer): layer = "outer"
			elif _aligned(foot, room.ground): layer = "low"
			else:
				_miss("uncatalogued contact")
				return
			var patch = rider._underfoot()
			if patch and patch.kind == Strip.POWDER and patch.bed == outer:
				report.powder_ticks += 1
				_expect(layer == "outer", label + " leaked powder")
		var here := [t, snappedf(foot.x, 0.001), snappedf(foot.y, 0.001), snappedf(rider.velocity.x, 0.001)]
		if previous != layer:
			if layer == "air": report.takeoffs.append(last)
			if previous == "air":
				report.falls.append(here + [_drop])
				_expect(_drop >= 0, label + " missing landing signal")
			previous = layer
			report.layers.append(layer)
		_drop = -1
		last = here
		var remaining := (lip.x - foot.x) * way
		if phase == "approach" and brake_at < 0 and remaining <= (188 if delay else STOPS[line]):
			brake_at = t + delay
		if phase == "approach" and t == brake_at:
			if delay:
				_expect(layer == "top" and absf(remaining) < 16, label + " missed rim")
			phase = "rest"
			until = t + 18
		elif phase in ["rest", "reset"] and t == until:
			report.stops.append(snappedf(remaining, 0.01))
			_expect(layer == "top" and absf(rider.velocity.x) < 1, label + " did not brake")
			phase = "back" if line == "turn" and phase == "rest" else "run"
		elif phase == "back" and remaining >= STOPS.centre:
			phase = "reset"
			until = t + 18
		elif phase == "run" and layer == "low":
			phase = "finish"
			until = t + 18
		elif phase == "finish" and t >= until:
			report.loss = hp - GameManager.player_hp
			_check_ride(report, cap, line)
			return
		command = way if phase in ["approach", "run"] else (-way if phase == "back" else 0)
		_hold([KEY_S if not command else (KEY_D if command > 0 else KEY_A)])
	_miss("never reached valley")


# The lip of the powder bank overlaps the old short turn when viewed from
# above. Check every knot in the common interval, including both endpoints.
func _check_banks(hill, room: Dictionary, mid: PackedVector2Array, outer: PackedVector2Array) -> void:
	var fan: Dictionary = room.snow_fan
	var inner := mid[0 if fan.way > 0 else -1]
	var shaft := hill.get_node("Thermal") as Area2D
	var column := shaft.get_node("CollisionShape2D").shape as RectangleShape2D
	var room_left: float = (inner.x - shaft.position.x) * fan.way - column.size.x * 0.5
	_expect(room_left >= 1.9 and room_left <= 2.1, label + " shaft clearance")
	var lo := maxf(mid[0].x, outer[0].x)
	var hi := minf(mid[-1].x, outer[-1].x)
	_expect(lo < hi, label + " no overlap between fast and slow lines")
	for knot: Vector2 in mid + outer:
		if knot.x < lo or knot.x > hi:
			continue
		var gap := Book.Land.foot(mid, knot.x).y - Book.Land.foot(outer, knot.x).y
		_expect(gap > 74.0, label + " insufficient clearance above the short turn")
	var floor_shape := hill.get_node("Snowline").get_child(0) as CollisionPolygon2D
	_expect(floor_shape.polygon == Book.Land.bedrock(room.ground), label + " changed valley")
	var strips := 0
	for patch in rider.snow_patches:
		if patch.bed != outer:
			continue
		strips += 1
		_expect(patch.kind == Strip.POWDER and patch.engaged
				and absf(patch.position.x - patch.half_width - outer[0].x - 22) < 0.1
				and absf(outer[-1].x - patch.position.x - patch.half_width - 22) < 0.1,
				label + " wrong powder extent")
	_expect(strips == 1, label + " missing or duplicate powder")


func _check_ride(report: Dictionary, cap: int, line: String) -> void:
	var direct := line == "direct" and cap > 580
	var expected: Array = ["top", "air", "outer" if direct else "mid", "air", "low"]
	if _baseline and direct:
		expected = ["top", "air", "low"]
	_expect(report.layers == expected, label + " route " + str(report.layers))
	if _baseline and direct:
		_expect(report.loss > 0, label + " did not reproduce a fall")
	else:
		_expect(report.loss == 0 and report.falls.all(func(f): return f[4] < 300), label + " damage")
	if direct and not _baseline:
		_expect(report.powder_ticks > 5 and report.takeoffs.size() == 2 and \
				absf(report.takeoffs[1][3]) < absf(report.falls[0][3]) - 45.0, label + " no deceleration")
	else:
		_expect(report.powder_ticks == 0, label + " powder touched short turn")
	_rides += 1
	print("FAN_RIDE ", JSON.stringify(report))


# Share the same physical shelves as the descent. Start on snow, then
# steer only once the ski tips clear the return lip.
func _wind_checks(room: Dictionary) -> void:
	var fan: Dictionary = room.snow_fan
	var lip: Vector2 = fan.lip
	var way: int = fan.way
	var inward := KEY_A if way > 0 else KEY_D
	var last := "closed" if room.id == "return_glow" else "center"
	for mode in ["near", "turn", "late", "hold", "brake", last, "rim", "rim_inner"]:
		_loadout(850 if mode in ["near", "late"] else 580)
		label = room.id + " " + mode
		var above: bool = mode in ["rim", "rim_inner"]
		var inlet: Vector2 = fan.inlet
		var start := inlet.x + way * (-76 if mode == "near" else 76)
		if mode == "center":
			start = inlet.x
		elif above:
			start = lip.x - way * (24 if mode == "rim_inner" else 0)
		var locked: bool = mode == "closed"
		if room.id == "return_glow":
			GameManager.set_story_flag("earthshine", not locked)
		if not await _camp("MoonTraverse", room, start, fan.shelf if above else room.ground):
			return
		await _frames(20)
		for n in 135:
			if rider._invincible_timer <= 0:
				break
			await _frames(1)
		var wind = rider.get_parent().active.get_node("Thermal")
		_expect(wind.is_physics_processing() != locked and rider._invincible_timer <= 0, label + " setup")
		var origin: Vector2 = rider.global_position + BOOTS - room.origin
		var hp := GameManager.player_hp
		var peak := 0.0
		var turn := -1
		var landed := false
		var top: bool = not (locked or mode == "brake")
		var target: PackedVector2Array = fan.shelf if top else room.ground
		_hold([KEY_SPACE])
		for tick in 240:
			await _frames(1)
			if not is_instance_valid(rider) or rider._is_dead or GameManager.current_room_id != room.id:
				_miss("left the shaft")
				return
			var foot: Vector2 = rider.global_position + BOOTS - room.origin
			peak = maxf(peak, origin.y - foot.y)
			if peak > 1.0 and rider.is_on_floor():
				landed = _aligned(foot, target)
				break
			if above or locked:
				_hold([])
			elif mode == "brake":
				if peak > 102.0:
					_hold([KEY_S])
			elif foot.y <= lip.y - 6.0:
				if turn < 0:
					turn = tick
				var held: bool = mode == "hold" or (mode == "late" and tick < turn + 12)
				_hold([KEY_SPACE, inward] if held else [inward])
		_hold([KEY_S])
		await _frames(20)
		var rest: Vector2 = rider.global_position + BOOTS - room.origin
		_expect(landed and _aligned(rest, target) and rider.is_on_floor()
				and GameManager.player_hp == hp, label + " wrong floor or injury")
		if above or locked:
			_expect(peak > 20.0 and peak < 80.0, label + " borrowed the wind")
		elif top:
			_expect(turn >= 0 and peak + lip.y - origin.y < 205.0, label + " overshot the turn")
		else:
			_expect(peak < 180.0, label + " brake ignored")
		_climbs += 1
