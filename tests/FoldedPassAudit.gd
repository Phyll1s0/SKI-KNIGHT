extends "res://tests/SpineWeaveAudit.gd"

# Local coordinates must stay compatible with a berth saved before the
# extra steps. Width and rise are measured from one snow edge to the next.
const STATIONS := {
	"wind_vane_room": [463, 436], "storm_walk": [463, 436],
	"ladle_yard": [419, 409], "strike_walk": [419, 409],
	"last_orbit": [421, 399], "east_eye": [365, 343],
}
const STAIRS := {
	"wind_vane_room": [Vector2(144, 52), Vector2(172, 19)],
	"storm_walk": [Vector2(168, 25), Vector2(140, 59)],
	"last_orbit": [Vector2(170, 41), Vector2(154, 83)],
	"east_eye": [Vector2(146, 94), Vector2(138, 65)],
}

var upper_catches := 0
var mine_steps := 0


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
	_expect(upper_catches == 4 and mine_steps == 6, "missing upper catches or mine landings")
	await _shared_switch()
	_hold([])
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


func _profile(room: Dictionary) -> bool:
	if not STATIONS.has(room.id): return true
	var trace: Dictionary = room.switchback
	var edge: float = room.width if trace.side > 0 else 0.0
	var station: Array = STATIONS[room.id]
	var high := Vector2(edge - trace.side * 1670, station[0])
	var door := Vector2(edge - trace.side * 2140, station[1])
	if trace.high.distance_to(high) > 0.5 or trace.door.distance_to(door) > 0.5 \
			or absf(trace.low.x - high.x) > 0.5 or trace.middle.is_empty():
		return _miss("lost a station or the intermediate ledge")
	for dx in [-100, 100]:
		if absf(Book.Land.foot(trace.far, high.x + dx).y - high.y) > 0.5 \
				or absf(Book.Land.foot(room.ground, high.x + dx).y - trace.low.y) > 0.5:
			return _miss("tilted cable landing")
	if room.id in ["wind_vane_room", "storm_walk", "last_orbit"]:
		var kind := "rise" if room.id == "storm_walk" else "bell"
		var count := 0
		for post in rider.get_parent().active.activities:
			if post.kind != kind: continue
			var gap := absf(post.pos.x - trace.low.x)
			if gap > 400: continue
			if gap < 170 or not is_instance_valid(post.obj) or absf(post.obj.position.x - post.pos.x) > 1:
				return _miss("bell obscures the car or lost its hook")
			count += 1
			print("TURN_BELL ", label, " kind=", kind, " pos=", post.pos, " gap=", gap)
		if count != 1: return _miss("lost the playable bell by the return station")
	if trace.down: return not STAIRS.has(room.id)
	var rail: Array[PackedVector2Array] = [trace.near, trace.middle, trace.far]
	for i in 2:
		var lip: Vector2 = rail[i][0 if trace.side > 0 else -1]
		var next: Vector2 = rail[i+1][-1 if trace.side > 0 else 0]
		var step := Vector2(absf(next.x - lip.x), lip.y - next.y)
		if step != STAIRS[room.id][i]:
			return _miss("changed jump %d at %s" % [i + 1, lip])
	for point: Vector2 in trace.recovery:
		if point.y - high.y < 170 or absf(point.x - high.x) < 120:
			return _miss("catch rail can reach the gate or obstruct the lift")
	if room.id in ["wind_vane_room", "storm_walk"]:
		return _abbey_runout(room)
	return true


func _abbey_runout(room: Dictionary) -> bool:
	var trace: Dictionary = room.switchback
	var catchment: PackedVector2Array = trace.recovery
	var tail := catchment[0 if trace.side > 0 else -1]
	# Test every vertex of either piecewise-linear profile. The new
	# downhill runout must not become a stepping stone from the valley.
	for point: Vector2 in catchment + room.ground:
		if point.x < catchment[0].x or point.x > catchment[-1].x: continue
		if Book.Land.foot(room.ground, point.x).y - Book.Land.foot(catchment, point.x).y < 160:
			return _miss("valley can jump straight onto the runout")
	# A skier slipping off the end can travel towards the winch and door.
	var bottom: PackedVector2Array = room.ground
	var span := PackedVector2Array([tail, trace.door])
	for point: Vector2 in bottom + span:
		if (point.x - tail.x) * trace.side > 0 or (point.x - trace.door.x) * trace.side < 0:
			continue
		if Book.Land.foot(bottom, point.x).y - tail.y > 298:
			return _miss("unsafe fall beyond the recovery tail")
	return true


func _on_bank(room: Dictionary, rail: PackedVector2Array) -> bool:
	var foot: Vector2 = rider.position - room.origin + BOOTS
	return rider.is_on_floor() and GameManager.current_room_id == room.id \
			and foot.x >= rail[0].x and foot.x <= rail[-1].x \
			and absf(foot.y - Book.Land.foot(rail, foot.x).y) < 8


# In addition to the uninterrupted descent and reload, take the short
# line off each lamp at walking speed. Inspect the very first landing.
func _stepped_descent(guide, room: Dictionary) -> bool:
	var trace: Dictionary = room.switchback
	var hp := GameManager.player_hp
	var rails: Array[PackedVector2Array] = [trace.far, trace.middle, trace.near, room.ground]
	for i in 3:
		var lip: Vector2 = rails[i][-1 if trace.side > 0 else 0]
		await guide.coast(lip.x - trace.side * 58)
		if guide.failed or not _on_bank(room, rails[i]):
			return _miss("missed the approach to drop %d" % (i + 1))
		_hold([KEY_D if trace.side > 0 else KEY_A])
		var air := false
		for tick in 120:
			await _frames(1)
			if not rider.is_on_floor():
				air = true
			elif air:
				break
		var foot: Vector2 = rider.position - room.origin + BOOTS
		if not air or not _on_bank(room, rails[i+1]) or GameManager.player_hp != hp \
				or foot.y - lip.y < 65 or foot.y - lip.y > 280:
			return _miss("wrong first contact on drop %d at %s" % [i + 1, foot])
		mine_steps += 1
		print("TURN_DROP ", label, " step=", i + 1, " fall=", foot.y - lip.y, " boots=", foot)
		_hold([KEY_S])
		await _frames(12)
	await guide.coast(trace.heel.x, 64)
	return not guide.failed and _on_bank(room, room.ground)


func _missed_lip(guide, room: Dictionary, second := false) -> bool:
	var trace: Dictionary = room.switchback
	var hp := GameManager.player_hp
	await guide.coast(trace.heel.x)
	if guide.failed: return false
	_hold([KEY_SPACE])
	await _frames(36)
	_hold([])
	for tick in 90:
		await _frames(1)
		if rider.is_on_floor(): break
	var rim: Vector2 = trace.near[0 if trace.side > 0 else -1]
	if second:
		await guide._crest_step(rider.get_parent().active, trace.side, rim, trace.middle)
		if guide.failed or not _on_bank(room, trace.middle) or GameManager.has_story_flag(trace.flag):
			return _miss("first leap missed the middle bank or opened the lift")
		rim = trace.middle[0 if trace.side > 0 else -1]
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
	if not _on_bank(room, trace.recovery) or GameManager.player_hp != hp:
		return _miss("wrong recovery bank or damage at %s" % foot)
	print("TURN_CATCH ", label, " fall=", depth, " boots=", foot, " second=", second)
	await guide.coast(trace.heel.x)
	if guide.failed or not _on_bank(room, room.ground) or GameManager.player_hp != hp \
			or GameManager.has_story_flag(trace.flag):
		return _miss("lost the retry at the foot of the wind column")
	if second: upper_catches += 1
	return true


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


# The long crossing and a vertical shaft share one switch in this room.
# During the crossing the unoccupied car must stay at its own station.
func _shared_switch() -> void:
	var book: Book = preload("res://scripts/patrol/FaultBook.gd").new()
	var room: Dictionary = book.routes.empty_cage
	label = "ChimeFault/" + room.id
	var dock: Vector2 = room.lifts[1][0]
	GameManager.set_story_flag("fault_reversed", false)
	if not await _camp("ChimeFault", room, dock.x): return
	var world = rider.get_parent()
	var scene: String = world.scene_file_path
	var survey = world.get_node("HUD/Minimap")._survey
	GameManager.charted_tracks[scene] = {room.id:{"*":true}}
	_expect(survey.known_winches(scene, room.id).is_empty(), label + " dormant cars")
	GameManager.set_story_flag("fault_reversed")
	await _frames(112)
	var boots: Vector2 = rider.global_position + BOOTS
	_expect(boots.x > room.origin.x + dock.x + 200, label + " did not depart")
	var lines: Array = survey.known_winches(scene, room.id)
	_expect(lines.size() == 2, label + " missing cable")
	for line: PackedVector2Array in lines:
		var expected: Vector2 = boots if line[0] == room.origin + dock else room.origin + room.lifts[0][0]
		_expect(line.size() == 3 and line[2].distance_to(expected) < 18, label + " swapped cars")


func _return_cable(survey, scene: String, room: Dictionary) -> PackedVector2Array:
	for cable: PackedVector2Array in survey.known_winches(scene, room.id):
		if cable[0] == room.origin + room.switchback.low:
			return cable
	return PackedVector2Array()


func _check_winch(room: Dictionary) -> void:
	var world = rider.get_parent()
	var scene: String = world.scene_file_path
	var pocket = world.get_node("HUD/Minimap")
	var survey = pocket._survey
	var ink: PackedVector2Array = _return_cable(survey, scene, room)
	var low: Vector2 = room.origin + room.switchback.low
	var high: Vector2 = room.origin + room.switchback.high
	_expect(ink.size() == 3 and ink[0] == low and ink[1] == high
			and ink[2].distance_to(rider.global_position + BOOTS) < 32, label + " missing return lift " + str(ink))
	var view: Dictionary = pocket._get_room_map_transform()
	for station in [low, high]:
		_expect(pocket.PLOT.grow(-6).has_point(view.offset + station * view.scale), label + " clipped winch")
	var sheet: Dictionary = GameManager.charted_tracks[scene]
	var saved: Dictionary = sheet[room.id]
	for end in [low, high]:
		sheet[room.id] = {}
		GameManager.chart_ground(scene, room.id, end)
		_expect(_return_cable(survey, scene, room).is_empty(), label + " revealed the opposite station")
	sheet[room.id] = saved


func _sealed_winch(room: Dictionary) -> void:
	var world = rider.get_parent()
	var scene: String = world.scene_file_path
	var survey = world.get_node("HUD/Minimap")._survey
	# Even a fully mapped room from an old save must wait for the real switch.
	var entries := GameManager.charted_tracks.duplicate(true)
	GameManager.charted_tracks[scene] = {room.id:{"*":true}}
	_expect(_return_cable(survey, scene, room).is_empty(), label + " sealed lift shown as a return")
	GameManager.charted_tracks = entries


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
		if not _profile(room): return
		_sealed_winch(room)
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
		if not _profile(room): return
		_sealed_winch(room)
		_hold([KEY_S])
		await _frames(90)
		if GameManager.has_story_flag(trace.flag) or rider.position.y - room.origin.y < trace.low.y - 38:
			_miss("early lift bypass")
			return
		guide.attach(self, false)
		if not trace.mail and not await _missed_lip(guide, room): return
		if STAIRS.has(room.id) and not await _missed_lip(guide, room, true): return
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
	_check_winch(room)
	await guide.coast(trace.door.x)
	if guide.failed or not await _cross(other.id): return
	var world = rider.get_parent()
	var distant = _return_cable(world.get_node("HUD/Minimap")._survey, world.scene_file_path, room)
	_expect(distant.size() == 2, label + " distant station invented a moving car")
	if not await _cross(room.id): return
	_expect(GameManager.player_hp == hp, label + " unsafe descent")
	print("TURN_BERTH ", label, " boots ", rider.position + BOOTS - room.origin, " stored ", trace.flag)
	if trace.down and not await _stepped_descent(guide, room): return
	trips += 1
