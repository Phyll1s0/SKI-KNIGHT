extends Area2D

signal grounded
# Portal — 传送点

@export var target_scene: String = ""
@export var chapter_entry := false
## Signed extra landing space behind an exit, never in front of it.
@export var landing_runout := 0.0
@export var spawn_point_name: String = "DefaultSpawn"
@export_enum("any", "right", "left") var activation_direction: String = "any"
@export var required_story_flag: String = ""
@export var required_equipment_slot_a: int = -1
@export var required_equipment_level_a: int = 1
@export var required_equipment_slot_b: int = -1
@export var required_equipment_level_b: int = 1

var _returning: CharacterBody2D
var _frost_left := 0.0

func _ready() -> void:
	add_to_group("portal")
	body_exited.connect(_on_body_exited)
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
	grounded.emit()

func destination_hint() -> String:
	if not _is_unlocked():
		return ""
	var stage := target_scene.get_file().get_basename()
	const Links := preload("res://scripts/patrol/PatrolLinks.gd")
	var stop: Dictionary = Links.STOPS.get(String(get_parent().name), {})
	if not stop.is_empty() and name == stop.gate and Links.needs_pass(stop.scene):
		stage = stop.scene
	return GameManager.AREA_NAMES.get(stage, "")

func blocked_hint() -> String:
	return "霜封" if _frost_left > 0.0 else ""

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_frost_left = 0.0

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if target_scene.is_empty() or not _at_mouth(body):
		return
	if not _is_unlocked():
		refresh_requirement_display()
		if activation_direction == "any" or (body is CharacterBody2D and _heading_in(body)):
			_frost_left = 1.65
			InteractionFocus.note_passage(self)
			set_process(true)
		return
	if activation_direction != "any" and body is CharacterBody2D:
		_returning = body
		if not _heading_in(_returning):
			# An exit may be halfway along a continuous ridge. Crossing it
			# from the far side is not consent to leave the mountain.
			set_process(true)
			return
	_enter_pass()

# Area2D's contact list can be a physics tick behind the live transforms
# after a passage, a respawn or a gate opening under a moving skier.
func _at_mouth(body: CollisionObject2D) -> bool:
	var mouth := $CollisionShape2D as CollisionShape2D
	if mouth.disabled:
		return false
	for id in body.get_shape_owners():
		var rider := body.shape_owner_get_owner(id) as CollisionShape2D
		if rider and not rider.disabled and mouth.shape.collide(mouth.global_transform, rider.shape, rider.global_transform):
			return true
	return false

func _heading_in(rider: CharacterBody2D) -> bool:
	return rider.velocity.x * (1 if activation_direction == "right" else -1) > 1.0

func _process(dt: float) -> void:
	_frost_left = maxf(0.0, _frost_left - dt)
	if not is_instance_valid(_returning) or not overlaps_body(_returning) or not _at_mouth(_returning):
		_returning = null
		set_process(_frost_left > 0.0)
	elif _heading_in(_returning) and _is_unlocked():
		_enter_pass()

func _enter_pass() -> void:
	_returning = null
	set_process(false)
	# A fatal collision can resolve just before the mouth reports entry.
	if GameManager.death_retry_pending or SceneManager.is_transitioning():
		return
	SoundManager.play_portal()
	if not preload("res://scripts/patrol/PatrolLinks.gd").enter(self):
		SceneManager.go_to(target_scene, spawn_point_name, chapter_entry)

func _is_unlocked() -> bool:
	var flag := required_story_flag.strip_edges()
	return (flag.is_empty() or GameManager.has_story_flag(flag)) \
		and _has_equipment(required_equipment_slot_a, required_equipment_level_a) \
		and _has_equipment(required_equipment_slot_b, required_equipment_level_b)

func _has_equipment(slot: int, level: int) -> bool:
	return slot < 0 or EquipmentManager.has_equipment(slot as EquipmentManager.Slot, maxi(level, 1))

func refresh_requirement_display() -> void:
	var open := _is_unlocked()
	$TrailProp.set_barred(not open)
	if open:
		_frost_left = 0.0
		if not target_scene.is_empty():
			InteractionFocus.note_passage(self)

func _on_equipment_changed(_slot: int, _level: int) -> void:
	refresh_requirement_display()

func _on_story_flag_changed(_flag_name: String, _value: bool) -> void:
	refresh_requirement_display()
