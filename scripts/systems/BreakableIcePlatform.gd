extends StaticBody2D
# BreakableIcePlatform — 站上后短暂碎裂，随后复原

const _ICE_CRACK_BURST_TEXTURE := preload("res://assets/generated/effects/ice_crack_burst_effect.png")
const IceSkin := preload("res://scripts/patrol/ThinIceSkin.gd")

@export var break_delay: float = 0.65
@export var respawn_delay: float = 2.4
@export_range(64.0, 160.0, 1.0) var span := 160.0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var trigger: Area2D = $Trigger
@onready var visual: Polygon2D = $Visual
@onready var crack_a: Line2D = $CrackA
@onready var crack_b: Line2D = $CrackB
@onready var _pockets := IceSkin.pockets(global_position, span)

var _breaking: bool = false
var _broken: bool = false
var _piece := 0
var _pieces := 1
var _origin := 0.0
var _spread := 0.0

static func bridge(parent: Node2D, start: Vector2, finish: Vector2) -> void:
	var scene := load("res://scenes/systems/BreakableIcePlatform.tscn") as PackedScene
	var length := start.distance_to(finish)
	var count := ceili(length / 160.0)
	var angle := (finish - start).angle()
	for i in count:
		var block := scene.instantiate()
		block.span = length / count
		block._piece = i
		block._pieces = count
		block.position = start.lerp(finish, (i + 0.5) / count) + Vector2.DOWN.rotated(angle) * 11.0
		block.rotation = angle
		block.z_index = -1
		parent.add_child(block)

func _ready() -> void:
	var full_width: float = collision.shape.get_rect().size.x
	if not is_equal_approx(span, full_width):
		var sensor := $Trigger/CollisionShape2D as CollisionShape2D
		_resize_box(collision, span)
		_resize_box(sensor, span + sensor.shape.get_rect().size.x - full_width)
	_paint_plate()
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

func _paint_plate() -> void:
	# One continuous underside and texture across the bridge. The top two
	# vertices remain the exact ends of this block's one-way collision.
	var left := collision.shape.get_rect().position
	var edge := PackedVector2Array([left, left + Vector2.RIGHT * span])
	var colors := PackedColorArray([IceSkin.SURFACE, IceSkin.SURFACE])
	var uv := PackedVector2Array()
	for i in range(16, -1, -1):
		var t := i / 16.0
		var depth := IceSkin.underside((_piece + t) / _pieces, span * _pieces)
		edge.append(left + Vector2(t * span, depth))
		colors.append(IceSkin.DEPTH)
	for i in edge.size():
		var u := (_piece * span + edge[i].x - left.x) / maxf(208, _pieces * span)
		uv.append(Vector2(u, 0.37 if i < 2 else 0.53) * IceSkin.GLASS.get_size())
	visual.texture = IceSkin.GLASS
	visual.color = Color.WHITE
	visual.polygon = edge
	visual.vertex_colors = colors
	visual.uv = uv
	for crack in [crack_a, crack_b]:
		crack.position = left
		crack.default_color = Color("#123337")

func _draw_crust() -> void:
	var left := visual.polygon[0]
	IceSkin.draw_pockets(visual, left, _pockets)
	if not _breaking:
		return
	visual.draw_set_transform(left)
	for branch in 8:
		var line := IceSkin.fracture(span, _origin, branch, _spread)
		if branch >= 2:
			visual.draw_polyline(line, Color("#123337bb"), 1.0 + _spread, true)
		var lip := Transform2D(0, Vector2.UP * 1.4) * line
		visual.draw_polyline(lip, Color("#f0fff7dc"), 1.3, true)
	visual.draw_set_transform(Vector2.ZERO)

func _grow_cracks(progress: float) -> void:
	_spread = lerpf(0.06, 1.0, progress)
	crack_a.points = IceSkin.fracture(span, _origin, 0, _spread)
	crack_b.points = IceSkin.fracture(span, _origin, 1, _spread)
	visual.queue_redraw()

func _on_trigger_body_entered(body: Node) -> void:
	if not _breaking and not _broken and body.is_in_group("player"):
		set_physics_process(true)

func _physics_process(_delta: float) -> void:
	# Recheck on descent even when a short hop never left the trigger.
	for rider in trigger.get_overlapping_bodies():
		if not rider is CharacterBody2D or not rider.is_in_group("player"):
			continue
		if rider.is_on_floor():
			var hit := _support(rider)
			if hit:
				StoryLogManager.record_terrain("thin_ice", GameManager.current_room_name, "bridge")
				_crack(to_local(hit.get_position()).x)
				set_physics_process(false)
		return
	set_physics_process(false)

# Snapping to a downhill pane does not always produce a slide collision.
# Test the actual ski footprint. A sensor by itself also reaches the bank.
func _support(rider: CharacterBody2D) -> KinematicCollision2D:
	for i in rider.get_slide_collision_count():
		var hit := rider.get_slide_collision(i)
		if hit.get_collider() == self:
			return hit
	var probe := KinematicCollision2D.new()
	if rider.test_move(rider.global_transform, Vector2.DOWN * 1.0, probe) and probe.get_collider() == self:
		return probe
	return null


func _crack(x := 0.0) -> void:
	_breaking = true
	_origin = clampf(x + span * 0.5, 0, span)
	_grow_cracks(0.0)
	SoundManager.play_ice_crack()
	_spawn_crack_burst()
	_set_cracks_visible(true)
	var tween: Tween = create_tween()
	tween.tween_method(_grow_cracks, 0.0, 0.45, break_delay * 0.45)
	tween.tween_method(_grow_cracks, 0.45, 1.0, break_delay * 0.55)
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
	visual.queue_redraw()

func _set_cracks_visible(is_visible: bool) -> void:
	if crack_a != null:
		crack_a.visible = is_visible
	if crack_b != null:
		crack_b.visible = is_visible

func _spawn_crack_burst() -> void:
	var burst := Sprite2D.new()
	burst.name = "GeneratedIceCrackBurst"
	burst.texture = _ICE_CRACK_BURST_TEXTURE
	burst.position = Vector2(_origin - span * 0.5, -10.0)
	var size := Vector2(span / 160.0, 1.0)
	burst.scale = size * 0.34
	burst.modulate = Color(0.75, 0.95, 0.91, 0.55)
	burst.z_index = 6
	add_child(burst)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(burst, "scale", size * 0.48, break_delay)
	tween.tween_property(burst, "modulate:a", 0.0, break_delay)
	# Leaving the room kills the bound tween without emitting finished.
	tween.chain().tween_callback(burst.queue_free)
