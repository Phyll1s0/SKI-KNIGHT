extends "res://scripts/systems/InteractionTarget.gd"
class_name RoomShortcut

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var shortcut_flag: String = ""
@export var display_name: String = "永久捷径"
@export var destination: Vector2 = Vector2.ZERO
@export var can_unlock_here: bool = false
@export var required_skill: int = -1
@export var required_skill_name: String = "冰刃"
@export var unlock_description: String = "封门已经打开，捷径现在可以双向使用。"
@export var locked_other_side_text: String = "捷径需要从另一侧打开"

var _player_nearby: CharacterBody2D = null
var _travel_cooldown: float = 0.0

const Passage := preload("res://scripts/systems/TrailProp.gd")
const Structures := preload("res://scripts/systems/AlpineStructures.gd")
var mouth: Passage
var seal_visual: Sprite2D

func _ready() -> void:
	add_to_group("room_shortcut")
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	KeybindManager.prompt_changed.connect(_refresh_prompt)
	_INTERACTION_VISUALS.expand_collision_shape(self, 120.0, Vector2(170, 130))
	mouth = Passage.new()
	mouth.name = "MaintenanceTunnel"
	mouth.kind = Passage.Kind.ENTRANCE
	mouth.compact = true
	mouth.timbered = true
	mouth.z_index = -3
	add_child(mouth)
	seal_visual = Structures.place(mouth, "Seal", Structures.SERAC, Vector2.ZERO, Vector2(160, 136))
	GameManager.story_flag_changed.connect(_on_flag_changed)
	_apply_visual_state()
	_refresh_prompt()

func _process(delta: float) -> void:
	_travel_cooldown = maxf(_travel_cooldown - delta, 0.0)

func can_focus() -> bool:
	return _player_nearby != null and _travel_cooldown <= 0.0

func use_focused() -> void:
	_interact()

func _interact() -> void:
	if _player_nearby == null or _travel_cooldown > 0.0:
		return
	if not _is_unlocked():
		try_unlock_shortcut()
		return
	_player_nearby.global_position = destination
	_player_nearby.velocity = Vector2.ZERO
	_travel_cooldown = 0.8
	GameManager.developer_status_message = "%s：已通过捷径" % display_name

func try_unlock_shortcut(
	persist_progress: bool = true,
	show_notification: bool = true
) -> bool:
	if _is_unlocked():
		return true
	if not can_unlock_here:
		if show_notification:
			NotificationManager.show_item_acquired(display_name, locked_other_side_text)
		return false
	if required_skill >= 0 and not SkillManager.has_skill(required_skill as SkillManager.Skill):
		if show_notification:
			NotificationManager.show_item_acquired(
				display_name,
				"需要%s才能切开这层封冰。" % required_skill_name
			)
		return false
	return unlock_shortcut(persist_progress, show_notification)

func unlock_shortcut(persist_progress: bool = true, show_notification: bool = true) -> bool:
	if _is_unlocked() or shortcut_flag.strip_edges().is_empty():
		return false
	GameManager.set_story_flag(shortcut_flag, true)
	if show_notification:
		NotificationManager.show_item_acquired(display_name, unlock_description)
	if persist_progress:
		SaveSystem.save()
	return true

func _is_unlocked() -> bool:
	return not shortcut_flag.strip_edges().is_empty() and GameManager.has_story_flag(shortcut_flag)

func _on_flag_changed(flag: String, _value: bool) -> void:
	if flag == shortcut_flag:
		_apply_visual_state()
		_refresh_prompt()

func _apply_visual_state() -> void:
	seal_visual.visible = not _is_unlocked()

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	var action_name := "穿行" if _is_unlocked() else ("破开封门" if can_unlock_here else "检查封门")
	prompt_label.text = "[%s] %s" % [KeybindManager.get_prompt_text("interact"), action_name]

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_nearby = body as CharacterBody2D
		_refresh_prompt()

func _on_body_exited(body: Node) -> void:
	if body == _player_nearby:
		_player_nearby = null
		_refresh_prompt()
