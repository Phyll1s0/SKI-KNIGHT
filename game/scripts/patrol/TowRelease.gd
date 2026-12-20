extends "res://scripts/systems/InteractionTarget.gd"

const Timber := preload("res://scripts/patrol/Timber.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")

var rider: CharacterBody2D
var rails: Patch
var arm: Sprite2D


func _init() -> void:
	var label := Label.new()
	label.name = "PromptLabel"
	label.text = "加速"
	add_child(label)
	collision_layer = 0
	collision_mask = 0


func _ready() -> void:
	var hill := get_parent()
	rails = Patch.place(hill, rider, hill.ground, position.x, 840, Patch.TRACK)
	rails.engaged = false
	rails.modulate = Color(0.57, 0.68, 0.78, 0.31)
	var stand := Timber.plant(self, Timber.BRAKE, Vector2.DOWN * 5, 88, -4)
	stand.rotation = hill._pitch(position.x, 32)
	# Split the handle from its casing at the axle. Only the arm turns.
	var cut := stand.region_rect
	var seam := 979.0
	var pivot := Vector2(208, 1005)
	stand.region_rect = Rect2(cut.position.x, seam, cut.size.x, cut.end.y - seam)
	stand.offset.y = -stand.region_rect.size.y * 0.5
	arm = Sprite2D.new()
	arm.texture = stand.texture
	arm.region_enabled = true
	arm.region_filter_clip_enabled = true
	arm.region_rect = Rect2(cut.position, Vector2(cut.size.x, seam - cut.position.y + 5))
	arm.offset = arm.region_rect.get_center() - pivot
	arm.position = pivot - Vector2(cut.get_center().x, cut.end.y)
	arm.show_behind_parent = true
	stand.add_child(arm)


func can_focus() -> bool:
	return not rails.engaged and rider.is_on_floor() and within_reach(rider, 113.0)


func focus_penalty() -> float:
	return 26.0


func use_focused() -> void:
	if not can_focus():
		return
	# Start the rollers, not the rider: both approaches work, and holding
	# the brake while throwing the lever cannot launch a stationary skier.
	rails.engaged = true
	rider.reach_for_keepsake(global_position, "haul")
	SoundManager.play_clasp()
	var motion := create_tween()
	motion.tween_property(arm, "rotation", -1.35, 0.24).set_trans(Tween.TRANS_SINE)
	motion.parallel().tween_property(rails, "modulate", Color(1.36, 1.2, 1.05), 0.19)
	motion.tween_property(arm, "rotation", -1.19, 0.09)
	motion.parallel().tween_property(rails, "modulate", Color.WHITE, 0.4)
