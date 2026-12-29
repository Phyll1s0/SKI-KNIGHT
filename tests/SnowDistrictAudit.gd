extends "res://tests/SkiTraversalAudit.gd"

const District := preload("res://scripts/patrol/SnowDistricts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Arch := preload("res://scripts/systems/TrailUnderpass.gd")
const Underpass := preload("res://scripts/effects/Underpass.gdshader")
var total := 0
var surfaces := 0
var joints := 0
var bends := 0
var untouched: Array[String] = []
var cuts := [0, 0, 0, 0, 0]
var stacked := 0
var checked_feet := 0
var split_bays := 0
var crossings := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_survey.call_deferred()


func _survey() -> void:
	TrailOptions.values.titles = false
	for map in ["ForestPost", "RimeWorks", "WindAbbey", "ChimeFault", "MoonTraverse"]:
		var world = load("res://scenes/maps/" + map + ".tscn").instantiate()
		get_tree().root.add_child(world)
		get_tree().current_scene = world
		var rider: CharacterBody2D = world.get_node("Player")
		var start := surfaces
		var catchments := {}
		for room: Dictionary in world.book.routes.values():
			var kind := District.terrain(room.id)
			catchments[kind] = true
			_check_connections(world.book.routes, room.id, kind)
			rider.travel_rescue_passage(room.origin + Vector2(265, Land.LINE - 24))
			world._refresh_room_membership()
			_expect(world.active.route.id == room.id, "wrong hillside " + room.id)
			_check(world.active, rider)
			await get_tree().process_frame
		_expect(catchments.size() >= (2 if map == "ForestPost" else 3), "indistinct districts in " + map)
		print("DISTRICT ", map, " rooms=", world.book.routes.size(), " fields=", surfaces - start)
		get_tree().current_scene = self
		world.free()
		await get_tree().process_frame
	print("DISTRICTS ", total, " fields=", surfaces, " bends=", bends, " joints=", joints, " bare=", untouched)
	_expect(cuts == [1, 2, 2, 2, 2], "missing switchback sections " + str(cuts))
	_expect(stacked >= 9 and checked_feet > 60 and split_bays >= 6, "missing stacked arch coverage")
	print("ARCH_SEATS rooms=", stacked, " feet=", checked_feet, " split=", split_bays)
	_expect(crossings >= 100, "missing stacked snow shelves")
	print("OVERHEAD_CLEARANCE pairs=", crossings)
	_expect(total >= 215 and surfaces >= 900 and bends >= 50 and joints > 20, "five broad and distinct sets of riding conditions")
	_expect(untouched.is_empty(), "each district leaves a sign underfoot")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SNOW_DISTRICT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# Start from every room: a one-way return shouldn't hide an isolated pocket.
func _check_connections(routes: Dictionary, origin: String, kind: int) -> void:
	var connected: Array[String] = [origin]
	var i := 0
	while i < connected.size() and connected.size() < 4:
		for gate in routes[connected[i]].ports:
			if routes.has(gate.target) and gate.target not in connected and District.terrain(gate.target) == kind:
				connected.append(gate.target)
		i += 1
	_expect(connected.size() >= 4, "small terrain island at " + origin)


func _check(wing: Node2D, rider: CharacterBody2D) -> void:
	var room: Dictionary = wing.route
	_check_outcrop(wing, room)
	_check_bearings(wing, room)
	_check_clearance(wing, room)
	var type := District.terrain(room.id)
	_expect(type >= 0, "no geology for " + room.id)
	var snow: ShaderMaterial = wing.get_node("ExposedMountainside").material
	var support: Texture2D = snow.get_shader_parameter("roadbed")
	if type == Patch.TRACK and room.chapter in [2, 4]:
		var expected := District.Strata.VIADUCT if room.chapter == 2 else District.Strata.BRACES
		_expect(support == expected, "missing haulage footing in " + room.id)
	else:
		_expect(support == null, "haulage footing outside its district in " + room.id)
	total += 1
	var found := 0
	var primary := 0.0
	var secondary := 0.0
	var locations := []
	var ground_bands: Array[Patch] = []
	var crests: Array[Wake] = []
	for patch: Patch in rider.snow_patches:
		_expect(wing.is_ancestor_of(patch), "previous handoff leaked into " + room.id)
		if patch.get_parent() != wing or patch.bed != room.ground:
			continue
		for other in ground_bands:
			_expect(absf(other.position.x - patch.position.x) >= other.half_width + patch.half_width - 0.1,
					"two materials on one contact in " + room.id + " " + str(patch.position))
		ground_bands.append(patch)
		if patch.kind == type:
			found += 1
			primary += patch.half_width * 2
			locations.append([roundi(patch.position.x), roundi(patch.half_width * 2)])
		else:
			secondary += patch.half_width * 2
		if patch.joint:
			joints += 1
		var x := patch.position.x
		for t in [-0.92, 0.0, 0.92]:
			var foot := Land.foot(room.ground, x + t * patch.half_width)
			if patch.engaged:
				_expect(patch.touches(wing.to_global(foot)), "wrong collision " + room.id)
			_expect(not patch.touches(wing.to_global(foot + Vector2.UP * 42)), "false upper lane " + room.id)
		_check_runout(room, x, patch.half_width, patch.kind in [Patch.SLUSH, Patch.SCREE] or patch.joint)
	for node in wing.get_children():
		if not node is Wake or node.kind != Wake.SPRING:
			continue
		var x: float = node.position.x
		if absf(node.position.y - Land.foot(room.ground, x).y) > 1.0:
			continue
		crests.append(node)
		_check_runout(room, x, 115.0, false)
		for deck in room.decks:
			var edge: PackedVector2Array = deck.surface
			_expect(x < edge[0].x or x > edge[-1].x, "wind under a roof in " + room.id)
		if type == District.WIND:
			found += 1
			locations.append([roundi(x), int(node.way)])
	# Compare the length of actual contacts along the valley floor. A dry
	# high route is an alternative and a wind lip is a takeoff, not a floor.
	if type == District.WIND:
		_expect(not crests.is_empty(), "no open takeoff in " + room.id)
	else:
		_expect(primary > secondary, "other special surfaces outweigh the district in " + room.id)
	_check_bends(room, type, ground_bands, crests)
	if OS.has_environment("SKI_SURVEY"):
		print("EDGE ", room.id, " ", type, " ", JSON.stringify(locations))
	if not found:
		untouched.append(room.id)
	surfaces += found


func _check_runout(room: Dictionary, x: float, half: float, keep_clear: bool) -> void:
	var stops: Array[Vector2] = []
	for marker in room.stops + room.ports:
		if keep_clear or marker.get("kind", "") != "patrol":
			stops.append(marker.place)
	for pair in room.lifts + room.drafts:
		stops.append(pair[0])
		stops.append(pair[1])
	for at in stops:
		if absf(at.y - Land.foot(room.ground, at.x).y) < 105:
			_expect(absf(x - at.x) > half + 300.0, "crowded stop in %s at %s" % [room.id, at])


func _check_bends(room: Dictionary, type: int, bands: Array[Patch], crests: Array[Wake]) -> void:
	var path: PackedVector2Array = room.ground
	for i in range(1, path.size()):
		_expect(path[i].x > path[i-1].x, "folded profile in " + room.id)
	for bend in room.sections:
		if not bend.has("strip"):
			continue
		bends += 1
		var x: float = bend.strip
		var expected := Patch.POWDER if bend.act == Book.CORNICE_DRIFT else type
		var reason := "incorrect footing on the surveyed bend in %s" % room.id
		if expected == District.WIND:
			var direction := -1 if bend.west else 1
			_expect(crests.any(func(w): return is_equal_approx(w.position.x, x) and w.way == direction), reason)
		else:
			_expect(bands.any(func(s): return is_equal_approx(s.position.x, x) and s.kind == expected), reason)
		for i in range(1, path.size()):
			if absf(path[i].x - x) <= 510:
				var delta := path[i] - path[i-1]
				_expect(absf(delta.y) <= delta.x * 0.54, "steep lip in %s at %s" % [room.id, path[i]])
	if room.id == "boot_point":
		for end in [room.high_span[0], room.high_span[-1]]:
			var catch := bands.any(func(s): return s.kind == Patch.POWDER and absf(s.position.x - end.x) < 350)
			_expect(catch, "a soft return ashore on both ends of the ice")


# Inspect the meshes actually bound to the underpass shader. A column
# may pass behind a short shelf, but its full heel must land on one
# continuous snow line, never end on a diagonal in air. UV material
# identifies the lunar arch, which also carries a central column.
func _check_bearings(wing: Node2D, room: Dictionary) -> void:
	var runs: Array[PackedVector2Array] = []
	if room.has("parcel"):
		runs.append_array(room.parcel.runs)
	elif room.has("switchback"):
		for deck: Dictionary in room.decks:
			if deck.get("switchback", false):
				runs.append(deck.surface)
	else:
		return
	stacked += 1
	var count := 0
	var needed := 0
	for run in runs:
		needed += ceili((run[-1].x - run[0].x) / 750.0)
	var banks := runs.duplicate()
	banks.append(room.ground)
	var split := 0
	for obj in wing.get_children():
		var stone := obj as MeshInstance2D
		if not stone:
			continue
		var paint := stone.material as ShaderMaterial
		if not paint or paint.shader != Underpass:
			continue
		var points: PackedVector2Array = stone.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lunar: bool = stone.texture == Arch.VAULTS
		var shift := 1.0 if lunar else 6.0
		var belongs := false
		for line in runs:
			if points[0].x < line[0].x - 0.01 or points[-4].x > line[-1].x + 0.01:
				continue
			if absf(_at_column(line, points[0].x) + shift - points[0].y) < 0.05 \
					and absf(_at_column(line, points[-4].x) + shift - points[-4].y) < 0.05:
				belongs = true
				break
		if not belongs:
			continue
		count += 1
		var toes := [-1, -1, -1] if lunar else [-1, -1]
		for i in range(0, points.size(), 4):
			var t := float(i) / (points.size() - 4)
			var side := 0 if t <= 0.14 else (1 if t >= 0.86 else -1)
			if lunar and absf(t - 0.5) < 0.08:
				side = 2
			if side < 0:
				continue
			var foot := points[i + 3]
			var support := -1
			for j in banks.size():
				var bed: PackedVector2Array = banks[j]
				if foot.x >= bed[0].x - 0.01 and foot.x <= bed[-1].x + 0.01 \
						and absf(_at_column(bed, foot.x) + 10.0 - foot.y) < 0.15:
					support = j
					break
			if support < 0 or (toes[side] >= 0 and toes[side] != support):
				_expect(false, "arch ends in air or splits at %s in %s" % [foot, room.id])
				return
			toes[side] = support
		_expect(not toes.has(-1), "unverified column in " + room.id)
		if toes[0] != toes[1] or (lunar and toes[0] != toes[2]):
			split += 1
		checked_feet += toes.size()
	split_bays += split
	_expect(count == needed, "arch count %d/%d in %s" % [count, needed, room.id])
	print("ARCH_ROOM ", room.id, " bays=", count, " split=", split)


# Compare the painted underside to the lower ski line, including the
# lower lip when it ends between two samples of the upper face.
func _check_clearance(wing: Node2D, room: Dictionary) -> void:
	for deck: Dictionary in room.decks:
		var top: PackedVector2Array = deck.surface
		var underside := PackedVector2Array()
		for shell: PackedVector2Array in wing.shelves:
			if shell.size() > top.size() and shell.slice(0, top.size()) == top:
				underside = shell.slice(top.size())
				underside.reverse()
				break
		if underside.is_empty():
			continue # Hanging steps and breaks have no permanent rock face.
		for other: Dictionary in room.decks:
			var bed: PackedVector2Array = other.surface
			var left := maxf(top[0].x, bed[0].x)
			var right := minf(top[-1].x, bed[-1].x)
			if right <= left or top == bed:
				continue
			var below := false
			for point: Vector2 in underside + bed:
				if point.x < left or point.x > right:
					continue
				var foot := Land.foot(bed, point.x).y
				var gap := foot - Land.foot(top, point.x).y
				if gap <= 0:
					continue
				below = true
				var free_height := foot - Land.foot(underside, point.x).y
				if free_height < minf(84.0, gap * 0.8):
					_expect(false, "low overhang in %s at %s" % [room.id, point])
					return
			if below:
				crossings += 1


# Re-read the visible rock in the finished scene, including the clipped
# underside of every shelf. Test interiors as well as vertices so a chord
# cannot span open air between two perfectly legal takeoff points.
func _check_outcrop(wing: Node2D, room: Dictionary) -> void:
	var faces := ["SwitchbackBeds", "SwitchbackVeins"]
	if not room.has("switchback"):
		_expect(not wing.has_node(faces[0]) and not wing.has_node(faces[1]), "stray outcrop " + room.id)
		return
	cuts[int(room.chapter) - 1] += 1
	var shell := Land.bedrock(room.ground)
	var collision := wing.get_node("Snowline").get_child(0) as CollisionPolygon2D
	_expect(collision != null and collision.polygon == shell, "valley contacts changed " + room.id)
	var undersides: Array[PackedVector2Array] = [PackedVector2Array([shell[-1], shell[-2]])]
	var rails: Array[PackedVector2Array] = [room.ground]
	for deck: Dictionary in room.decks:
		if not deck.get("switchback", false):
			continue
		var surface: PackedVector2Array = deck.surface
		for edge: PackedVector2Array in wing.shelves:
			if edge.size() > surface.size() and edge.slice(0, surface.size()) == surface:
				var back := edge.slice(surface.size())
				back.reverse()
				undersides.append(back)
				break
		rails.append(surface)
	if rails.size() <= 1 or rails.size() != undersides.size():
		_expect(false, "missing real shelf outline in " + room.id)
		return
	var shown := PackedInt32Array()
	shown.resize(rails.size())
	var vertices := 0
	for id: String in faces:
		var ink := wing.get_node_or_null(id) as MeshInstance2D
		if not ink or not ink.mesh or ink.mesh.get_surface_count() != 1:
			_expect(false, "missing batched cut " + room.id + "/" + id)
			return
		_expect(ink.position == Vector2.ZERO and ink.z_index == -3 and ink.texture != null,
				"rock layer or origin differs from the snow " + room.id)
		var arrays := ink.mesh.surface_get_arrays(0)
		var points: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		vertices += points.size()
		if points.is_empty() or uv.size() != points.size() or tones.size() != points.size() \
				or indices.is_empty() or indices.size() % 3 != 0:
			_expect(false, "malformed cut " + room.id)
			return
		var lanes := PackedInt32Array()
		for i in points.size():
			var p := points[i]
			var lane := _inside_stone(p, rails, undersides)
			lanes.append(lane)
			if lane < 0:
				_expect(false, "paint outside rock in %s at %s" % [room.id, p])
				return
			if not uv[i].is_finite() or uv[i] != uv[i].clamp(Vector2.ZERO, Vector2.ONE):
				_expect(false, "sample outside plate in %s at %s" % [room.id, uv[i]])
				return
			if tones[i].a > 0.08:
				if p.y - Land.foot(rails[lane], p.x).y < (26.5 if lane == 0 else 2.0):
					_expect(false, "paint on ski surface in %s at %s" % [room.id, p])
					return
				shown[lane] += 1
		for i in range(0, indices.size(), 3):
			var middle := (points[indices[i]] + points[indices[i + 1]] + points[indices[i + 2]]) / 3.0
			var lane := lanes[indices[i]]
			if lane != lanes[indices[i+1]] or lane != lanes[indices[i+2]] \
					or lane != _inside_stone(middle, rails, undersides):
				_expect(false, "paint bridges an opening in %s at %s" % [room.id, middle])
				return
	_expect(vertices < 16000, "turn mesh grew beyond budget " + room.id)
	for i in shown.size():
		_expect(shown[i] >= 3, "unpainted shelf %d in %s" % [i, room.id])
	print("TURN_STRATA ", room.id, " vertices=", vertices, " visible_by_rail=", shown)


func _inside_stone(point: Vector2, rails: Array[PackedVector2Array],
		undersides: Array[PackedVector2Array]) -> int:
	if not point.is_finite():
		return -1
	for i in rails.size():
		var edge := rails[i]
		if point.x < edge[0].x - 0.002 or point.x > edge[-1].x + 0.002:
			continue
		if point.y >= _at_column(edge, point.x) and point.y <= _at_column(undersides[i], point.x):
			return i
	return -1


# A general ray test can cross a distant collinear vertex on a nearly
# horizontal snowbank. Both halves are x-monotone. Use the two exact
# intersections at this abscissa, independent of the renderer's sampler.
func _at_column(edge: PackedVector2Array, x: float) -> float:
	var lo := 0
	var hi := edge.size() - 1
	while hi > lo + 1:
		var probe := (lo + hi) >> 1
		if x < edge[probe].x:
			hi = probe
		else:
			lo = probe
	var segment := edge[hi] - edge[lo]
	return edge[lo].y + (x - edge[lo].x) * segment.y / segment.x
