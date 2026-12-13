extends "res://scripts/systems/InteractionTarget.gd"

@export var display_name: String = "山脚村民"
@export_multiline var dialogue_text: String = "风停了。"
@export var response_flag: String = ""
@export_multiline var response_dialogue: String = ""
@export var prompt_action_text: String = "交谈"
@export var interaction_radius: float = 145.0
@export var quote_duration: float = 5.0
@export_range(0, 2) var portrait := 0

var _showing_quote := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_point")
	$Portrait.frame = portrait
	KeybindManager.prompt_changed.connect(_refresh_prompt)
	_refresh_prompt()


func can_focus() -> bool:
	if _showing_quote:
		return false
	var skier := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(skier):
		return false
	var gap := skier.global_position - global_position
	return absf(gap.y + 24.0) < 47 and absf(gap.x) < interaction_radius


func use_focused() -> void:
	_show_dialogue()


func _show_dialogue() -> void:
	if _showing_quote:
		return
	_showing_quote = true
	await SceneManager.show_story_quote("%s\n%s" % [display_name, get_resolved_dialogue()], quote_duration)
	_showing_quote = false


func get_resolved_dialogue() -> String:
	if (
		not response_flag.is_empty()
		and GameManager.has_story_flag(response_flag)
		and not response_dialogue.strip_edges().is_empty()
	):
		return response_dialogue
	return dialogue_text


func _refresh_prompt() -> void:
	prompt_label.text = (
		"[%s] %s"
		% [
			KeybindManager.get_prompt_text("interact"),
			prompt_action_text,
		]
	)
