extends "res://tests/SkiTraversalAudit.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Bell := preload("res://scripts/patrol/ClimbBell.gd")
const CENTER := 5200.0
const HALF := 330.0
const WEST := 4130.0
const EAST := 6510.0
const Slot := EquipmentManager.Slot
enum Line { WATER, CHIME, WALK }
var map: Circuit
var rider: CharacterBody2D
var room: Dictionary
var bell: Bell
var drop := 0.0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or GameManager.developer_mode_enabled:
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	map = preload("res://scenes/maps/ChimeFault.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	rider = map.get_node("Player")
	await _frames(8)
	room = map.book.routes.flame_basin
	await _start(CENTER)
	_expect(map.active.route.id == "flame_basin", "enter the foundry")
	rider.landed.connect(func(height: float): drop = maxf(drop, height))
	_check_layout()
	if failures.is_empty():
		await _kits()
	get_tree().current_scene = self
	map.queue_free()
	await _frames(5)
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("FLAME_BASIN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _check_layout() -> void:
	var pool := rider._underfoot() as Patch
	_expect(pool != null and pool.kind == Patch.SLUSH and pool.position.x == CENTER and
			pool.half_width == HALF, "ride the original 660 px return-water trench")
	var anchors := {
		"molten_gold": Vector2(9375, 821.66),
		"trail_flame_basin_0": Vector2(6995, 920),
		"trail_flame_basin_1": Vector2(15145, 920),
	}
	for point in room.stops:
		if anchors.has(point.flag) and point.place.distance_to(anchors[point.flag]) < 1.0:
			anchors.erase(point.flag)
	_expect(anchors.is_empty(), "keep the casting station and both patrols")
	var flags := []
	for action in map.active.activities:
		if action.kind == "flag":
			flags.append(action.pos.x)
		if action.kind == "rise" and action.pos.x < EAST:
			bell = action.obj
			_expect(map.active._headroom(action.pos) > 100, "keep the bell clear of the painted soffit")
	_expect(flags == [4439.0, 6311.0], "both approach pennants")
	_expect(bell != null and bell.position.x == 5675, "climb bell at the eastern spillway")


func _kits() -> void:
	_expect(rider.max_ski_speed == 580 and not SkillManager.can_brake_on_ice(), "start on the first skis")
	var bare := await _pair("bare", Line.WATER)
	var bell_run := await _pair("bare", Line.CHIME)
	await _pair("bare", Line.WALK)
	await _pair("early", Line.WALK, -64)
	await _pair("late", Line.WALK, 64)
	GameManager.set_story_flag("refit_wax_2")
	var wax := await _pair("wax", Line.WATER)
	await _pair("wax", Line.WALK)
	GameManager.set_story_flag("refit_wax_2", false)
	EquipmentManager.equip(Slot.SUIT)
	GameManager.set_story_flag("refit_lining_2")
	var suit := await _pair("lining", Line.WATER)
	await _pair("lining", Line.WALK)
	for i in 2:
		_expect(absf(bare[i].entry - 580) < 1 and absf(bare[i].exit - 400) < 6, "carry speed through shallow water")
		_expect(bell_run[i].ticks < bare[i].ticks - 20, "a well-timed strike carries the climb")
		_expect(absf(wax[i].entry - bare[i].entry) < 1 and wax[i].exit > bare[i].exit + 44
				and wax[i].thaw == bare[i].thaw, "wax protects momentum, not the recovery")
		_expect(absf(suit[i].exit - bare[i].exit) < 5 and suit[i].thaw == 0 and bare[i].thaw == 1
				and suit[i].recovery > bare[i].recovery + 35, "lining helps only after leaving the water")
	EquipmentManager.equip(Slot.SNOWBOARD)
	GameManager.set_story_flag("refit_wax_4")
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	_expect(rider.max_ski_speed == 850, "upgraded skis")
	var fast := await _pair("full", Line.WATER)
	var cut := await _pair("full", Line.CHIME)
	var dry := await _pair("full", Line.WALK)
	for i in 2:
		_expect(fast[i].entry >= 845 and fast[i].exit > 750, "skim with the faster pair")
		_expect(cut[i].ticks < dry[i].ticks, "a clean cut rewards the fast low line")


func _start(x: float) -> void:
	Input.action_press("brake")
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, x) + Vector2.UP * 26)
	await _frames(10)
	_expect(rider.is_on_floor() and rider.velocity.x == 0.0, "start on the snow at " + str(x))
	Input.action_release("brake")


# Only the initial setup places the rider. Brake on the far bank and use
# the actual stopping point, not a matching fixture, for the return trip.
func _pair(kit: String, line: int, offset := 0.0) -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	await _start(WEST)
	for way: int in [1, -1]:
		runs.append(await _ride(kit, way, line, offset))
		Input.action_press("brake")
		for tick in 60:
			await _frames(1)
			if rider.is_on_floor() and rider.velocity.x == 0: break
		Input.action_release("brake")
		_expect(rider.is_on_floor() and rider.velocity.x == 0, "brake to a real stop on the far bank")
	return runs


func _ride(kit: String, way: int, line: int, offset: float) -> Dictionary:
	var key := "move_right" if way > 0 else "move_left"
	var goal := EAST if way > 0 else WEST
	var jump_at := (4439.0 if way > 0 else 6311.0) + way * offset
	var hp := GameManager.player_hp
	var entry := 0.0
	var exit := 0.0
	var thaw := 0.0
	var recovery := 0.0
	var last_wet := -1
	var deck := 0.0
	var above := false
	var jumped := false
	var attacked := false
	var carried := false
	var ticks := 0
	drop = 0
	Input.action_press(key)
	while ticks < 750:
		var x: float = rider.global_position.x - room.origin.x
		if (x - goal) * way >= 0: break
		if line == Line.WALK and not jumped and (x - jump_at) * way >= 0:
			Input.action_press("jump")
			jumped = true
		if line == Line.CHIME and not attacked and (bell.position.x - x) * way < 105:
			Input.action_press("attack")
			attacked = true
		var before := rider.velocity.x * way
		await _frames(1)
		ticks += 1
		var sole: Vector2 = rider.global_position - room.origin + Vector2.DOWN * 24
		var speed := rider.velocity.x * way
		if rider.snow_contact.surface == Patch.SLUSH:
			if last_wet < 0: entry = before
			last_wet = ticks
			exit = speed
			thaw = rider.snow_contact.wet
		elif last_wet > 0 and ticks - last_wet == 8:
			recovery = speed
		if rider.is_on_floor() and Land.foot(room.ground, sole.x).y - sole.y > 75:
			deck += absf(sole.x - x)
			above = above or absf(sole.x - CENTER) < 16
		carried = carried or bell.is_physics_processing()
		if rider._is_dead: break
	for action in [key, "attack", "jump"]:
		Input.action_release(action)
	var tag := "%s %s %d" % [kit, Line.keys()[line], way]
	print("BASIN ", tag, " ticks=", ticks, " wet=", [entry, exit, thaw, recovery],
			" deck=", deck, " drop=", drop, " ring=", carried)
	_expect(ticks < 750 and rider.is_on_floor(), "reach the opposite bank " + tag)
	_expect(hp == GameManager.player_hp and drop < rider.fall_damage_height_threshold, "safe landings " + tag)
	if line == Line.WALK:
		_expect(above and deck > 650 and last_wet < 0, "ski a dry deck " + tag)
	else:
		_expect(entry > 0 and exit > 0 and deck == 0, "skim water " + tag)
	_expect(carried == (line == Line.CHIME), "strike the climb bell deliberately " + tag)
	return {"ticks": ticks, "entry": entry, "exit": exit, "thaw": thaw, "recovery": recovery}
