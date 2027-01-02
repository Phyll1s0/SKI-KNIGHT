extends RefCounted

# Trace the unbroken stretch of snow on this floor. Cables, open air
# and the advertised landing of a jump never count as snow underfoot.
const SEAM := 1.0


static func follow(runs: Array, boot: Vector2, aim: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array()
	var way := signf(aim.x - boot.x)
	if absf(aim.x - boot.x) < 32:
		return line
	# Work in travel order, keeping a ridge and the tunnel below it
	# separate even when they have identical horizontal limits.
	var edges: Array[Vector4] = []
	for run in runs:
		if run[2]: continue
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		if (b.x - a.x) * way < 0:
			a = run[1]
			b = run[0]
		if is_equal_approx(a.x, b.x) or (a.x - aim.x) * way >= 0 or (b.x - boot.x) * way <= 0:
			continue
		edges.append(Vector4(a.x, a.y, b.x, b.y))
	var foot := boot
	for i in edges.size():
		var distance := 12.0 if i == 0 else SEAM
		var onward := foot
		var at := foot
		for edge in edges:
			if (edge.x - foot.x) * way > SEAM or (edge.z - foot.x) * way < 0.01:
				continue
			var x := foot.x if (foot.x - edge.x) * way >= 0 else edge.x
			var y := remap(x, edge.x, edge.z, edge.y, edge.w)
			var gap := absf(foot.y - y)
			if gap >= distance:
				continue
			distance = gap
			at = Vector2(x, y)
			onward = Vector2(edge.z, edge.w)
			if is_zero_approx(gap):
				break
		if onward == foot:
			break
		if line.is_empty():
			line.append(at)
		if (onward.x - aim.x) * way >= 0:
			var end := Vector2(aim.x, remap(aim.x, at.x, onward.x, at.y, onward.y))
			# A target on an isolated floor can share the same x.
			# Don't promise it is on this track.
			if absf(end.y - aim.y) > 70.0:
				return PackedVector2Array()
			line.append(end)
			break
		line.append(onward)
		foot = onward
	return line
