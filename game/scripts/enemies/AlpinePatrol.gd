extends CharacterBody2D

const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
const FLASH := preload("res://scenes/effects/HitEffect.tscn")

enum Tell { WING, GEODE, SEAL, SPRAY, SHARDS, COLUMN }
const TELLS := preload("res://assets/generated/effects/alpine_tells.webp")
const CUTS := [Rect2(118,32,344,438), Rect2(522,40,492,401), Rect2(1053,5,445,466),
	Rect2(28,566,477,385), Rect2(596,711,349,244), Rect2(1030,489,482,485)]

@export var max_hp := 80
@export var attack_damage := 21
@export var exp_reward := 35
var gold_min := 4
var gold_max := 7
var hp: int
var _is_dead := false
var age := 0.0
var clock := 0.0
var face := -1
var struck := false
var hit_glint := 0.0
var motion := preload("res://scripts/systems/EnemyAnimationTimeline.gd").new()
@onready var sprite: Sprite2D = $Sprite2D
@onready var body: CollisionShape2D = $CollisionShape2D
@onready var rider := get_parent().get_node_or_null("Player") as CharacterBody2D

func _ready() -> void:
	SCALING.apply(self, [&"attack_damage"])
	hp = max_hp
	RULES.register_spawn(self)
	_pose(0.0)

func _physics_process(dt: float) -> void:
	if _is_dead or not is_instance_valid(rider):
		return
	clock += dt
	age += dt
	hit_glint = maxf(0.0, hit_glint - dt)
	_act(dt)
	_pose(dt)
	if hit_glint > 0.0:
		sprite.self_modulate = Color(1.65, 1.42, 1.27)
	queue_redraw()

func _has_target(radius: float) -> bool:
	return global_position.distance_squared_to(rider.global_position) <= radius * radius \
		and not rider._is_dead and not rider.is_traversing_depth() and not rider.aboard_balloon \
		and RULES.can_chase(self, rider, radius) and RULES.share_lane(self, rider)

func _face_rider() -> void:
	if absf(rider.global_position.x - global_position.x) > 2:
		face = 1 if rider.global_position.x > global_position.x else -1

func _hit(label: String, weight := RiderImpact.LIGHT) -> void:
	if struck or not _has_target(480.0): return
	struck = true
	rider.take_damage(attack_damage, global_position, label, weight)

func _floor_below(origin: Vector2, distance: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters2D.create(origin, origin + Vector2.DOWN * distance, 1, [get_rid()])
	var surface := get_world_2d().direct_space_state.intersect_ray(ray)
	if surface.is_empty() or surface.normal.y > -0.60:
		return {}
	return surface

# Align painted frames about the same physical foot or breast, even when mirrored.
func _paint(frame: int, center_x: float, tint := Color.WHITE) -> void:
	sprite.frame = frame
	sprite.flip_h = face > 0
	sprite.offset = Vector2((center_x - 256.0) * face, 0.0)
	sprite.self_modulate = tint

func _plant(frame: int, sole: Vector2, scale_factor: float, dt: float, lean: float, load: float) -> void:
	_paint(frame, sole.x)
	if dt == 0.0:
		sprite.scale = Vector2.ONE * scale_factor
	motion.sample_ground(self, body)
	motion.plant_on_snow(sprite, body, sole.y, Vector2.ONE * scale_factor, lean * face, load, dt, 0.60)

func _effect(key: Tell, box: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(TELLS, box, CUTS[key], tint)

func take_damage(amount: int, source := Vector2.ZERO) -> void:
	if _is_dead: return
	var fx := FLASH.instantiate()
	get_parent().add_child(fx)
	fx.strike(global_position, source)
	hp -= amount
	if hp > 0:
		hit_glint = 0.074
		_on_hit()
		return
	_is_dead = true
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	queue_redraw()
	GameManager.gain_exp(exp_reward)
	GameManager.drop_gold(randi_range(gold_min, gold_max), get_parent(), global_position)
	GameManager.on_enemy_killed()
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.22)
	fade.tween_callback(queue_free)

func _act(_dt: float) -> void:
	pass

func _pose(_dt: float) -> void:
	pass

func _on_hit() -> void:
	pass
