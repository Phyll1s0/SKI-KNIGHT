extends "res://tests/FirstAscentAudit.gd"

const Weave := preload("res://scripts/patrol/SpineWeave.gd")
const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Guide := preload("res://tests/PatrolRider.gd")
const RAISED := {2: ["rime_tail", "narrows"], 5: ["eastern_halo", "star_lobby"]}
const BOOTS := Vector2.DOWN * 24
const BEFORE_LIP := 36.0

var label := ""
var trips := 0
var denied := 0
var free_returns := 0
var branches := 0
var glides := 0


func _run() -> void:
	if DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	# Keep the audit outside the scenes replaced by the normal camp loader.
	get_tree().current_scene = null
	for area in Journey.BOOKS:
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		for room in book.routes.values():
			if room.category != Book.MAIN:
				await _follow_standard(area, room)
		for row in Weave.TURNOUTS[book.chapter]:
			await _pair(area, book, row[0], row[2], row[4] if row.size() == 5 else "")
		if RAISED.has(book.chapter):
			var pair: Array = RAISED[book.chapter]
			await _pair(area, book, pair[0], pair[1], "")
		print("SPINE_WEAVE ", area, " round_trips=", trips, " denied=", denied,
				" free_returns=", free_returns, " branches=", branches, " through=", glides, " ticks=", Engine.get_physics_frames())
	_hold([])
	_expect(branches == 159, "not all branches have a skiable way home")
	_expect(trips == (32 + 2) * 2 and glides == trips and denied == 11 and free_returns == 11, "incomplete crossing coverage")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("SPINE_WEAVE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _shelf(room: Dictionary, target: String) -> PackedVector2Array:
	for port in room.ports:
		if port.target != target:
			continue
		for deck in room.decks:
			var edge: PackedVector2Array = deck.surface
			if port.place.x > edge[0].x and port.place.x < edge[-1].x \
					and Book.Land.foot(edge, port.place.x).distance_to(port.place) < 2:
				return edge
	return PackedVector2Array()


# Start on the longer approach. A line on the survey is not a return
# unless the skier can focus it, cross and still stop by the other door.
func _follow_standard(area: String, room: Dictionary) -> void:
	var doors: Array = room.ports.filter(func(p): return p.get("homeward", false))
	if doors.size() != 1:
		failures.append(room.id + " should have one way home")
		return
	var port: Dictionary = doors[0]
	label = room.id + " -> " + port.target
	var rail := _shelf(room, port.target)
	if rail.is_empty():
		rail = room.ground
	var x: float = port.place.x
	var side := 1 if rail[-1].x - x > x - rail[0].x else -1
	if not await _camp(area, room, x + side * 138, rail):
		return
	var gate = rider.get_parent().active.gates.get(port.target)
	if not is_instance_valid(gate) or not gate.is_visible_in_tree() or gate.locked():
		_miss("closed return")
		return
	var flag: Sprite2D = gate.get_node_or_null("RidgeStandard")
	if port.deep:
		_expect(not flag, label + " revealed a hidden entry")
	elif not flag or not flag.is_visible_in_tree() or not flag.texture:
		_miss("no visible flag on the free way back")
		return
	if await _ski_to(port.target) and await _cross(port.target):
		branches += 1


func _pair(area: String, book: Book, source: String, target: String, lock: String) -> void:
	var room: Dictionary = book.routes[source]
	var rail := _shelf(room, target)
	if rail.is_empty():
		failures.append(source + " -> " + target + " missing raised sill")
		return
	# Come from the valley before earning the latch. A round trip with
	# the key already in hand cannot catch a two-sided lock.
	if not lock.is_empty():
		label = target + " -> " + source + " without " + lock
		var valley: Dictionary = book.routes[target]
		for port in valley.ports:
			if port.target == source:
				if await _camp(area, valley, port.place.x - 170) and await _ski_to(source) and await _cross(source):
					_expect(not GameManager.has_story_flag(lock), label + " granted the key")
					free_returns += 1
				break
	for way in [1, -1]:
		var lip := rail[0 if way > 0 else -1]
		label = "%s -> %s %s lip %s" % [source, target, "left" if way > 0 else "right", lip]
		if await _pass_below(area, room, rail, way, target):
			glides += 1
		if not await _camp(area, room, lip.x - way * BEFORE_LIP):
			continue
		if not await _jump_onto(rail, way) or not await _ski_to(target):
			continue
		if not lock.is_empty() and way == 1:
			if not await _try_latch(lock, target):
				continue
			GameManager.set_story_flag(lock)
		if not await _cross(target):
			continue
		# Check both immediate return and a fresh approach from the valley.
		if lock.is_empty() and way == -1 and not await _ski_to(source, true):
			continue
		if await _cross(source):
			trips += 1
	if not lock.is_empty():
		GameManager.set_story_flag(lock, false)


# A skier following the lower trail must not accidentally select the
# turnout, even on a rise or while an enemy is guarding the snow below.
func _pass_below(area: String, room: Dictionary, rail: PackedVector2Array, way: int, target: String) -> bool:
	var before := rail[0 if way > 0 else -1].x - way * 312.0
	var beyond := rail[-1 if way > 0 else 0].x + way * 42.0
	if not await _camp(area, room, clampf(before, 105.0, room.width - 105.0)):
		return false
	var gate = rider.get_parent().active.gates.get(target)
	_hold([KEY_D if way > 0 else KEY_A])
	for tick in 900:
		await _frames(1)
		if GameManager.current_room_id != room.id or not is_instance_valid(gate):
			return _miss("left the main trail without using the door")
		if gate.can_focus() or InteractionFocus.focused == gate or rider.is_on_ceiling():
			return _miss("overhead turnout interfered with the lower trail")
		if (rider.global_position.x - room.origin.x - beyond) * way > 0:
			return true
	return _miss("could not pass below the turnout")


func _camp(area: String, room: Dictionary, x: float, rail := PackedVector2Array()) -> bool:
	var bed: Vector2 = room.origin + Book.Land.foot(room.ground if rail.is_empty() else rail, x)
	_hold([KEY_S])
	GameManager.respawn_scene = "res://scenes/maps/%s.tscn" % area
	GameManager.respawn_position = bed + Vector2.UP * 26
	# Load the normal save berth without the fade: an untrained skier
	# slides down an icy bank during those 21 ticks, even with S held.
	SceneManager.redirect_to(GameManager.respawn_scene, SceneManager.SAVE_RESPAWN_POINT)
	if get_tree().change_scene_to_file(GameManager.respawn_scene) != OK:
		_fail("missing map " + area)
		return false
	await get_tree().scene_changed
	rider = get_tree().current_scene.get_node("Player")
	for tick in 12:
		await _frames(1)
		if rider.is_on_floor() and absf(rider.velocity.x) <= 1:
			break
	if GameManager.current_room_id != room.id or not rider.is_on_floor() \
			or (rider.global_position + BOOTS).distance_to(bed) > 5 or absf(rider.velocity.x) > 1:
		return _miss("not standing on the approach at %s" % (bed - room.origin))
	return true


func _jump_onto(rail: PackedVector2Array, way: int) -> bool:
	var hill: Node2D = rider.get_parent().active
	var start: Vector2 = hill.to_local(rider.global_position + BOOTS)
	var hp := GameManager.player_hp
	var steer := KEY_D if way > 0 else KEY_A
	_hold([KEY_S, KEY_SPACE])
	for tick in 4:
		await _frames(1)
		if not rider.is_on_floor():
			break
	if rider.is_on_floor() or rider.velocity.y >= 0 or absf(rider.velocity.x) > 12:
		return _miss("no standing takeoff from " + str(start))
	_hold([steer, KEY_SPACE])
	for tick in 100:
		if tick == 30:
			_hold([steer])
		await _frames(1)
		if not rider.is_on_floor():
			continue
		# Inspect the FIRST contact, before PatrolRider can correct a miss.
		var foot: Vector2 = hill.to_local(rider.global_position + BOOTS)
		var trace := "%s -> %s in %d ticks" % [start, foot, tick + 1]
		if tick < 2 or foot.x < rail[0].x or foot.x > rail[-1].x \
				or absf(foot.y - Book.Land.foot(rail, foot.x).y) > 8 or GameManager.player_hp != hp:
			return _miss("missed first landing " + trace)
		print("SPINE_JUMP ", label, " ", trace)
		return true
	return _miss("no landing from " + str(start))


func _ski_to(target: String, leave_first := false) -> bool:
	var gate = rider.get_parent().active.gates.get(target)
	if not is_instance_valid(gate):
		return _miss("missing door " + target)
	var guide := Guide.new()
	guide.attach(self, false)
	if leave_first:
		await guide.coast(gate.position.x + 170)
		if guide.failed or gate.can_focus() or InteractionFocus.focused == gate:
			return _miss("could not ski clear of " + target)
	await guide.coast(gate.position.x)
	if guide.failed or not rider.is_on_floor() or InteractionFocus.focused != gate or not gate.can_focus():
		return _miss("cannot ski to " + target + " at " + str(gate.position))
	return true


func _try_latch(lock: String, target: String) -> bool:
	var world := rider.get_parent()
	var gate = world.active.gates[target]
	var from: String = world.active.route.id
	if GameManager.has_story_flag(lock) or not gate.locked():
		return _miss("prematurely open: " + lock)
	await _tap(KEY_F)
	await _frames(3) # Give the cue a draw even at 8 fps.
	if rider.is_traversing_depth() or world.active.route.id != from or not gate.locked() \
			or InteractionFocus.focused != gate or InteractionFocus.caption.text != gate.missing_part:
		return _miss("lock failed to refuse F: " + lock)
	denied += 1
	return true


func _cross(target: String) -> bool:
	var world := rider.get_parent()
	var from: String = world.active.route.id
	var gate = world.active.gates.get(target)
	if not is_instance_valid(gate) or InteractionFocus.focused != gate or gate.locked() or not gate.can_focus():
		return _miss("door unavailable: " + target)
	var peer: Vector2 = gate.connection.peer
	var berth: Vector2 = peer - world.book.routes[target].origin
	var hp := GameManager.player_hp
	await _tap(KEY_F)
	if not rider.is_traversing_depth():
		return _miss("F did not start passage to " + target)
	_hold([KEY_S])
	for tick in 114:
		if not rider.is_traversing_depth() and rider.is_on_floor():
			break
		await _frames(1)
	# A first contact on ice can still slide out of reach. Keep braking
	# for half a second before accepting either end as a usable landing.
	await _frames(30)
	var back = world.active.gates.get(from)
	if rider.is_traversing_depth() or world.active.route.id != target or GameManager.current_room_id != target \
			or not rider.is_on_floor() or (rider.global_position + BOOTS).distance_to(peer) > 8 \
			or absf(rider.velocity.x) > 1 or GameManager.player_hp != hp \
			or not is_instance_valid(back) or InteractionFocus.focused != back \
			or not back.can_focus() or back.global_position.distance_to(peer) > 2:
		return _miss("bad landing or return door in %s, expected %s" % [target, berth])
	if world.active.route.category != Book.MAIN:
		print("SPINE_BERTH ", target, " gate=", berth, " feet=", world.active.to_local(rider.global_position + BOOTS))
	return true


func _miss(reason: String) -> bool:
	var feet: Vector2 = rider.get_parent().active.to_local(rider.global_position + BOOTS)
	var report := "%s: %s; %s feet=%s speed=%s" % [label, reason, GameManager.current_room_id, feet, rider.velocity]
	print("SPINE_FAIL ", report)
	failures.append(report)
	return false
