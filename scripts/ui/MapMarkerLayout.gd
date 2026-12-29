extends RefCounted

const _MAX_LAYOUT_RINGS := 5
const _RING_SLOTS := 12

static func layout(
		markers: Array[Dictionary],
		bounds: Rect2,
		minimum_distance: float = 16.0,
		cluster_distance: float = 9.0,
		trails: Array = []
	) -> Array[Dictionary]:
	if markers.is_empty():
		return []
	var clusters := _cluster_same_kind(markers, cluster_distance)
	clusters.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var priority_a := int(a.get("priority", 0))
		var priority_b := int(b.get("priority", 0))
		if priority_a != priority_b:
			return priority_a > priority_b
		var anchor_a: Vector2 = a.get("anchor", Vector2.ZERO)
		var anchor_b: Vector2 = b.get("anchor", Vector2.ZERO)
		if not is_equal_approx(anchor_a.y, anchor_b.y):
			return anchor_a.y < anchor_b.y
		if not is_equal_approx(anchor_a.x, anchor_b.x):
			return anchor_a.x < anchor_b.x
		return String(a.get("kind", "")) < String(b.get("kind", ""))
	)

	var output: Array[Dictionary] = []
	for cluster in clusters:
		var marker := cluster.duplicate(true)
		var anchor: Vector2 = marker.get("anchor", Vector2.ZERO)
		var chosen := _clamp_to_bounds(anchor, bounds)
		if not bool(marker.get("locked", false)):
			chosen = _find_available_position(anchor, bounds, output, minimum_distance, trails)
			if chosen == Vector2.INF:
				_merge_into_nearest(output, marker)
				continue
		marker["position"] = chosen
		output.append(marker)
	return output

static func _cluster_same_kind(markers: Array[Dictionary], cluster_distance: float) -> Array[Dictionary]:
	var clusters: Array[Dictionary] = []
	for source in markers:
		var marker := source.duplicate(true)
		var kind := String(marker.get("kind", "marker"))
		var anchor: Vector2 = marker.get("anchor", Vector2.ZERO)
		var marker_count := maxi(int(marker.get("count", 1)), 1)
		var merged := false
		if not bool(marker.get("locked", false)):
			for index in range(clusters.size()):
				var cluster := clusters[index]
				if bool(cluster.get("locked", false)) or String(cluster.get("kind", "")) != kind:
					continue
				var cluster_anchor: Vector2 = cluster.get("anchor", Vector2.ZERO)
				if cluster_anchor.distance_to(anchor) > cluster_distance:
					continue
				var old_count := maxi(int(cluster.get("count", 1)), 1)
				var total_count := old_count + marker_count
				cluster["anchor"] = (cluster_anchor * old_count + anchor * marker_count) / float(total_count)
				cluster["count"] = total_count
				cluster["priority"] = maxi(int(cluster.get("priority", 0)), int(marker.get("priority", 0)))
				var members: Array = cluster.get("members", [])
				members.append(marker)
				cluster["members"] = members
				clusters[index] = cluster
				merged = true
				break
		if merged:
			continue
		marker["count"] = marker_count
		marker["members"] = [marker.duplicate(true)]
		clusters.append(marker)
	return clusters

static func _find_available_position(
		anchor: Vector2,
		bounds: Rect2,
		placed: Array[Dictionary],
		minimum_distance: float,
		trails: Array
	) -> Vector2:
	# Stay on the same side of the road when moving a stamp off the rider.
	# A circular search alone tends to put a crowded camp below the snow.
	if not trails.is_empty():
		var best := Vector2.INF
		var distance := INF
		var step := minimum_distance * 0.25
		for lift in [0,1,2,3,4]:
			for dx in [0,-1,1,-2,2,-3,3,-4,4,-5,5,-6,6]:
				var spot := _clamp_to_bounds(anchor+Vector2(dx,-lift)*step,bounds)
				var cost := absf(spot.x-anchor.x) + absf(spot.y-anchor.y)*1.45
				if cost>=distance or not _is_available(spot,placed,minimum_distance): continue
				if _covers_snow(spot, trails, minimum_distance*0.39): continue
				if cost<1: return spot
				best = spot
				distance = cost
		if best.is_finite(): return best
	var candidates: Array[Vector2] = [_clamp_to_bounds(anchor, bounds)]
	for ring in range(1, _MAX_LAYOUT_RINGS + 1):
		var radius := minimum_distance * float(ring)
		for slot in range(_RING_SLOTS):
			var angle := TAU * float(slot) / float(_RING_SLOTS)
			candidates.append(_clamp_to_bounds(anchor + Vector2.from_angle(angle) * radius, bounds))
	for candidate in candidates:
		if _is_available(candidate, placed, minimum_distance):
			return candidate
	return Vector2.INF

static func _covers_snow(spot: Vector2, trails: Array, radius: float) -> bool:
	for path: PackedVector2Array in trails:
		if spot.x < path[0].x-radius or spot.x > path[-1].x+radius: continue
		for i in range(1,path.size()):
			if path[i].x<spot.x-radius: continue
			if path[i-1].x>spot.x+radius: break
			var surface := Geometry2D.get_closest_point_to_segment(spot,path[i-1],path[i])
			if spot.distance_squared_to(surface) < radius*radius: return true
	return false

static func _is_available(position: Vector2, placed: Array[Dictionary], minimum_distance: float) -> bool:
	for marker in placed:
		var occupied: Vector2 = marker.get("position", marker.get("anchor", Vector2.ZERO))
		if occupied.distance_to(position) < minimum_distance:
			return false
	return true

static func _clamp_to_bounds(position: Vector2, bounds: Rect2) -> Vector2:
	return Vector2(
		clampf(position.x, bounds.position.x, bounds.end.x),
		clampf(position.y, bounds.position.y, bounds.end.y)
	)

static func _merge_into_nearest(output: Array[Dictionary], marker: Dictionary) -> void:
	if output.is_empty():
		marker["position"] = marker.get("anchor", Vector2.ZERO)
		output.append(marker)
		return
	var anchor: Vector2 = marker.get("anchor", Vector2.ZERO)
	var nearest_index := 0
	var nearest_distance := INF
	for index in range(output.size()):
		var position: Vector2 = output[index].get("position", Vector2.ZERO)
		var distance := position.distance_squared_to(anchor)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_index = index
	var target := output[nearest_index]
	target["count"] = int(target.get("count", 1)) + int(marker.get("count", 1))
	var merged_kinds: Array = target.get("merged_kinds", [String(target.get("kind", "marker"))])
	var marker_kind := String(marker.get("kind", "marker"))
	if marker_kind not in merged_kinds:
		merged_kinds.append(marker_kind)
	target["merged_kinds"] = merged_kinds
	output[nearest_index] = target
