extends "res://tests/FirstAscentAudit.gd"

const Weave := preload("res://scripts/patrol/SpineWeave.gd")
const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Guide := preload("res://tests/PatrolRider.gd")
const RAISED := {2: ["rime_tail", "narrows"], 5: ["eastern_halo", "star_lobby"]}
const BOOTS := Vector2.DOWN * 24
const BEFORE_LIP := 36.0

# Each itinerary begins on ordinary snow. No teleport or injected
# vertical velocity is allowed between the approach and the parcel.
# Steps give the landing, facing, optional coast point, and running
# takeoff (0 to ski off the edge). Only two gaps need a short jump.
const Post := preload("res://scripts/patrol/SideContours.gd")
const SPURS := {
	"lamp_oil": ["ForestPost", 1150, [[0, 1], [1, -1, 2720], [2, 1, 1780]]],
	"signal_hill": ["RimeWorks", 14250, [[0, -1], [1, 1, 12320], [2, 1, 0, 12780, 7], [3, -1, 13630]]],
	"cloud_spokes": ["WindAbbey", 18630, [[0, 1], [1, -1, 20630], [2, 1, 19250], [3, 1, 19370, 19620]]],
	"heel_brake": ["ChimeFault", 6740, [[0, -1], [1, -1, 5260, 0], [2, 1, 5240, 0]]],
	"fire_slope": ["MoonTraverse", 2220, [[0, 1], [2, -1, 4600], [1, -1, 0, 3640, 7], [3, 1, 2800], [4, 1, 0, 3420]]],
}

var label := ""
var trips := 0
var denied := 0
var free_returns := 0
var branches := 0
var glides := 0
var standing_hold := 30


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
	await _reflected_return()
	await _parcel_journey()
	_hold([])
	_expect(branches == 159, "not all branches have a skiable way home")
	_expect(trips == (32 + 2) * 2 and glides == trips and denied == 11 and free_returns == 11, "incomplete crossing coverage")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("SPINE_WEAVE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _reflected_return() -> void:
	# The moon chamber has two approaches. Visit the corridor first so
	# the default way back would lead into an as-yet undiscovered room.
	GameManager.clear_room_progress()
	GameManager.set_story_flag("earthshine")
	var book := preload("res://scripts/patrol/LuneBook.gd").new()
	var hall: Dictionary = book.routes.drift_quiet
	var port: Dictionary = hall.ports.filter(func(p): return p.target == "moon_eye").front()
	label = "white corridor to moon chamber"
	if not await _camp("MoonTraverse", hall, port.place.x, _shelf(hall, "moon_eye")):
		return
	await _frames(12)
	if not await _cross("moon_eye"):
		return
	var map := rider.get_parent()
	var gates: Dictionary = map.active.gates
	var flag := gates.drift_quiet.get_node_or_null("RidgeStandard") as Sprite2D
	_expect(GameManager.has_story_flag("home_reflection") and not gates.drift_quiet.locked()
			and InteractionFocus.caption.text == "返回", "the corridor just opened behind the skier")
	_expect(is_instance_valid(flag) and flag.is_visible_in_tree() and flag.material.get_shader_parameter("homeward"),
			"the return flag points to the known corridor")
	_expect(not GameManager.is_room_discovered(map.scene_file_path, "shadow_box")
			and not gates.shadow_box.has_node("RidgeStandard") and gates.shadow_box.prompt_label.text == "穿过",
			"the other recess is neither mapped nor advertised as the way home")
	# A Continue does not run the lift's arrival code. Use the camp that
	# the real crossing just wrote, release the brake and let gravity act.
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	var here := Vector2(slot.get("respawn_x", 0), slot.get("respawn_y", 0))
	_expect(slot.get("respawn_scene") == map.scene_file_path and
			here.distance_to(gates.drift_quiet.global_position) < 85, "saved at the corridor door")
	var scene: String = map.scene_file_path
	_hold([])
	GameManager.respawn_position = here
	SceneManager.redirect_to(scene, SceneManager.SAVE_RESPAWN_POINT)
	if get_tree().change_scene_to_file(scene) != OK:
		_fail("could not reload the moon chamber")
		return
	await get_tree().scene_changed
	rider = get_tree().current_scene.get_node("Player")
	await _frames(20)
	var standing := rider.global_position
	await _frames(155)
	var shift := standing.distance_to(rider.global_position)
	_expect(GameManager.current_room_id == "moon_eye" and rider.is_on_floor() and shift < 2.0
			and InteractionFocus.caption.text == "返回", "drifted away from the saved exit")
	print("SPINE_COLD_RETURN drift=", shift)
	if not await _cross("drift_quiet"):
		return
	# Rebuild the chamber from the other end after personally finding it.
	var box: Dictionary = book.routes.shadow_box
	port = box.ports.filter(func(p): return p.target == "moon_eye").front()
	if not await _camp("MoonTraverse", box, port.place.x, _shelf(box, "moon_eye")):
		return
	await _frames(12)
	if not await _cross("moon_eye"):
		return
	gates = rider.get_parent().active.gates
	_expect(InteractionFocus.caption.text == "返回" and not gates.shadow_box.has_node("RidgeStandard")
			and not gates.drift_quiet.has_node("RidgeStandard"), "both approaches recover the original hidden return")
	print("SPINE_REFLECTION corridor_first box_seen")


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
		if tick == standing_hold:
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


func _parcel_journey() -> void:
	for id: String in SPURS:
		var area: String = SPURS[id][0]
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		var room: Dictionary = book.routes[id]
		label = "parcel " + id
		var post: Dictionary = Post.PARCELS[id]
		if not await _approach_parcel(area, room, SPURS[id], post):
			continue
		# Rebuild at the service, after leaving the item on its rack.
		# Exercise the shipper itself, including the wagon and flag race.
		var served: bool
		match post.service:
			"weight_in": served = await _parcel_scale(area, book, room)
			"cross_slope": served = await _parcel_flags(area, room, post.service)
			_: served = await _parcel_device(area, room, post.service)
		if not served:
			_miss("service did not deliver " + post.part)
			continue
		var stop = rider.get_parent().active.marks[post.part]
		_expect(stop.taken and not stop.main.visible and not stop.sack.visible, label + " sent")
		var receipts: Array = rider.get_parent().get_node("HUD/Minimap")._prints.known(id)
		_expect(receipts.size() == 1 and receipts[0].done and not receipts[0].waiting, label + " missing delivered stamp")
		print("SPINE_SENT ", id, " ", room.parcel.seat)
	await _village_sled()


func _approach_parcel(area: String, room: Dictionary, run: Array, post: Dictionary) -> bool:
	if not await _camp(area, room, run[1]):
		return false
	var slope = rider.get_parent().active
	var point: Vector2 = room.parcel.seat
	var stop = slope.marks[post.part]
	var guide := Guide.new()
	guide.attach(self, false)
	var hp := GameManager.player_hp
	_expect(not stop.can_focus() and not GameManager.has_story_flag(post.part), label + " low road")
	for step: Array in run[2]:
		var bank: PackedVector2Array = room.parcel.runs[step[0]]
		if room.id == "heel_brake" and step[0] == 1:
			await guide.coast(5260)
			await _frames(12)
			if guide.failed or InteractionFocus.focused != slope.marks.sled_drum_free:
				return _miss("no drum handle")
			await _tap(KEY_F)
			_expect(stop.lowering and stop.lowering.is_running() and stop.main.position.y < -190, "actual pulley")
			_expect(not GameManager.has_story_flag(post.part), "drum is not a delivery")
		if step.size() > 2 and step[2]:
			await guide.coast(step[2])
			if guide.failed:
				return _miss("approach to " + str(step[0]))
		if step.size() >= 4:
			var short_jump: int = step[4] if step.size() > 4 else 0
			if not await _over_lip(bank, step[1], step[3], short_jump):
				return false
		elif not await _jump_onto(bank, step[1]):
			return false
		var toe: Vector2 = slope.to_local(rider.global_position + BOOTS)
		var promised: float = post.legs[step[0]][0]
		_expect(absf(toe.x - promised) <= 64, label + " missed mineral bed at " + str(toe))
		await _frames(1)
		if GameManager.player_hp < hp or rider._is_dead:
			return _miss("hard landing at shelf " + str(step[0]))
	await guide.coast(point.x)
	await _frames(12)
	if guide.failed or not stop.can_focus() or InteractionFocus.focused != stop:
		return _miss("no focus at " + str(point))
	var before: int = GameManager.gold
	var chart = rider.get_parent().get_node("HUD/Minimap")._prints
	var stamps: Array = chart.known(room.id)
	_expect(stamps.size() == 1 and not stamps[0].done and not stamps[0].waiting, label + " missed rack on arrival")
	_expect(InteractionFocus.caption.text == post.verb, label + " missing action")
	await _tap(KEY_F)
	await _frames(12)
	var disk := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(stop.taken and not stop.main.visible and not stop.can_focus(), label + " taken once")
	_expect(GameManager.has_story_flag(post.part) and disk.story_flags.get(post.part, false), label + " saved item")
	_expect(before == GameManager.gold and hp == GameManager.player_hp, label + " no gold or health change")
	stamps = chart.known(room.id)
	_expect(stamps.size() == 1 and stamps[0].waiting and stamps[0].targets.is_empty(), label + " return to empty rack")
	if not is_instance_valid(stop.sack) or not stop.sack.visible or GameManager.has_story_flag(post.service):
		return _miss("missing waiting sack")
	return true


func _over_lip(bank: PackedVector2Array, way: int, takeoff: int, short_jump: int) -> bool:
	var key := KEY_D if way > 0 else KEY_A
	var started := -1
	var airborne := false
	_hold([key])
	for frame in 460:
		if takeoff and started < 0 and (rider.position.x - takeoff) * way >= 0:
			if not rider.is_on_floor():
				return _miss("too late to jump")
			started = frame
			_hold([key, KEY_SPACE])
		if short_jump > 0 and started >= 0 and frame - started == short_jump:
			_hold([key])
		await _frames(1)
		if not rider.is_on_floor() and (takeoff == 0 or started >= 0):
			airborne = true
		elif airborne:
			var foot: Vector2 = rider.get_parent().active.to_local(rider.global_position + BOOTS)
			_hold([KEY_S])
			if foot.x < bank[0].x or foot.x > bank[-1].x or absf(foot.y - Book.Land.foot(bank, foot.x).y) > 9:
				return _miss("wrong lip at " + str(takeoff))
			print("SPINE_LIP ", label, " ", takeoff, " ", foot)
			return true
	return _miss("no second lip")


func _parcel_device(area: String, room: Dictionary, key: String) -> bool:
	var stops: Array = room.stops.filter(func(s): return s.flag == key)
	if stops.size() != 1:
		return false
	var place: Vector2 = stops[0].place
	var support: PackedVector2Array = room.ground
	for shelf in room.decks:
		var rail: PackedVector2Array = shelf.surface
		if place.x >= rail[0].x and place.x <= rail[-1].x and absf(Book.Land.foot(rail, place.x).y - place.y) < 22:
			support = rail
			break
	if not await _camp(area, room, place.x, support):
		return false
	await _frames(14)
	var device = rider.get_parent().active.marks[key]
	if InteractionFocus.focused != device or GameManager.has_story_flag(key) or not device.can_focus():
		return _miss("not at original device " + key)
	await _tap(KEY_F)
	_hold([KEY_S])
	await _frames(12)
	return device.taken and GameManager.has_story_flag(key)


func _parcel_scale(area: String, book: Book, room: Dictionary) -> bool:
	if not await _parcel_device(area, book.routes.sorting_gate, "cart_chain"):
		return false
	var stops: Array = room.stops.filter(func(s): return s.flag == "weight_in")
	if stops.size() != 1:
		return false
	var x: float = stops[0].place.x
	if not await _camp(area, room, x - 435):
		return false
	var wing = rider.get_parent().active
	var tow = wing.get_node_or_null("Towcart_chain")
	var scale = wing.marks.weight_in
	if not is_instance_valid(tow) or scale.balance > 0 or GameManager.has_story_flag("weight_in"):
		return _miss("missing unweighed wagon")
	var guide := Guide.new()
	guide.attach(self, false)
	await guide.coast(x + 100)
	await _frames(28)
	var contact: Vector2 = scale.to_local(tow.vehicle.global_position)
	print("SPINE_WAGON ", contact, " ", scale.balance)
	return not guide.failed and tow.visible and absf(contact.x) < 184 and absf(contact.y) < 20 \
			and scale.balance == 1.0 and GameManager.has_story_flag("weight_in")


func _parcel_flags(area: String, room: Dictionary, key: String) -> bool:
	var run: Dictionary = room.sections[2]
	if run.get("signal", "") != key or not await _camp(area, room, run.start + 45):
		return false
	var guide := Guide.new()
	guide.attach(self, false)
	await guide.signal_pass(key)
	var count := 0
	for gate in rider.get_parent().active.activities:
		if gate.get("signal_id", "") == key and gate.down and GameManager.has_story_flag(gate.stamp):
			count += 1
	print("SPINE_FLAGS ", count)
	return not guide.failed and count == 3 and GameManager.has_story_flag(key)


func _village_sled() -> void:
	const VILLAGE := "res://scenes/maps/EndingVillage.tscn"
	label = "delivery"
	_hold([KEY_S])
	GameManager.respawn_scene = VILLAGE
	GameManager.respawn_position = Vector2(-657, 484)
	SceneManager.redirect_to(VILLAGE, SceneManager.SAVE_RESPAWN_POINT)
	if get_tree().change_scene_to_file(VILLAGE) != OK:
		_fail("no village")
		return
	await get_tree().scene_changed
	var map := get_tree().current_scene
	rider = map.get_node("Player")
	var sled = map.get_node("ParcelSled")
	await _frames(48)
	if sled.parts.size() != SPURS.size() or not sled.can_focus() or InteractionFocus.focused != sled:
		_expect(false, "missing village parcels or trial started without a key")
		return
	var camera := rider.get_node("Camera2D") as Camera2D
	var start := camera.position.x
	await _tap(KEY_F)
	_hold([KEY_S])
	var furthest := 0.0
	var reversed := false
	var framed := false
	for n in 420:
		await _frames(1)
		furthest = maxf(furthest, sled.distance)
		reversed = reversed or sled.back
		framed = framed or camera.position.x > start + 80
		if not sled.is_physics_processing():
			break
	_expect(furthest > 235 and reversed and is_zero_approx(sled.distance) and not sled.is_physics_processing(),
			"sled did not come home")
	_expect(framed and is_equal_approx(camera.position.x, start), "camera did not return to skier")
	print("SPINE_SLED ", furthest, " ", reversed, " ", sled.distance)
