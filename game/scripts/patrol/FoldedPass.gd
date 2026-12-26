extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const Buffer := preload("res://scripts/patrol/PostBuffer.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const WINCH := 1670.0
const PORT := 2140.0

# Coordinates run from the headwall back towards the open slope. All
# geometry stays in the original room, including the snow below the gap.
static func _rail(room: Dictionary, tile: int, side: int, line: Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for p: Vector2 in line:
		path.append(Vector2(room.width - p.x if side > 0 else p.x, p.y))
	if side > 0:
		path.reverse()
	var rail := Land.shelf(room, tile, path)
	room.decks[-1].switchback = true
	return rail


# A windward lip goes up to the next room. In a mine it is the arrival
# side instead, with two safe drops back to the unbroken valley floor.
static func bend(book, room: Dictionary, next: Dictionary, side: int, art: int,
		down := false, lock := "", back := "", fittings := {}) -> void:
	var edge: float = room.width if side > 0 else 0.0
	var heel := Land.foot(room.ground, edge - side * 265.0)
	# Level both runners of the 200 px carriage. On a rising bank the
	# uphill side of its one-way collider can otherwise catch the skis.
	room.ground = book._station_sill(room.ground, edge - side * WINCH)
	var low := Land.foot(room.ground, edge - side * WINCH)
	var key: String = "turn_" + room.id
	var mail: bool = book.chapter == 1
	var near: PackedVector2Array
	var far: PackedVector2Array
	var middle := PackedVector2Array()
	if down:
		# Leave room to touch down before the timber shoe even at
		# parallel speed, with a full intermediate bank for a slow drop.
		near = _rail(room, book.tile, side, [
			Vector2(799, 681), Vector2(923, 677), Vector2(1252, 643),
			Vector2(1471, 636), Vector2(1706, 650)])
		far = _rail(room, book.tile, side, [
			Vector2(1436, 444), Vector2(1512, 439), Vector2(1528, 431), Vector2(1560, 419),
			Vector2(1870, 419), Vector2(1970, 409), Vector2(2490, 409)])
	elif mail:
		# The first fold teaches the reversal without a jump. Stay on
		# the hoist to the top, then ski west over a single shoulder.
		near = _rail(room, book.tile, side, [
			Vector2(27, 594), Vector2(468, 594), Vector2(652, 579), Vector2(968, 526),
			Vector2(1110, 514), Vector2(1490, 530), Vector2(1850, 530),
			Vector2(1990, 514), Vector2(2400, 514)])
		far = near
		room.lifts.append([heel, Land.foot(near, heel.x)])
	# The far crest takes two separate launches. A continuous, inclined
	# recovery shelf follows both gaps back towards the same column.
	elif book.chapter == 5:
		var rise := 28.0 if side < 0 else 0.0
		_rail(room, book.tile, side, [
			Vector2(456, 764), Vector2(699, 734), Vector2(923, 708),
			Vector2(1080, 686), Vector2(1315, 651), Vector2(1520, 634)])
		near = _rail(room, book.tile, side, [
			Vector2(0, 581), Vector2(403, 581), Vector2(567, 565), Vector2(697, 565)])
		middle = _rail(room, book.tile, side, [
			Vector2(865, 513 - rise), Vector2(981, 513 - rise),
			Vector2(1172, 487 - rise), Vector2(1342, 487 - rise)])
		far = _rail(room, book.tile, side, [
			Vector2(1517, 421 - rise * 2), Vector2(1850, 421 - rise * 2),
			Vector2(1990, 399 - rise * 2), Vector2(2490, 399 - rise * 2)])
		room.drafts.append([heel, Land.foot(near, heel.x) + Vector2.DOWN * 11])
	else:
		# Let a missed leap land on the bank below the split, not at the
		# bottom of the shaft. It never reaches the gate in one jump.
		_rail(room, book.tile, side, [
			Vector2(693, 764), Vector2(875, 734), Vector2(1090, 716),
			Vector2(1240, 721), Vector2(1360, 741)])
		near = _rail(room, book.tile, side, [
			Vector2(0, 581), Vector2(410, 581), Vector2(725, 549), Vector2(954, 551)])
		far = _rail(room, book.tile, side, [
			Vector2(1145, 518), Vector2(1303, 508), Vector2(1500, 463),
			Vector2(1860, 463), Vector2(1978, 436), Vector2(2490, 436)])
		# Carry even a released jump to the lip. Leaving the wind short
		# made a two-tick difference decide between the deck and a long fall.
		room.drafts.append([heel, Land.foot(near, heel.x) + Vector2.DOWN * 11])
	# A fast line can coast over the first glacial notch. Stopping
	# cracks the thin middle, with the sheltered bank still below it.
	var glaze: bool = room.id == "flood_lamp"
	if glaze:
		var crossing := PackedVector2Array([far[-1], near[0]])
		room.decks.append({"surface":crossing, "tile":book.tile, "fracture":true})
	var door := Land.foot(far, edge - side * PORT)
	var top := Land.foot(far, low.x)
	room.lifts.append([low, top, key])
	room.switchback = {"side":side, "down":down, "mail":mail, "glaze":glaze, "flag":key, "door":door,
			"heel":heel, "low":low, "high":top, "near":near, "middle":middle, "far":far}
	var peer: Vector2 = book.base(next, book.RIGHT if side > 0 else book.LEFT)
	var options := {"landmark":art} if art >= 0 else {}
	options.merge(fittings)
	if down:
		book.connect_landings(next, peer, room, door, "", "", options)
	else:
		book.connect_landings(room, door, next, peer, lock, back, options)
	room.ports[-1].turn = -side


static func fit(hill) -> void:
	var trace: Dictionary = hill.route.switchback
	# A timber shoe catches a skier who holds forward at the end of each
	# landing. Its face is on the appropriate deck, not on the snow below.
	if not trace.mail:
		Buffer.new().mount(hill, hill.rider, hill.ground, trace.heel.x, trace.side, "", false)
	Buffer.new().mount(hill, hill.rider, trace.far, trace.door.x, -trace.side, "", false)
	if trace.down:
		# The second lamp must be visible from the upper lip through the
		# moving mine veil, before committing to either drop.
		_wick(hill, trace.near, trace.near[0 if trace.side > 0 else -1].x + trace.side * 401)
		var drop: Vector2 = trace.near[-1 if trace.side > 0 else 0]
		_wick(hill, hill.ground, drop.x + trace.side * 132)
	elif not trace.mail:
		var rim: Vector2 = trace.near[0 if trace.side > 0 else -1]
		_wick(hill, trace.near, rim.x + trace.side * 83)
		if not trace.middle.is_empty():
			var crown: Vector2 = trace.middle[0 if trace.side > 0 else -1]
			_wick(hill, trace.middle, crown.x + trace.side * 79)


static func _wick(hill, shelf: PackedVector2Array, x: float) -> void:
	var mine: bool = hill.route.switchback.down
	var lamp := Sprite2D.new()
	Lamp.fit(lamp, Lamp.PIT if mine else Lamp.BRASS, 92,
			Vector2(175, 540) if mine else Vector2(106, 579))
	var radius := (102 if mine else 68) * lamp.scale.x
	lamp.position = Vector2(x, maxf(Land.foot(shelf, x-radius).y, Land.foot(shelf, x+radius).y) + 2)
	lamp.z_index = -4
	hill.add_child(lamp)
	hill.lamps.append(lamp)
	Lamp.spill(lamp, Lamp.glass(lamp), Vector2(208, 194), Lamp.BLUE if mine else Lamp.AMBER, 0.46)


static func overlook(trace: Dictionary, at: Vector2) -> Vector2:
	if not trace.down: return Vector2.ZERO
	# Look ahead and down only when poised above an open drop. Return
	# framing to the boots during the fall, also on the return lift.
	var bias := 0.0
	for rail: PackedVector2Array in [trace.far, trace.near]:
		var edge := rail[-1 if trace.side > 0 else 0]
		var dx := absf(edge.x - at.x)
		var dy := absf(edge.y - (at.y + 24.0))
		bias = maxf(bias, (1.0 - smoothstep(65, 495, dx)) * (1.0 - smoothstep(16, 180, dy)))
	return Vector2(57.0 * trace.side, 92) * bias


static func trip(hill, here: Vector2) -> void:
	var trace: Dictionary = hill.route.switchback
	if GameManager.has_story_flag(trace.flag) or not hill.rider.is_on_floor():
		return
	var plate: Vector2 = trace.heel if trace.down else trace.door
	if absf(here.x - plate.x) > (254 if trace.down else 176) or absf(here.y + 24.0 - plate.y) > 20:
		return
	GameManager.set_story_flag(trace.flag)
	SoundManager.play_pipe(0)
	SaveSystem.save()
