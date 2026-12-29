extends "res://tests/SkiTraversalAudit.gd"

# Mounted geometry and chart contacts. These visits do not certify a jump or a route.
const Land := preload("res://scripts/patrol/Relief.gd")
const Yard := preload("res://scripts/patrol/SpurLandmark.gd")
const Chart := preload("res://scripts/ui/PrintChart.gd")
const NEW := ["pine_cellar", "lamp_well", "fold_closet", "hammer_crypt", "moon_eye"]
const SPURS := ["siding", "saw_cradle", "sap_kiln", "night_green",
		"narrows", "sluice_house", "hour_house", "wind_mill", "dyer_hall", "kite_yard",
		"organ_loft", "sorting_gate", "casting_sun", "star_lobby", "moss_gate", "return_glow"]
const PARCELS := ["lamp_oil", "signal_hill", "cloud_spokes", "heel_brake", "fire_slope"]
const LAYERS := ["OutcropRock", "OutcropMinerals"]
var climbs := 0
var spurs := 0
var parcels := 0
var untouched := 0
var triangles := 0
var peak := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_survey.call_deferred()


func _survey() -> void:
	TrailOptions.values.titles = false
	var seen: Array[String] = []
	for map in ["ForestPost", "RimeWorks", "WindAbbey", "ChimeFault", "MoonTraverse"]:
		var world = load("res://scenes/maps/" + map + ".tscn").instantiate()
		get_tree().root.add_child(world)
		get_tree().current_scene = world
		var rider: CharacterBody2D = world.get_node("Player")
		world.get_node("HUD/Minimap").set_process(false)
		var chart := Chart.new()
		chart.collect(world)
		for room: Dictionary in world.book.routes.values():
			var selected: bool = room.id in NEW or room.id in SPURS or room.id in PARCELS
			if not selected and not room.has("switchback"):
				continue
			rider.travel_rescue_passage(room.origin + Vector2(265, Land.LINE - 24))
			world._refresh_room_membership()
			_expect(world.active.route.id == room.id, "wrong room " + room.id)
			if selected:
				_check(world.active, room)
				if room.id in SPURS:
					await _check_landmark(world.active, room, chart)
				seen.append(room.id)
			else:
				for layer in LAYERS:
					_expect(not world.active.has_node(layer), "unexpected layer " + room.id)
				untouched += 1
			await get_tree().process_frame
		get_tree().current_scene = self
		world.free()
		await get_tree().process_frame
	for id in NEW + SPURS + PARCELS:
		_expect(seen.count(id) == 1, "missing or duplicate cut " + id)
	_expect(climbs == 19 and spurs == 34 and parcels == 19 and untouched == 9, "unexpected survey extent")
	print("OUTCROP_TOTAL rooms=", seen.size(), " new_runs=", climbs, " spur_runs=", spurs,
			" parcel_runs=", parcels, " controls=", untouched, " triangles=", triangles, " max_vertices=", peak)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("OUTCROP_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_landmark(wing: Node2D, room: Dictionary, chart: Chart) -> void:
	# A doorway in night_green uses the same atlas as the ridge beacon.
	var matches := wing.get_children().filter(func(node):
		return node is Polygon2D and node.material is ShaderMaterial and node.material.shader == Yard.Motion \
				and node.material.get_shader_parameter("kind") == room.fold.tile)
	_expect(matches.size() == 1, room.id + " missing or duplicate ridge landmark")
	if matches.size() != 1:
		return
	var world := wing.get_parent()
	var point: Vector2 = matches[0].global_position
	GameManager.chart_ground(world.scene_file_path, room.id, point)
	for rail: PackedVector2Array in [room.ground, Yard.footing(room.fold)]:
		var boot := Land.foot(rail, room.fold.bearing)
		wing.rider.travel_rescue_passage(wing.to_global(boot) + Vector2.UP * 26)
		var contacts := 0
		var stamps := 0
		for tick in 12:
			await _frames(1)
			if wing.rider.is_on_floor():
				contacts += 1
			if chart.encounter(world, room.id):
				stamps += 1
		var on_shelf: bool = rail != room.ground
		_expect(contacts > 0 and stamps == int(on_shelf)
				and chart.landmark(room.id).is_empty() != on_shelf, room.id + " wrong landmark floor")
	var mark: Dictionary = chart.landmark(room.id)
	_expect(not mark.is_empty() and mark.toe.is_equal_approx(point)
			and mark.tile == room.fold.tile, room.id + " misplaced landmark")


func _check(wing: Node2D, room: Dictionary) -> void:
	var fresh: bool = room.id in NEW
	var parcel: bool = room.id in PARCELS
	var plan: Dictionary = room.get("parcel" if parcel else ("exposure" if fresh else "fold"), {})
	if plan.is_empty():
		_expect(false, "no plan in " + room.id)
		return
	var spaces: Array[Vector2] = []
	if fresh:
		climbs += plan.runs.size()
		spaces.append(plan.anchor)
		spaces.append(plan.seat)
	elif parcel:
		parcels += plan.runs.size()
		spaces.append(wing.marks[plan.post.part].position)
		if room.id == "heel_brake":
			spaces.append(wing.marks.sled_drum_free.position)
		for i in plan.runs.size():
			var leg: Array = plan.post.legs[i]
			var bank: PackedVector2Array = plan.runs[i]
			for x in leg:
				_expect(x >= bank[0].x and x <= bank[-1].x, room.id + " bearing in air")
			if i == plan.post.crest:
				_expect(plan.seat.x == leg[1], room.id + " misses rack")
	else:
		spurs += plan.runs.size()
	var floor_shape := wing.get_node("Snowline").get_child(0) as CollisionPolygon2D
	var floor_line := Land.bedrock(room.ground)
	_expect(floor_shape.polygon == floor_line, "valley reshaped " + room.id)
	var rails: Array[PackedVector2Array] = [room.ground]
	var toes: Array[PackedVector2Array] = [PackedVector2Array([floor_line[-1], floor_line[-2]])]
	for run: PackedVector2Array in plan.runs:
		_expect(_on_sill(wing, run), "missing one-way deck in " + room.id + str(run[0]))
		rails.append(run)
		for shell: PackedVector2Array in wing.shelves:
			if shell.size() > run.size() and shell.slice(0, run.size()) == run:
				var back := shell.slice(run.size())
				back.reverse()
				toes.append(back)
				break
	if rails.size() != toes.size():
		_expect(false, "no physical snow shell " + room.id)
		return
	var total := 0
	for key: String in LAYERS:
		var mesh := wing.get_node_or_null(key) as MeshInstance2D
		if not mesh or not mesh.texture or not mesh.mesh or mesh.mesh.get_surface_count() != 1:
			_expect(false, "missing single batch " + room.id + "/" + key)
			return
		_expect(mesh.transform == Transform2D.IDENTITY and mesh.z_index == -3 and mesh.visible
			and mesh.get_child_count() == 0, "displaced or interactive layer " + room.id)
		var buffers := mesh.mesh.surface_get_arrays(0)
		var points: PackedVector2Array = buffers[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = buffers[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = buffers[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = buffers[Mesh.ARRAY_INDEX]
		if points.is_empty() or uv.size() != points.size() or colors.size() != points.size() \
				or indices.is_empty() or indices.size() % 3 != 0:
			_expect(false, "bad buffers " + room.id)
			return
		total += points.size()
		var visible := PackedInt32Array()
		visible.resize(rails.size())
		var lanes := PackedInt32Array()
		var receiving := PackedInt32Array()
		receiving.resize(rails.size())
		for i in points.size():
			var p := points[i]
			var lane := _inside(p, rails, toes)
			if lane < 0 or not uv[i].is_finite() or uv[i] != uv[i].clamp(Vector2.ZERO, Vector2.ONE):
				_expect(false, "outside snow or atlas %s/%s %s uv=%s" % [room.id, key, p, uv[i]])
				return
			lanes.append(lane)
			if colors[i].a <= 0.08:
				continue
			visible[lane] += 1
			var edge := rails[lane]
			if p.y - _at(edge, p.x) < (26.5 if lane == 0 else 2.0):
				_expect(false, "paint on snow %s/%s %s" % [room.id, key, p])
				return
			if fresh and lane > 0:
				var way: int = plan.ways[lane - 1]
				var along := (p.x - edge[0 if way > 0 else -1].x) * way
				# The two ore chutes receive the rider under the outgoing
				# lip above them, not at the outer edge of the runout.
				if room.id == "hammer_crypt" and lane > 1:
					var chute: PackedVector2Array = rails[lane - 1]
					if absf(p.x - chute[0 if way > 0 else -1].x) < 220.0:
						receiving[lane] += 1
				elif along < minf(edge[-1].x - edge[0].x, 1050.0) * 0.47:
					receiving[lane] += 1
			elif parcel and lane > 0:
				var x: float = plan.post.legs[lane - 1][0]
				if absf(p.x - x) < 135.0:
					receiving[lane] += 1
			if (fresh or parcel) and lane > 0:
				for foot in spaces:
					if absf(p.x - foot.x) < 64 and p.y <= foot.y and p.y >= foot.y - 96:
						_expect(false, "busy object silhouette %s at %s" % [room.id, p])
						return
				for lower: PackedVector2Array in (plan.runs if parcel else plan.banks):
					if lower == edge or p.x < lower[0].x or p.x > lower[-1].x:
						continue
					var y := _at(lower, p.x)
					if y > _at(edge, p.x) and p.y + 6.0 > y:
						_expect(false, "lower traverse obscured %s at %s" % [room.id, p])
						return
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var center := (points[a] + points[b] + points[c]) / 3.0
			if lanes[a] != lanes[b] or lanes[a] != lanes[c] or lanes[a] != _inside(center, rails, toes):
				_expect(false, "diagonal crosses open air %s/%s %s" % [room.id, key, center])
				return
			triangles += 1
		for lane in rails.size():
			_expect(visible[lane] >= 3, "empty %s/%s lane %d" % [room.id, key, lane])
			if lane > 0 and (fresh or parcel):
				_expect(receiving[lane] >= 3, "no landing mark %s/%s lane %d" % [room.id, key, lane])
	peak = maxi(peak, total)
	_expect(total < 16000, "large geometry batch " + room.id)
	print("OUTCROP_ROOM ", room.id, " runs=", plan.runs.size(), " vertices=", total)


# Compare to the actual collision chain. A visually plausible rail in a
# survey does not count when an installed segment differs or is absent.
func _on_sill(wing: Node2D, edge: PackedVector2Array) -> bool:
	for child in wing.get_children():
		if not child is StaticBody2D or child.get_child_count() != edge.size() - 1:
			continue
		var matches := true
		for i in child.get_child_count():
			var part := child.get_child(i) as CollisionPolygon2D
			if not part or not part.one_way_collision or part.polygon.size() < 2 \
					or part.polygon[0] != edge[i] or part.polygon[1] != edge[i + 1]:
				matches = false
				break
		if matches and child.transform == Transform2D.IDENTITY:
			return true
	return false


func _inside(p: Vector2, rails: Array[PackedVector2Array], toes: Array[PackedVector2Array]) -> int:
	if not p.is_finite():
		return -1
	for lane in rails.size():
		var edge := rails[lane]
		if p.x >= edge[0].x - 0.003 and p.x <= edge[-1].x + 0.003 \
				and p.y >= _at(edge, p.x) and p.y <= _at(toes[lane], p.x):
			return lane
	return -1


# Independently intersect a vertical line with the finished upper and
# lower edges. Avoid the renderer's own sampler when checking its output.
func _at(edge: PackedVector2Array, x: float) -> float:
	var lo := 0
	var hi := edge.size() - 1
	while hi > lo + 1:
		var m := (lo + hi) >> 1
		if x < edge[m].x:
			hi = m
		else:
			lo = m
	var d := edge[hi] - edge[lo]
	return edge[lo].y + (x - edge[lo].x) * d.y / d.x
