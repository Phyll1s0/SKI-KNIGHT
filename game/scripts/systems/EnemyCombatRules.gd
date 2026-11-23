extends RefCounted

const SAFE_NODE_RADIUS := 170.0

static func register_spawn(enemy: Node2D) -> void:
	enemy.set_meta("combat_spawn_position", enemy.global_position)

static func can_chase(enemy: Node2D, player: Node2D, patrol_range: float) -> bool:
	if not is_instance_valid(enemy) or not is_instance_valid(player):
		return false
	var spawn_position: Vector2 = enemy.get_meta("combat_spawn_position", enemy.global_position)
	if absf(enemy.global_position.x - spawn_position.x) > patrol_range * 1.25:
		return false
	if _player_is_in_safe_node(player):
		return false
	var spawn_room := _resolve_room_id(enemy, spawn_position)
	if spawn_room.is_empty():
		return true
	return GameManager.current_room_id == spawn_room

static func get_return_direction(enemy: Node2D) -> float:
	var spawn_position: Vector2 = enemy.get_meta("combat_spawn_position", enemy.global_position)
	return signf(spawn_position.x - enemy.global_position.x)

static func choose_attack(candidates: Array[String], last_attack: String, cycle_index: int) -> String:
	if candidates.is_empty():
		return ""
	var available: Array[String] = candidates.duplicate()
	if available.size() > 1 and last_attack in available:
		available.erase(last_attack)
	if available.is_empty():
		return ""
	return available[posmod(cycle_index, available.size())]

static func get_spacing_velocity(
		delta_x: float,
		too_close_distance: float,
		preferred_distance: float,
		approach_speed: float,
		retreat_speed: float
	) -> float:
	var distance := absf(delta_x)
	var direction := signf(delta_x)
	if is_zero_approx(direction):
		direction = 1.0
	if distance < too_close_distance:
		return -direction * retreat_speed
	if distance > preferred_distance:
		return direction * approach_speed
	return 0.0

static func get_recovery_velocity(
		current_velocity: float,
		delta_x: float,
		elapsed: float,
		duration: float,
		retreat_distance: float,
		retreat_speed: float,
		delta: float
	) -> float:
	var deceleration := maxf(retreat_speed * 7.0, 420.0)
	if elapsed < duration * 0.45 or absf(delta_x) >= retreat_distance:
		return move_toward(current_velocity, 0.0, deceleration * delta)
	var direction := signf(delta_x)
	if is_zero_approx(direction):
		direction = 1.0
	return move_toward(current_velocity, -direction * retreat_speed, deceleration * delta)

static func get_spawn_room_id(enemy: Node2D) -> String:
	var spawn_position: Vector2 = enemy.get_meta("combat_spawn_position", enemy.global_position)
	return _resolve_room_id(enemy, spawn_position)

static func _resolve_room_id(enemy: Node2D, world_position: Vector2) -> String:
	var cached := String(enemy.get_meta("combat_spawn_room_id", ""))
	if not cached.is_empty():
		return cached
	var selected_id := ""
	var selected_area := INF
	for room in enemy.get_tree().get_nodes_in_group("map_room"):
		if not room.has_method("contains_world_position") \
				or not bool(room.call("contains_world_position", world_position)):
			continue
		var data: Dictionary = room.call("get_room_data")
		var rect: Rect2 = data.get("rect", Rect2())
		var area := rect.size.x * rect.size.y
		if area < selected_area:
			selected_area = area
			selected_id = String(data.get("id", ""))
	if not selected_id.is_empty():
		enemy.set_meta("combat_spawn_room_id", selected_id)
	return selected_id

static func _player_is_in_safe_node(player: Node2D) -> bool:
	for group_name in ["savepoint", "shop"]:
		for node in player.get_tree().get_nodes_in_group(group_name):
			if node is Node2D and player.global_position.distance_to((node as Node2D).global_position) <= SAFE_NODE_RADIUS:
				return true
	return false
