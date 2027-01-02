extends RefCounted

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Deck := preload("res://scripts/systems/SnowCrossing.gd")

var rider: CharacterBody2D


func _init(skier: CharacterBody2D) -> void:
	rider = skier


# Both banks are measured in the host's survey, including the detached galleries.
# Keep the whole grade in one contact, even across a change of pitch.
func cover(host: Node2D, edge: PackedVector2Array, west: float, east: float, kind: int,
		runout := false, layer := -1) -> void:
	assert(edge[0].x <= west and west < east and east <= edge[-1].x)
	var field := Patch.place(host, rider, edge, (west + east) * 0.5, east - west, kind, runout)
	field.z_index = layer


func ridge(host: Node2D, edge: PackedVector2Array, x: float, direction := 1.0) -> void:
	# A jump from the valley or the other side of the arch gets no lift.
	var wind := Wake.fit(host, rider, edge, x, Wake.SPRING, direction, false)
	wind.mark_takeoff()


static func profile(deck: Deck) -> PackedVector2Array:
	return deck.transform * deck.profile


# The furnace rails and timber bridges both use SnowCrossing.install_deck.
# Each one-way face starts with the two ends of its skiable edge.
static func rail_edge(rail: StaticBody2D) -> PackedVector2Array:
	var top := PackedVector2Array()
	for face in rail.get_children():
		if face is CollisionPolygon2D and face.one_way_collision:
			var line: PackedVector2Array = face.transform * face.polygon
			if top.is_empty():
				top.append(line[0])
			assert(top[-1].is_equal_approx(line[0]))
			top.append(line[1])
	return top


func haul(rail: StaticBody2D, west := -INF, east := INF) -> void:
	var top := rail_edge(rail)
	cover(rail, top, maxf(west, top[0].x), minf(east, top[-1].x), Patch.TRACK, true, 0)
