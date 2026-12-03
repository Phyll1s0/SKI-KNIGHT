extends Area2D
# Portal — 传送点

@export var target_scene: String = ""
@export var chapter_entry := false
@export var spawn_point_name: String = "DefaultSpawn"
@export var activation_direction: String = "any"
@export var required_story_flag: String = ""
@export var locked_text: String = ""
@export var unlocked_text: String = ""
@export var required_equipment_slot_a: int = -1
@export var required_equipment_level_a: int = 1
@export var required_equipment_slot_b: int = -1
@export var required_equipment_level_b: int = 1
@export var equipment_locked_text: String = ""

var _rider: Node2D
var _default_label_text: String = ""

func _ready() -> void:
	add_to_group("portal")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	var label := get_node_or_null("PortalLabel") as Label
	if label != null:
		_default_label_text = label.text
		label.hide()
	if not EquipmentManager.equipment_changed.is_connected(_on_equipment_changed):
		EquipmentManager.equipment_changed.connect(_on_equipment_changed)
	if not GameManager.story_flag_changed.is_connected(_on_story_flag_changed):
		GameManager.story_flag_changed.connect(_on_story_flag_changed)
	refresh_requirement_display()
	# 外圈脉冲动画
	var tween := create_tween().set_loops()
	tween.tween_property($PortalOuter, "modulate:a", 0.35, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property($PortalOuter, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)

func _process(_delta: float) -> void:
	if not is_instance_valid(_rider):
		_rider = get_parent().get_node_or_null("Player") as Node2D
	$PortalLabel.visible = is_instance_valid(_rider) and _rider.global_position.distance_squared_to(global_position) < 140.0 * 140.0

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if target_scene == "":
		return
	if not _is_unlocked():
		refresh_requirement_display()
		return
	SceneManager.go_to(target_scene, spawn_point_name, chapter_entry)

func _is_unlocked() -> bool:
	return _is_story_unlocked() and _missing_equipment_labels().is_empty()

func _is_story_unlocked() -> bool:
	var flag := required_story_flag.strip_edges()
	return flag.is_empty() or GameManager.has_story_flag(flag)

func refresh_requirement_display() -> void:
	var label := get_node_or_null("PortalLabel") as Label
	if label == null:
		return
	if not _is_story_unlocked():
		if not locked_text.strip_edges().is_empty():
			label.text = locked_text
		return
	var missing := _missing_equipment_labels()
	if not missing.is_empty():
		label.text = equipment_locked_text if not equipment_locked_text.strip_edges().is_empty() \
			else "还需要：%s" % "、".join(missing)
		return
	if not unlocked_text.strip_edges().is_empty():
		label.text = unlocked_text
	elif not _default_label_text.is_empty():
		label.text = _default_label_text

func _missing_equipment_labels() -> Array[String]:
	var missing: Array[String] = []
	_append_missing_equipment(missing, required_equipment_slot_a, required_equipment_level_a)
	_append_missing_equipment(missing, required_equipment_slot_b, required_equipment_level_b)
	return missing

func _append_missing_equipment(missing: Array[String], slot: int, level: int) -> void:
	if slot < 0:
		return
	if EquipmentManager.has_equipment(slot as EquipmentManager.Slot, maxi(level, 1)):
		return
	missing.append(EquipmentManager.get_label_text(slot as EquipmentManager.Slot, maxi(level, 1)))

func _on_equipment_changed(_slot: int, _level: int) -> void:
	refresh_requirement_display()

func _on_story_flag_changed(_flag_name: String, _value: bool) -> void:
	refresh_requirement_display()
