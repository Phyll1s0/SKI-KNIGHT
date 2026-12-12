extends Area2D

@onready var prompt_label: Label = $PromptLabel

func _enter_tree() -> void:
	add_to_group("world_interaction_target")
	var hint := get_node("PromptLabel") as Label
	hint.hide()
	hint.add_theme_font_size_override("font_size", maxi(20, hint.get_theme_font_size("font_size")))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_outline_color", Color(0.035, 0.08, 0.12, 0.98))
	hint.add_theme_constant_override("outline_size", 4)

func can_focus() -> bool:
	return false

func allows_airborne_reach() -> bool:
	return false

func use_focused() -> void:
	pass

func has_open_panel() -> bool:
	return false

func focus_penalty() -> float:
	return 0.0
