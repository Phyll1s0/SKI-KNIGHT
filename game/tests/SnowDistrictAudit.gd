extends "res://tests/SkiTraversalAudit.gd"

const District := preload("res://scripts/patrol/SnowDistricts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
var total := 0
var surfaces := 0
var joints := 0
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
		for room: Dictionary in world.book.routes.values():
			rider.travel_rescue_passage(room.origin + Vector2(265, Land.LINE - 24))
			world._refresh_room_membership()
			_expect(world.active.route.id == room.id, "wrong hillside " + room.id)
			_check(world.active, rider)
			await get_tree().process_frame
		print("DISTRICT ", map, " rooms=", world.book.routes.size(), " fields=", surfaces - start)
		get_tree().current_scene = self
		world.free()
		await get_tree().process_frame
	print("DISTRICTS ", total, " fields=", surfaces, " joints=", joints, " bare=", untouched)
	_expect(total >= 215 and surfaces >= 680 and joints > 20, "five broad and distinct sets of riding conditions")
	_expect(untouched.is_empty(), "each district leaves a sign underfoot")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SNOW_DISTRICT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _check(wing: Node2D, rider: CharacterBody2D) -> void:
	var room: Dictionary = wing.route
	var type := District.terrain(room.id)
	_expect(type >= 0, "no geology for " + room.id)
	total += 1
	var found := 0
	var locations := []
	for patch: Patch in rider.snow_patches:
		_expect(wing.is_ancestor_of(patch), "previous handoff leaked into " + room.id)
		if patch.get_parent() != wing or patch.bed != room.ground:
			continue
		if patch.kind == type:
			found += 1
			locations.append([roundi(patch.position.x), roundi(patch.half_width * 2)])
		if patch.joint:
			joints += 1
		var x := patch.position.x
		for t in [-0.92, 0.0, 0.92]:
			var foot := Land.foot(room.ground, x + t * patch.half_width)
			if patch.engaged:
				_expect(patch.touches(wing.to_global(foot)), "wrong collision " + room.id)
			_expect(not patch.touches(wing.to_global(foot + Vector2.UP * 42)), "false upper lane " + room.id)
		if patch.kind in [Patch.SLUSH, Patch.SCREE] or patch.joint:
			for entry in room.stops + room.ports:
				if absf(entry.place.y - Land.foot(room.ground, entry.place.x).y) < 100:
					_expect(absf(entry.place.x - x) > patch.half_width + 300.0,
							"crowded stop " + room.id + " " + str(x))
	if type == District.WIND:
		for node in wing.get_children():
			if node is Wake and node.kind == Wake.SPRING:
				found += 1
				locations.append([roundi(node.position.x), int(node.way)])
	if OS.has_environment("SKI_SURVEY"):
		print("EDGE ", room.id, " ", type, " ", JSON.stringify(locations))
	if not found:
		untouched.append(room.id)
	surfaces += found
