extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("SnowShedRouteAudit needs a disposable QA profile")
		get_tree().quit(2)
		return
	var map = load("res://scenes/maps/TestMap.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var rider: CharacterBody2D = map.get_node("Player")
	await _frames(12)
	var hp := GameManager.player_hp
	await _ski(rider,1680)
	_expect(rider.position.y>630 and GameManager.current_room_id=="snow_shed","no-jump approach enters the shed: "+str(rider.position))
	_expect(SoundManager._get_environment_targets().x == -80,"the snow shed shelters the rider from the trail wind")
	await _ski(rider,2250)
	_expect(rider.position.x>2215 and rider.position.y<700 and GameManager.player_hp==hp,"lower line rejoins the original training road without health loss")
	await _ski(rider,1580)
	await _hop_toward("move_right",16)
	await _ski(rider,1640)
	_expect(rider.position.y<590,"first maintenance balcony: "+str(rider.position))
	await _hop_toward("move_right",24)
	await _ski(rider,1726)
	_expect(rider.position.y<503,"second maintenance balcony: "+str(rider.position))
	Input.action_press("jump")
	await _frames(32)
	Input.action_release("jump")
	await _frames(40)
	await _ski(rider,1760)
	_expect(rider.position.y<409 and GameManager.current_room_id=="training_ridge","chimney reaches the upper ridge: "+str(rider.position))
	_expect(SoundManager._get_environment_targets().x == -31,"wind returns on the exposed ridge")
	await _ski(rider,1680)
	_expect(rider.position.y>455 and rider.position.y<530,"a deliberate drop returns to the upper balcony: "+str(rider.position))
	await _ski(rider,1885)
	await _ski(rider,1206)
	Input.action_press("jump")
	await _frames(19)
	Input.action_press("move_right")
	await _frames(18)
	Input.action_release("move_right")
	Input.action_release("jump")
	await _ski(rider,1450)
	_expect(rider.position.y<530 and rider.position.x>1410,"ordinary jump at the west fork enters the roof: "+str(rider.position))
	_expect(GameManager.player_hp==hp,"changing routes imposes no fall damage")
	await _under_eave(rider, 1141, 1)
	await _under_eave(rider, 2249, -1)
	get_tree().current_scene = self
	map.free()
	for fault in failures:
		push_error(fault)
	if failures.is_empty():
		print("SNOW_SHED_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# A short hop cannot reach the roof. Keep travelling under it even when
# the skier's helmet is level with the snow above the first column.
func _under_eave(rider: CharacterBody2D, start: float, side: int) -> void:
	var direction := "move_right" if side > 0 else "move_left"
	Input.action_press("brake")
	rider.travel_rescue_passage(Vector2(start, 649))
	await _frames(20)
	Input.action_release("brake")
	_expect(rider.is_on_floor(), "settled beside the shed")
	rider.velocity.x = 435.0 * side
	Input.action_press(direction)
	Input.action_press("jump")
	var nose := ""
	var high := rider.position.y
	for tick in 34:
		if tick == 5: Input.action_release("jump")
		await _frames(1)
		high = minf(high, rider.position.y)
		for i in rider.get_slide_collision_count():
			var contact := rider.get_slide_collision(i)
			if contact.get_normal().x * side < -0.85:
				nose = contact.get_collider().name
	Input.action_release(direction)
	_expect(high < 605 and nose.is_empty() and (rider.position.x - start) * side > 155,
			"carry a short hop through the eave at %d, caught on %s" % [start, nose])
