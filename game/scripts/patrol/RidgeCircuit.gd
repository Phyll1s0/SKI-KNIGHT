extends "res://scripts/systems/BaseMap.gd"

# All rooms exist in the journal. Only the occupied hillside owns physics
# bodies. A depth passage swaps them while the view is fully covered.
const Book := preload("res://scripts/patrol/PassBook.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Spawn := preload("res://scripts/systems/SpawnPoint.gd")
const Door := preload("res://scripts/systems/RescueDoor.gd")

@export var itinerary: Script
var book: Book
var active: Hill
var heat := 0.0
var _pending_berth := false


static func prepare_runner(body: CharacterBody2D) -> void:
	# In the lower chart rows coordinates exceed 100,000 px. A slightly
	# wider recovery margin stops a shared vertex reading as a 45-degree wall.
	body.safe_margin = 0.36
	# Round only the terrain contact. The rectangular RiderContact used for
	# damage is intentionally separate and retains its exact dimensions.
	var sole := CapsuleShape2D.new()
	sole.radius = 14.0
	sole.height = 48.0
	body.get_node("CollisionShape2D").shape = sole


func _ready() -> void:
	prepare_runner($Player)
	book = itinerary.new()
	encounter_chapter = book.chapter
	pit_death_y = 2140
	cold_zone = false
	var sheets: Array[Dictionary] = []
	var mouth: Dictionary = book.routes[book.first]
	var exit: Dictionary = book.routes[book.last]
	mouth.ports.append(
		{
			"place": book.base(mouth, Book.LEFT),
			"name": "回山路",
			"target": "west",
			"lock": "",
			"returning": true,
			"deep": false,
			"spine": true
		}
	)
	exit.ports.append(
		{
			"place": book.base(exit, Book.RIGHT),
			"name": "出山",
			"target": "east",
			"lock": book.summit_flag,
			"hint": exit.get("hint", "风还没停。"),
			"returning": false,
			"deep": false,
			"spine": true
		}
	)
	for stop in book.coach_stops(scene_file_path):
		if stop.spawn == "DefaultSpawn":
			continue
		var lane: Dictionary = book.routes[stop.id]
		var landing := Spawn.new()
		landing.name = stop.spawn
		landing.point_name = stop.spawn
		landing.position = lane.origin + stop.foot + Vector2.UP * 26
		add_child(landing)
		if stop.id == book.interchange:
			lane.ports.append({
				"place":stop.foot, "name":"回山路", "target":"west", "lock":"",
				"returning":true, "deep":false, "coach":true
			})
	for path in book.routes.values():
		sheets.append(path)
		for connection in path.ports:
			if book.routes.has(connection.target):
				var far: Dictionary = book.routes[connection.target]
				connection.spine = path.category == Book.MAIN and far.category == Book.MAIN and not connection.has("vent")
			else:
				var forward: bool = connection.target == "east"
				var back := make_room_exit(
					path.id + "_rim",
					path.origin + connection.place,
					"right" if forward else "left",
					"melt_camp" if book.chapter == 1 and forward else book.home_link,
					"portal",
					"",
					connection.lock
				)
				back.destination_scene = _leaving(forward)
				back.destination_name = GameManager.AREA_NAMES[back.destination_scene.get_file().get_basename()]
				path.exits.append(back)
	setup_map_rooms(sheets)
	super._ready()
	_refresh_room_membership()
	if not is_instance_valid(active):
		_player.travel_rescue_passage($DefaultSpawn.position)
		_refresh_room_membership()
	_adjust_view()
	if encounter_chapter == 4:
		add_child(preload("res://scripts/patrol/PitLamp.gd").new())
	_pending_berth = true


func _adjust_view() -> void:
	var camera := _player.get_node("Camera2D") as Camera2D
	camera.reset_smoothing()
	camera.force_update_scroll()


func _physics_process(delta: float) -> void:
	heat = maxf(0.0, heat - delta)
	super._physics_process(delta)
	if is_instance_valid(active) and active.route.has("loft"):
		var offset: Vector2 = active.to_local(_player.global_position) - active.route.loft
		var approach := 1.0 - smoothstep(420, 1140, absf(offset.x))
		var focus := Vector2(0, -clampf(offset.y * 0.59, 0, 142))
		if active.route.has("pouch"):
			# Bias towards the rack before the takeoff, from either direction.
			var dx: float = active.route.pouch.x - active.route.loft.x - offset.x
			focus.x = clampf(dx * 0.3, -124, 124)
			focus.y = -clampf(offset.y * 0.68, 0, 152)
		$Player/Camera2D.position = approach * focus
	if (
		_pending_berth
		and not SceneManager.is_world_input_blocked()
		and not _player.is_traversing_depth()
		and _player.is_on_floor()
	):
		_pending_berth = false
		make_camp(_player.global_position)
		SaveSystem.save()


func _refresh_room_membership() -> void:
	if not is_instance_valid(_player):
		return
	if is_instance_valid(active) and active.view.has_point(_player.global_position):
		return
	super._refresh_room_membership()
	if not book.routes.has(_active_map_room_id):
		return
	if is_instance_valid(active):
		if active.route.has("loft"):
			$Player/Camera2D.position = Vector2.ZERO
		remove_child(active)
		active.queue_free()
	active = Hill.new()
	active.build(self, book, book.routes[_active_map_room_id])
	get_node("HUD/Minimap").refresh()
	_pending_berth = true


func make_camp(sill: Vector2) -> void:
	GameManager.respawn_scene = scene_file_path
	GameManager.respawn_position = sill


func _leaving(forward: bool) -> String:
	var next := "GlacierMaze" if book.chapter == 1 and forward else book.parent_map
	return "res://scenes/maps/%s.tscn" % next


func depart(gate: Door) -> void:
	var step: Dictionary = gate.connection
	var to: String = step.target
	if not book.routes.has(to):
		var upward := to == "east"
		if upward and not GameManager.has_story_flag(book.completed):
			GameManager.set_story_flag(book.completed)
			const FIRST_CROSSING_XP := {1:145, 2:165, 3:110, 4:130, 5:150}
			GameManager.gain_exp(FIRST_CROSSING_XP[book.chapter])
			if book.chapter in [1, 2]:
				GameManager.add_gold(45 if book.chapter == 1 else 12)
		make_camp(_player.global_position)
		SaveSystem.save()
		var glacier := book.chapter == 1 and upward
		var spawn := "DefaultSpawn" if glacier else "SurveyLinkReturn"
		SceneManager.go_to(_leaving(upward), spawn, glacier)
		return
	if not _player.enter_depth_passage(gate.global_position, step.peer + Vector2.UP * 26.5, gate.carriage):
		return
	if step.has("unlatch"):
		GameManager.set_story_flag(step.unlatch)
	if gate.carriage == null:
		SoundManager.play_portal()


# Inactive slopes have no bodies to scan. Keep exactly the same polylines in
# the atlas; the ordinary cell mask still decides which pieces can be drawn.
func survey_routes(paper) -> void:
	for path in book.routes.values():
		var rows := []
		_append_surface(rows, path.ground, path.origin)
		for deck in path.decks:
			_append_surface(rows, deck.surface, path.origin)
		for pair in path.lifts:
			rows.append([path.origin + pair[0], path.origin + pair[1], true])
		for pair in path.drafts:
			paper.drafts.append(PackedVector2Array([path.origin + pair[0], path.origin + pair[1]]))
		paper.runs[path.id] = rows
	if is_instance_valid(active):
		for child in active.get_children():
			if child.has_method("survey_track"):
				paper.cabins.append(child)


func _append_surface(rows: Array, points: PackedVector2Array, origin: Vector2) -> void:
	for i in range(1, points.size()):
		rows.append([origin + points[i - 1], origin + points[i], false])
