extends "res://tests/SpineWeaveAudit.gd"

# The final two keyways must turn away an untrained skier first. Only
# then supply the missing part to test the crossing and its reverse.
func _run() -> void:
	if DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	get_tree().current_scene = null
	for area in Journey.BOOKS:
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		for room in book.routes.values():
			if not room.has("switchback"): continue
			label = area + "/" + room.id
			for gate in room.ports:
				if gate.has("turn"):
					await _turn(area, book, room, gate)
	_hold([])
	_expect(trips == 9 and denied == 2, "missing hairpin tests: %d" % trips)
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("FOLDED_PASS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# A rider who stepped off the ascending car can still summon it from
# below. No new respawn, travel flag or brake tap is needed.
func _recall_post(guide, room: Dictionary) -> bool:
	var trace: Dictionary = room.switchback
	var dock := Book.Land.foot(trace.near, trace.heel.x)
	_hold([])
	await _frames(104)
	if not rider.is_on_floor() or (rider.position - room.origin + BOOTS).distance_to(dock) > 80:
		return _miss("the hoist carried a waiting skier back down")
	rider.travel_rescue_passage(room.origin + trace.heel + Vector2.UP * 28)
	await _frames(8)
	await guide.mail_hoist(trace)
	return not guide.failed


func _missed_lip(guide, room: Dictionary) -> bool:
	var trace: Dictionary = room.switchback
	await guide.coast(trace.heel.x)
	if guide.failed: return false
	_hold([KEY_SPACE])
	await _frames(36)
	_hold([])
	for tick in 90:
		await _frames(1)
		if rider.is_on_floor(): break
	var rim: Vector2 = trace.near[0 if trace.side > 0 else -1]
	await guide.coast(rim.x + trace.side * 56)
	if guide.failed: return false
	if trace.glaze:
		await guide.coast(rim.x - trace.side * 82)
		if guide.failed: return false
		_hold([KEY_S])
	else:
		_hold([KEY_A if trace.side > 0 else KEY_D])
	var air := false
	for tick in 120:
		await _frames(1)
		if not rider.is_on_floor():
			air = true
		elif air:
			break
	var foot: Vector2 = rider.position - room.origin + BOOTS
	var depth := foot.y - rim.y
	if not air or not rider.is_on_floor() or depth < 85 or depth > 218 or GameManager.has_story_flag(trace.flag):
		return _miss("unguarded drop from %s" % rim)
	print("TURN_CATCH ", label, " fall=", depth, " boots=", foot)
	await guide.coast(trace.heel.x)
	return not guide.failed


# Keep one continuous direction from the lower slope through take-off.
# A centred jump after braking does not test the edge of the wind column.
func _lean_into_wall(area: String, room: Dictionary) -> bool:
	var trace: Dictionary = room.switchback
	var forward := KEY_D if trace.side > 0 else KEY_A
	if not await _camp(area, room, trace.low.x - trace.side * 970.0):
		return false
	_hold([forward])
	var approach := 0
	for tick in 460:
		await _frames(1)
		var gap: float = (trace.heel.x - (rider.position.x - room.origin.x)) * trace.side
		if gap < 120 and rider.is_on_floor():
			approach += 1
			if approach == 20: break
	if approach != 20: return _miss("failed to reach the end stop")
	if not trace.mail:
		_hold([forward, KEY_SPACE])
	for tick in 155:
		if tick == 34: _hold([forward])
		await _frames(1)
	_hold([])
	var boots: Vector2 = rider.position + BOOTS - room.origin
	var upper := Book.Land.foot(trace.near, boots.x)
	if minf(boots.x, room.width - boots.x) < 113:
		return _miss("ski tip outside the windward wall: %s" % boots)
	if not rider.is_on_floor() or absf(boots.y - upper.y) > 8 or GameManager.has_story_flag(trace.flag):
		return _miss("lost the first bank with forward held: %s" % boots)
	# Turn away from the wall on the first ledge without touching the
	# return lift. A bumper that catches both ways would strand the rider.
	var target: float = trace.heel.x - trace.side * 206
	var guide := Guide.new()
	guide.attach(self, false)
	await guide.coast(target)
	return not guide.failed and rider.position.y - room.origin.y < trace.heel.y - 220.0


# Resume the switch save itself, before a doorway overwrites the
# checkpoint. An ascending skier may already be riding the loaded lift.
func _resume_switch(guide, room: Dictionary, hp: int) -> bool:
	var trace: Dictionary = room.switchback
	if GameManager.player_hp != hp or not SaveSystem._read_slot().get("story_flags", {}).get(trace.flag, false):
		return _miss("unsafe or unsaved first crossing")
	_hold([KEY_S])
	GameManager.set_story_flag(trace.flag, false)
	if not SaveSystem.load_save():
		return _miss("could not reload switch")
	await SceneManager.scene_transition_finished
	await _frames(24)
	rider = get_tree().current_scene.get_node("Player")
	if GameManager.current_room_id != room.id or not GameManager.has_story_flag(trace.flag):
		failures.append(label + " lost the room or the shortcut on reload")
		return false
	var landing: Vector2 = trace.door if trace.down else trace.low
	if absf(rider.global_position.x - room.origin.x - landing.x) > 8 or not rider.is_on_floor():
		return _miss("lost the save berth")
	guide.attach(self, false)
	if trace.down:
		await guide.descend_turn(trace)
	else:
		await guide.ride_winch(trace)
		await guide.coast(trace.door.x)
	return not guide.failed


func _turn(area: String, book: Book, room: Dictionary, gate: Dictionary) -> void:
	# Load through the normal chapter gates, not a debug warp.
	for i in range(1, book.chapter - 1):
		GameManager.set_story_flag("boss%d_defeated" % i)
	var trace: Dictionary = room.switchback
	var other: Dictionary = book.routes[gate.target]
	var mate: Vector2 = gate.peer - other.origin
	var hp := GameManager.player_hp
	var guide := Guide.new()
	if trace.down:
		if not await _camp(area, other, mate.x - trace.side * 111.0): return
		if not await _ski_to(room.id) or not await _cross(room.id): return
		_expect(not GameManager.has_story_flag(trace.flag), label + " opens on entry")
		if (rider._facing > 0) != (trace.side > 0):
			_miss("facing the high wall")
			return
		guide.attach(self, false)
		await guide.descend_turn(trace)
		if guide.failed or not await _resume_switch(guide, room, hp): return
	else:
		if not await _lean_into_wall(area, room): return
		if not await _camp(area, room, trace.low.x): return
		_hold([KEY_S])
		await _frames(90)
		if GameManager.has_story_flag(trace.flag) or rider.position.y - room.origin.y < trace.low.y - 38:
			_miss("early lift bypass")
			return
		guide.attach(self, false)
		if not trace.mail and not await _missed_lip(guide, room): return
		await guide.climb_turn(trace)
		if guide.failed: return
		if trace.mail and not await _recall_post(guide, room): return
		await guide.coast(trace.door.x)
		if guide.failed or not await _resume_switch(guide, room, hp): return
		if not gate.lock.is_empty():
			if guide.failed or not await _try_latch(gate.lock, other.id): return
			GameManager.set_story_flag(gate.lock)
			await _frames(3)
		if guide.failed or not await _cross(other.id) or not await _cross(room.id): return
	if guide.failed: return
	if trace.down:
		# A flush landing at rest is insufficient: the 200px car can
		# block a loaded skier passing either edge at full speed.
		await guide.coast(trace.low.x - trace.side * 571)
		await guide.coast(trace.heel.x, 64)
		if guide.failed: return
	if not SaveSystem._read_slot().get("story_flags", {}).get(trace.flag, false):
		_miss("switch not saved")
		return
	# Approach from below a second time, with the saved switch and on a
	# fresh map instance. Ride to the upper floor and cross in both ways.
	if not await _camp(area, room, trace.low.x - trace.side * 175): return
	guide.attach(self, false)
	await guide.ride_winch(trace)
	if guide.failed: return
	await guide.coast(trace.door.x)
	if guide.failed or not await _cross(other.id) or not await _cross(room.id): return
	_expect(GameManager.player_hp == hp, label + " unsafe descent")
	trips += 1
	print("TURN_BERTH ", label, " boots ", rider.position + BOOTS - room.origin, " stored ", trace.flag)
