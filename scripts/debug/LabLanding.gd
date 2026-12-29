extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")


static func resolve(map: Node, destination: Dictionary) -> Vector2:
	if destination.has("at"):
		return destination.at
	var rider := map.get_node("Player") as CharacterBody2D
	if destination.kind == "起点":
		return rider.global_position
	if map.has_method("survey_routes"):
		var route: Dictionary = map.book.routes.get(destination.room, {})
		if route.is_empty():
			return Vector2.INF
		# The destination is not mounted yet. Its own collision blueprint is
		# available even though the actual body belongs to the previous room.
		for stop in route.stops:
			if stop.flag != destination.id:
				continue
			if stop.kind == "guard":
				return route.origin + Land.foot(route.ground, stop.place.x - 480) + Vector2.UP * 29
			return route.origin + stop.place + Vector2.UP * 29
		return route.origin + Land.foot(route.ground, 490) + Vector2.UP * 28
	var atlas = map.get_node_or_null("HUD/Minimap")
	if atlas == null:
		return Vector2.INF
	var survey = atlas._survey
	if survey.runs.is_empty():
		atlas._find_nodes()
	if destination.kind == "地标":
		var target := map.find_child(destination.id, true, false) as Node2D
		if not is_instance_valid(target):
			return Vector2.INF
		return nearest(map, target.global_position, "", 340.0)
	for room in survey.rooms:
		if room.id != destination.room:
			continue
		var center: Vector2 = room.rect.get_center()
		if destination.kind == "首领" and not room.exits.is_empty():
			center = room.exits[0].position + Vector2.RIGHT * 44
		return nearest(map, center, room.id)
	return Vector2.INF


static func nearest(map: Node, foot: Vector2, room := "", radius := INF) -> Vector2:
	var survey = map.get_node("HUD/Minimap")._survey
	var probes: Array = []
	for id in [room] if not room.is_empty() else survey.runs.keys():
		for run in survey.runs.get(id, []):
			var a: Vector2 = run[0]
			var b: Vector2 = run[1]
			if b.x < a.x:
				var swap := a
				a = b
				b = swap
			if run[2] or b.x - a.x < 1:
				continue
			var grade := absf((b.y - a.y) / (b.x - a.x))
			if grade > 0.82:
				continue
			var inset := minf(33, (b.x - a.x) * 0.45)
			var mid := clampf(foot.x, a.x + inset, b.x - inset)
			for x: float in [mid, a.x + inset, b.x - inset, lerpf(a.x, b.x, 0.5)]:
				var floor_point := a.lerp(b, (x - a.x) / (b.x - a.x))
				var distance := floor_point.distance_to(foot)
				if distance > radius:
					continue
				var point := floor_point + Vector2.UP * (28.0 + grade * 15.0)
				if not room.is_empty() and survey.room_at(point) != room:
					continue
				var score := distance + grade * 53.0
				probes.append([score, point])
	probes.sort_custom(func(a, b): return a[0] < b[0])
	var space := map.get_viewport().world_2d.direct_space_state
	var hull := RectangleShape2D.new()
	hull.size = Vector2(30, 48)
	var test := PhysicsShapeQueryParameters2D.new()
	test.shape = hull
	test.collision_mask = 1
	test.exclude = [map.get_node("Player").get_rid()]
	for choice in probes:
		test.transform = Transform2D(0.0, choice[1])
		if space.intersect_shape(test, 1).is_empty():
			return choice[1]
	return Vector2.INF


static func land(map: Node, point: Vector2) -> void:
	var player = map.get_node("Player")
	player.travel_rescue_passage(point)
	player._lab_brake = GameManager.developer_mode_enabled
	map._refresh_room_membership()
	var camera: Camera2D = player.get_node("Camera2D")
	camera.reset_smoothing()
	camera.force_update_scroll()
