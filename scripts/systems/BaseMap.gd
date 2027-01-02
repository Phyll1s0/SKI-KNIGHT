extends Node2D
# BaseMap — 所有地图场景的基类脚本
# 子类场景 script 改为继承此脚本，或直接使用

const _EQUIPMENT_PICKUP_SCENE := preload("res://scenes/systems/EquipmentPickup.tscn")
const _ROOM_DEBUG_OVERLAY := preload("res://scripts/systems/RoomDebugOverlay.gd")
const _WORLD_INTERACTION_SCENE := preload("res://scenes/systems/WorldInteraction.tscn")
const _TITLE_LAYER := 11
const _TITLE_TOTAL_TIME := 2.5
const _ENEMY_TERRAIN_MASK := 1
const _ENEMY_FLOOR_RAY_UP := 48.0
const _ENEMY_FLOOR_RAY_DOWN := 520.0
const _ENEMY_FLOOR_MARGIN := 0.45
const _ENEMY_SAFE_X_STEP := 24.0
const _ENEMY_SAFE_X_ATTEMPTS := 16
const _ENEMY_UNSTUCK_STEP := 6.0
const _ENEMY_UNSTUCK_ATTEMPTS := 36
const _ENEMY_RUNTIME_UNSTUCK_INTERVAL := 0.55
const _ENEMY_RUNTIME_UNSTUCK_MAX_PER_TICK := 64

@export var cold_zone: bool = false
@export var cold_damage_per_sec: int = 5
@export var bgm_path: String = ""
@export var respawn_delay: float = 180.0   # 敌人死亡后多少秒重新刷新（3分钟）
@export var camera_limit_right: int = -1
@export var camera_limit_bottom: int = -1
@export var pit_death_y: float = 1100.0
@export_range(1, 5) var encounter_chapter: int = 1
@export var area_title: String = ""
@export var area_title_duration: float = -1.0
@export var drop_equipment_on_death: bool = false

var _player: CharacterBody2D = null
var _unlanded_camp := Vector2.ZERO
var _check_camp := false
var _cold_timer: float = 0.0
var _enemy_unstuck_timer: float = 0.0
var _room_title_layer: CanvasLayer = null
var _room_title_content: Control = null
var _room_title_tween: Tween
var _rooms: Array[MapRoom] = []
var _active_room: MapRoom
var _active_map_room_id: String:
	get: return _active_room.room_id if _active_room else ""
var _court_id := ""
var _court_flags := {}
var _room_clear_check_timer := 0.0
var _room_had_enemies: Dictionary = {}
var _map_elapsed := 0.0
var _last_rest_id := ""
var _last_rest_elapsed := 0.0

# 刷怪数据：{ scene_path, spawn_position, group }
class _EnemyRecord:
	var scene_path: String
	var spawn_pos: Vector2
	var node_name: String
	var tuning := {}

var _enemy_records: Array[_EnemyRecord] = []
var _respawn_queue: Array = []   # [{record, timer}]

func _ready() -> void:
	preload("res://scripts/systems/TraverseLinks.gd").install(self)
	preload("res://scripts/patrol/PatrolLinks.gd").install(self)
	_register_enemies()
	SaveSystem.load_equipment_drops_only()  # 从存档加载装备掉落（死亡复活时需要）
	_locate_legacy_drops()
	_spawn_pending_equipment_drops()         # 先生成装备掉落
	_place_player()                          # 再放置玩家（避免玩家刚好在掉落点导致 require_reenter）
	_apply_camera_limits()
	_connect_rest_pacing_nodes()
	_ensure_room_debug_overlay()
	_queue_area_title()

func _physics_process(delta: float) -> void:
	# A retired camp can load below the current snow. Only watch the
	# initial landing. Once the skis touch down, a fall is ordinary play.
	if _unlanded_camp != Vector2.ZERO and is_instance_valid(_player):
		if GameManager.respawn_position != _unlanded_camp or GameManager.respawn_scene != scene_file_path:
			_unlanded_camp = Vector2.ZERO
		elif _check_camp and not _camp_supported(_unlanded_camp):
			var stop := _camp_shelter(_unlanded_camp)
			# Older starts over open snow can have a safe drop into the
			# village. Prefer a matching fire when a ledge disappeared.
			if stop != Vector2.ZERO or not _camp_supported(_unlanded_camp, _player.fall_damage_height_threshold):
				_recover_camp(stop)
		elif _player.is_on_floor():
			_unlanded_camp = Vector2.ZERO
		elif pit_death_y > 0.0 and _player.global_position.y > pit_death_y:
			_recover_camp()
		_check_camp = false
	_refresh_room_membership()
	_update_room_clear_oath(delta)
	if cold_zone and is_instance_valid(_player):
		_tick_exposure(delta)

var _road_zoom := Vector2.ZERO

func _refresh_room_membership() -> void:
	if not is_instance_valid(_player):
		return
	var room := MapRoom.at_point(_rooms, _player.global_position)
	if room == _active_room:
		return
	_active_room = room
	if not room:
		return
	room.activate_for_player(_player)
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if not camera: return
	if _road_zoom != Vector2.ZERO:
		camera.zoom = _road_zoom
		_road_zoom = Vector2.ZERO
	var chamber := get_node_or_null("KeeperChamber")
	if chamber: chamber.frame_room(room.room_id,camera)
	var framing := room.camera_zoom
	if framing > 0.0:
		_road_zoom = camera.zoom
		camera.zoom = Vector2.ONE * framing

func on_side_trail() -> bool:
	return _active_room != null and _active_room.side_trail

func _update_room_clear_oath(delta: float) -> void:
	_room_clear_check_timer = maxf(_room_clear_check_timer - delta, 0.0)
	if _room_clear_check_timer > 0.0 or _active_map_room_id.is_empty():
		return
	_room_clear_check_timer = 0.35
	var room_rect := _active_room.room_rect
	var living_enemies := 0
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_ancestor_of(enemy) or not enemy is Node2D or enemy.is_queued_for_deletion():
			continue
		if room_rect.has_point((enemy as Node2D).global_position):
			living_enemies += 1
	var scene_path := _active_room.map_path
	var key := "%s::%s" % [scene_path, _active_map_room_id]
	if living_enemies > 0:
		_room_had_enemies[key] = true
		return
	if not bool(_room_had_enemies.get(key, false)):
		return
	if SnowOathManager.claim_room_clear_heal(scene_path, _active_map_room_id):
		NotificationManager.show_oath("nightwatch_warmth", "风雪歇了，暖意回到袖口。")
		SaveSystem.save()

func _ensure_room_debug_overlay() -> void:
	if has_node("RoomDebugOverlay"):
		return
	var overlay := _ROOM_DEBUG_OVERLAY.new()
	overlay.name = "RoomDebugOverlay"
	overlay.map_root = self
	add_child(overlay)

# The cabin and patrol maps share BaseMap but never visit the five main galleries.
# Keep their artwork and the late workshop encounters out of the first load.
func _add_galleries(definitions: Array[Dictionary], chapter: String) -> void:
	var passage = load("res://scripts/systems/RescuePassage.gd").new()
	passage.name = "RescuePassage"
	add_child(passage)
	passage.build(self, definitions)
	var wells = load("res://scripts/systems/MountainWell.gd")
	if not wells.ROUTES.has(chapter):
		return
	var well = wells.new()
	well.name = "MountainWell"
	add_child(well)
	well.build(self, definitions, wells.ROUTES[chapter])
	load("res://scripts/systems/SummitWorkshop.gd").install(self, definitions, well)

func _room_entered(room: Node) -> void:
	if room is MapRoom:
		_rooms.append(room)

func _room_exiting(room: Node) -> void:
	if not room is MapRoom:
		return
	_rooms.erase(room)
	if _active_room == room:
		_active_room = null

func setup_map_rooms(definitions: Array[Dictionary], root_name: String = "MapRooms") -> void:
	if has_node(root_name):
		return
	if root_name == "MapRooms":
		var chapter := scene_file_path.get_file().get_basename()
		if preload("res://scripts/systems/RescueRouteData.gd").ROUTES.has(chapter):
			var fork := definitions.size()
			_add_galleries(definitions, chapter)
			for i in range(fork, definitions.size()):
				definitions[i].side_trail = true
		preload("res://scripts/systems/TraverseLinks.gd").append_exits(self,definitions)
		preload("res://scripts/patrol/PatrolLinks.gd").append_exits(self,definitions)
	var unmarked := {}
	for definition in definitions:
		if definition.get("hidden", false):
			unmarked[definition.id] = true
	var room_root := Node2D.new()
	room_root.name = root_name
	room_root.child_entered_tree.connect(_room_entered)
	room_root.child_exiting_tree.connect(_room_exiting)
	add_child(room_root)
	for definition in definitions:
		var room := MapRoom.new()
		room.name = "Room_%s" % String(definition["id"])
		room.room_id = String(definition["id"])
		room.side_trail = definition.get("side_trail", false)
		room.display_name = String(definition["name"])
		room.landmark_name = String(definition.get("landmark", ""))
		room.challenge_name = String(definition.get("challenge", ""))
		room.challenge_flag = String(definition.get("challenge_flag", ""))
		room.room_rect = definition["rect"]
		room.chart_station = definition.get("station", Vector2.INF)
		room.outline = definition.get("outline", PackedVector2Array())
		room.camera_rect = definition["camera"]
		room.camera_zoom = definition.get("zoom", 0.0)
		room.show_title_on_discovery = bool(definition.get("show_title", true))
		var room_exits: Array[Dictionary] = []
		for exit_data in definition.get("exits", []):
			if exit_data is Dictionary:
				if not exit_data.has("destination_scene") and unmarked.has(exit_data.target_room):
					exit_data.hidden = true
				room_exits.append(exit_data)
		room.exits = room_exits
		room_root.add_child(room)

func make_room_exit(
		exit_id: String,
		world_position: Vector2,
		direction: String,
		target_room: String,
		kind: String,
		requirement: String = "",
		unlock_flag: String = ""
) -> Dictionary:
	return {
		"id": exit_id,
		"position": world_position,
		"direction": direction,
		"target_room": target_room,
		"kind": kind,
		"requirement": requirement,
		"unlock_flag": unlock_flag,
	}

func ensure_world_interaction(definition: Dictionary) -> WorldInteraction:
	var node_name := String(definition.get("name", "WorldInteraction"))
	var existing := get_node_or_null(node_name) as WorldInteraction
	if existing != null:
		return existing
	var interaction := _WORLD_INTERACTION_SCENE.instantiate() as WorldInteraction
	interaction.name = node_name
	interaction.position = definition.get("position", Vector2.ZERO)
	interaction.interaction_id = String(definition.get("id", node_name.to_snake_case()))
	interaction.display_name = String(definition.get("display_name", "旧机关"))
	interaction.prompt_action_text = String(definition.get("prompt", "拨动"))
	interaction.completion_text = String(definition.get("completion", "旧机关重新转了起来。"))
	interaction.visual_style = int(definition.get("style", 0))
	interaction.gold_reward = int(definition.get("gold", 0))
	interaction.heal_ratio = float(definition.get("heal_ratio", 0.0))
	add_child(interaction)
	return interaction

func _unhandled_input(event: InputEvent) -> void:
	if SceneManager.is_world_input_blocked() or not event.is_action_pressed("ui_cancel"):
		return
	if get_tree().has_group("victory_sequence") or _has_modal_ui_open():
		return
	var pause_menu := _get_pause_menu()
	if pause_menu != null:
		pause_menu.call("open_menu")
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	get_viewport().set_input_as_handled()
	if not GameManager.developer_mode_enabled and not SaveSystem.save():
		return
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")

func _has_modal_ui_open() -> bool:
	for shop in get_tree().get_nodes_in_group("shop"):
		if shop.get("_open") == true:
			return true
	return false

# ── 注册场景内所有敌人 ──────────────────────────────────────────────────
func _register_enemies() -> void:
	# Read authored overrides, never the already chapter-scaled runtime stats.
	var tuning := {}
	if not scene_file_path.is_empty():
		var authored := (load(scene_file_path) as PackedScene).get_state()
		for i in authored.get_node_count():
			var path := authored.get_node_path(i)
			if authored.get_node_instance(i) == null: continue
			var instance := get_node_or_null(path)
			if instance == null or instance.get_parent() != self or not instance.is_in_group("enemy"): continue
			var values := {}
			for j in authored.get_node_property_count(i):
				var key := authored.get_node_property_name(i,j)
				if key != &"position" and key != &"script":
					values[key] = authored.get_node_property_value(i,j)
			tuning[instance.name] = values
	for child in get_children():
		if child.is_in_group("enemy") and not child.is_queued_for_deletion():
			var rec := _EnemyRecord.new()
			rec.scene_path = child.scene_file_path
			rec.spawn_pos  = child.global_position
			rec.node_name  = child.name
			rec.tuning = tuning.get(child.name,{})
			_enemy_records.append(rec)
			# Elite victories persist; only ordinary patrols rejoin the respawn queue.
			if not child.is_in_group("pass_elite"):
				child.tree_exited.connect(_on_enemy_removed.bind(rec))
	# Runtime passes build one-way floors after super._ready(). Raycast once their transforms sync.
	get_tree().physics_frame.connect(_place_initial_patrols, CONNECT_ONE_SHOT)

func _place_initial_patrols() -> void:
	for rec in _enemy_records:
		var enemy := get_node_or_null(NodePath(rec.node_name))
		if enemy != null and not enemy.is_queued_for_deletion():
			_place_enemy_safely(enemy, rec.spawn_pos)

func _on_enemy_removed(rec: _EnemyRecord) -> void:
	# Boss 不刷新（IceLynx / FrozenGuard / AvalancheGiant / SnowKing）
	if rec.scene_path.contains("Boss") or rec.scene_path.contains("IceLynx") \
			or rec.scene_path.contains("FrozenGuard") or rec.scene_path.contains("AvalancheGiant") \
			or rec.scene_path.contains("SnowKing"):
		return
	_respawn_queue.append({ "rec": rec, "timer": respawn_delay })

# ── 主循环：倒计时刷怪 ────────────────────────────────────────────────
func _process(delta: float) -> void:
	_map_elapsed += delta
	# 刷怪倒计时
	var still_waiting: Array = []
	for entry in _respawn_queue:
		entry["timer"] -= delta
		if entry["timer"] <= 0.0:
			_spawn_enemy(entry["rec"])
		else:
			still_waiting.append(entry)
	_respawn_queue = still_waiting

	_enemy_unstuck_timer = maxf(_enemy_unstuck_timer - delta, 0.0)
	if _enemy_unstuck_timer <= 0.0:
		_enemy_unstuck_timer = _ENEMY_RUNTIME_UNSTUCK_INTERVAL
		_unstuck_active_enemies()


func _tick_exposure(delta: float) -> void:
	if SceneManager.is_world_input_blocked() or _player.is_traversing_depth(): return
	if EquipmentManager.is_cold_proof() or not _is_cold_exposed(_player.global_position):
		_cold_timer = 0.0
		return
	_cold_timer += delta
	if _cold_timer >= 1.0:
		_cold_timer -= 1.0
		_player.lose_warmth(cold_damage_per_sec)

func _is_cold_exposed(_at: Vector2) -> bool:
	return true

func get_rest_pacing_plan() -> Array[Dictionary]:
	return []

func migrate_removed_rest_respawn(
	removed_positions: Array,
	fallback_node_names: Array,
	tolerance: float = 110.0
) -> bool:
	if not GameManager.respawn_scene.is_empty() and GameManager.respawn_scene != scene_file_path:
		return false
	var old_position := GameManager.respawn_position
	var removed_match := false
	for removed_value in removed_positions:
		if not removed_value is Vector2:
			continue
		if old_position.distance_to(removed_value as Vector2) <= tolerance:
			removed_match = true
			break
	if not removed_match:
		return false
	var nearest: Node2D = null
	var nearest_distance := INF
	for node_name_value in fallback_node_names:
		var candidate := get_node_or_null(String(node_name_value)) as Node2D
		if candidate == null:
			continue
		var distance := old_position.distance_to(candidate.global_position)
		if nearest == null or distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
	if nearest == null:
		return false
	_relocate_camp(nearest.global_position)
	return true

func _relocate_camp(landing: Vector2) -> void:
	var previous := GameManager.respawn_position
	GameManager.respawn_scene = scene_file_path
	GameManager.respawn_position = landing
	if is_inside_tree() and previous != landing:
		SaveSystem.relocate_camp(scene_file_path, previous, landing)

func _connect_rest_pacing_nodes() -> void:
	for node in get_tree().get_nodes_in_group("savepoint"):
		if not is_ancestor_of(node) or not node.has_signal("activated"):
			continue
		if not node.activated.is_connected(_on_rest_pacing_activated):
			node.activated.connect(_on_rest_pacing_activated)

func _on_rest_pacing_activated(rest_id: String) -> void:
	if rest_id.is_empty() or rest_id == _last_rest_id:
		return
	if _last_rest_id.is_empty():
		_last_rest_id = rest_id
		_last_rest_elapsed = _map_elapsed
		return
	var elapsed := maxf(_map_elapsed - _last_rest_elapsed, 0.0)
	var expected := _find_rest_pacing_target(_last_rest_id, rest_id)
	GameManager.rest_pacing_samples.append({
		"scene": scene_file_path,
		"from": _last_rest_id,
		"to": rest_id,
		"seconds": elapsed,
		"target_seconds": expected,
		"within_target": expected <= 0.0 or (elapsed >= 90.0 and elapsed <= 180.0),
	})
	if GameManager.developer_mode_enabled:
		GameManager.developer_status_message = "休息节拍 %s→%s：%.1fs / 目标%.0fs" % [
			_last_rest_id, rest_id, elapsed, expected,
		]
	_last_rest_id = rest_id
	_last_rest_elapsed = _map_elapsed

func _find_rest_pacing_target(from_id: String, to_id: String) -> float:
	for interval in get_rest_pacing_plan():
		var plan_from := String(interval.get("from", ""))
		var plan_to := String(interval.get("to", ""))
		if (plan_from == from_id and plan_to == to_id) or (plan_from == to_id and plan_to == from_id):
			return float(interval.get("target_seconds", 0.0))
	return 0.0

# ── 实例化单个敌人 ────────────────────────────────────────────────────
func _spawn_enemy(rec: _EnemyRecord) -> void:
	if rec.scene_path == "":
		return
	var packed: PackedScene = load(rec.scene_path)
	if not packed:
		return
	var node: Node = packed.instantiate()
	node.name = rec.node_name
	for key in rec.tuning:
		node.set(key,rec.tuning[key])
	node.position = to_local(rec.spawn_pos)
	add_child(node)
	node.global_position = rec.spawn_pos
	_place_enemy_safely(node, rec.spawn_pos)
	# 重新注册（下次死亡继续刷）
	node.tree_exited.connect(_on_enemy_removed.bind(rec))

func _place_enemy_safely(enemy: Node, desired_position: Vector2) -> void:
	if is_instance_valid(enemy) and enemy.is_in_group("air_patrol"):
		return
	if not is_instance_valid(enemy) or not (enemy is Node2D):
		return
	var body := enemy as Node2D
	var collision := _get_body_collision_shape(body)
	if collision == null or collision.shape == null:
		body.global_position = desired_position
		return
	var bottom_offset := _get_collision_bottom_offset(collision)
	var placement := _find_enemy_safe_position(body, collision, desired_position, bottom_offset)
	body.global_position = placement
	_resolve_enemy_terrain_overlap(body, collision)
	if body.has_meta("combat_spawn_position"):
		preload("res://scripts/systems/EnemyCombatRules.gd").register_spawn(body)

func _get_body_collision_shape(body: Node2D) -> CollisionShape2D:
	for child in body.get_children():
		var collision := child as CollisionShape2D
		if collision != null and not collision.disabled and collision.shape != null:
			return collision
	return null

func _get_collision_bottom_offset(collision: CollisionShape2D) -> float:
	if collision.shape is RectangleShape2D:
		var rect := collision.shape as RectangleShape2D
		return collision.position.y + rect.size.y * absf(collision.scale.y) * 0.5
	if collision.shape is CircleShape2D:
		var circle := collision.shape as CircleShape2D
		return collision.position.y + circle.radius * absf(collision.scale.y)
	return collision.position.y + 24.0

func _find_enemy_safe_position(body: Node2D, collision: CollisionShape2D, desired_position: Vector2, bottom_offset: float) -> Vector2:
	var fallback := desired_position
	var half_width := 0.0
	if collision.shape is RectangleShape2D:
		half_width = collision.shape.get_rect().size.x * absf(collision.scale.x) * 0.5
	for x_offset in _get_enemy_safe_x_offsets():
		var sample_position := desired_position + Vector2(x_offset, 0.0)
		var floor_hit := _query_enemy_floor_position(sample_position, bottom_offset, half_width)
		if not floor_hit.has("position"):
			continue
		var candidate: Vector2 = floor_hit["position"]
		if is_zero_approx(x_offset):
			fallback = candidate
		body.global_position = candidate
		if not _is_enemy_overlapping_terrain(body, collision):
			return candidate
	return fallback

func _query_enemy_floor_position(desired_position: Vector2, bottom_offset: float, half_width: float) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var feet := desired_position + Vector2.DOWN * bottom_offset
	var to := desired_position + Vector2(0.0, _ENEMY_FLOOR_RAY_DOWN)
	var nearest_distance := INF
	var result := {}
	# The tall recovery ray may see an overhead shelf before the intended floor.
	for start in [feet - Vector2.DOWN * 6.0, desired_position - Vector2.DOWN * maxf(_ENEMY_FLOOR_RAY_UP, bottom_offset + 12.0)]:
		var query := PhysicsRayQueryParameters2D.create(start, to, _ENEMY_TERRAIN_MASK)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector2 = hit.normal
		if normal.y > -0.65:
			continue
		var surface: Vector2 = hit.position
		var distance := absf(surface.y - feet.y)
		if distance < nearest_distance:
			nearest_distance = distance
			var corner_rise := half_width * absf(normal.x / normal.y)
			result = {"position": Vector2(desired_position.x, surface.y - corner_rise - bottom_offset - _ENEMY_FLOOR_MARGIN)}
	return result

func _get_enemy_safe_x_offsets() -> Array[float]:
	var offsets: Array[float] = [0.0]
	for i in range(1, _ENEMY_SAFE_X_ATTEMPTS + 1):
		offsets.append(float(i) * _ENEMY_SAFE_X_STEP)
		offsets.append(float(-i) * _ENEMY_SAFE_X_STEP)
	return offsets

func _resolve_enemy_terrain_overlap(body: Node2D, collision: CollisionShape2D) -> void:
	var origin := body.global_position
	for _attempt in range(_ENEMY_UNSTUCK_ATTEMPTS):
		if not _is_enemy_overlapping_terrain(body, collision):
			return
		body.global_position.y -= _ENEMY_UNSTUCK_STEP
	if not _is_enemy_overlapping_terrain(body, collision):
		return
	var pushed_up := body.global_position
	body.global_position = origin
	var side_steps := [Vector2.LEFT, Vector2.RIGHT, Vector2(0.0, -1.0), Vector2(-1.0, -0.5), Vector2(1.0, -0.5)]
	for distance in [12.0, 24.0, 36.0, 48.0, 72.0, 96.0]:
		for direction in side_steps:
			body.global_position = origin + direction.normalized() * distance
			if not _is_enemy_overlapping_terrain(body, collision):
				return
	body.global_position = pushed_up

func _unstuck_active_enemies() -> void:
	var checked := 0
	for child in get_children():
		if checked >= _ENEMY_RUNTIME_UNSTUCK_MAX_PER_TICK:
			return
		if not is_instance_valid(child) or not child.is_in_group("enemy") or child.is_in_group("air_patrol") or not (child is Node2D):
			continue
		var body := child as Node2D
		var collision := _get_body_collision_shape(body)
		if collision == null or collision.shape == null:
			continue
		checked += 1
		if not _is_enemy_overlapping_terrain(body, collision):
			continue
		_resolve_enemy_terrain_overlap(body, collision)
		if child is CharacterBody2D:
			(child as CharacterBody2D).velocity = Vector2.ZERO

func _is_enemy_overlapping_terrain(body: Node2D, collision: CollisionShape2D) -> bool:
	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = body.global_transform * collision.transform
	query.collision_mask = _ENEMY_TERRAIN_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = _get_collision_exclude(body)
	return not space.intersect_shape(query, 1).is_empty()

func _get_collision_exclude(body: Node2D) -> Array[RID]:
	var exclude: Array[RID] = []
	if body is CollisionObject2D:
		exclude.append((body as CollisionObject2D).get_rid())
	return exclude

# ── 玩家落点 ──────────────────────────────────────────────────────────
func register_court(room: String, flag: String, mouth: Vector2, primary := true) -> void:
	if primary:
		_court_id = room
	_court_flags[room] = flag
	# A retry or resumed crossing lands outside. Never move the saved camp.
	var spawn := SceneManager.get_spawn_point_name()
	if spawn == SceneManager.COURT_RETRY + room or (primary and spawn == SceneManager.COURT_RETRY):
		_player.travel_rescue_passage(mouth + Vector2.UP * 29)
		_player.get_node("Camera2D").reset_smoothing()

func can_retry_court() -> bool:
	return _court_flags.has(_active_map_room_id) and not GameManager.has_story_flag(_court_flags[_active_map_room_id])

func _place_player() -> void:
	var spawn_name := SceneManager.get_spawn_point_name()
	_player = get_node_or_null("Player")
	if _player == null:
		return
	if spawn_name == SceneManager.SAVE_RESPAWN_POINT and GameManager.respawn_position != Vector2.ZERO:
		if not GameManager.developer_mode_enabled and GameManager.respawn_scene == scene_file_path:
			_check_camp = true
			_unlanded_camp = GameManager.respawn_position
			if not _unlanded_camp.is_finite():
				_recover_camp()
				return
		_player.travel_rescue_passage(GameManager.respawn_position)
		return
	var spawn: Node = _find_spawn(spawn_name)
	if not spawn:
		spawn = _find_spawn("DefaultSpawn")
	if spawn:
		if spawn_name.begins_with("SurveyLink"):
			_player.travel_rescue_passage(spawn.global_position)
		else:
			_player.global_position = spawn.global_position

# Check once, when the generated snow and one-way bridges have entered
# physics. A buried body can report is_on_floor() inside a solid mass.
# The centre of a camp, door or returning berth sits just above its skis.
func _camp_supported(at: Vector2, reach := 96.0) -> bool:
	if not at.is_finite() or (pit_death_y > 0.0 and at.y > pit_death_y):
		return false
	var space := get_world_2d().direct_space_state
	var point := PhysicsPointQueryParameters2D.new()
	point.position = at
	point.collision_mask = 1
	# The east post returns below a bridge, on a separate snow bank.
	for contact in space.intersect_point(point):
		var body := contact.collider as CollisionObject2D
		if not body or not body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(contact.shape)):
			return false
	var ray := PhysicsRayQueryParameters2D.create(at, at + Vector2.DOWN * reach, 1)
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y < -0.55


func _camp_shelter(at: Vector2) -> Vector2:
	# A saved rest uses the marker's x but the skier's height. Never
	# choose a new checkpoint across a gate, or on a different storey.
	var markers := get_tree().get_nodes_in_group("savepoint")
	var berth := _find_spawn(preload("res://scripts/patrol/PatrolLinks.gd").RETURN)
	if berth:
		markers.append(berth)
	for marker in markers:
		if not is_ancestor_of(marker):
			continue
		var stop: Vector2 = marker.global_position
		if is_equal_approx(at.x, stop.x) and absf(at.y - stop.y) <= 196 and _camp_supported(stop):
			return stop
	return Vector2.ZERO


func _recover_camp(stop := Vector2.ZERO) -> void:
	_unlanded_camp = Vector2.ZERO
	if stop == Vector2.ZERO:
		var entry := _find_spawn("DefaultSpawn") as Marker2D
		if entry == null:
			return
		_player.travel_rescue_passage(entry.global_position)
	else:
		_player.travel_rescue_passage(stop)
	# Unlocated gear has already been set at the old fire in _ready.
	# Follow only that exact point. A drop on another slope stays there.
	var previous := GameManager.respawn_position
	for drop in GameManager.get_pending_equipment_drops(scene_file_path):
		if Vector2(drop.x, drop.y) == previous:
			drop.x = _player.global_position.x
			drop.y = _player.global_position.y
	for item in get_tree().get_nodes_in_group("equipment_pickup"):
		if is_ancestor_of(item) and item.runtime_drop and item.global_position == previous:
			item.global_position = _player.global_position
	_relocate_camp(stop)


func _apply_camera_limits() -> void:
	if _player == null:
		return
	var camera: Camera2D = _player.get_node_or_null("Camera2D")
	if camera == null:
		return
	if camera_limit_right >= 0:
		camera.limit_right = camera_limit_right
	if camera_limit_bottom >= 0:
		camera.limit_bottom = camera_limit_bottom

# The old ledger sometimes recorded the lost kit without a map or
# coordinates. Keep located items on their own slopes. Place the rest
# with an actual camp or trailhead before any room adjusts its contours.
func _locate_legacy_drops() -> void:
	for item in GameManager.pending_equipment_drops:
		var path: String = item.get("scene_path", "")
		if not path.is_empty() and path != scene_file_path:
			continue
		if not path.is_empty() and item.has("x") and item.has("y"):
			var spot := Vector2(item.x, item.y)
			if spot.is_finite() and spot != Vector2.ZERO:
				continue
		var origin := GameManager.respawn_position
		if GameManager.respawn_scene != scene_file_path or not origin.is_finite() or origin == Vector2.ZERO:
			var entry := _find_spawn("DefaultSpawn") as Marker2D
			if not entry:
				continue
			origin = entry.global_position
		item.scene_path = scene_file_path
		item.x = origin.x
		item.y = origin.y


func _spawn_pending_equipment_drops() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path.is_empty():
		return
	var drops := GameManager.get_pending_equipment_drops(scene.scene_file_path)
	print("[BaseMap] _spawn_pending_equipment_drops: %d drops" % drops.size())
	for entry in drops:
		var pickup: Area2D = _EQUIPMENT_PICKUP_SCENE.instantiate()
		var pos := Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
		pickup.global_position = pos  # 在 add_child 之前设置位置
		pickup.slot = int(entry.get("slot", 0))
		pickup.level = int(entry.get("level", 1))
		pickup.label_text = String(entry.get("label_text", "装备"))
		pickup.runtime_drop = true
		pickup.drop_id = String(entry.get("id", ""))
		pickup.pickup_delay = 0.0  # 场景重载后不需要延迟，玩家已复活
		print("[BaseMap] Spawning equipment: slot=%d level=%d pos=%s id=%s delay=%.2f" % [pickup.slot, pickup.level, pos, pickup.drop_id, pickup.pickup_delay])
		add_child(pickup)

func _find_spawn(point_name: String) -> Node:
	for child in get_children():
		if child is Marker2D and child.get("point_name") == point_name:
			return child
	return null

func _get_pause_menu() -> Control:
	var current_scene: Node = get_tree().current_scene
	if current_scene == null:
		return null
	var nodes: Array = current_scene.get_tree().get_nodes_in_group("pause_menu")
	if nodes.is_empty():
		return null
	return nodes[0] as Control

func _queue_area_title() -> void:
	if SceneManager.is_chapter_intro() or area_title.strip_edges().is_empty():
		return
	if SceneManager.is_transitioning():
		SceneManager.scene_transition_finished.connect(_on_scene_transition_finished, CONNECT_ONE_SHOT)
		return
	_show_area_title.call_deferred()

func _on_scene_transition_finished() -> void:
	if is_inside_tree():
		_show_area_title()

func _show_area_title() -> void:
	if not is_instance_valid(_room_title_layer) and not area_title.strip_edges().is_empty():
		var duration := area_title_duration if area_title_duration > 0.0 else _TITLE_TOTAL_TIME
		show_room_title(area_title, maxf(0.0, duration - 0.5))

func show_room_title(title_text: String, hold_time := 1.55) -> void:
	if not TrailOptions.values.titles: return
	if SceneManager.is_chapter_intro() or title_text.strip_edges().is_empty():
		return
	if is_instance_valid(_room_title_layer):
		_room_title_layer.hide()
		_room_title_layer.queue_free()
	if _room_title_tween != null:
		_room_title_tween.kill()
	_room_title_layer = CanvasLayer.new()
	_room_title_layer.name = "RoomTitleLayer"
	_room_title_layer.layer = _TITLE_LAYER + 1
	add_child(_room_title_layer)
	_room_title_content = Control.new()
	_room_title_content.name = "RoomTitleContent"
	_room_title_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_title_layer.add_child(_room_title_content)

	var title := Label.new()
	title.position = Vector2(32.0, 242.0)
	title.text = title_text
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", Color(0.91, 0.98, 1.0, 0.98))
	title.add_theme_color_override("font_shadow_color", Color(0.02, 0.06, 0.10, 0.92))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	var ui_font := SceneManager.get_ui_font()
	if ui_font != null:
		title.add_theme_font_override("font", ui_font)
	_room_title_content.add_child(title)

	_room_title_content.modulate.a = 0.0
	_room_title_tween = create_tween()
	_room_title_tween.tween_property(_room_title_content, "modulate:a", 1.0, 0.18)
	_room_title_tween.tween_interval(hold_time)
	_room_title_tween.tween_property(_room_title_content, "modulate:a", 0.0, 0.32)
	_room_title_tween.tween_callback(_clear_room_title_layer)

func _clear_room_title_layer() -> void:
	if is_instance_valid(_room_title_layer):
		_room_title_layer.queue_free()
	_room_title_layer = null
	_room_title_content = null
