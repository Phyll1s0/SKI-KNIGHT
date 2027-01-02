extends "res://tests/SpineWeaveAudit.gd"

const Turning := preload("res://scripts/player/SkiTurn.gd")
const RELEASES := [KEY_SPACE, KEY_J, KEY_D]
var pairs := 0
var one_way := 0


func _run() -> void:
	if DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	get_tree().current_scene = null
	TrailOptions.values.titles = false
	for area in Journey.BOOKS:
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		for room in book.routes.values():
			for gate in room.ports:
				var far: Dictionary = book.routes[gate.target]
				var reverse: Array = far.ports.filter(func(p):
					return p.target == room.id and gate.peer.distance_to(far.origin + p.place) < 2.0)
				if reverse.is_empty():
					await _unpaired(area, room, gate, far)
				elif _incline(far, reverse.front()):
					await _berth(area, room, gate, far, reverse.front())
		print("RIDGE_BERTH ", area, " pairs=", pairs, " one_way=", one_way, " ticks=", Engine.get_physics_frames())
	await _low_return()
	await _closed_return()
	_hold([])
	_expect(pairs >= 27 and one_way >= 9, "lost a slope crossing or a single exit")
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("RIDGE_BERTH_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _incline(room: Dictionary, door: Dictionary) -> bool:
	var rail := _shelf(room, door.get("lamp", door.target))
	if rail.is_empty():
		rail = room.ground
	var left := Book.Land.foot(rail, door.place.x - 14)
	var right := Book.Land.foot(rail, door.place.x + 14)
	return absf((right - left).normalized().y) > Turning.SLOPE


func _load_approach(area: String, room: Dictionary, step: Dictionary, back := {}) -> bool:
	label = "%s/%s to %s" % [area, room.id, step.target]
	GameManager.clear_room_progress()
	GameManager.story_flags.clear()
	for boss in range(1, room.chapter - 1):
		GameManager.set_story_flag("boss%d_defeated" % boss)
	# Supply prerequisites for this approach. The crossing still has to
	# lift its own return catch through the normal interaction.
	if not step.lock.is_empty():
		GameManager.set_story_flag(step.lock)
	if not back.is_empty() and not back.lock.is_empty() and step.get("unlatch", "") != back.lock:
		GameManager.set_story_flag(back.lock)
	if not await _camp(area, room, step.place.x, _shelf(room, step.get("lamp", step.target))):
		return false
	await _frames(12)
	return true


func _traverse(target: String, steer := 0, entrance := "") -> bool:
	var gate = rider.get_parent().active.gates.get(target if entrance.is_empty() else entrance)
	if not gate or InteractionFocus.focused != gate or gate.locked() or not gate.can_focus():
		return _miss("cannot enter " + target)
	await _tap(KEY_F)
	if not rider.is_traversing_depth():
		return _miss("missed F at " + target)
	if steer:
		_hold([steer])
	for tick in 180:
		if not rider.is_traversing_depth():
			break
		await _frames(1)
	await _frames(18)
	_hold([])
	if rider.is_traversing_depth() or GameManager.current_room_id != target:
		return _miss("did not arrive at " + target)
	return true


func _unpaired(area: String, room: Dictionary, step: Dictionary, far: Dictionary) -> void:
	if not await _load_approach(area, room, step):
		return
	_expect(not rider._station_brake, label + " parked at a single exit on load")
	if await _traverse(far.id, 0, step.get("lamp", "")):
		_expect(not rider._station_brake, label + " forced a stop without a return")
		one_way += 1


func _stand(entrance: String, peer: Vector2, phase: String) -> void:
	var floor_at := rider.global_position
	await _frames(132)
	var gate = rider.get_parent().active.gates.get(entrance)
	_expect(rider.is_on_floor() and (rider.global_position + BOOTS).distance_to(peer) < 8.0
			and rider.global_position.distance_to(floor_at) < 1.0, label + phase + " slipped")
	_expect(gate != null and gate == InteractionFocus.focused and not gate.locked() and gate.can_focus(),
			label + phase + " lost return")


func _berth(area: String, room: Dictionary, step: Dictionary, far: Dictionary, back: Dictionary) -> void:
	if not await _load_approach(area, room, step, back):
		return
	var hp := GameManager.player_hp
	if not await _traverse(far.id, 0, step.get("lamp", "")):
		return
	var entrance: String = back.get("lamp", room.id)
	await _stand(entrance, step.peer, " live")
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	var here := Vector2(slot.get("respawn_x", 0), slot.get("respawn_y", 0))
	var scene: String = rider.get_parent().scene_file_path
	if slot.get("respawn_scene") != scene or (here + BOOTS).distance_to(step.peer) > 8.0:
		_miss("wrong saved berth")
		return
	var key: int = RELEASES[pairs % RELEASES.size()]
	_hold([key])
	await _frames(6)
	_hold([])
	_expect(not rider._station_brake, label + " did not release")
	if key == KEY_SPACE:
		_expect(not rider.is_on_floor() and rider.velocity.y < 0, label + " jump blocked")
	elif key == KEY_J:
		_expect(rider._is_attacking, label + " strike blocked")
	else:
		_expect(rider.velocity.x > 0, label + " push blocked")
	# Continue from the actual berth written by the passage. No brake input.
	if not SaveSystem.load_save():
		_fail("could not reload " + label)
		return
	await SceneManager.scene_transition_finished
	if get_tree().current_scene.scene_file_path != scene or GameManager.current_room_id != far.id:
		_fail("wrong route restored at " + label)
		return
	rider = get_tree().current_scene.get_node("Player")
	await _frames(18)
	await _stand(entrance, step.peer, " saved")
	_expect(GameManager.player_hp == hp, label + " took damage")
	var steer := KEY_A if step.place.x > room.width * 0.5 else KEY_D
	if not await _traverse(room.id, steer, back.get("lamp", "")):
		return
	var dx: float = rider.global_position.x - back.peer.x
	_expect((dx if steer == KEY_D else -dx) > 4.0 and not rider._station_brake,
			label + " held direction did not carry through the return")
	pairs += 1


# The return from a missing vane is just one short hop above the snow.
# Its open prompt used to catch an F meant for the road underneath it.
func _low_return() -> void:
	var book := preload("res://scripts/patrol/AbbeyBook.gd").new()
	var room: Dictionary = book.routes.sail_spindle
	var step: Dictionary = room.ports.filter(func(p): return p.target == "wind_vane_room").front()
	GameManager.set_story_flag(step.lock)
	if not await _camp("WindAbbey", room, step.place.x):
		return
	await _frames(8)
	var gate = rider.get_parent().active.gates[step.target]
	_expect(not gate.locked() and not gate.can_focus() and InteractionFocus.focused != gate,
			"the spindle return belongs on the high step")
	await _tap(KEY_F)
	_expect(not rider.is_traversing_depth(), "no passage through the ceiling")
	if await _load_approach("WindAbbey", room, step) and await _traverse(step.target):
		await _traverse(room.id)


# A save on the run can predate the catch in the upper room. A genuine
# door at the far end is insufficient while that door remains barred.
func _closed_return() -> void:
	var book := preload("res://scripts/patrol/RimeBook.gd").new()
	var run: Dictionary = book.routes.red_flume
	var step: Dictionary = run.ports.filter(func(p): return p.target == "press_gate").front()
	if not await _load_approach("RimeWorks", run, step) or not await _traverse(step.target):
		return
	var gate = rider.get_parent().active.gates[run.id]
	_expect(gate.locked() and not gate.can_focus() and not rider._station_brake,
			"closed return acted like an open door")
	if not SaveSystem.load_save():
		_fail("cannot resume above the closed gate")
		return
	await SceneManager.scene_transition_finished
	rider = get_tree().current_scene.get_node("Player")
	await _frames(20)
	_expect(GameManager.current_room_id == step.target and not rider._station_brake
			and not GameManager.has_story_flag("rill_race"), "resume released the sealed chute")
