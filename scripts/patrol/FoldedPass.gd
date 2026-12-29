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
# side instead, with three drops back to the unbroken valley floor.
static func bend(book, room: Dictionary, next: Dictionary, side: int, art: int,
		down := false, lock := "", back := "", fittings := {}) -> void:
	var edge: float = room.width if side > 0 else 0.0
	var heel := Land.foot(room.ground, edge - side * 265.0)
	# Level both runners of the 200 px carriage. On a rising bank the
	# uphill side of its one-way collider can otherwise catch the skis.
	room.ground = book._station_sill(room.ground, edge - side * WINCH)
	var low := Land.foot(room.ground, edge - side * WINCH)
	# The second drum bell shares the return car's upright on these
	# east faces. Move the playable bell and its strike point together.
	if room.id in ["wind_vane_room", "last_orbit"]:
		room.sections[-1].bell_stops = [0.33, 0.61]
	var key: String = "turn_" + room.id
	var mail: bool = book.chapter == 1
	var near: PackedVector2Array
	var far: PackedVector2Array
	var middle := PackedVector2Array()
	var recovery := PackedVector2Array()
	if down:
		# Brake at each lamp to ski all three steps. At cruising speed the
		# skis can clear the short upper shelf, so the long bank below must
		# catch that flight too. Its upturned tip checks the final drop.
		if side > 0:
			near = _rail(room, book.tile, side, [
				Vector2(813, 674), Vector2(969, 693), Vector2(1206, 659), Vector2(1380, 655)])
			middle = _rail(room, book.tile, side, [
				Vector2(1172, 577), Vector2(1224, 577), Vector2(1362, 524), Vector2(1518, 524)])
		else:
			near = _rail(room, book.tile, side, [
				Vector2(828, 665), Vector2(974, 691), Vector2(1074, 684),
				Vector2(1210, 655), Vector2(1405, 655)])
			middle = _rail(room, book.tile, side, [
				Vector2(1240, 561), Vector2(1332, 547), Vector2(1518, 547)])
		far = _rail(room, book.tile, side, [
			Vector2(1544, 419), Vector2(1870, 419), Vector2(1970, 409), Vector2(2490, 409)])
	elif mail:
		# The first fold teaches the reversal without a jump. Stay on
		# the hoist to the top, then ski west over a single shoulder.
		near = _rail(room, book.tile, side, [
			Vector2(27, 594), Vector2(468, 594), Vector2(652, 579), Vector2(968, 526),
			Vector2(1110, 514), Vector2(1490, 530), Vector2(1850, 530),
			Vector2(1990, 514), Vector2(2400, 514)])
		far = near
		room.lifts.append([heel, Land.foot(near, heel.x)])
	elif book.chapter == 3 or book.chapter == 5:
		# The first and last flats are also the wind column and cable
		# stations. Shape the two jumps between them, never the berths.
		# Below both gaps one continuous runout leads back to the wind.
		# Carry the middle grade almost to the second lip. A long flat
		# here builds enough speed to fly over the catch bank on a miss.
		if book.chapter == 3 and side > 0:
			# Wind vane. A short high step, then a long, low crossing.
			# In both abbey rooms the tail bends back down to keep a
			# second fall below the injury threshold after a late stop.
			recovery = _rail(room, book.tile, side, [
				Vector2(456, 746), Vector2(685, 713), Vector2(902, 710),
				Vector2(1128, 682), Vector2(1330, 690), Vector2(1540, 701)])
			near = _rail(room, book.tile, side, [
				Vector2(0, 581), Vector2(397, 581), Vector2(548, 565), Vector2(653, 565)])
			middle = _rail(room, book.tile, side, [
				Vector2(797, 513), Vector2(969, 518), Vector2(1148, 495), Vector2(1196, 495)])
			far = _rail(room, book.tile, side, [
				Vector2(1368, 476), Vector2(1526, 463), Vector2(1860, 463),
				Vector2(1978, 436), Vector2(2490, 436)])
		elif book.chapter == 3:
			# Storm walk. Carry speed over the notch before the high stair.
			recovery = _rail(room, book.tile, side, [
				Vector2(497, 752), Vector2(691, 741), Vector2(965, 709),
				Vector2(1190, 706), Vector2(1360, 718), Vector2(1550, 730)])
			near = _rail(room, book.tile, side, [
				Vector2(0, 581), Vector2(397, 581), Vector2(448, 594),
				Vector2(643, 560), Vector2(713, 560)])
			middle = _rail(room, book.tile, side, [
				Vector2(881, 535), Vector2(1002, 544), Vector2(1178, 522), Vector2(1222, 522)])
			far = _rail(room, book.tile, side, [
				Vector2(1362, 463), Vector2(1860, 463), Vector2(1978, 436), Vector2(2490, 436)])
		elif side > 0:
			# Last orbit. Gather speed on the low terrace before the long rise.
			recovery = _rail(room, book.tile, side, [
				Vector2(456, 753), Vector2(650, 726), Vector2(937, 704),
				Vector2(1070, 700), Vector2(1330, 623), Vector2(1540, 614)])
			near = _rail(room, book.tile, side, [
				Vector2(0, 581), Vector2(397, 581), Vector2(451, 596),
				Vector2(610, 562), Vector2(696, 562)])
			middle = _rail(room, book.tile, side, [
				Vector2(866, 521), Vector2(992, 528), Vector2(1177, 504), Vector2(1232, 504)])
			far = _rail(room, book.tile, side, [
				Vector2(1386, 421), Vector2(1850, 421), Vector2(1990, 399), Vector2(2490, 399)])
		else:
			# East eye. Take the tallest stair first. The slanted shelf
			# continues the climb, then levels out before a shorter jump.
			recovery = _rail(room, book.tile, side, [
				Vector2(467, 741), Vector2(680, 708), Vector2(893, 702),
				Vector2(1085, 642), Vector2(1330, 576), Vector2(1540, 566)])
			near = _rail(room, book.tile, side, [
				Vector2(0, 581), Vector2(397, 581), Vector2(455, 600),
				Vector2(634, 565), Vector2(722, 565)])
			middle = _rail(room, book.tile, side, [
				Vector2(868, 471), Vector2(976, 471), Vector2(1186, 430), Vector2(1233, 430)])
			far = _rail(room, book.tile, side, [
				Vector2(1371, 365), Vector2(1850, 365), Vector2(1990, 343), Vector2(2490, 343)])
		room.drafts.append([heel, Land.foot(near, heel.x) + Vector2.DOWN * 11])
	else:
		# Let a missed leap land on the bank below the split, not at the
		# bottom of the shaft. It never reaches the gate in one jump.
		recovery = _rail(room, book.tile, side, [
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
			"heel":heel, "low":low, "high":top, "near":near, "middle":middle, "far":far,
			"recovery":recovery}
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
		# Mark the actual downhill edges on both short shelves. Keep the
		# valley light below the final drop where it can be seen from above.
		for rail: PackedVector2Array in [trace.middle, trace.near]:
			var ledge := rail[-1 if trace.side > 0 else 0]
			_wick(hill, rail, ledge.x - trace.side * 82, trace.side < 0)
		var drop: Vector2 = trace.near[-1 if trace.side > 0 else 0]
		_wick(hill, hill.ground, drop.x + trace.side * 132)
	elif not trace.mail:
		var rim: Vector2 = trace.near[0 if trace.side > 0 else -1]
		_wick(hill, trace.near, rim.x + trace.side * 83)
		if not trace.middle.is_empty():
			var crown: Vector2 = trace.middle[0 if trace.side > 0 else -1]
			_wick(hill, trace.middle, crown.x + trace.side * 79)
			_ski_marks(hill, trace)


# Only the paired uphill launches carry tracks. Let two narrow grooves
# fade out before the snow ends, leaving the return bank unmarked.
static func _ski_marks(hill, trace: Dictionary) -> void:
	var marks := Node2D.new()
	marks.name = "TakeoffTracks"
	marks.z_index = -2
	var side: int = trace.side
	marks.draw.connect(func() -> void:
		var shade := PackedColorArray()
		var glint := PackedColorArray()
		for i in 5:
			var pressure := 1.0 - absf(i - 2.0) * 0.5
			shade.append(Color("#264468", pressure * 0.86))
			glint.append(Color("#f3ffff", pressure * 0.92))
		for rail: PackedVector2Array in [trace.near, trace.middle]:
			var lip := rail[0 if side > 0 else -1]
			for runner in 2:
				var cut := PackedVector2Array()
				for i in 5:
					var inset := 49.0 - 6.5 * i - 2.0 * runner
					var snow := Land.foot(rail, lip.x + side * inset)
					cut.append(snow + Vector2.DOWN * (1.35 + 2.7 * runner + 0.18 * i * (4 - i)))
				marks.draw_polyline_colors(cut, shade, 1.55, true)
				marks.draw_polyline_colors(Transform2D(0, Vector2.DOWN) * cut, glint, 1.0, true)
	)
	hill.add_child(marks)


static func _wick(hill, shelf: PackedVector2Array, x: float, left_drop := false) -> void:
	var trace: Dictionary = hill.route.switchback
	var mine: bool = trace.down
	var lamp := Sprite2D.new()
	# Reflect the pinned foot with the glass. Keep both bases at their
	# existing positions and the illumination on the side of the gap.
	var pin := Vector2(175, 540) if mine else Vector2(106, 579)
	var cut := Lamp.PIT if mine else Lamp.BRASS
	if left_drop or (not mine and trace.side > 0):
		lamp.flip_h = true
		pin.x = cut.size.x - pin.x
	Lamp.fit(lamp, cut, 92, pin)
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
	for rail: PackedVector2Array in [trace.far, trace.middle, trace.near]:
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
