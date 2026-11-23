extends Area2D

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var display_name: String = "山脚村民"
@export_multiline var dialogue_text: String = "风停了。"
@export var response_flag: String = ""
@export_multiline var response_dialogue: String = ""
@export var prompt_action_text: String = "交谈"
@export var interaction_radius: float = 145.0
@export var quote_duration: float = 5.0
@export var accent_color: Color = Color(0.62, 0.86, 1.0, 1.0)

@onready var prompt_label: Label = $PromptLabel
@onready var name_label: Label = $NameLabel
@onready var body_visual: Polygon2D = $VisualRoot/Body
@onready var scarf_visual: Polygon2D = $VisualRoot/Scarf

var _player_nearby: bool = false
var _showing_quote: bool = false
var _beacon_time: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_point")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(190.0, 130.0))
	_INTERACTION_VISUALS.ensure_beacon(self, "NpcBeacon", accent_color, 26.0, -70.0, 16)
	if not KeybindManager.bindings_changed.is_connected(_refresh_prompt):
		KeybindManager.bindings_changed.connect(_refresh_prompt)
	_apply_visuals()
	_refresh_prompt()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "NpcBeacon", _beacon_time)
	_refresh_player_presence()
	if _showing_quote or not _player_nearby:
		return
	if Input.is_action_just_pressed("interact"):
		_show_dialogue()

func _show_dialogue() -> void:
	if _showing_quote:
		return
	_showing_quote = true
	prompt_label.visible = false
	await SceneManager.show_story_quote("%s\n%s" % [display_name, get_resolved_dialogue()], quote_duration)
	_showing_quote = false
	prompt_label.visible = _player_nearby

func get_resolved_dialogue() -> String:
	if not response_flag.is_empty() \
			and GameManager.has_story_flag(response_flag) \
			and not response_dialogue.strip_edges().is_empty():
		return response_dialogue
	return dialogue_text

func _apply_visuals() -> void:
	if name_label != null:
		name_label.text = display_name
	if body_visual != null:
		body_visual.color = Color(accent_color.r * 0.50, accent_color.g * 0.62, accent_color.b * 0.72, 0.96)
	if scarf_visual != null:
		scarf_visual.color = accent_color

func _refresh_prompt() -> void:
	prompt_label.text = "[%s] %s" % [
		KeybindManager.get_combined_display_text("interact"),
		prompt_action_text,
	]

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_set_player_nearby(true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	var player := _get_player()
	if player == null:
		_set_player_nearby(false)
		return
	_set_player_nearby(global_position.distance_to(player.global_position) <= interaction_radius)

func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D

func _set_player_nearby(is_nearby: bool) -> void:
	_player_nearby = is_nearby
	prompt_label.visible = _player_nearby and not _showing_quote
