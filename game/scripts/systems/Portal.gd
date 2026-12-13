extends Area2D
# Portal — 传送点

@export var target_scene: String = ""
@export var chapter_entry := false
## Signed extra landing space behind an exit, never in front of it.
@export var landing_runout := 0.0
@export var spawn_point_name: String = "DefaultSpawn"
@export_enum("any", "right", "left") var activation_direction: String = "any"
@export var required_story_flag: String = ""
@export var locked_text: String = ""
@export var unlocked_text: String = ""
@export var required_equipment_slot_a: int = -1
@export var required_equipment_level_a: int = 1
@export var required_equipment_slot_b: int = -1
@export var required_equipment_level_b: int = 1
@export var equipment_locked_text: String = ""

var _default_label_text: String = ""
var _returning: CharacterBody2D

func _ready() -> void:
	add_to_group("portal")
	set_process(false)
	if not is_zero_approx(landing_runout):
		# A skier can clear the low sill from a loft and land against the end wall.
		var trigger := $CollisionShape2D as CollisionShape2D
		var rect := trigger.shape.duplicate() as RectangleShape2D
		rect.size.x += absf(landing_runout)
		trigger.shape = rect
		trigger.position.x += landing_runout * 0.5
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
	$TrailProp.set_physics_process(false)

func _physics_process(_delta: float) -> void:
	# Return mouths at the west boundary used to hang a jump above the track.
	var at := global_position + Vector2(6 if name == &"PortalBack" else 0, 0)
	var ray := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 20, at + Vector2.DOWN * 180, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y < -0.45:
		global_position.y = hit.position.y + 2.0
	$TrailProp.fit_rock_to_floor()
	set_physics_process(false)

func blocked_hint() -> String:
	return $PortalLabel.text if not _is_unlocked() else ""

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if target_scene == "":
		return
	if not _is_unlocked():
		refresh_requirement_display()
		return
	if activation_direction != "any" and body is CharacterBody2D:
		_returning = body
		if not _heading_in():
			# An exit may be halfway along a continuous ridge. Crossing it
			# from the far side is not consent to leave the mountain.
			set_process(true)
			return
	_enter_pass()

func _heading_in() -> bool:
	return _returning.velocity.x * (1 if activation_direction == "right" else -1) > 1.0

func _process(_dt: float) -> void:
	if not is_instance_valid(_returning) or not overlaps_body(_returning):
		_returning = null
		set_process(false)
	elif _heading_in() and _is_unlocked():
		_enter_pass()

func _enter_pass() -> void:
	_returning = null
	set_process(false)
	if not preload("res://scripts/patrol/PatrolLinks.gd").enter(self):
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
	$TrailProp.set_barred(not _is_unlocked())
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
