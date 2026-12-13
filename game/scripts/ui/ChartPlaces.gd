extends RefCounted

# The room survey can reach over a ridge, but a landmark stamp cannot.
# Never reconstruct a visit from fog cells or from a list of available rooms.
const PRIORITY := {"boss": 89, "savepoint": 84, "shop": 82, "cave": 76}


static func collect(map: Node, survey) -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	for group: String in ["shop", "savepoint", "room_shortcut", "portal"]:
		for node: Node2D in map.get_tree().get_nodes_in_group(group):
			if not map.is_ancestor_of(node) or not node.is_visible_in_tree():
				continue
			var kind := group
			if group == "room_shortcut":
				if not "into_wall" in node or not node.into_wall:
					continue
				kind = "boss" if node.keeper_index >= 0 else "cave"
			elif group == "portal":
				kind = "cave"
			var foot := node.global_position
			foot.y = survey.nearest_floor(foot + Vector2.DOWN * 12, 87.0)
			var key := "%s:%d:%d" % [kind, roundi(node.global_position.x), roundi(node.global_position.y)]
			sites.append(
				{
					"kind": kind,
					"pos": foot,
					"key": key,
					"node": node,
					"priority": PRIORITY[kind],
					"room": survey.room_at(foot + Vector2.UP * 18)
				}
			)
	# An unloaded route has no live nodes. Retain only the impressions that
	# were made there while its hillside was actually under the skis.
	if map.has_method("survey_routes"):
		for key: String in GameManager.sighted_places.get(map.scene_file_path, {}):
			var parts := key.split(":")
			if parts.size() != 3 or not PRIORITY.has(parts[0]):
				continue
			var pos := Vector2(parts[1].to_float(), parts[2].to_float())
			if is_instance_valid(map.active) and map.active.view.has_point(pos):
				continue
			var id: String = survey.room_at(pos)
			if not id.is_empty():
				sites.append(
					{
						"kind": parts[0],
						"pos": pos,
						"room": id,
						"key": key,
						"priority": PRIORITY[parts[0]],
						"node": null
					}
				)
	return sites


static func encounter(scene: String, here: Vector2, points: Array[Dictionary]) -> bool:
	var changed := false
	var visited: Dictionary = GameManager.sighted_places.get(scene, {})
	for point in points:
		if visited.has(point.key):
			continue
		var gap: Vector2 = point.pos - here
		if absf(gap.x) > 94 or absf(gap.y - 24) > 50:
			continue
		if not is_instance_valid(point.node) or not point.node.is_visible_in_tree():
			continue
		if not point.room.is_empty() and not GameManager.is_room_discovered(scene, point.room):
			continue
		visited[point.key] = true
		changed = true
	if changed:
		GameManager.sighted_places[scene] = visited
	return changed


static func visible(scene: String, point: Dictionary, rooms: Array[Dictionary]) -> bool:
	if not GameManager.sighted_places.get(scene, {}).has(point.key):
		return false
	if not point.room.is_empty() and not GameManager.chart_has_room(scene, point.room):
		return false
	if point.kind == "cave":
		for room in rooms:
			for edge in room.exits:
				if (
					edge.get("hidden", false)
					and edge.position.distance_to(point.pos) < 84
					and not GameManager.chart_has_room(scene, edge.target_room)
				):
					return false
	return true


static func services(scene: String, points: Array[Dictionary], rooms: Array[Dictionary]) -> Dictionary:
	var known := {}
	for point in points:
		if point.kind == "cave" or point.room.is_empty() or not visible(scene, point, rooms):
			continue
		if not known.has(point.room):
			known[point.room] = []
		if point.kind not in known[point.room]:
			known[point.room].append(point.kind)
	return known


static func marker(point: Dictionary, offset: Vector2, scale: float, compact: bool) -> Dictionary:
	var toe: Vector2 = offset + point.pos * scale
	var mark := {
		"kind": point.kind,
		"point": point,
		"toe": toe,
		"priority": point.priority,
		"anchor": toe - Vector2(0, 12 if compact else 20),
		"draw_kind": "point",
		"destination": "",
		"target": "",
		"peer": Vector2.INF,
		"sill": Vector2.INF
	}
	return mark
