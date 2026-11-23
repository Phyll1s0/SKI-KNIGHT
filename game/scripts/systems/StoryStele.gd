extends Area2D

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export_multiline var message_text: String = ""
@export var entry_id: String = ""
@export var entry_title: String = "无名碑文"
@export var log_source: String = ""
@export var prompt_action_text: String = "查看碑文"
@export var quote_duration: float = 5.0
@export var interaction_radius: float = 155.0

@onready var prompt_label: Label = $PromptLabel

var _player_nearby: bool = false
var _showing_quote: bool = false
var _beacon_time: float = 0.0
var _resolved_entry_id: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_point")
	_resolved_entry_id = _resolve_entry_id()
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	prompt_label.visible = false
	prompt_label.size = Vector2(260.0, 32.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(220.0, 172.0))
	_INTERACTION_VISUALS.ensure_beacon(self, "SteleBeacon", Color(0.72, 0.92, 1.0, 0.82), 38.0, -144.0, 18)
	KeybindManager.bindings_changed.connect(_refresh_prompt)
	_refresh_prompt()
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "SteleBeacon", _beacon_time)
	_refresh_player_presence()
	if _showing_quote:
		return
	if not _player_nearby:
		return
	if not Input.is_action_just_pressed("interact"):
		return
	if message_text.strip_edges().is_empty():
		return
	mark_read()
	_showing_quote = true
	prompt_label.visible = false
	await SceneManager.show_story_quote(message_text, quote_duration)
	_showing_quote = false
	if _player_nearby:
		prompt_label.visible = true

func mark_read(persist_progress: bool = true) -> bool:
	return StoryLogManager.record_entry(
		_resolved_entry_id if not _resolved_entry_id.is_empty() else _resolve_entry_id(),
		entry_title,
		message_text,
		_resolve_log_source(),
		"碑文",
		persist_progress
	)

func is_unread() -> bool:
	var resolved_id := _resolved_entry_id if not _resolved_entry_id.is_empty() else _resolve_entry_id()
	return not StoryLogManager.is_read(resolved_id)

func _resolve_entry_id() -> String:
	if not entry_id.strip_edges().is_empty():
		return entry_id.strip_edges()
	var scene_name := "unknown_scene"
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename().to_snake_case()
	return "%s_%s" % [scene_name, name.to_snake_case()]

func _resolve_log_source() -> String:
	if not log_source.strip_edges().is_empty():
		return log_source.strip_edges()
	if not GameManager.current_room_name.is_empty():
		return GameManager.current_room_name
	return "雪山旧路"

func _refresh_prompt() -> void:
	prompt_label.text = "[%s] %s" % [
		KeybindManager.get_combined_display_text("interact"),
		prompt_action_text,
	]

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_set_player_nearby(true)

func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	var player := _get_player()
	if player == null:
		_set_player_nearby(false)
		return
	var distance := global_position.distance_to(player.global_position)
	_set_player_nearby(distance <= interaction_radius)

func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D

func _set_player_nearby(is_nearby: bool) -> void:
	_player_nearby = is_nearby
	prompt_label.visible = _player_nearby and not _showing_quote
