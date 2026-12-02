extends Node

const Target := preload("res://scripts/systems/InteractionTarget.gd")
var focused: Target
var _panel: Target

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 90 # After local proximity updates, before rendering.

func has_open_panel() -> bool:
	return is_instance_valid(_panel) and _panel.has_open_panel()

func _process(_delta: float) -> void:
	var targets := get_tree().get_nodes_in_group("world_interaction_target")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var nearest: Target = null
	if player != null and not _blocked():
		var best := INF
		for target: Target in targets:
			if not target.can_focus() or not target.is_visible_in_tree() or not player.get_parent().is_ancestor_of(target):
				continue
			var distance := player.global_position.distance_to(target.global_position) + target.focus_penalty()
			if target == focused:
				distance -= 8.0
			if distance < best:
				best = distance
				nearest = target
	if nearest != focused:
		if is_instance_valid(focused):
			focused.prompt_label.hide()
		focused = nearest
		if is_instance_valid(focused):
			focused.prompt_label.show()

func _blocked() -> bool:
	if get_tree().paused or has_open_panel() or SceneManager.is_world_input_blocked():
		return true
	var rider := get_tree().get_first_node_in_group("player")
	return rider != null and rider.has_method("is_traversing_depth") and rider.is_traversing_depth()

func _input(event: InputEvent) -> void:
	# The panel keeps ownership until it closes, even when a note pauses the tree.
	if has_open_panel():
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_panel.use_focused()
			_panel = null
		return
	if event.is_action_pressed("interact") and not _blocked() and is_instance_valid(focused) and focused.can_focus():
		get_viewport().set_input_as_handled()
		var chosen := focused
		chosen.use_focused()
		if is_instance_valid(chosen) and chosen.has_open_panel():
			_panel = chosen
