extends "res://scripts/systems/InteractionTarget.gd"

const Ink := preload("res://scripts/ui/SummitUI.gd")
const Print := preload("res://scripts/ui/Letterpress.gd")
const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export_multiline var note_text: String = ""
@export var entry_id: String = ""
@export var entry_title: String = "师父的留言"
@export var log_source: String = ""
@export var signature_text: String = "—— 师父"
@export var prompt_action_text: String = "读信"
@export var interaction_radius: float = 108.0

@onready var dim: ColorRect = $NoteCanvas/Dim
@onready var note_panel: PanelContainer = $NoteCanvas/NotePanel
@onready var title_label: Label = $NoteCanvas/NotePanel/Margin/VBox/TitleLabel
@onready var body_label: Label = $NoteCanvas/NotePanel/Margin/VBox/BodyLabel
@onready var signature_label: Label = $NoteCanvas/NotePanel/Margin/VBox/SignatureLabel
@onready var fold: Button = $NoteCanvas/Dim/Fold

var _player_nearby: bool = false
var _open: bool = false
var _unfold: Tween
var _did_pause_tree: bool = false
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
	prompt_label.position = Vector2(-76.0, -58.0)
	prompt_label.size = Vector2(152.0, 28.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dim.visible = false
	note_panel.visible = false
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(200.0, 130.0))
	_apply_note_font_overrides()
	fold.pressed.connect(_toggle_note)
	body_label.resized.connect(_set_lines)
	_set_lines()
	Ink.set_title(title_label, entry_title)
	signature_label.text = signature_text
	prompt_label.text = prompt_action_text
	fold.text = "收起"
	_refresh_player_presence.call_deferred()

func _set_lines() -> void:
	if body_label.size.x <= 0.0:
		body_label.text = note_text
		return
	var paragraphs := note_text.split("\n")
	var font := body_label.get_theme_font("font")
	var pixels := body_label.get_theme_font_size("font_size")
	for i in paragraphs.size():
		paragraphs[i] = Print.compose(paragraphs[i], font, pixels, body_label.size.x)
	body_label.text = "\n".join(paragraphs)

func _process(_delta: float) -> void:
	_refresh_player_presence()

func approach_radius() -> float:
	return 0.0 if _open else interaction_radius

func can_focus() -> bool:
	return _player_nearby and not _open

func has_open_panel() -> bool:
	return _open

func use_focused() -> void:
	_toggle_note()

func _apply_note_font_overrides() -> void:
	Ink.heading(title_label, 39)
	title_label.add_theme_color_override("font_color", Color("#233645"))
	for label in [prompt_label, body_label, signature_label, fold]:
		label.add_theme_font_override("font", SceneManager.get_ui_font())
	Ink.style_button(fold)

func _toggle_note() -> void:
	_open = not _open
	if _unfold: _unfold.kill()
	dim.visible = _open
	note_panel.visible = _open
	if _open:
		_set_lines()
		note_panel.pivot_offset = note_panel.size * 0.5
		_unfold = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_unfold.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_unfold.tween_property(dim, "modulate:a", 1.0, 0.14).from(0.0)
		_unfold.tween_property(note_panel, "modulate:a", 1.0, 0.14).from(0.0)
		_unfold.tween_property(note_panel, "scale", Vector2.ONE, 0.19).from(Vector2.ONE * 0.95)
		_unfold.tween_property(note_panel, "rotation", 0.0, 0.19).from(-0.024)
		mark_read()
		if not get_tree().paused:
			get_tree().paused = true
			_did_pause_tree = true
	else:
		if _did_pause_tree:
			get_tree().paused = false
			_did_pause_tree = false

func journal_body() -> String:
	return "%s\n\n%s" % [note_text, signature_text]

func mark_read(persist_progress: bool = true) -> bool:
	return StoryLogManager.record_entry(
		_resolved_entry_id if not _resolved_entry_id.is_empty() else _resolve_entry_id(),
		entry_title,
		journal_body(),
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
	_refresh_player_presence()

func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	if not is_inside_tree():
		return
	var player := _get_player()
	if player == null:
		_set_player_nearby(false)
		return
	_set_player_nearby(within_reach(player, interaction_radius))

func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D

func _set_player_nearby(is_nearby: bool) -> void:
	if _player_nearby == is_nearby:
		return
	_player_nearby = is_nearby
	if _player_nearby:
		return
	if _open:
		_toggle_note()
