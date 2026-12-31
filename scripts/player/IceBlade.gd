extends Node2D

const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Sparks := preload("res://scripts/effects/SteelContact.gd")
const Frost := preload("res://scenes/effects/HitEffect.tscn")
# 冰刃弹丸：玩家发射，直线飞行，穿透0个敌人（命中即消失）

@export var speed: float = 500.0
@export var damage: int = 15
@export var lifetime: float = 2.5
@export var pierce: int = 0   # 穿透敌人数量（0=不穿透）

var direction: Vector2 = Vector2.RIGHT
var _timer: float = 0.0
var _hit_count: int = 0

@onready var area: Area2D = $Area2D

func _ready() -> void:
	add_to_group(Impact.IN_FLIGHT)

func init(dir: Vector2, dmg: int) -> void:
	direction = dir.normalized()
	damage = dmg
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_timer += delta
	if _timer >= lifetime:
		queue_free()


func _on_area_2d_body_entered(body: Node) -> void:
	# Changes to a guard's collision areas must wait for the overlap flush.
	if not body.is_in_group("player"):
		_land.call_deferred(body.get_instance_id())


func _land(id: int) -> void:
	var body := instance_from_id(id) as Node2D
	if is_queued_for_deletion() or body == null:
		return
	if body.is_in_group("enemy"):
		var hit := Impact.new()
		if not hit.land(body, global_position, direction, damage):
			return
		Sparks.new().play(get_parent(), hit)
		_hit_count += 1
		if hit.damage > 0 and _hit_count <= pierce:
			return
	else:
		var frost := Frost.instantiate()
		get_parent().add_child(frost)
		frost.strike(global_position, global_position - direction)
	queue_free()
