extends RefCounted

# The overview is a projection of inked rooms, never an unlock table.
# No scene or collectible is instantiated just to browse a distant pass.
const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Patrol := preload("res://scripts/patrol/PatrolLinks.gd")
const Saddles := preload("res://scripts/systems/TraverseLinks.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
const RIMS := [
	["east_post", "melt_camp", ""],
	["cirque_pass", "buried_watchtower", "boss1_defeated"],
	["second_lock_wind_gate", "blue_lantern_entrance", "boss2_defeated"],
	["giant_lock_room", "pilgrimage_ridge", "boss3_defeated"]
]
const ALIASES := {
	"training_map": "TestMap",
	"glacier_maze": "GlacierMaze",
	"blizzard_highlands": "BlizzardHighlands",
	"ice_cave": "IceCave",
	"snowy_peak": "SnowyPeak"
}

var here := ""
var network: Array[Dictionary] = []
var zones := {}
var exits := {}
var paths := {}


static func _ink(name: String, room: String) -> bool:
	return GameManager.chart_has_room(Saddles.scene_file(name), room)


static func _crossing(edge: Dictionary) -> String:
	if edge.has("destination_scene"):
		return edge.destination_scene.get_file().get_basename()
	if edge.get("kind", "") == "portal":
		return ALIASES.get(edge.target_room, "")
	return ""


func _join(a: String, b: String) -> void:
	if not zones.has(a) or not zones.has(b):
		return
	for edge in zones[a].exits:
		if edge.target_room == b:
			return
	zones[a].exits.append({"target_room": b})


func _link(a: String, b: String) -> void:
	_join(a, b)
	_join(b, a)


func build(scene: String, start: String, rooms: Array[Dictionary]) -> void:
	here = scene.get_file().get_basename()
	network.clear()
	zones.clear()
	exits.clear()
	paths.clear()
	for act in Journey.ACTS:
		for name: String in act:
			var route := Saddles.scene_file(name)
			var known: Dictionary = GameManager.charted_tracks.get(route, {})
			if not known.keys().any(func(id): return GameManager.chart_has_room(route, id)):
				continue
			if name in ["IntroCabin", "EndingVillage"]:
				continue
			zones[name] = {"id": name, "exits": []}
			network.append(zones[name])
	if not zones.has(here):
		return
	for i in RIMS.size():
		var a: String = Journey.SPINE[i]
		var b: String = Journey.SPINE[i + 1]
		var rim: Array = RIMS[i]
		if not _ink(a, rim[0]) or not _ink(b, rim[1]):
			continue
		if rim[2] != "" and not GameManager.has_story_flag(rim[2]):
			continue
		_join(b, a)
		if i != 0 or not Patrol.needs_pass("ForestPost"):
			_join(a, b)
	for a: String in Patrol.STOPS:
		var post: Dictionary = Patrol.STOPS[a]
		if _ink(post.scene, post.first):
			_link(a, post.scene)
	if (
		_ink("ForestPost", "white_mail")
		and GameManager.has_story_flag("post_sled_away")
		and _ink("GlacierMaze", "melt_camp")
	):
		_join("ForestPost", "GlacierMaze")
	for a: String in Saddles.STOPS:
		var station: Array = Saddles.STOPS[a]
		if GameManager.has_story_flag("traverse_open_" + a.to_snake_case()) and _ink(station[3], station[4]):
			_link(a, station[3])
	if GameManager.has_story_flag(Saddles.SADDLE_LOCK):
		var low := _both_sides(Saddles.SADDLES)
		var high := _both_sides(Saddles.HIGH) and Saddles.DIAL.FLAGS.all(GameManager.has_story_flag)
		if low or high:
			_link(Saddles.WEST, Saddles.EAST)
	# The first hop is special: it must be reachable on the current, directed
	# local graph and the actual doorway has to be inside the skier's chalk.
	var candidates := []
	for room in rooms:
		for edge in room.exits:
			var other := _crossing(edge)
			if not zones.has(other) or Chart.locked(edge):
				continue
			if not GameManager.chart_shows(scene, room.id, edge.position):
				continue
			if not zones[here].exits.any(func(x): return x.target_room == other):
				continue
			var walk := Chart.route(rooms, start, room.id)
			if walk.is_empty():
				continue
			candidates.append({"zone": other, "room": room.id, "at": edge.position, "cost": walk.size()})
	# A suggestion mustn't loop back through the current zone to circumvent
	# a missing latch. Pick the shortest available chain, then the nearest door.
	var away: Array[Dictionary] = network.filter(func(region): return region.id != here)
	for target in zones:
		if target == here:
			continue
		var best := INF
		for candidate in candidates:
			var through := Chart.route(away, candidate.zone, target)
			if through.is_empty():
				continue
			var cost: float = through.size() * 1000.0 + candidate.cost
			if cost >= best:
				continue
			best = cost
			through.push_front(here)
			paths[target] = through
			exits[target] = candidate


# Resolve only the next crossing. A surveyed one-way descent and a return
# passage can have different latches. Neither is reversible by assumption.
static func next_exit(scene: String, start: String, rooms: Array[Dictionary], from: Vector2) -> Dictionary:
	return nearest_exit(next_exits(scene, start, rooms), from)


# Keep the reachable mouths of this hop separate from the skier's position.
static func next_exits(scene: String, start: String, rooms: Array[Dictionary]) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var zone := GameManager.atlas_goal
	if zone.is_empty() or not GameManager.chart_has_room(scene, start):
		return choices
	var ink := Chart.surveyed(scene, rooms)
	var goal := GameManager.atlas_room
	if scene.get_file().get_basename() != zone:
		var passes := new()
		passes.build(scene, start, ink)
		if not passes.exits.has(zone):
			return choices
		var border: Dictionary = passes.exits[zone]
		if start == border.room:
			choices.append({"at": border.at, "gate": true})
			return choices
		goal = border.room
	var walk := Chart.route(ink, start, goal)
	if walk.size() < 2:
		return choices
	for room in ink:
		if room.id != start:
			continue
		for edge in room.exits:
			if edge.target_room != walk[1] or edge.has("destination_scene") or Chart.locked(edge):
				continue
			choices.append({"at": edge.position, "gate": edge.has("passage_peer")})
		break
	return choices


static func nearest_exit(choices: Array[Dictionary], from: Vector2) -> Dictionary:
	var step := {}
	var best := INF
	for choice in choices:
		var gap := from.distance_squared_to(choice.at)
		if gap < best:
			step = choice
			best = gap
	return step


func _both_sides(pair: Dictionary) -> bool:
	return _ink(Saddles.WEST, pair[Saddles.WEST][0]) and _ink(Saddles.EAST, pair[Saddles.EAST][0])


func connected(a: String, b: String) -> bool:
	return zones.has(a) and zones[a].exits.any(func(exit): return exit.target_room == b)
