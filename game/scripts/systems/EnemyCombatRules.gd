extends RefCounted

const SAFE_NODE_RADIUS := 170.0

static func register_spawn(enemy: Node2D) -> void:
	enemy.set_meta("combat_spawn_position", enemy.global_position)
	if enemy.has_meta("combat_spawn_room_id"):
		enemy.remove_meta("combat_spawn_room_id")

static func patrol_direction(body: CharacterBody2D, direction: int, radius: float) -> int:
	var home: Vector2 = body.get_meta("combat_spawn_position", body.global_position)
	if (body.global_position.x - home.x) * direction > radius:
		direction = -direction
	if body.is_on_wall() and body.get_wall_normal().x * direction < -0.1:
		direction = -direction
	if not has_footing_ahead(body,direction):
		direction = -direction
	return direction

static func has_footing_ahead(body: CharacterBody2D, direction: int) -> bool:
	if direction == 0 or not body.is_on_floor(): return true
	var col := body.get_node("CollisionShape2D") as CollisionShape2D
	var bounds := col.shape.get_rect()
	var half := bounds.size.x * 0.5
	var speed := maxf(0.0, body.velocity.x * direction)
	var ahead := half + 7.0 + minf(20.0, speed * speed / 780.0)
	var foot := col.to_global(Vector2(direction * ahead, bounds.end.y))
	# The uphill corner supports a rectangular collider, not its centre.
	var normal := body.get_floor_normal()
	var slope := normal.x / maxf(0.65, -normal.y)
	var fall := absf(slope) * half + slope * direction * ahead
	var query := PhysicsRayQueryParameters2D.create(
		foot + Vector2.UP * maxf(18, -fall + 5),
		foot + Vector2.DOWN * maxf(12, fall + 7), 1, [body.get_rid()])
	var space := body.get_world_2d().direct_space_state
	var hit := space.intersect_ray(query)
	var floor_limit := -cos(body.floor_max_angle) + 0.01
	if not hit.is_empty(): return hit.normal.y <= floor_limit
	# A broad body can still be standing on the flat while its braking
	# distance reaches past a convex crest. Trace the bank, not a deeper
	# single ray which could mistake a lower trail for connected ground.
	var uphill := -signf(slope) if absf(slope) > 0.01 else -float(direction)
	var support := col.to_global(Vector2(uphill * (half-1.0),bounds.end.y))
	query.from = support + Vector2.UP * 3.0
	query.to = support + Vector2.DOWN * 5.0
	var here := space.intersect_ray(query)
	if here.is_empty() or here.normal.y > floor_limit: return false
	var steps := maxi(1, ceili(absf(foot.x - support.x) / 8.0))
	var step := (foot.x - support.x) / steps
	var reach := absf(step) * tan(body.floor_max_angle) + 1.0
	for i in steps:
		var at := Vector2(support.x + (i + 1) * step, here.position.y)
		query.from = at + Vector2.UP * reach
		query.to = at + Vector2.DOWN * reach
		var next := space.intersect_ray(query)
		if next.is_empty() or next.normal.y > floor_limit: return false
		var grade := maxf(absf(here.normal.x/here.normal.y), absf(next.normal.x/next.normal.y))
		if absf(next.position.y - at.y) > grade * absf(step) + 1.5: return false
		here = next
	return true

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

# Cast downwards so one-way ice shelves also separate overlapping hurtboxes.
static func share_lane(a: Node2D, b: Node2D, offset := Vector2.ZERO, support: StaticBody2D = null) -> bool:
	var start := a.global_position
	var end := b.global_position + offset
	if start.is_equal_approx(end):
		return true
	var exclude: Array[RID] = []
	for actor in [a, b, support]:
		if actor is CollisionObject2D:
			exclude.append(actor.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(start, end, 1, exclude)
	if start.y > end.y:
		ray.from = end
		ray.to = start
	return a.get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

# A detection circle starts a duel. Crossing its edge on skis must not
# interrupt a committed move or reset its cooldown inside a sealed room.
static func in_live_court(boss: Node2D, rider: Node) -> bool:
	var map := boss.get_parent()
	return rider is Node2D and rider.get_parent() == map and map.has_method("can_retry_court") \
		and map.can_retry_court() and absf(rider.global_position.y - boss.global_position.y) < 820.0

static func get_return_direction(enemy: Node2D) -> float:
	var spawn_position: Vector2 = enemy.get_meta("combat_spawn_position", enemy.global_position)
	return signf(spawn_position.x - enemy.global_position.x)

static func choose_attack(candidates: Array[String], last_attack: String, cycle_index: int, followup := "") -> String:
	if candidates.is_empty():
		return ""
	# A reply is an ordinary attack, still gated by range, cooldown and recovery.
	if followup != last_attack and followup in candidates:
		return followup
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
	return near_shelter(player,player.global_position)

static func inside_room(actor: Node, id: String, at: Vector2) -> bool:
	for room in actor.get_tree().get_nodes_in_group("map_room"):
		if room.has_method("contains_world_position") and room.contains_world_position(at) and room.get_room_data().id == id:
			return true
	return false

static func near_shelter(actor: Node, at: Vector2) -> bool:
	for group_name in ["savepoint", "shop"]:
		for node in actor.get_tree().get_nodes_in_group(group_name):
			if node is Node2D and at.distance_to((node as Node2D).global_position) <= SAFE_NODE_RADIUS:
				return true
	return false
