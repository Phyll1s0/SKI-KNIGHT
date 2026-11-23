extends Area2D
class_name WorldInteraction

signal completed(interaction_id: String)

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var interaction_id: String = ""
@export var display_name: String = "旧设施"
@export var prompt_action_text: String = "操作"
@export_multiline var completion_text: String = "设施重新运转。"
@export_enum("ROUTE_MARKER:0", "BEACON:1", "WIND_VANE:2", "BLUE_LANTERN:3", "CABLE_WINCH:4") var visual_style: int = 0
@export var gold_reward: int = 0
@export_range(0.0, 1.0, 0.01) var heal_ratio: float = 0.0
@export_range(80.0, 180.0, 5.0) var interaction_radius: float = 125.0

@onready var prompt_label: Label = $PromptLabel

var _resolved_id := ""
var _is_complete := false
var _player_nearby: CharacterBody2D = null
var _visual_root: Node2D = null
var _active_piece: CanvasItem = null
var _beacon_time := 0.0


func _ready() -> void:
	add_to_group("world_interaction")
	collision_layer = 0
	collision_mask = 2
	_resolved_id = _resolve_id()
	_is_complete = GameManager.has_story_flag(_resolved_id)
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(170.0, 120.0))
	_build_visual()
	_INTERACTION_VISUALS.ensure_beacon(self, "InteractionBeacon", Color(0.64, 0.92, 1.0, 0.82), 30.0, -76.0, 16)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if not KeybindManager.bindings_changed.is_connected(_refresh_prompt):
		KeybindManager.bindings_changed.connect(_refresh_prompt)
	_refresh_prompt()
	_apply_completion_visual()
	_refresh_player_presence.call_deferred()


func _process(delta: float) -> void:
	if _is_complete:
		return
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "InteractionBeacon", _beacon_time)
	_refresh_player_presence()
	if _player_nearby != null and Input.is_action_just_pressed("interact"):
		interact()


func interact(persist_progress: bool = true, show_notification: bool = true) -> bool:
	if _is_complete:
		return false
	_is_complete = true
	GameManager.set_story_flag(_resolved_id, true)
	if gold_reward > 0:
		GameManager.add_gold(gold_reward)
	if heal_ratio > 0.0:
		GameManager.heal(maxi(1, int(ceil(float(GameManager.player_max_hp) * heal_ratio))))
	_apply_completion_visual()
	_refresh_prompt()
	if show_notification:
		var result_text := completion_text
		if gold_reward > 0:
			result_text += "\n+%d G" % gold_reward
		if heal_ratio > 0.0:
			result_text += "\n恢复%d%%最大生命" % int(round(heal_ratio * 100.0))
		NotificationManager.show_item_acquired(display_name, result_text)
	if persist_progress:
		SaveSystem.save()
	completed.emit(_resolved_id)
	return true


func is_completed() -> bool:
	return _is_complete


func get_interaction_data() -> Dictionary:
	return {
		"id": _resolved_id,
		"name": display_name,
		"style": visual_style,
		"completed": _is_complete,
		"gold": gold_reward,
		"heal_ratio": heal_ratio,
	}


func _resolve_id() -> String:
	if not interaction_id.strip_edges().is_empty():
		return interaction_id.strip_edges()
	var scene_name := "unknown_scene"
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename().to_snake_case()
	return "world_interaction_%s_%s" % [scene_name, name.to_snake_case()]


func _build_visual() -> void:
	_visual_root = Node2D.new()
	_visual_root.name = "WorldObject"
	_visual_root.z_index = 4
	add_child(_visual_root)
	match visual_style:
		0: _build_route_marker()
		1: _build_beacon()
		2: _build_wind_vane()
		3: _build_blue_lantern()
		_: _build_cable_winch()


func _build_route_marker() -> void:
	_add_line("Post", PackedVector2Array([Vector2(0, 22), Vector2(0, -62)]), Color(0.38, 0.29, 0.22), 7.0)
	var sign_board := _add_polygon("DirectionBoard", PackedVector2Array([
		Vector2(-8, -54), Vector2(42, -54), Vector2(55, -42), Vector2(42, -30), Vector2(-8, -30),
	]), Color(0.64, 0.78, 0.82))
	_active_piece = sign_board


func _build_beacon() -> void:
	for side in [-1, 1]:
		_add_line("Leg%d" % side, PackedVector2Array([Vector2(18 * side, 4), Vector2(23 * side, 21), Vector2(28 * side, 25)]), Color("#394d5b"), 5.0)
	_add_polygon("Bowl", PackedVector2Array([Vector2(-32, -6), Vector2(32, -6), Vector2(24, 6), Vector2(12, 12), Vector2(-15, 12), Vector2(-26, 5)]), Color("#394958"))
	_add_line("CopperRim", PackedVector2Array([Vector2(-33, -6), Vector2(-19, -3), Vector2(21, -3), Vector2(33, -7)]), Color("#b99572"), 3.0)
	var flame := _add_polygon("Flame", PackedVector2Array([Vector2(-19, -6), Vector2(-21, -19), Vector2(-14, -30), Vector2(-13, -19), Vector2(-5, -26), Vector2(1, -52), Vector2(9, -42), Vector2(6, -24), Vector2(13, -29), Vector2(18, -38), Vector2(21, -21), Vector2(14, -7)]), Color("#f39650"))
	var wick := Polygon2D.new()
	wick.polygon = PackedVector2Array([Vector2(-11, -6), Vector2(-8, -19), Vector2(-3, -15), Vector2(4, -33), Vector2(6, -22), Vector2(4, -15), Vector2(13, -21), Vector2(9, -7)])
	wick.color = Color("#ffdf95")
	flame.add_child(wick)
	var flicker := flame.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	flicker.tween_property(flame, "scale", Vector2(0.95, 1.09), 0.46)
	flicker.tween_property(flame, "scale", Vector2.ONE, 0.62)
	_active_piece = flame


func _build_wind_vane() -> void:
	_add_line("Mast", PackedVector2Array([Vector2(0, 30), Vector2(0, -64)]), Color(0.48, 0.56, 0.64), 6.0)
	var vane := Node2D.new()
	vane.name = "Vane"
	vane.position = Vector2(0, -54)
	_visual_root.add_child(vane)
	var arrow := Line2D.new()
	arrow.width = 5.0
	arrow.default_color = Color(0.76, 0.90, 0.94)
	arrow.points = PackedVector2Array([Vector2(-38, 0), Vector2(38, 0), Vector2(24, -10), Vector2(38, 0), Vector2(24, 10)])
	vane.add_child(arrow)
	_active_piece = vane


func _build_blue_lantern() -> void:
	_add_line("Frame", PackedVector2Array([Vector2(-22, -50), Vector2(-22, 18), Vector2(22, 18), Vector2(22, -50), Vector2(-22, -50)]), Color(0.45, 0.62, 0.72), 5.0)
	_add_line("Handle", PackedVector2Array([Vector2(-14, -50), Vector2(0, -66), Vector2(14, -50)]), Color(0.45, 0.62, 0.72), 4.0)
	_active_piece = _add_polygon("LampGlow", PackedVector2Array([Vector2(0, -42), Vector2(15, -16), Vector2(8, 8), Vector2(-8, 8), Vector2(-15, -16)]), Color(0.32, 0.82, 1.0, 0.92))


func _build_cable_winch() -> void:
	var wheel := Line2D.new()
	wheel.name = "WinchWheel"
	wheel.width = 5.0
	wheel.default_color = Color(0.62, 0.72, 0.78)
	wheel.closed = true
	var points := PackedVector2Array()
	for index in range(16):
		var angle := TAU * float(index) / 16.0
		points.append(Vector2(cos(angle), sin(angle)) * 28.0)
	wheel.points = points
	_visual_root.add_child(wheel)
	_add_line("Axle", PackedVector2Array([Vector2(-28, 0), Vector2(28, 0), Vector2(0, -28), Vector2(0, 28)]), Color(0.48, 0.58, 0.66), 4.0)
	_add_line("Cable", PackedVector2Array([Vector2(28, 0), Vector2(54, -62)]), Color(0.52, 0.66, 0.74), 3.0)
	_active_piece = wheel


func _add_line(node_name: String, points: PackedVector2Array, color: Color, width: float) -> Line2D:
	var line := Line2D.new()
	line.name = node_name
	line.points = points
	line.default_color = color
	line.width = width
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	_visual_root.add_child(line)
	return line


func _add_polygon(node_name: String, points: PackedVector2Array, color: Color) -> Polygon2D:
	var polygon := Polygon2D.new()
	polygon.name = node_name
	polygon.polygon = points
	polygon.color = color
	_visual_root.add_child(polygon)
	return polygon


func _apply_completion_visual() -> void:
	if _visual_root != null:
		_visual_root.modulate = Color.WHITE if _is_complete else Color(0.54, 0.62, 0.68, 0.78)
	if _active_piece != null:
		_active_piece.visible = _is_complete if visual_style in [1, 3] else true
		_active_piece.rotation = 0.0 if _is_complete else (0.34 if visual_style in [0, 2] else 0.0)
	var beacon := get_node_or_null("InteractionBeacon") as CanvasItem
	if beacon != null:
		beacon.visible = not _is_complete
	prompt_label.visible = _player_nearby != null and not _is_complete


func _refresh_prompt() -> void:
	prompt_label.text = "[%s] %s" % [
		KeybindManager.get_combined_display_text("interact"),
		prompt_action_text,
	]
	prompt_label.visible = _player_nearby != null and not _is_complete


func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D and body.is_in_group("player"):
		_player_nearby = body as CharacterBody2D
		_refresh_prompt()


func _on_body_exited(body: Node) -> void:
	if body == _player_nearby:
		_player_nearby = null
		_refresh_prompt()


func _refresh_player_presence() -> void:
	if _is_complete:
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty() or not players[0] is CharacterBody2D:
		_player_nearby = null
	else:
		var player := players[0] as CharacterBody2D
		_player_nearby = player if global_position.distance_to(player.global_position) <= interaction_radius else null
	_refresh_prompt()
