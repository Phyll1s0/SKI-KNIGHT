extends "res://tests/RidgeRide.gd"

const Pass := preload("res://scripts/patrol/PassBook.gd")
const Veil := preload("res://scripts/patrol/PitLamp.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	var count := 0
	for zone in ["ChimeFault", "MoonTraverse"]:
		await _load_hill(zone)
		for room in _map.book.routes.values():
			for item in room.stops:
				if item.kind in ["patrol", "guard", "scale"]:
					continue
				var at := Pass.stop_seat(room, item).origin
				if Land.foot(room.ground, at.x).y - at.y < 96 and item.flag != "summit_post_wind":
					continue
				for way in [-1, 1]:
					await _pass_below(room, item, at, way)
				count += 1
		if zone == "ChimeFault":
			await _catch_the_light()
		await _leave_hill()
	_expect(count >= 36, "mountain workshops above the track")
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("WORKSHOP_SIGHT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


# Check painted pixels while the lens is trailing the skis. Reusing the
# lens's framing sizes here would miss a change in the model or its seat.
func _top(basis: Node2D, node: Node) -> float:
	if node is CanvasItem and not node.visible:
		return 0.0
	var y := 0.0
	if node is Sprite2D and node.texture:
		var offset: Transform2D = basis.global_transform.affine_inverse() * node.global_transform
		var box: Rect2 = offset * node.get_rect()
		y = minf(y, box.position.y)
	if node is Polygon2D:
		for corner in node.polygon:
			y = minf(y, basis.to_local(node.to_global(corner)).y)
	for child in node.get_children():
		y = minf(y, _top(basis, child))
	return y


func _pass_below(room: Dictionary, item: Dictionary, at: Vector2, way: int) -> void:
	await _arrive(room.id, at.x - way * 680)
	var station: Node2D = _map.active.marks[item.flag]
	var roof := station.position + Vector2.DOWN * _top(station, station)
	var lens := _rider.get_node("Camera2D") as Camera2D
	_map._adjust_view()
	var initial := lens.zoom
	Input.action_press("move_right" if way > 0 else "move_left")
	_rider.velocity.x = way * 420
	var observed := 0
	for tick in 370:
		await get_tree().physics_frame
		var dx := (_foot().x - at.x) * way
		if dx > 344:
			break
		if dx < -344:
			continue
		var top: Vector2 = _map.active.get_global_transform_with_canvas() * roof
		var boots := _rider.get_global_transform_with_canvas() * BOOTS
		var shown := top.y > (79.0 if top.x < 310 else 15.0) and top.x > 0 and top.x < 1280
		if not shown or boots.y > 700 or lens.zoom != initial:
			_expect(false, item.flag + " from the valley " + str([way, dx, top, boots, lens.zoom]))
			break
		observed += 1
	_release()
	_expect(observed >= 8, item.flag + " visible before and after the turn")


func _catch_the_light() -> void:
	var veil: Veil = _map.get_children().filter(func(child): return child is Veil)[0]
	var room: Dictionary = _map.book.routes.heart_rail
	var item: Dictionary = room.stops.filter(func(m): return m.flag == "foundry_stamp")[0]
	var seat := Pass.stop_seat(room, item).origin
	await _arrive(room.id, seat.x + 425)
	veil._process(0.0)
	var light: Vector4 = veil.shade.get_shader_parameter("reflected")
	var target: Vector2 = _map.active.get_global_transform_with_canvas() * seat
	_expect(light.w > 0.25 and Vector2(light.x, light.y).distance_to(target) < light.z,
			"reflected light falls on the die")
	GameManager.set_story_flag("sled_lantern")
	GameManager.set_story_flag("lamp_fed")
	Input.action_press("brake")
	await _frames(28)
	veil._process(0.0)
	var brighter: Vector4 = veil.shade.get_shader_parameter("reflected")
	_expect(brighter.w > light.w + 0.15 and brighter.z > light.z + 30, "lantern goggles")
	GameManager.set_story_flag("foundry_stamp")
	veil._process(0.0)
	_expect(veil.shade.get_shader_parameter("reflected") == Vector4.ZERO, "the empty anvil stays dark")
