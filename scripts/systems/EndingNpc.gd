extends "res://scripts/systems/InteractionTarget.gd"

@export var display_name: String = "山脚村民"
@export_multiline var dialogue_text: String = "风停了。"
@export var response_flag: String = ""
@export_multiline var response_dialogue: String = ""
@export var prompt_action_text: String = "交谈"
@export var interaction_radius: float = 145.0
@export_range(0, 2) var portrait := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_point")
	$Portrait.frame = portrait
	prompt_label.text = prompt_action_text


func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("HUD") if scene else null


func _talking() -> bool:
	var hud := _hud()
	return hud != null and hud.dialogue != null and hud.dialogue.actor == self


func offers_action() -> bool:
	return not _talking()


func can_focus() -> bool:
	var skier := SceneManager.current_rider()
	if not is_instance_valid(skier):
		return false
	var gap := skier.global_position - global_position
	if _talking():
		prompt_label.text = ""
		return gap.length() <= preload("res://scripts/ui/TrailTalk.gd").RANGE
	prompt_label.text = prompt_action_text
	return absf(gap.y + 24.0) < 47 and absf(gap.x) < interaction_radius


func use_focused() -> void:
	var hud := _hud()
	if hud and hud.dialogue:
		var skier := SceneManager.current_rider()
		if is_instance_valid(skier) and skier.is_on_floor():
			skier.hold_at_station(hud.dialogue)
		hud.dialogue.turn(self, display_name, get_resolved_dialogue())


func get_resolved_dialogue() -> String:
	if (
		not response_flag.is_empty()
		and GameManager.has_story_flag(response_flag)
		and not response_dialogue.strip_edges().is_empty()
	):
		return response_dialogue
	return dialogue_text
