extends RefCounted

# The cut follows the finished snow shell, including its clipped lip. Never
# extend stone across a jump or down to the next one-way deck. An outcrop
# lower down the valley picks up the same material where the seam resurfaces.
const Land := preload("res://scripts/patrol/Relief.gd")
const GRAIN := [Land._ROOTS, Land._BLUE, Land._LEE, Land._RUST, Land._QUARTZ]
const VEIN := [Land._OCHRE, Land._CORE, Land._SLATE, Land._OCHRE, Land._QUARTZ]
const TONE := [Color("#f7d7adea"), Color("#b2efffea"), Color("#c9d4edde"),
		Color("#ffa781e9"), Color("#dfd5ffed")]
const GLINT := [Color("#ffce89ef"), Color("#ccf5fff5"), Color("#afc8e3e3"),
		Color("#ffc174ea"), Color("#ffdfb8f2")]
# Horizontal drift per pixel of burial. The fault in the mine dips west.
const DIP := [0.32, -0.21, 0.62, -0.39, 0.15]


static func dress(wing) -> void:
	var room: Dictionary = wing.route
	var ascent := room.has("exposure")
	var parcel := room.has("parcel")
	if not ascent and not parcel and not room.has("fold"):
		return
	var plan: Dictionary = room.parcel if parcel else (room.exposure if ascent else room.fold)
	var act: int = room.chapter
	var beds := Land.StonePrint.new(Land._LUNAR if act == 5 else Land._SOIL)
	var veins := Land.StonePrint.new(Land._LUNAR if act == 5 else Land.Contour.PLATES)
	var roots := PackedVector2Array()
	for k in plan.runs.size():
		var edge: PackedVector2Array = plan.runs[k]
		var toe := _underside(wing.shelves, edge)
		if toe.is_empty():
			continue
		var width := edge[-1].x - edge[0].x
		if parcel:
			_delivery(edge, toe, plan.post.legs[k], beds, veins, act, k == plan.post.crest)
			roots.append(Land.foot(edge, plan.post.legs[k][0]))
		elif ascent:
			# Read each leg in its own direction, even where it overlaps
			# the previous one. Gather the vein beneath the receiving end.
			var way: int = plan.ways[k]
			var start := edge[0 if way > 0 else -1].x
			var span := minf(width, 1050.0)
			# A drop from an ore chute falls into the middle of a much
			# wider bank. Centre the broken vein under that drop, leaving
			# the long emergency runout as untouched snow.
			if k > 0 and k <= plan.turns.size():
				var drop: Vector2 = plan.turns[k - 1]
				var offset := (drop.x - start) * way
				if offset > 0 and offset < width and Land.foot(edge, drop.x).y > drop.y + 60.0:
					start += way * clampf(offset - span * 0.42, 0.0, width - span)
			var face := Land.CutFace.new(edge, toe, start, start + way * span)
			_pocket(face, beds, veins, act)
			roots.append(Land.foot(edge, start + way * span * 0.32))
			# Let long traverses go quiet before the far shoulder comes up.
			var reach := 0.0
			for bend: Vector2 in plan.turns:
				if bend.x < edge[0].x or bend.x > edge[-1].x:
					continue
				if absf(Land.foot(edge, bend.x).y - bend.y) < 0.25:
					reach = maxf(reach, (bend.x - start) * way)
			if reach > 1230.0:
				var next := start + way * reach
				var takeoff := Land.CutFace.new(edge, toe,
						next - way * minf(reach * 0.39, 660.0), next)
				_tongue(takeoff, veins, act)
		else:
			# Older spur cuts are bidirectional. Put a pair of broken ends
			# on the two real sides of each gap. A continuous viaduct only
			# has one large inclusion, directly under its working landmark.
			var before: bool = k > 0
			var after: bool = k + 1 < plan.runs.size()
			if not before and not after:
				var center := clampf(plan.bearing, edge[0].x, edge[-1].x)
				var a := maxf(edge[0].x, center - 510.0)
				var b := minf(edge[-1].x, center + 510.0)
				_pocket(Land.CutFace.new(edge, toe, a, b), beds, veins, act)
				roots.append(Land.foot(edge, center))
			else:
				var extent := minf(810.0, width * (0.5 if before and after else 1.0))
				if before:
					_pocket(Land.CutFace.new(edge, toe, edge[0].x, edge[0].x + extent), beds, veins, act)
				if after:
					_pocket(Land.CutFace.new(edge, toe, edge[-1].x, edge[-1].x - extent), beds, veins, act)
					var other: PackedVector2Array = plan.runs[k + 1]
					roots.append(edge[-1].lerp(other[0], 0.5))
	_valley(room.ground, roots, beds, veins, act)
	# Fade only the stone behind the working objects.
	var spaces: Array[Vector2] = []
	if ascent:
		spaces.append(plan.anchor)
		spaces.append(plan.seat)
	elif parcel:
		spaces.append(plan.seat)
		if plan.has("brake"):
			spaces.append(plan.brake)
	for point in spaces:
		_reserve(beds, point)
		_reserve(veins, point)
	beds.hang(wing, "OutcropRock")
	veins.hang(wing, "OutcropMinerals")


# A longer run has a broken tongue below its departure. On short
# crossings the pocket itself runs out towards the lip. Either way
# the bearing comes from the next turn, including the two ore drops.
static func _delivery(edge: PackedVector2Array, toe: PackedVector2Array, leg: Array,
		beds: Land.StonePrint, veins: Land.StonePrint, act: int, last: bool) -> void:
	var landing: float = leg[0]
	var end: float = leg[1]
	var way := signf(end - landing)
	var reach := absf(end - landing)
	var span := minf(edge[-1].x - edge[0].x, clampf(reach * 0.74, 430.0, 865.0))
	var left := clampf(landing - span * (0.31 if way > 0 else 0.69), edge[0].x, edge[-1].x - span)
	var start := left if way > 0 else left + span
	_pocket(Land.CutFace.new(edge, toe, start, start + span * way), beds, veins, act)
	var open := (end - start) * way - span
	if not last and open > 205.0:
		var tip := Land.CutFace.new(edge, toe, end - way * minf(open * 0.91, 500.0), end)
		_tongue(tip, veins, act)


static func _underside(shells: Array, edge: PackedVector2Array) -> PackedVector2Array:
	for shell: PackedVector2Array in shells:
		if shell.size() > edge.size() and shell[0] == edge[0] and shell.slice(0, edge.size()) == edge:
			var toe := shell.slice(edge.size())
			toe.reverse()
			return toe
	return PackedVector2Array()


static func _reserve(sheet: Land.StonePrint, foot: Vector2) -> void:
	for k in sheet.points.size():
		var p := sheet.points[k] - foot
		if absf(p.x) > 132.0 or p.y > 0.0 or p.y < -155.0:
			continue
		var fade := maxf(smoothstep(70.0, 132.0, absf(p.x)), smoothstep(98.0, 155.0, -p.y))
		var shade := sheet.shades[k]
		shade.a *= fade
		sheet.shades[k] = shade


static func _valley(ground: PackedVector2Array, roots: PackedVector2Array,
		beds: Land.StonePrint, veins: Land.StonePrint, act: int) -> void:
	# Intersect each dipping seam with the valley, rather than stamping a
	# stripe at every fixed interval. Coalesce closely stacked shelves.
	var pivots := PackedFloat32Array()
	for root: Vector2 in roots:
		var x := root.x
		for _step in 5:
			var depth := maxf(0.0, Land.foot(ground, x).y - root.y)
			x = root.x + depth * DIP[act - 1]
		var crowded := false
		for previous: float in pivots:
			if absf(x - previous) < 675.0:
				crowded = true
				break
		if not crowded:
			pivots.append(x)
	pivots.sort()
	for k in pivots.size():
		var pivot := pivots[k]
		var a := maxf(ground[0].x, pivot - 610.0)
		var b := minf(ground[-1].x, pivot + 610.0)
		if k > 0:
			a = maxf(a, (pivot + pivots[k - 1]) * 0.5)
		if k + 1 < pivots.size():
			b = minf(b, (pivot + pivots[k + 1]) * 0.5)
		var bank := Land.CutFace.new(ground, PackedVector2Array(), a, b)
		var joint := bank.along(pivot)
		# Fragments collecting at the foot are cooler and less distinct
		# than the freshly exposed stone tucked into the landing above.
		if act == 2:
			bank.lay(beds, Land._BOULDERS, 0.02, 0.97, [
				0,0.6,0.61, 0.19,0.29,0.74, 0.43,0.35,0.96, 0.77,0.17,0.88, 1,0.56,0.6
			], Color("#aabad6bb"))
		var side := 1.0 if DIP[act - 1] > 0.0 else -1.0
		var tint: Color = TONE[act - 1]
		tint.a = 0.48
		bank.lay(beds, GRAIN[act - 1], joint - side * 0.43, joint + side * 0.51, [
			0,0.31,0.33, 0.22,0.16,0.62, 0.39,0.19,0.80, 0.47,0.04,0.76,
			0.58,0.27,0.92, 0.77,0.38,0.87, 1,0.69,0.71
		], tint)
		# A vein showing through drift has softer edges and less contrast
		# than the same fresh fracture high on the shelf. Bury thin tips
		# first so a fork cannot read like an arrow on the snow.
		var first := veins.points.size()
		_seam(bank, veins, act, joint - side * 0.11, joint + side * 0.27)
		for i in range(first, veins.points.size()):
			var shade := veins.shades[i]
			var depth := veins.points[i].y - Land.foot(ground, veins.points[i].x).y
			shade.a *= lerpf(0.16, 0.52, smoothstep(40, 182, depth))
			veins.shades[i] = shade


# Local distance runs inwards from a real lip. Leave the washed-out end
# of the snow alone. The mass is near the landing; the fine end trails
# into the run. All the profiles are clipped again at every snow knot.
static func _pocket(face: Land.CutFace, beds: Land.StonePrint, veins: Land.StonePrint, act: int) -> void:
	var stone: Rect2 = GRAIN[act - 1]
	var tint: Color = TONE[act - 1]
	match act:
		1:
			# A buried root ball with two shallow forks.
			face.lay(beds, stone, 0.02, 0.87, [
				0,0.18,0.2, 0.16,0.07,0.63, 0.29,0.12,0.96, 0.48,0.03,0.73,
				0.61,0.26,0.89, 0.77,0.22,0.52, 1,0.32,0.33
			], tint)
		2:
			# A blue lens pinched between the chips of dark till.
			face.lay(beds, Land._BOULDERS, 0.15, 0.94, [
				0,0.52,0.55, 0.29,0.25,0.91, 0.61,0.36,0.96, 0.76,0.49,0.79, 1,0.4,0.42
			], Color("#94abc5dd"))
			face.lay(beds, stone, 0.0, 0.69, [
				0,0.38,0.39, 0.24,0.12,0.96, 0.39,0.03,0.82, 0.48,0.25,0.73,
				0.65,0.09,0.43, 1,0.22,0.24
			], tint)
		3:
			# A blunt head and a long, scooped-out tail.
			face.lay(beds, stone, 0.04, 1.0, [
				0,0.45,0.47, 0.14,0.12,0.78, 0.22,0.04,0.9, 0.44,0.24,0.8,
				0.56,0.32,0.54, 0.76,0.2,0.4, 1,0.16,0.17
			], tint)
		4:
			# The downthrown block resumes the same bed a step lower.
			face.lay(beds, stone, 0.01, 0.42, [
				0,0.3,0.31, 0.53,0.07,0.58, 0.88,0.19,0.73, 1,0.25,0.66
			], tint)
			face.lay(beds, stone, 0.39, 0.96, [
				0,0.52,0.96, 0.23,0.39,0.88, 0.42,0.26,0.91, 0.78,0.31,0.67, 1,0.25,0.28
			], tint)
		5:
			# A split cluster of quartz growing from the underside.
			face.lay(beds, stone, 0.0, 0.9, [
				0,0.42,0.44, 0.24,0.22,0.84, 0.32,0.02,0.77, 0.38,0.27,0.95,
				0.58,0.06,0.8, 0.62,0.31,0.67, 0.79,0.18,0.53, 1,0.35,0.38
			], tint)
	_seam(face, veins, act, 0.13, 0.66)


static func _seam(face: Land.CutFace, veins: Land.StonePrint, act: int, a: float, b: float) -> void:
	var cut: Rect2 = VEIN[act - 1]
	var tint: Color = GLINT[act - 1]
	match act:
		1:
			face.lay(veins, cut, a, b, [
				0,0.09,0.1, 0.36,0.19,0.39, 0.57,0.46,0.61, 1,0.71,0.72
			], tint)
			face.lay(veins, cut, lerpf(a,b,0.36), lerpf(a,b,0.64), [
				0,0.33,0.38, 0.36,0.23,0.37, 1,0.09,0.1
			], tint)
		2:
			face.lay(veins, cut, a, b, [
				0,0.16,0.18, 0.23,0.07,0.41, 0.48,0.45,0.87, 0.55,0.31,0.62, 1,0.04,0.06
			], tint)
		3:
			Land._flute(face, veins, a, b, 0.09, 0.34)
			Land._flute(face, veins, lerpf(a,b,0.14), lerpf(a,b,1.38), 0.51, 0.31)
		4:
			face.lay(veins, cut, a, b, [
				0,0.04,0.06, 0.35,0.15,0.37, 0.49,0.27,0.42,
				0.51,0.68,0.83, 0.7,0.53,0.7, 1,0.35,0.37
			], tint)
		5:
			face.lay(veins, cut, a, b, [
				0,0.74,0.75, 0.28,0.41,0.86, 0.43,0.05,0.59,
				0.46,0.42,0.69, 0.7,0.28,0.5, 1,0.07,0.09
			], tint)


static func _tongue(face: Land.CutFace, veins: Land.StonePrint, act: int) -> void:
	face.lay(veins, VEIN[act - 1], 0.0, 1.0, [
		0,0.76,0.78, 0.31,0.48,0.68, 0.51,0.49,0.7, 0.72,0.13,0.53, 1,0.1,0.11
	], GLINT[act - 1])
