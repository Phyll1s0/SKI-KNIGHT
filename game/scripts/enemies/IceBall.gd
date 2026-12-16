extends Node2D

const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Sparks := preload("res://scripts/effects/SteelContact.gd")

var returned := false

@export var speed: float = 300.0
@export var damage: int = 10
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var _timer: float = 0.0

@onready var area: Area2D = $Area2D
@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	# The blade can see the projectile, but it has no physical body to graze.
	area.collision_layer = 4
	area.set_collision_mask_value(1, true)
	area.set_collision_mask_value(2, true)

func init(dir: Vector2) -> void:
	direction = dir.normalized()
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_timer += delta
	sprite.frame = floori(_timer * 18.0) % (sprite.hframes * sprite.vframes)
	if _timer >= lifetime:
		queue_free()

func send_back(limit: int) -> void:
	returned = true
	_timer = 0.0
	direction = -direction
	rotation = direction.angle()
	speed *= 1.55
	damage = mini(damage, limit)
	sprite.self_modulate = Color(1.85, 1.19, 0.68)
	area.set_deferred("collision_layer", 0)
	area.set_deferred("collision_mask", 1 | 4)


func _on_area_2d_body_entered(body: Node) -> void:
	if is_queued_for_deletion():
		return
	if body.is_in_group("enemy"):
		if returned:
			_strike.call_deferred(body.get_instance_id())
		return
	if body.is_in_group("player"):
		if returned:
			return
		body.take_damage(damage, global_position, "冰球炮弹", RiderImpact.GRAZE)
	queue_free()


func _strike(id: int) -> void:
	var body := instance_from_id(id) as Node2D
	if is_queued_for_deletion() or body == null:
		return
	var hit := Impact.new()
	if hit.land(body, global_position, direction, damage):
		if body.has_method("returned_frost"):
			body.returned_frost()
		Sparks.new().play(get_parent(), hit)
		Achievements.on_return_hit()
		queue_free()
