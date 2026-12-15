extends Area2D

const Lane := preload("res://scripts/systems/EnemyCombatRules.gd")

@onready var prompt_label: Label = $PromptLabel
var countertop: StaticBody2D

func _enter_tree() -> void:
	InteractionFocus.register_target(self)
	var hint := get_node("PromptLabel") as Label
	hint.hide()
	hint.add_theme_font_size_override("font_size", maxi(20, hint.get_theme_font_size("font_size")))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_outline_color", Color(0.035, 0.08, 0.12, 0.98))
	hint.add_theme_constant_override("outline_size", 4)

func _exit_tree() -> void:
	InteractionFocus.unregister_target(self)

func can_focus() -> bool:
	return false

# Only pick-ups, letters and hand-operated fixtures may remember an approach.
# Doors, travel, resting and conversations always need an on-the-spot press.
func approach_radius() -> float:
	return 0.0

func within_reach(player: Node2D, radius: float) -> bool:
	return radius > 0 and global_position.distance_squared_to(player.global_position) <= radius * radius \
		and Lane.share_lane(player, self, Vector2.UP * 18, countertop)

func allows_airborne_reach() -> bool:
	return false

# A recovery notice has no actionable button. Some passages have only a key.
func offers_action() -> bool:
	return true

func use_focused() -> void:
	pass

func has_open_panel() -> bool:
	return false

func focus_penalty() -> float:
	return 0.0
