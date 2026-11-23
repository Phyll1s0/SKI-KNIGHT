extends Area2D
# SkillGate — 技能门控
# 玩家接触时检查是否持有指定技能；未持有则显示提示并阻止通行（静态碰撞体）

const SKILL_GATE_ICON_PATH := "res://assets/sprites/ui/skill_gate_icon.png"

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
	var icon := _load_optional_texture(SKILL_GATE_ICON_PATH)
	if sprite != null:
		sprite.texture = icon
		sprite.visible = icon != null
	_ensure_fallback_visual()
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

func _load_optional_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var absolute_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(absolute_path):
		return null
	var image := Image.load_from_file(absolute_path)
	if image != null and not image.is_empty():
		return ImageTexture.create_from_image(image)
	return null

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

func _ensure_fallback_visual() -> void:
	if sprite != null and sprite.texture != null:
		return
	_gate_visual = Node2D.new()
	_gate_visual.name = "AbilitySealVisual"
	_gate_visual.z_index = 5
	_gate_visual.scale.y = gate_height / 120.0
	add_child(_gate_visual)
	var colors := [
		Color(0.48, 0.88, 1.0, 0.86),
		Color(0.56, 0.82, 1.0, 0.86),
		Color(0.76, 0.68, 1.0, 0.88),
		Color(1.0, 0.76, 0.34, 0.90),
	]
	var seal_color: Color = colors[clampi(required_skill, 0, colors.size() - 1)]
	var slab := Polygon2D.new()
	slab.name = "SealSlab"
	slab.polygon = PackedVector2Array([
		Vector2(-19, -62), Vector2(14, -68), Vector2(21, -14),
		Vector2(14, 65), Vector2(-18, 58), Vector2(-23, 8),
	])
	slab.color = Color(seal_color.r, seal_color.g, seal_color.b, 0.36)
	_gate_visual.add_child(slab)
	var rune := Line2D.new()
	rune.name = "SkillRune"
	rune.width = 5.0
	rune.default_color = seal_color
	rune.joint_mode = Line2D.LINE_JOINT_ROUND
	rune.begin_cap_mode = Line2D.LINE_CAP_ROUND
	rune.end_cap_mode = Line2D.LINE_CAP_ROUND
	if required_skill == SkillManager.Skill.CARVING:
		rune.points = PackedVector2Array([
			Vector2(-10, -43), Vector2(11, -22), Vector2(-10, 0),
			Vector2(11, 22), Vector2(-10, 43),
		])
	else:
		rune.points = PackedVector2Array([
			Vector2(0, -42), Vector2(0, 42), Vector2(-11, 25), Vector2(11, 8),
		])
	_gate_visual.add_child(rune)

func _ensure_approach_preview() -> void:
	if _approach_preview != null:
		return
	_approach_preview = Node2D.new()
	_approach_preview.name = "LockedApproachPreview"
	_approach_preview.z_index = 4
	add_child(_approach_preview)
	var side_sign := _get_configured_safe_side_sign()
	var preview_line := Line2D.new()
	preview_line.name = "PreviewLine"
	preview_line.width = 3.0
	preview_line.default_color = Color(0.72, 0.90, 1.0, 0.58)
	preview_line.points = PackedVector2Array([
		Vector2(side_sign * preview_distance, 42.0),
		Vector2(side_sign * 34.0, 42.0),
	])
	_approach_preview.add_child(preview_line)
	var stop_mark := Line2D.new()
	stop_mark.name = "SafeStopMark"
	stop_mark.width = 4.0
	stop_mark.default_color = Color(1.0, 0.78, 0.34, 0.82)
	stop_mark.points = PackedVector2Array([
		Vector2(side_sign * safe_return_offset, 24.0),
		Vector2(side_sign * safe_return_offset, 60.0),
	])
	_approach_preview.add_child(stop_mark)
	var pedestal := Polygon2D.new()
	pedestal.name = "PreviewPedestal"
	pedestal.polygon = PackedVector2Array([
		Vector2(side_sign * (preview_distance + 22.0), 54.0),
		Vector2(side_sign * (preview_distance - 22.0), 54.0),
		Vector2(side_sign * (preview_distance - 14.0), 66.0),
		Vector2(side_sign * (preview_distance + 14.0), 66.0),
	])
	pedestal.color = Color(0.34, 0.58, 0.72, 0.52)
	_approach_preview.add_child(pedestal)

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
