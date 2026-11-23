extends Area2D

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export_multiline var note_text: String = ""
@export var entry_id: String = ""
@export var entry_title: String = "师父的留言"
@export var log_source: String = ""
@export var signature_text: String = "—— 师父"
@export var prompt_action_text: String = "阅读纸条"
@export var interaction_radius: float = 150.0

@onready var prompt_label: Label = $PromptLabel
@onready var dim: ColorRect = $NoteCanvas/Dim
@onready var note_panel: PanelContainer = $NoteCanvas/NotePanel
@onready var title_label: Label = $NoteCanvas/NotePanel/Margin/VBox/TitleLabel
@onready var body_label: Label = $NoteCanvas/NotePanel/Margin/VBox/BodyLabel
@onready var signature_label: Label = $NoteCanvas/NotePanel/Margin/VBox/SignatureLabel
@onready var close_tip: Label = $NoteCanvas/NotePanel/Margin/VBox/CloseTip

var _player_nearby: bool = false
var _open: bool = false
var _did_pause_tree: bool = false
var _beacon_time: float = 0.0
var _resolved_entry_id: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_point")
	_resolved_entry_id = _resolve_entry_id()
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	prompt_label.visible = false
	prompt_label.position = Vector2(-76.0, -58.0)
	prompt_label.size = Vector2(152.0, 28.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dim.visible = false
	note_panel.visible = false
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(200.0, 130.0))
	_INTERACTION_VISUALS.ensure_beacon(self, "NoteBeacon", Color(0.98, 0.88, 0.48, 0.92), 30.0, -50.0, 18)
	_apply_note_font_overrides()
	body_label.text = note_text
	title_label.text = entry_title
	signature_label.text = signature_text
	KeybindManager.bindings_changed.connect(_refresh_input_hints)
	_refresh_input_hints()
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "NoteBeacon", _beacon_time)
	_refresh_player_presence()
	if Input.is_action_just_pressed("interact") and _player_nearby:
		_toggle_note()
		return
	if Input.is_action_just_pressed("ui_cancel") and _open:
		_toggle_note()

func _refresh_input_hints() -> void:
	prompt_label.text = "[%s] %s" % [
		KeybindManager.get_combined_display_text("interact"),
		prompt_action_text,
	]
	close_tip.text = "[ %s ] 收起   [ %s ] 关闭" % [
		KeybindManager.get_combined_display_text("interact"),
		KeybindManager.get_combined_display_text("ui_cancel"),
	]

func _apply_note_font_overrides() -> void:
	title_label.add_theme_font_override("font", _make_font_variation(2))
	prompt_label.add_theme_font_override("font", _make_font_variation(1))
	body_label.add_theme_font_override("font", _make_font_variation(1))
	signature_label.add_theme_font_override("font", _make_font_variation(2))
	close_tip.add_theme_font_override("font", _make_font_variation(1))

func _make_font_variation(glyph_spacing: int) -> FontVariation:
	var base_font: Font = SceneManager.get_ui_font()
	var font := FontVariation.new()
	font.base_font = base_font
	font.spacing_glyph = glyph_spacing
	return font

func _toggle_note() -> void:
	_open = not _open
	dim.visible = _open
	note_panel.visible = _open
	if _open:
		mark_read()
		if not get_tree().paused:
			get_tree().paused = true
			_did_pause_tree = true
		prompt_label.visible = false
	else:
		if _did_pause_tree:
			get_tree().paused = false
			_did_pause_tree = false
		prompt_label.visible = _player_nearby and not _open

func mark_read(persist_progress: bool = true) -> bool:
	return StoryLogManager.record_entry(
		_resolved_entry_id if not _resolved_entry_id.is_empty() else _resolve_entry_id(),
		entry_title,
		"%s\n\n%s" % [note_text, signature_text],
		_resolve_log_source(),
		"纸条",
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
	if _player_nearby == is_nearby:
		prompt_label.visible = _player_nearby and not _open
		return
	_player_nearby = is_nearby
	prompt_label.visible = _player_nearby and not _open
	if _player_nearby:
		return
	if _open:
		_toggle_note()
