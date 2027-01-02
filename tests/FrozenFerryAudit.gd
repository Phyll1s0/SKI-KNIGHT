extends "res://tests/SkiTraversalAudit.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Ferry := preload("res://scripts/patrol/FrozenFerry.gd")
const Ice := preload("res://scripts/patrol/ThinIce.gd")
const Knot := preload("res://scripts/patrol/FrozenFerryKnot.gd")
const SWORD := EquipmentManager.Slot.SWORD
const BOARD := EquipmentManager.Slot.SNOWBOARD
var map: Circuit
var rider: CharacterBody2D
var room: Dictionary
var ferry: Ferry
var bank: PackedVector2Array
var panes: Array[Ice] = []
var contacts: Array[float] = []
var crossings: Array[int] = []
var breaks := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	map = preload("res://scenes/maps/RimeWorks.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	rider = map.get_node("Player")
	await _frames(8)
	await _enter("narrows")
	_expect(panes.size() == 2 and panes[0].span == 200 and panes[1].span == 240 and (
		panes[1].position.x - panes[0].position.x == 580), "two panes with a 380 px stop")
	for way in [1, -1]:
		StoryLogManager.snow_notes.pages.clear()
		await _preview(way)
		var low := await _run_line(way, false)
		_expect(not StoryLogManager.snow_notes.pages.has("thin_ice"), "no discovery from below")
		var high := await _run_line(way, true)
		var page: Dictionary = StoryLogManager.snow_notes.pages.get("thin_ice", {})
		_expect(page.get("events", []) == ["crossed"] and page.get("site") == room.name, "ferry postscript")
		print("FERRY SAVED dir=", way, " seconds=", (low - high) / 60.0)
		_expect(low - high >= 6 * 60 and low - high <= 10 * 60, "six to ten seconds saved")
		await _fall(way)
		await _leap(way)
		await _fall(way, true)
		await _fall(way, true, true)
		await _retreat(way)
	await _start(bank, ferry.knot.position.x - 60)
	rider.face_passage_exit(false)
	await _swing()
	_expect(ferry.knot.remaining == 3 and not GameManager.has_story_flag(Ferry.PLANK_FLAG),
			"one standing cut leaves the line tied")
	await _door("watch_jetty")
	var tied := SaveSystem.read_slot(SaveSystem.active_slot)
	await _door("narrows")
	_observe()
	_expect(ferry.knot.remaining == Knot.THICK and panes.size() == 2,
			"a partly cut knot is still tied on return, even with a crossing note")
	await _stationary_cut()
	_expect(SaveSystem.read_slot(SaveSystem.active_slot).story_flags.get(Ferry.PLANK_FLAG, false),
		"keep the severed rope before leaving the harbour")
	StoryLogManager.snow_notes.pages.clear()
	await _door("watch_jetty")
	var released := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(not tied.story_flags.has(Ferry.PLANK_FLAG) and released.story_flags.get(Ferry.PLANK_FLAG, false),
			"only a severed rope is remembered by the harbour checkpoint")
	await _door("narrows")
	_observe()
	_check_plank()
	for way in [1, -1]:
		await _run_line(way, true)
	await _enter("moor_line")
	_clearance()
	for way in [1, -1]:
		await _preview(way)
		var low := await _run_line(way, false)
		var high := await _run_line(way, true)
		_expect(high < low, "the single sheet pays off from either bank")
		await _fall(way)
		await _fall(way, true)
	SaveSystem.apply_progress(tied, true)
	await _enter("narrows")
	_expect(ferry.knot != null and panes.size() == 2, "reload before the cut")
	await _enter("moor_line")
	SaveSystem.apply_progress(released, true)
	await _enter("narrows")
	_check_plank()
	await _enter("moor_line")
	SaveSystem.apply_progress(tied, true)
	await _enter("narrows")
	await _fittings()
	await _kits()
	get_tree().current_scene = self
	map.queue_free()
	await _frames(5)
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("FROZEN_FERRY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _enter(id: String) -> void:
	room = map.book.routes[id]
	bank = room.sections[0 if id == "narrows" else 2].bridge
	await _start(room.ground, bank[0].x - 320)
	_observe()


func _door(target: String) -> void:
	var gate := map.active.gates[target] as Node2D
	if not gate.can_focus():
		rider.travel_rescue_passage(gate.global_position + Vector2.UP * 26)
		await _frames(9)
	_expect(gate.can_focus() and not gate.locked(), "open passage to " + target)
	gate.use_focused()
	for tick in 180:
		await get_tree().physics_frame
		if map.active.route.id == target and not rider.is_traversing_depth() and map._pending_berth == map.Berth.NONE:
			return
	_expect(false, "did not settle through the door to " + target)


func _observe() -> void:
	ferry = map.active.get_node("FrozenFerry")
	panes.clear()
	for child in ferry.get_children():
		if child is Ice:
			panes.append(child)
			child.load_started.connect(func(_p): contacts.append(absf(rider.velocity.x)))
			child.crossed.connect(func(way): crossings.append(way))
			child.collapsed.connect(func(_p): breaks += 1)
	_expect(map.active.route.id == room.id and not panes.is_empty(), "missing " + room.id)


func _check_plank() -> void:
	_mapped_floor(map, room.id, ferry.gangway.to_global(Vector2.RIGHT * 100), true, "solid return plank")
	var deck := ferry.gangway.find_children("*", "CollisionPolygon2D", false, false)
	_expect(ferry.knot == null and panes.size() == 1 and panes[0].position.x > ferry.gangway.position.x + 500
			and is_zero_approx(ferry.gangway.rotation) and deck.size() == 1
			and ferry._timber.region_rect == Ferry.Art.PLANK and ferry._tackle.is_empty(),
			"return to a single solid plank and an independent east pane")
	_expect(not StoryLogManager.snow_notes.pages.has("thin_ice"), "plank does not depend on the postscript")


func _preview(way: int) -> void:
	var toe := bank[0 if way > 0 else -1].x
	var sample := ferry.get_node("WestSample" if way > 0 else "EastSample") as Sprite2D
	var snow := Land.foot(room.ground, sample.position.x)
	_expect(sample.region_rect == Ferry.Art.FLOE and sample.is_visible_in_tree() and sample.z_index < 0
			and absf(snow.y - sample.position.y) <= 12, "broken sample on approach snow")
	# Frame the decision 0.65 s before the short jump, allowing another
	# 130 px for camera lag. No speed overrides or actual ice contact here.
	for speed in [580, 850]:
		await _start(room.ground, toe - way * (113 + 0.65 * speed + 130))
		map._adjust_view()
		var bounds := sample.get_global_transform_with_canvas() * sample.get_rect()
		_expect(sample.get_viewport_rect().encloses(bounds) and bounds.position.y > 100,
				"%s sample out of frame dir=%d speed=%d rect=%s" % [room.id, way, speed, bounds])


func _clearance() -> void:
	# Every minimum of two piecewise linear paths lies at a vertex of either path.
	var gap := INF
	for point in bank + room.ground:
		if point.x >= bank[0].x and point.x <= bank[-1].x:
			gap = minf(gap, Land.foot(room.ground, point.x).y - Land.foot(bank, point.x).y)
	print("FERRY CLEARANCE ", room.id, " px=", gap)
	_expect(gap >= 64, "both weir shoulders clear the low road")


func _start(profile: PackedVector2Array, x: float) -> void:
	rider.travel_rescue_passage(room.origin + Land.foot(profile, x) + Vector2.UP * 26)
	await _frames(9)
	_expect(rider.is_on_floor(), "setup on " + room.id)
	contacts.clear()
	crossings.clear()
	breaks = 0


func _foot() -> Vector2:
	return rider.global_position - room.origin + Vector2.DOWN * 24


func _key(way: int) -> String:
	return "move_right" if way > 0 else "move_left"


func _run_line(way: int, high: bool, cut := false, long_jump := false) -> int:
	var start := bank[0 if way == 1 else -1].x
	var finish := bank[-1 if way == 1 else 0].x + 210 * way
	await _start(room.ground, start - 680 * way)
	var hp: int = rider.hp
	var jump := -1
	var strike := -1
	var ticks := 0
	Input.action_press(_key(way))
	for i in 960:
		if (_foot().x - finish) * way > 0:
			break
		if high and jump == -1 and (start - _foot().x) * way < 113 and rider.is_on_floor():
			Input.action_press("jump")
			jump = i
		if jump >= 0 and i == jump + (19 if long_jump else 9):
			Input.action_release("jump")
		if cut and strike == -1 and (ferry.knot.position.x - _foot().x) * way < 150:
			strike = i
			Input.action_press("attack")
		if strike >= 0 and i == strike + 3:
			Input.action_release("attack")
		await get_tree().physics_frame
		ticks += 1
	Input.action_release("jump")
	Input.action_release("attack")
	Input.action_release(_key(way))
	var label := "%s dir=%d upper=%s" % [room.id, way, high]
	print("FERRY ", label, " ticks=", ticks, " seam=", contacts, " crosses=", crossings)
	_expect(ticks < 960 and rider.hp == hp and breaks == 0, "finish without damage " + label)
	var expected := panes.size() if high else 0
	if cut:
		_expect(ferry.knot.remaining == 0 and is_zero_approx(ferry.gangway.rotation), "one sliding cut")
		if way < 0:
			expected -= 1 # Return on the newly landed plank.
	_expect(contacts.size() == expected and crossings.count(way) == expected - int(long_jump),
			"true contact " + label)
	return ticks


func _fall(way: int, climb_back := false, from_island := false) -> void:
	var pane := panes[0 if (way > 0) != from_island else -1]
	var edge := pane.position.x + (pane.span if way < 0 else 0.0)
	await _start(bank, edge - 54 * way)
	var hp: int = rider.hp
	var label := "%s collapse dir=%d from_island=%s" % [room.id, way, from_island]
	var stages: Array[int] = []
	var changes: Array[int] = []
	var time := 0
	Input.action_press(_key(way), 0.32)
	for i in 190:
		if (_foot().x - edge) * way > 68:
			Input.action_release(_key(way))
			Input.action_press("brake")
		if not contacts.is_empty():
			time += 1
			if stages.is_empty() or pane.phase != stages.back():
				stages.append(pane.phase)
				changes.append(time)
		if pane.phase == Ice.Phase.OPEN:
			break
		await get_tree().physics_frame
	Input.action_release(_key(way))
	Input.action_release("brake")
	print("FERRY ", label, " stages=", stages, " frames=", changes)
	_expect(stages == [Ice.Phase.CLEAR, Ice.Phase.WHITE, Ice.Phase.CRACKED, Ice.Phase.OPEN]
			and changes == [1, 17, 30, 45] and breaks == 1, "staged pressure " + label)
	for other in panes:
		if other != pane:
			_expect(other.phase == Ice.Phase.CLEAR, "local pressure " + label)
	await _frames(54)
	for surface in panes:
		_mapped_floor(map, room.id, surface.to_global(Vector2.RIGHT * surface.span * 0.5),
				surface != pane, "independent ice " + label)
	_mapped_floor(map, room.id, room.origin + Land.foot(room.ground, _foot().x), true, "catch " + label)
	var facets := pane._skin.get_node("Facets") as Sprite2D
	_expect(is_zero_approx(facets.self_modulate.a), "no glass over open water " + label)
	_expect(rider.is_on_floor() and absf(_foot().y - Land.foot(room.ground, _foot().x).y) <= 2.0
			and rider.hp == hp and crossings.is_empty(), "lower timber " + label)
	if climb_back:
		await _frames(78)
		Input.action_press("jump")
		await _frames(14)
		var through := _foot().y - pane.position.y
		_expect(through > 0 and through < 48 and pane.collision.disabled and contacts.size() == 1,
				"ice waits until both boots clear the hole " + label)
		await _frames(22)
		Input.action_release("jump")
		_expect(_foot().y < pane.position.y and pane.phase == Ice.Phase.CLEAR
				and contacts.size() == 1, "no pressure in midair " + label)
		await _frames(20)
		_expect(rider.is_on_floor() and contacts.size() == 2 and crossings.is_empty() and facets.self_modulate.a > 0,
				"land back on the fresh sheet " + label)
		if not from_island:
			Input.action_press(_key(-way))
			await _frames(41)
			Input.action_release(_key(-way))
			_expect((edge - _foot().x) * way > 0 and rider.hp == hp and crossings.is_empty(),
					"leaving mid-sheet is not a crossing " + label)
			return
		# Stop on the same refrozen sheet again, without resetting the rider.
		for tick in 46:
			if pane.phase == Ice.Phase.OPEN:
				break
			await get_tree().physics_frame
		_expect(breaks == 2 and pane.phase == Ice.Phase.OPEN, "second collapse " + label)
		await _frames(54)
		_expect(rider.is_on_floor() and rider.hp == hp, "second safe landing " + label)
	Input.action_press(_key(way))
	var elapsed := 54
	for i in 546:
		if (_foot().x - bank[-1 if way > 0 else 0].x) * way > 60:
			break
		await get_tree().physics_frame
		elapsed += 1
	Input.action_release(_key(way))
	print("FERRY RECOVERY dir=", way, " seconds=", elapsed / 60.0)
	_expect(pane.phase == Ice.Phase.CLEAR and not pane.collision.disabled, "refreeze " + label)
	_mapped_floor(map, room.id, pane.to_global(Vector2.RIGHT * pane.span * 0.5), true, "refreeze " + label)
	_expect((_foot().x - bank[-1 if way > 0 else 0].x) * way > 60 and contacts.size() == breaks
			and rider.hp == hp and crossings.is_empty(), "recover in ten seconds " + label)


func _swing() -> void:
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	await _frames(35)


func _stationary_cut() -> void:
	var target := ferry.knot.position.x
	var seat := panes[0].position.x + panes[0].span * 0.5
	await _start(bank, target - 60)
	var flags := GameManager.story_flags.duplicate()
	_expect(ferry._timber.region_rect == Ferry.Art.UNDERSIDE and ferry.gangway.rotation < -1.0
			and ferry.gangway.find_children("*", "CollisionPolygon2D", false, false).is_empty(),
			"raised timber has no skiable lip")
	rider.face_passage_exit(true)
	await _swing()
	_expect(ferry.knot.remaining == Knot.THICK, "no backward hit")
	rider.face_passage_exit(false)
	for value in [3, 1, 0]:
		await _swing()
		_expect(ferry.knot.remaining == value, "one decrement per real swing")
		var deck := ferry.gangway.find_children("*", "CollisionPolygon2D", false, false)
		_expect(deck.size() == int(value == 0) and (ferry._timber.region_rect == Ferry.Art.PLANK) == (value == 0),
				"snow edge and physical plank release together")
	flags[Ferry.PLANK_FLAG] = true
	_expect(GameManager.story_flags == flags, "only the ferry changes on environmental hits")
	await _start(bank, seat)
	await _frames(75)
	_expect(rider.is_on_floor() and absf(_foot().y - ferry.gangway.position.y) < 2
			and contacts.is_empty(), "plank holds a stopped rider")
	await _start(room.ground, seat)
	Input.action_press("jump")
	await _frames(36)
	Input.action_release("jump")
	await _frames(40)
	_expect(rider.is_on_floor() and absf(_foot().y - ferry.gangway.position.y) < 2
			and contacts.is_empty(), "return from below on the lowered plank")


# One clean jump from the bank to the thick stop must not count as loading
# the sheet, even when an arc passes through the original sensor height.
func _leap(way: int) -> void:
	var pane := panes[0 if way > 0 else -1]
	var edge := pane.position.x + (pane.span if way < 0 else 0.0)
	await _start(bank, edge - 224 * way)
	var leap := -1
	var landed := false
	Input.action_press(_key(way))
	for i in 165:
		if leap < 0 and (edge - _foot().x) * way < 54:
			Input.action_press("jump")
			leap = i
		if leap >= 0 and i == leap + 13:
			Input.action_release("jump")
		if leap >= 0 and i > leap + 5 and rider.is_on_floor():
			landed = rider._underfoot() != null and rider._underfoot().kind == Ferry.Patch.ICE
			break
		await get_tree().physics_frame
	Input.action_release(_key(way))
	Input.action_release("jump")
	_expect(landed and contacts.is_empty() and crossings.is_empty(), "skip to island dir=%d" % way)


func _fittings() -> void:
	var pane := panes[0]
	var lip := pane.position.x
	await _start(bank, lip - 58)
	map._adjust_view()
	EquipmentManager.unequip(EquipmentManager.Slot.GOGGLES)
	await _frames(4)
	_expect(pane._skin.glint == 0, "no extra contrast without glasses")
	EquipmentManager.equip(EquipmentManager.Slot.GOGGLES)
	for rank in 3:
		if rank:
			GameManager.set_story_flag("refit_lens_%d" % rank)
		await _frames(4)
		_expect(pane._skin.glint == 160 + rank * 100, "visible ruts at lens rank %d" % rank)
	await _start(room.ground, lip + 88)
	_expect(pane._skin.glint == 0 and contacts.is_empty(), "no lens or load through the underside")
	await _start(bank, lip - 58)
	for rank in range(1, EquipmentManager.refit_limit(SWORD) + 1):
		var key := "refit_sword_%d" % rank
		GameManager.set_story_flag(key)
		_expect(Knot.cut_force(rider) == 2 + rank, "standing sword force %d" % rank)
		GameManager.set_story_flag(key, false)


func _kits() -> void:
	# Isolated equipment fixtures only. No progression gates, movement
	# overrides or invulnerability; the actual rider makes each crossing.
	TrailOptions.values.steady_brake = true
	EquipmentManager.equip(BOARD)
	for way in [1, -1]:
		await _run_line(way, true)
	EquipmentManager.unequip(BOARD)
	GameManager.set_story_flag("refit_wax_2")
	for way in [1, -1]:
		await _run_line(way, true)
		_expect(not contacts.is_empty() and is_equal_approx(contacts.back(), 580 - 46 * 0.7),
				"wax is independent of the ski model")
	GameManager.set_story_flag("refit_wax_2", false)
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	for way in [1, -1]:
		await _run_line(way, true)
		await _island_stop(way, false)
	GameManager.set_story_flag("refit_sword_2")
	var before_cut := SaveSystem.capture_progress().duplicate(true)
	var force: Array[int] = []
	ferry.knot.struck.connect(func(value): force.append(value))
	await _run_line(-1, true, true)
	_expect(force == [5], "tempered sliding cut consumes exactly one strike")
	await _enter("moor_line")
	SaveSystem.apply_progress(before_cut)
	await _enter("narrows")
	EquipmentManager.equip(BOARD)
	EquipmentManager.equip(EquipmentManager.Slot.GOGGLES, 2)
	GameManager.set_story_flag("refit_wax_4")
	GameManager.set_story_flag("refit_sword_4")
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	for way in [1, -1]:
		await _run_line(way, true)
		await _island_stop(way, true)
	_expect(rider.max_ski_speed == 850, "top board speed with technique")
	await _run_line(-1, true, false, true)
	await _run_line(1, true, true)


func _retreat(way: int) -> void:
	var pane := panes[0 if way > 0 else -1]
	var edge := pane.position.x + (pane.span if way < 0 else 0.0)
	await _start(bank, edge - 32 * way)
	Input.action_press(_key(way), 0.25)
	for tick in 50:
		if (_foot().x - edge) * way > 14:
			break
		await get_tree().physics_frame
	Input.action_release(_key(way))
	Input.action_press(_key(-way))
	await _frames(40)
	Input.action_release(_key(-way))
	_expect((edge - _foot().x) * way > 0 and contacts.size() == 1 and crossings.is_empty()
			and breaks == 0 and is_zero_approx(pane.pressure), "back out without earning a crossing")


func _island_stop(way: int, carve: bool) -> void:
	var pane := panes[0 if way > 0 else -1]
	var edge := pane.position.x + (pane.span if way < 0 else 0.0)
	await _start(bank, edge - 74 * way)
	Input.action_press(_key(way), 420.0 / rider.max_ski_speed)
	for tick in 155:
		if (_foot().x - edge) * way >= pane.span + (145 if carve else 22):
			break
		await get_tree().physics_frame
	Input.action_release(_key(way))
	var start := _foot().x
	Input.action_press("brake")
	await _frames(56)
	Input.action_release("brake")
	var slide := (_foot().x - start) * way
	print("FERRY STOP dir=", way, " carve=", carve, " runout=", slide)
	_expect(rider.is_on_floor() and rider._is_on_ice_surface() and is_zero_approx(rider.velocity.x)
			and (slide < 1 if carve else slide > 65 and slide < 190), "brake on thick ice")
	Input.action_press(_key(way))
	await _frames(104)
	Input.action_release(_key(way))
	_expect(crossings == [way, way] and breaks == 0, "restart on the far ramp")
