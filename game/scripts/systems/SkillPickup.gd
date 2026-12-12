extends Area2D
# SkillPickup — 技能信物
# 玩家进入触发区域后解锁对应技能，并显示提示，然后消失

@export_enum("ICE_BLADE:0", "PARALLEL_SKIING:1", "BACK_FLIP:2", "CARVING:3") var skill: int = 0
@export var label_text: String = "新技能"

@onready var label: Label = $Label

func _ready() -> void:
	add_to_group("skill_pickup")
	label.text = label_text
	const Hardware := preload("res://scripts/systems/TrailHardware.gd")
	$Sprite2D.display(Hardware.Part.CRYSTAL if skill == 0 else Hardware.Part.SKIS)
	label.visible = false
	# 如果已经解锁就直接消失（读档后重进地图）
	if SkillManager.has_skill(skill as SkillManager.Skill):
		queue_free()
		return

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	SkillManager.unlock(skill as SkillManager.Skill)
	# 显示技能获得通知
	var notif: Dictionary = NotificationManager.get_skill_description(skill)
	NotificationManager.show_item_acquired(notif["name"], notif["desc"])
	set_deferred("monitoring", false)
	# 显示提示后淡出消失
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)
