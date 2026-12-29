extends "res://tests/SkiTraversalAudit.gd"

const Book := preload("res://scripts/patrol/LuneBook.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Player := preload("res://scenes/player/Player.tscn")


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var book := Book.new()
	for id in ["sidereal_stair", "two_meridians"]:
		var room: Dictionary = book.routes[id]
		_expect(room.decks.filter(func(deck): return deck.has("fold")).size() == 2, id + " shelves")
		await _ride(room, 0)
		await _ride(room, -1)
		if id == "two_meridians":
			await _ride(room, 1)
		else:
			_expect(not GameManager.has_story_flag("reflected_starlight"), "missing lens opened shortcut")
			GameManager.set_story_flag("night_lens")
			await _ride(room, -1)
			_expect(GameManager.has_story_flag("reflected_starlight"), "two reflections did not meet")
			GameManager.set_story_flag("reflected_starlight", false)
			await _ride(room, 1)
			_expect(GameManager.has_story_flag("reflected_starlight"), "second mirror first")
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("STAR_REFLECTIONS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# Zero starts under the mirror. The other runs approach on the original arch.
func _ride(room: Dictionary, side: int) -> void:
	var stair: bool = room.id == "sidereal_stair"
	var bridge: PackedVector2Array = room.sections[4 if stair else 2].bridge
	var mirror := 18275.0 if stair else 8875.0
	var hill := Hill.new()
	hill.route = room
	hill.position = room.origin
	hill.ground = room.ground
	hill.set_process(false)
	hill.set_physics_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	hill._lowlands.append(room.ground)
	for deck in room.decks:
		hill._build_sill(deck)
	var rider := Player.instantiate() as CharacterBody2D
	Circuit.prepare_runner(rider)
	rider.position = Land.foot(room.ground if side == 0 else bridge, mirror + side * 260) + Vector2.UP * 25
	hill.add_child(rider)
	hill.rider = rider
	preload("res://scripts/patrol/SideContours.gd").dress(hill)
	await _frames(6)
	var hp: int = rider.hp
	var strips: Array = rider.snow_patches
	_expect(strips.size() == 2, room.id + " receivers")
	if stair and side == 1:
		# A return from above can visit the same two mirrors in reverse.
		rider.travel_rescue_passage(room.origin + Land.foot(room.stars[0], 17500) + Vector2.UP * 25)
		await _frames(32)
		_expect(strips[1].engaged and not strips[0].engaged and not GameManager.has_story_flag("reflected_starlight"),
				"one star opened the pass")
		rider.travel_rescue_passage(room.origin + Land.foot(bridge, mirror) + Vector2.UP * 25)
		await _frames(32)
		_expect(strips[0].engaged, "lower star unreachable on return")
	elif side == 0:
		await _frames(36)
		_expect(rider.is_on_floor() and not strips.any(func(p): return p.engaged or p.visible),
				room.id + " low road activated a mirror")
	else:
		var first := 0 if side < 0 else 1
		await _turn(rider, mirror, side, strips[first])
		_expect(not strips[1 - first].engaged, room.id + " lit both faces at once")
		if stair:
			_expect(strips[0].position.x - strips[0].half_width >= 17725, "icy second turn")
			await _turn(rider, 17500, 1, strips[1])
		var way := 1 if stair else side
		var exit: PackedVector2Array = strips[1 if stair else first].bed
		var lip := exit[-1 if way > 0 else 0].x
		var action := "move_right" if way > 0 else "move_left"
		Input.action_press(action)
		for tick in 320:
			if (rider.position.x - lip) * way > 30 and rider.is_on_floor():
				break
			await get_tree().physics_frame
		Input.action_release(action)
		var foot := rider.position + Vector2.DOWN * 24
		_expect((foot.x - lip) * way > 30 and absf(foot.y - Land.foot(bridge, foot.x).y) < 12
				and rider.hp == hp, room.id + " missed the old arch on return")
	remove_child(hill)
	_expect(strips.is_empty(), room.id + " leaked ice")
	hill.free()


func _turn(rider: CharacterBody2D, x: float, side: int, ice: Patch) -> void:
	await _ski(rider, x)
	await _frames(20)
	_expect(ice.engaged and ice.visible, "unlit reflection at " + str(x))
	var action := "move_right" if side > 0 else "move_left"
	Input.action_press(action)
	await _frames(9)
	await _hop_toward(action, 62)
	_expect(rider.is_on_floor() and rider._underfoot() == ice,
			"missed reflected shelf at %d: %s" % [x, rider.position])
