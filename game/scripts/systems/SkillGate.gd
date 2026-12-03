extends Area2D
# SkillGate — 技能门控
# 玩家接触时检查是否持有指定技能；未持有则显示提示并阻止通行（静态碰撞体）

const WAYMARKS := preload("res://assets/generated/foregrounds/alpine_waymarks.webp")

@export_enum("ICE_BLADE:0", "PARALLEL_SKIING:1", "BACK_FLIP:2", "CARVING:3") var required_skill: int = 1
@export var hint_text: String = "需要特定技能才能通过"
@export_range(80.0, 360.0, 10.0) var gate_height: float = 120.0
@export_enum("AUTO:0", "LEFT:1", "RIGHT:2") var safe_side: int = 0
@export_range(64.0, 180.0, 4.0) var preview_distance: float = 108.0
@export_range(42.0, 90.0, 2.0) var safe_return_offset: float = 58.0

@onready var collision: CollisionShape2D = get_node_or_null("Blocker/BlockCollision")
@onready var trigger_collision: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var hint: Label = get_node_or_null("HintLabel")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

var _gate_visual: Node2D = null
var _approach_preview: Node2D = null

var _hint_timer: float = 0.0

func _ready() -> void:
	add_to_group("ability_gate")
	_ensure_hint_label()
	_configure_collision_shapes()
	_plant_barrier()
	_ensure_approach_preview()
	_apply_gate_state()
	if hint != null:
		hint.text = hint_text
		hint.position = Vector2(-130.0, -104.0)
		hint.size = Vector2(260.0, 48.0)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.visible = false
	if not SkillManager.skill_unlocked.is_connected(_on_skill_unlocked):
		SkillManager.skill_unlocked.connect(_on_skill_unlocked)

func _ensure_hint_label() -> void:
	if hint != null:
		return
	hint = Label.new()
	hint.name = "HintLabel"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(1.0, 0.62, 0.28, 1.0))
	hint.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.09, 0.96))
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	var ui_font := SceneManager.get_ui_font()
	if ui_font != null:
		hint.add_theme_font_override("font", ui_font)
	add_child(hint)

func _configure_collision_shapes() -> void:
	for shape_node in [collision, trigger_collision]:
		if shape_node == null or not shape_node.shape is RectangleShape2D:
			continue
		var rectangle := shape_node.shape.duplicate() as RectangleShape2D
		rectangle.size.y = gate_height
		shape_node.shape = rectangle


func _process(delta: float) -> void:
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0 and hint != null:
			hint.visible = false

func is_gate_open() -> bool:
	return SkillManager.has_skill(required_skill as SkillManager.Skill)

func _apply_gate_state() -> void:
	var gate_open := is_gate_open()
	if collision != null:
		collision.set_deferred("disabled", gate_open)
	if _gate_visual != null:
		_gate_visual.visible = not gate_open
	if _approach_preview != null:
		_approach_preview.visible = not gate_open
	if sprite != null:
		sprite.visible = not gate_open and sprite.texture != null
	if gate_open and hint != null:
		hint.visible = false

func _plant_barrier() -> void:
	var fence := Sprite2D.new()
	fence.name = "TimberSeal"
	fence.texture = WAYMARKS
	fence.hframes = 4
	fence.vframes = 3
	fence.frame = 7
	fence.centered = false
	fence.offset = Vector2(-160,-240)
	fence.position.y = gate_height * 0.45
	fence.scale = Vector2(0.29,gate_height * 0.005)
	fence.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fence.z_index = -1
	add_child(fence)
	_gate_visual = fence

func _ensure_approach_preview() -> void:
	_approach_preview = Node2D.new()
	_approach_preview.name = "LockedApproachPreview"
	_approach_preview.position = Vector2(_get_configured_safe_side_sign() * safe_return_offset, gate_height * 0.30)
	_approach_preview.z_index = -1
	add_child(_approach_preview)
	_approach_preview.draw.connect(_draw_stop_peg)

func _draw_stop_peg() -> void:
	_approach_preview.draw_line(Vector2(0,3),Vector2(2,-17),Color("#57463e"),3.5,true)
	_approach_preview.draw_colored_polygon(PackedVector2Array([Vector2(2,-17),Vector2(16,-14),
			Vector2(13,-11),Vector2(17,-9),Vector2(2,-12)]),Color("#b05646"))

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if SkillManager.has_skill(required_skill as SkillManager.Skill):
		_apply_gate_state()
	else:
		_return_body_to_safe_side(body)
		if hint != null:
			hint.visible = true
			_hint_timer = 2.5

func _return_body_to_safe_side(body: Node) -> void:
	if not body is Node2D:
		return
	var body_2d := body as Node2D
	var side_sign := _resolve_safe_side_sign(body_2d)
	var local_position := to_local(body_2d.global_position)
	if local_position.x * side_sign >= safe_return_offset:
		return
	local_position.x = side_sign * safe_return_offset
	body_2d.global_position = to_global(local_position)
	if body is CharacterBody2D:
		var character := body as CharacterBody2D
		if character.velocity.x * side_sign < 0.0:
			character.velocity.x = 0.0

func _resolve_safe_side_sign(body: Node2D) -> float:
	if safe_side != 0:
		return _get_configured_safe_side_sign()
	var side := signf(body.global_position.x - global_position.x)
	return side if not is_zero_approx(side) else -1.0

func _get_configured_safe_side_sign() -> float:
	return 1.0 if safe_side == 2 else -1.0

func get_preview_data() -> Dictionary:
	return {
		"hint": hint_text,
		"safe_side": safe_side,
		"preview_distance": preview_distance,
		"safe_return_offset": safe_return_offset,
		"has_visual": _approach_preview != null,
		"open": is_gate_open(),
	}

func _on_skill_unlocked(skill: int) -> void:
	if skill == required_skill:
		_apply_gate_state()
