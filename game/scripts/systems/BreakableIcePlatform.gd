extends StaticBody2D
# BreakableIcePlatform — 站上后短暂碎裂，随后复原

const _ICE_CRACK_BURST_TEXTURE := preload("res://assets/generated/effects/ice_crack_burst_effect.png")

@export var break_delay: float = 0.65
@export var respawn_delay: float = 2.4
@export_range(64.0, 160.0, 1.0) var span := 160.0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var trigger: Area2D = $Trigger
@onready var visual: Polygon2D = $Visual
@onready var crack_a: Line2D = $CrackA
@onready var crack_b: Line2D = $CrackB

var _breaking: bool = false
var _broken: bool = false

static func bridge(parent: Node2D, start: Vector2, finish: Vector2) -> void:
	var scene := load("res://scenes/systems/BreakableIcePlatform.tscn") as PackedScene
	var length := start.distance_to(finish)
	var count := ceili(length / 160.0)
	var angle := (finish - start).angle()
	for i in count:
		var block := scene.instantiate()
		block.span = length / count
		block.position = start.lerp(finish, (i + 0.5) / count) + Vector2.DOWN.rotated(angle) * 11.0
		block.rotation = angle
		block.z_index = -1
		parent.add_child(block)

func _ready() -> void:
	var full_width: float = collision.shape.get_rect().size.x
	if not is_equal_approx(span, full_width):
		# Keep the shelf and its landing sensor in world units. Only scale
		# the paint; the same packed scene is used by full-width glacier ice.
		var sensor := $Trigger/CollisionShape2D as CollisionShape2D
		_resize_box(collision, span)
		_resize_box(sensor, span + sensor.shape.get_rect().size.x - full_width)
		for ink: Node2D in [visual, crack_a, crack_b]:
			ink.scale.x = span / full_width
	visual.texture = preload("res://assets/generated/terrain/glacier_cracked_surface.png")
	var coords := PackedVector2Array()
	for point in visual.polygon:
		coords.append((point + Vector2(82, 14)) * visual.texture.get_size() / Vector2(167, 106))
	visual.uv = coords
	visual.draw.connect(_draw_crust)
	trigger.set_collision_mask_value(1, false)
	trigger.set_collision_mask_value(2, true)
	trigger.body_entered.connect(_on_trigger_body_entered)
	set_physics_process(false)
	_set_cracks_visible(false)

func _resize_box(box: CollisionShape2D, width: float) -> void:
	var shape := box.shape.duplicate() as RectangleShape2D
	shape.size.x = width
	box.shape = shape

func _draw_crust() -> void:
	var frost := PackedVector2Array([Vector2(-80,-11), Vector2(80,-11)])
	preload("res://scripts/systems/Firn.gd").crest(visual, frost, 17, Color("#d9f6ff"), true)

func _on_trigger_body_entered(body: Node) -> void:
	if not _breaking and not _broken and body.is_in_group("player"):
		set_physics_process(true)

func _physics_process(_delta: float) -> void:
	# Recheck on descent even when a short hop never left the trigger.
	for rider in trigger.get_overlapping_bodies():
		if not rider is CharacterBody2D or not rider.is_in_group("player"):
			continue
		if rider.is_on_floor():
			for i in rider.get_slide_collision_count():
				if rider.get_slide_collision(i).get_collider() == self:
					StoryLogManager.record_terrain("thin_ice", GameManager.current_room_name, "bridge")
					_crack()
					set_physics_process(false)
					return
		return
	set_physics_process(false)

func _crack() -> void:
	_breaking = true
	SoundManager.play_ice_crack()
	_spawn_crack_burst()
	_set_cracks_visible(true)
	var tween: Tween = create_tween()
	tween.tween_property(visual, "modulate", Color(1.25, 1.25, 1.25, 1.0), break_delay * 0.45)
	tween.tween_property(visual, "modulate", Color(0.72, 0.88, 1.0, 0.72), break_delay * 0.55)
	tween.tween_callback(_break_platform)

func _break_platform() -> void:
	_breaking = false
	_broken = true
	collision.set_deferred("disabled", true)
	trigger.set_deferred("monitoring", false)
	visual.visible = false
	_set_cracks_visible(false)
	# Leaving a patrol discards its bridges, including their recovery clocks.
	create_tween().tween_callback(_restore_platform).set_delay(respawn_delay)

func _restore_platform() -> void:
	_broken = false
	collision.set_deferred("disabled", false)
	trigger.set_deferred("monitoring", true)
	visual.visible = true
	visual.modulate = Color(1, 1, 1, 1)

func _set_cracks_visible(is_visible: bool) -> void:
	if crack_a != null:
		crack_a.visible = is_visible
	if crack_b != null:
		crack_b.visible = is_visible

func _spawn_crack_burst() -> void:
	var burst := Sprite2D.new()
	burst.name = "GeneratedIceCrackBurst"
	burst.texture = _ICE_CRACK_BURST_TEXTURE
	burst.position = Vector2(0.0, -10.0)
	burst.scale = Vector2.ONE * 0.34
	burst.scale.x *= visual.scale.x
	burst.modulate = Color(0.72, 0.94, 1.0, 0.86)
	burst.z_index = 6
	add_child(burst)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(burst, "scale", Vector2(visual.scale.x, 1.0) * 0.48, break_delay)
	tween.tween_property(burst, "modulate:a", 0.0, break_delay)
	# Leaving the room kills the bound tween without emitting finished.
	tween.chain().tween_callback(burst.queue_free)
