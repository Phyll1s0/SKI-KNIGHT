extends "res://tests/RidgeRide.gd"

const Route := preload("res://scripts/systems/MountainRoute.gd")
const Ice := preload("res://scripts/systems/EastCirque.gd")
var _ice: Ice


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	EquipmentManager.ensure_departure_goggles()
	GameManager.set_story_flag("forest_post_passed")
	await _load_hill("GlacierMaze")
	_ice = _map.get_node("EastCirque")
	await _lip()
	await _moraine()
	await _wind()
	await _pin()
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("ICE_TURN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _aim() -> Dictionary:
	return Route.current(_map, _rider.global_position, GameManager.current_room_id)


func _stand(x: float, bed: Array) -> void:
	_release()
	Input.action_press("brake")
	_rider.travel_rescue_passage(Vector2(x, _ice._height(bed, x) - 27))
	await _frames(16)
	_release()
	_expect(_rider.is_on_floor(), "reach the ice at " + str(x))


func _lip() -> void:
	# A high traverse works on the first visit, before picking up the
	# matches. A late brake trades the crossing for a trip to the tent.
	for way: int in [-1, 1]:
		var west := way > 0
		var edge: float = (Ice.RIDGE_M[-1] if west else Ice.RIDGE_E[0]).x
		var toward := "move_right" if west else "move_left"
		for ride: String in ["ski", "coast", "release", "reverse", "descend"]:
			await _stand(edge - way * 39, Ice.RIDGE_M if west else Ice.RIDGE_E)
			_expect(_aim().get("action", "") == "brake" and _aim().title == "鸣风井口",
					"offer the way down before takeoff from either direction")
			if ride != "coast": Input.action_press(toward)
			_rider.velocity.x = way * 445
			for tick in 44:
				await _frames(1)
				if not _rider.is_on_floor(): break
			if ride == "reverse":
				await _frames(6)
				_release()
				Input.action_press("move_left" if west else "move_right")
			if ride == "release": _release()
			if ride == "descend":
				await _frames(19)
				_release()
				Input.action_press("brake")
			for tick in 244:
				await _frames(1)
				if _rider.is_on_floor(): break
			_release()
			var foot := _rider.global_position + BOOTS
			var side := signf(foot.x - _ice.get_node("Chimney").position.x)
			var arrived := foot.y > 895 if ride == "descend" else (
					foot.y < 410 and side == (-way if ride == "reverse" else way))
			_expect(arrived and _rider.is_on_floor() and _rider.hp == GameManager.player_max_hp,
					"choose the ice bank or the valley: " + str([way, ride, foot]))
	_expect(not GameManager.has_story_flag("cirque_matches"), "no matches just by using the well")


func _moraine() -> void:
	var rope = _ice.get_node("TentRope")
	await _stand(4820, Ice.BENCH)
	_expect(not rope.can_focus() and _aim().title == "冰台尽头", "no grip through the ceiling")
	for spot in [[4815, Ice.RIDGE_W, 1], [5030, Ice.SERAC, 0], [5130, Ice.RIDGE_M, -1]]:
		await _stand(spot[0], spot[1])
		_expect(rope.can_focus() and _aim().key == "EastCirque/TentRope", "both lamps mark the rope")
		if spot[2]:
			Input.action_press("move_right" if spot[2] == 1 else "move_left")
			_rider.velocity.x = 570 * spot[2]
		_press_interact()
		await _frames(7)
		_expect(rope._time >= 0.0 and not _rider.is_on_floor(), "leave the actual lip")
		await _land()
		_expect(absf(_rider.position.x - rope.position.x) < 24 and _aim().title == "冰台尽头"
				and is_equal_approx(rope._time, -1.0), "descend through the notch")
	_expect(not GameManager.has_story_flag("cirque_matches"), "descending never opens the box")
	await _ski(_rider, 5680)
	_expect(_aim().key == "EastCirque/PatrolChest", "turn back from the bottom of the shelf")
	await _ski(_rider, 5195)
	_expect(InteractionFocus.focused == _ice.get_node("Matches"), "the chest is on this floor")


func _wind() -> void:
	GameManager.set_story_flag("cirque_matches")
	var x: float = _ice.get_node("Chimney").position.x
	await _stand(x - 430, Ice.VALLEY)
	_expect(_aim().symbol == "wind" and absf(_aim().at.x - x) < 1, "the pole leads to the correct current")
	await _ski(_rider, x + 286)
	_expect(_rider.global_position.y > 820, "ski through the fan without taking off")
	for pair in [[-76, 0], [-57, 1], [0, 0], [38, 1], [60, 1], [31, -1]]:
		await _stand(x + pair[0], Ice.VALLEY)
		if pair[1] != 0:
			Input.action_press("move_right" if pair[1] > 0 else "move_left")
			_rider.velocity.x = pair[1] * 392.0
		Input.action_press("jump")
		await _frames(2)
		Input.action_release("jump")
		for i in 201:
			await _frames(1)
			if _rider.is_on_floor(): break
		var foot := _rider.global_position + BOOTS
		var east: bool = pair[1] >= 0
		_expect(_rider.is_on_floor() and foot.y < 418 and ((foot.x > x) == east)
				and _rider.hp == GameManager.player_max_hp, "escape the chimney " + str(pair) + " " + str(foot))
		_expect(_aim().symbol == "balloon", "on the ridge find the balloon")
	await _stand(x, Ice.VALLEY)
	Input.action_press("jump")
	await _frames(49)
	_release()
	Input.action_press("brake")
	for i in 145:
		await _frames(1)
		if _rider.is_on_floor(): break
	_expect(_rider.is_on_floor() and _rider.position.y > 859 and _rider.hp == GameManager.player_max_hp,
			"braking in the shaft lets the rider return safely")
	_release()


func _pin() -> void:
	GameManager.set_story_flag("cirque_burner_lit")
	_rider.travel_rescue_passage(Vector2(10406, -495))
	await _frames(17)
	var pin = _ice.get_node("HaulPin")
	_expect(InteractionFocus.focused == pin and pin.cache_title == _aim().title
			and _aim().title in pin.prompt_label.text, "name the same pin on the map and in the hand")
	_press_interact()
	await _frames(3)
	_expect(GameManager.has_story_flag("cirque_haul_pin") and not pin.can_focus()
			and _aim().symbol == "balloon", "do not take the pin twice")
	_expect(not GameManager.has_story_flag("haul_brake_released"), "the winch still needs the skier")
