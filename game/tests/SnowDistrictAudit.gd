extends "res://tests/SkiTraversalAudit.gd"

const District := preload("res://scripts/patrol/SnowDistricts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
var total := 0
var surfaces := 0
var joints := 0
var bends := 0
var untouched: Array[String] = []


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
