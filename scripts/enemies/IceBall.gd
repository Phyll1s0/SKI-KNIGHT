extends Node2D

const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Sparks := preload("res://scripts/effects/SteelContact.gd")

var returned := false
var reply := RiderImpact.Reply.NORMAL
var _source := "冰球炮弹"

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

func as_wind_seal() -> void:
	const Press := preload("res://scripts/effects/KeeperImprint.gd")
	_source = "风门霜印"
	sprite.frame = 0
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.texture = Press.ART
	sprite.region_enabled = true
	sprite.region_rect = Press.PATCH[Press.Kind.LOCK]
	sprite.offset = Vector2.ZERO
	sprite.scale = Vector2(30,30)/sprite.region_rect.size


# A crescent has the same parry and contact rules as a shard. Put the
# leading rim over the hit circle and let the painted tail trail behind.
func as_frost_edge(tint: Color, large := false) -> void:
	_source = "霜刃"
	sprite.frame = 0
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.texture = preload("res://assets/generated/effects/ice_slash_effect.png")
	sprite.flip_h = true
	sprite.offset = Vector2.ZERO
	sprite.position = Vector2(-8,0)
	sprite.scale = Vector2(37,30)/sprite.texture.get_size()
	sprite.self_modulate = tint
	if large:
		sprite.scale *= 1.55
		# The scene's 6px circle is shared with every ordinary snowball.
		var circle := CircleShape2D.new()
		circle.radius = 15.0
		$Area2D/CollisionShape2D.shape = circle


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_timer += delta
	if sprite.region_enabled:
		sprite.rotation += delta * 3.0
	elif sprite.hframes > 1:
		sprite.frame = floori(_timer * 18.0) % (sprite.hframes * sprite.vframes)
	if _timer >= lifetime:
		queue_free()

func send_back(limit: int) -> void:
	add_to_group(Impact.IN_FLIGHT)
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
		body.take_damage(damage, global_position, _source, RiderImpact.GRAZE)
	queue_free()


func _strike(id: int) -> void:
	var body := instance_from_id(id) as Node2D
	if not returned or is_queued_for_deletion() or body == null:
		return
	var hit := Impact.new()
	# The storm catches its own returning edge before health damage is resolved.
	if body.has_method("catch_return") and body.catch_return(self):
		hit.kind = Impact.Kind.BREAK
		hit.point = global_position
		hit.direction = direction
		Sparks.new().play(get_parent(), hit)
		Achievements.on_return_hit()
		queue_free()
		return
	if hit.land(body, global_position, direction, damage):
		if hit.damage > 0:
			if body.has_method("returned_frost"):
				body.returned_frost()
			Achievements.on_return_hit()
		Sparks.new().play(get_parent(), hit)
		queue_free()
