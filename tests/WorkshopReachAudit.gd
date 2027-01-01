extends "res://tests/RidgeRide.gd"

const Pass := preload("res://scripts/patrol/PassBook.gd")
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Record := preload("res://scripts/effects/FieldRecord.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	var original := SaveSystem.capture_progress().duplicate(true)
	for direction in [1, -1]:
		var visited := {}
		for zone in ["ChimeFault", "MoonTraverse"]:
			SaveSystem.apply_progress(original, true)
			await _load_hill(zone)
			for room in _map.book.routes.values():
				_room = room
				for item in room.stops:
					if item.kind not in ["record", "medicine", "relic", "plate"] and not item.get("take", false):
						continue
					if item.kind == "relic":
						GameManager.set_story_flag(Relics.SEALS[item.flag][0])
					await _pass_item(item, direction)
					visited[item.flag] = true
			await _leave_hill()
			SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
			await _load_hill(zone)
			await _check_holders()
			await _leave_hill()
		_expect(visited.size() >= 20, "both readings of the mail road")
	SaveSystem.apply_progress(original, true)
	await _load_hill("ChimeFault")
	await _separate_actions()
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("WORKSHOP_REACH_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _taken(item: Dictionary) -> bool:
	if item.kind == "plate":
		return StoryLogManager.is_read(item.flag)
	return GameManager.has_story_flag(item.flag)


func _pass_item(item: Dictionary, way: int) -> void:
	var at := Pass.stop_seat(_room, item).origin
	var rail := Pass.support(_room, item.place)
	# A few cases are right on the eastern lip. Always start on its real
	# surface instead of extending a virtual slope into the drop.
	var x := clampf(at.x - way * 129, rail[0].x + 4, rail[-1].x - 4)
	GameManager.heal(999)
	await _on_snow(rail, x)
	var key: String = item.flag
	var mark = _map.active.marks[key]
	if item.kind == "medicine":
		_expect(mark.approach_radius() == 0, "save the supply at full health")
		GameManager.player_hp = 38
		_rider.hp = 38
	Input.action_press("move_right" if way > 0 else "move_left")
	_rider.velocity.x = way * 265
	for tick in 16:
		if (at.x - _foot().x) * way < 109:
			break
		await get_tree().physics_frame
	_expect(_rider.is_on_floor() and not _taken(item), key + " no collection by contact")
	_press_interact()
	_expect(_taken(item) or InteractionFocus._pending == mark, key + " one early reach")
	await _frames(8)
	_expect(_taken(item) and InteractionFocus._pending == null, key + " inside the short approach window")
	if Tray.PIECES.has(key):
		_expect(not mark.main.visible and is_instance_valid(mark.tray._carry), "transfer " + key)
	if item.kind == "medicine":
		_expect(_rider.hp == 82, key + " receive one ordinary ration")
	var hp := GameManager.player_hp
	_press_interact()
	_release()
	await _frames(24)
	_expect(GameManager.player_hp == hp and not mark.can_focus(), key + " no second use")
	if Tray.PIECES.has(key):
		_expect(not is_instance_valid(mark.tray._carry), "free hand after " + key)


func _check_holders() -> void:
	for room in _map.book.routes.values():
		_room = room
		for item in room.stops:
			if not Tray.PIECES.has(item.flag) and not Record.MARKS.has(item.flag):
				continue
			var rail := Pass.support(room, item.place)
			await _on_snow(rail, item.place.x)
			var mark = _map.active.marks[item.flag]
			_expect(mark.taken and not mark.can_focus(), "resume " + item.flag)
			if Tray.PIECES.has(item.flag):
				_expect(mark.tray._rest.is_visible_in_tree() and not mark.main.visible
						and not is_instance_valid(mark.tray._carry), "empty holder " + item.flag)
			else:
				_expect(mark.main._read and mark.main._art.is_visible_in_tree(), "inscription stays " + item.flag)


func _separate_actions() -> void:
	_room = _map.book.routes.heart_rail
	var item: Dictionary = _room.stops.filter(func(s): return s.flag == "foundry_stamp")[0]
	var x := Pass.stop_seat(_room, item).origin.x
	await _arrive(_room.id, x)
	_press_interact()
	await _frames(10)
	_expect(not _taken(item), "no pickup through the stamping floor")
	await _on_snow(Pass.support(_room, item.place), x - 114)
	_rider.velocity.x = 285
	_press_interact()
	_expect(is_instance_valid(InteractionFocus._pending), "approaching a reachable die")
	_rider.velocity.x = -285
	Input.action_press("move_left")
	await _frames(9)
	_expect(not _taken(item) and not InteractionFocus._pending, "turning away forfeits the reach")
	await _arrive("hearth_bend", 808)
	var slab: Node2D = _map.active.marks.handed_notes
	var reply: Node2D = _map.active.get_node("TrailReply")
	_rider.travel_rescue_passage(slab.global_position + Vector2(-66, -28))
	Input.action_press("brake")
	await _frames(18)
	_press_interact()
	await _frames(14)
	_expect(slab.taken and not InteractionFocus.focused, "no reply stealing the inscription just read")
	_rider.travel_rescue_passage(reply.global_position + Vector2.UP * 28)
	await _frames(18)
	_expect(InteractionFocus.focused == reply, "step over to the wax seal")
	await _arrive("sorting_gate", 643)
	_expect(_map.active.marks.cart_chain.approach_radius() == 0, "never dispatch the tow from a distance")
	await _arrive("iris_slit", 549)
	var box = _map.active.marks.twin_iris_slit
	_expect(box.approach_radius() == 0, "bells keep separate live keys")
	GameManager.set_story_flag(box.data.flag + "_tuned")
	var wallet := GameManager.gold
	_rider.travel_rescue_passage(box.global_position + Vector2(-112, -28))
	Input.action_press("brake")
	await _frames(16)
	_release()
	_rider.velocity.x = 291
	Input.action_press("move_right")
	_press_interact()
	await _frames(8)
	_press_interact()
	_release()
	_expect(box._opened and GameManager.gold == wallet + box.data.gold, "only one payment per opened lock")
