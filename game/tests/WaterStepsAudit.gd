extends "res://tests/SkiTraversalAudit.gd"

const Rime := preload("res://scripts/patrol/RimeBook.gd")
const Steps := preload("res://scripts/patrol/WaterSteps.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Player := preload("res://scenes/player/Player.tscn")


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var book := Rime.new()
	var dam: Dictionary = book.routes.reflected_dam
	var gate: Dictionary = book.routes.press_gate
	for room in [dam, gate]:
		_expect(room.has("water_steps"), room.id + " sluice missing")
	for key in ["upper_weir", "pump_float", "check_valve"]:
		GameManager.set_story_flag(key, false)
	await _ride(dam, 10370, 12600, [10560], 0)
	await _ride(dam, 10370, 12600, [10560], 1, "upper_weir")
	await _ride(dam, 10370, 12600, [], 0)
	await _ride(gate, 8400, 5850, [8220, 7500], 2, "pump_float")
	await _ride(gate, 5900, 8500, [6160, 7190], 2, "check_valve")
	await _ride(gate, 5900, 8500, [6160], 1)
	await _ride(gate, 5900, 8500, [], 0)
	await _ride(gate, 8400, 5850, [], 0)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("WATER_STEPS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _running(hill: Node) -> Array:
	var outlets := []
	for unit in hill.get_children():
		if unit is Steps and unit.is_physics_processing():
			outlets.append(unit.way)
	return outlets


# Real ski contacts, without spawning encounters or activating a save point.
func _ride(room: Dictionary, start: int, finish: int, jumps: Array, expected: int, turn := "") -> void:
	var hill := Hill.new()
	hill.route = room
	hill.ground = room.ground
	hill.position = room.origin
	hill.set_physics_process(false)
	hill.set_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	hill._lowlands.append(room.ground)
	for deck in room.decks:
		hill._build_sill(deck)
	var rider := Player.instantiate() as CharacterBody2D
	Circuit.prepare_runner(rider)
	rider.position = Land.foot(room.ground, start) + Vector2.UP * 25
	hill.add_child(rider)
	hill.rider = rider
	preload("res://scripts/patrol/SideContours.gd").dress(hill)
	await _frames(5)
	if not turn.is_empty():
		var before := [-1] if turn == "check_valve" else []
		_expect(_running(hill) == before, "wrong initial flow: " + turn)
		GameManager.set_story_flag(turn)
		var after: Array = {"upper_weir": [0], "pump_float": [-1], "check_valve": [1]}[turn]
		_expect(_running(hill) == after, "wrong live flow: " + turn)
	elif room.id == "press_gate":
		_expect(_running(hill) == [1], "lost flow on return")
	var flags := GameManager.story_flags.duplicate()
	var hp: int = rider.hp
	var way := signi(finish - start)
	var action := "move_right" if way > 0 else "move_left"
	var trace := "%s %d %s %s" % [room.id, start, jumps, turn]
	var landed := {}
	var jump := 0
	var release := -1
	Input.action_press(action)
	for tick in 1200:
		var foot := rider.position + Vector2.DOWN * 24
		if (foot.x - finish) * way >= 0:
			break
		if tick == release:
			Input.action_release("jump")
		if rider.is_on_floor():
			for rail: PackedVector2Array in room.water_steps:
				if foot.x >= rail[0].x and foot.x <= rail[-1].x and absf(foot.y - Land.foot(rail, foot.x).y) < 4:
					landed[rail[0].x] = true
			if jump < jumps.size() and (foot.x - jumps[jump]) * way >= 0:
				Input.action_press("jump")
				trace += " hop %d@%d" % [foot.x, rider.velocity.x]
				if jump == 1:
					_expect(rider.velocity.x * way > 420, "no carry " + trace)
				release = tick + 39
				jump += 1
		await get_tree().physics_frame
	Input.action_release("jump")
	Input.action_release(action)
	_expect(jump == jumps.size() and landed.size() == expected, "wrong bank " + trace + str(landed))
	_expect((rider.position.x - finish) * way >= 0 and rider.hp == hp, "bad runout " + trace)
	_expect(GameManager.story_flags == flags, "progress changed " + trace)
	hill.queue_free()
	await _frames(2)
