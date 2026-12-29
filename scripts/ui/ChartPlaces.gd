extends RefCounted

# The room survey can reach over a ridge, but a landmark stamp cannot.
# Never reconstruct a visit from fog cells or from a list of available rooms.
const PRIORITY := {"boss": 89, "savepoint": 84, "shop": 82, "cave": 76}


static func stamp(kind: String, at: Vector2) -> String:
	return "%s:%d:%d" % [kind, roundi(at.x), roundi(at.y)]


static func collect(map: Node, survey) -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	var live := {}
	for group: String in ["shop", "savepoint", "room_shortcut", "chart_gate", "portal"]:
		for node: Node2D in map.get_tree().get_nodes_in_group(group):
			if not map.is_ancestor_of(node):
				continue
			# A valve or chute can open without rebuilding its hillside. Keep
			# it in the contact list, but never stamp it while behind the wall.
			if not node.is_visible_in_tree() and group not in ["room_shortcut","chart_gate"]:
				continue
			var kind := group
			if group == "room_shortcut" and "into_wall" in node:
				if not node.into_wall:
					continue
				kind = "boss" if node.keeper_index >= 0 else "cave"
			elif group in ["room_shortcut", "chart_gate", "portal"]:
				kind = "cave"
			var foot := node.global_position
			foot.y = survey.nearest_floor(foot + Vector2.DOWN * 12, 87.0)
			var key := stamp(kind, node.global_position)
			# A portal and its shortcut can share the same stamped mouth.
			if live.has(key):
				if not live[key].node.is_visible_in_tree() and node.is_visible_in_tree():
					live[key].node = node
				continue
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
			live[key] = sites.back()
	# An unloaded route has no live nodes. Retain only the impressions that
	# were made there while its hillside was actually under the skis.
	if map.has_method("survey_routes"):
		for key: String in GameManager.sighted_places.get(map.scene_file_path, {}):
			var parts := key.split(":")
			if live.has(key) or parts.size() != 3 or not PRIORITY.has(parts[0]):
				continue
			if not parts[1].is_valid_int() or not parts[2].is_valid_int():
				continue
			var pos := Vector2(parts[1].to_int(), parts[2].to_int())
			if is_instance_valid(map.active) and map.active.view.has_point(pos):
				continue
			var id: String = survey.room_at(pos)
			if parts[0] == "cave" and not _has_mouth(map.book.routes.get(id, {}), pos):
				continue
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


# An old slot remembers the ground under a visit. Don't stamp the new
# switchback above it, or keep a phantom door when the old one is gone.
static func _has_mouth(room: Dictionary, pos: Vector2) -> bool:
	for port in room.get("ports", []):
		var mouth: Vector2 = room.origin + port.place
		if mouth.round() == pos:
			return true
	return false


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
	if is_instance_valid(point.get("node")) and not point.node.is_visible_in_tree():
		return false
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


static func bearing(scene: String, id: String, rooms: Array[Dictionary], skier: Vector2,
		points: Array[Dictionary], survey) -> Dictionary:
	const Passes := preload("res://scripts/systems/KnownPasses.gd")
	return locate_exit(scene, id, rooms, Passes.next_exit(scene, id, rooms, skier), points, survey)


static func locate_exit(scene: String, id: String, rooms: Array[Dictionary], step: Dictionary,
		points: Array[Dictionary], survey) -> Dictionary:
	if step.is_empty():
		return {}
	if step.gate:
		for point in points:
			if point.kind not in ["cave", "boss"] or point.pos.distance_to(step.at) >= 81:
				continue
			if visible(scene, point, rooms):
				return {"at": point.pos, "key": point.key, "node": point.node}
		return {}
	# Junction coordinates describe a room boundary, often just above the
	# ramp. Place the clasp on that side's actual ink, never on a lower floor.
	var best := 110.0
	var mark := {}
	for run in survey.inked_runs(scene, id):
		if run[2]:
			continue
		var foot := Geometry2D.get_closest_point_to_segment(step.at, run[0], run[1])
		var gap := foot.distance_to(step.at)
		if gap < best:
			best = gap
			mark = {"at": foot}
	return mark


# The clasp borrows the real site's place. Never draw a second symbol on
# top of it, or introduce a new cave stamp just because a route passes there.
static func guide(markers: Array[Dictionary], step: Dictionary, offset: Vector2, scale: float, plot: Rect2) -> void:
	if step.is_empty():
		return
	var toe: Vector2 = offset + step.at * scale
	if not plot.has_point(toe):
		return
	if step.has("key"):
		for pin in markers:
			if pin.point.key == step.key:
				pin.guided = true
				pin.priority = 94
				return
		return
	markers.append({
		"kind": "bookmark", "guided": true, "priority": 94, "toe": toe,
		"anchor": toe + Vector2.UP * (15 if scale < 0.2 else 28)
	})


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
	if point.kind == "cave" and is_instance_valid(point.get("node")):
		var door: Node = point.node
		# The marked snow doors and the pin-operated mine hatch share a bank.
		# Use the door the rider visited and keep its original stamp.
		if door.is_in_group(&"chart_gate") or is_instance_valid(door.get("socket")):
			var front := door.get_node_or_null("RecessedMouth") as Sprite2D
			if front and front.texture and front.is_visible_in_tree():
				mark.front = front
	return mark


# An obstruction is not a visited passage. Follow the grate's live state
# only on surveyed snow, without giving it a key, a label or a destination.
static func shutters(markers: Array[Dictionary], survey, offset: Vector2, scale: float,
		clip: Rect2, small := false) -> void:
	for gate in survey.shutters:
		if not is_instance_valid(gate) or not gate.is_visible_in_tree():
			continue
		var grille := gate.get_node_or_null("Visual/SealedGrille") as Sprite2D
		if not grille or not grille.texture or not grille.is_visible_in_tree():
			continue
		var at := grille.global_position
		var id: String = survey.room_at(at)
		if id.is_empty() or id != GameManager.current_room_id or not GameManager.chart_shows(GameManager.current_room_scene, id, at):
			continue
		var toe := offset + at * scale
		if clip.has_point(toe):
			markers.append({"kind":"shutter", "priority":83, "grille":grille, "toe":toe,
					"anchor":toe - Vector2(0, 16 if small else 30)})
