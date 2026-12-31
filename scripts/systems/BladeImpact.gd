extends RefCounted

const IN_FLIGHT := &"rider_projectile"

# A resolved contact, shared by the sword, helmet and thrown ice. Touching a
# hitbox is not enough: the target can disappear or refuse damage this tick.
enum Kind { MISS, CUT, ARMOUR, ANSWER, BREAK }
var kind := Kind.MISS
var point := Vector2.ZERO
var direction := Vector2.RIGHT
var damage := 0
var lethal := false
var heavy := false
var counter := false


func land(target: Node2D, source: Vector2, axis: Vector2, amount: int, flow := -1.0) -> bool:
	if amount <= 0 or not target.is_in_group("enemy") or target.is_queued_for_deletion() \
			or not target.is_visible_in_tree() or target.get("_is_dead") or not target.has_method("take_damage"):
		return false
	if target.has_method("has_solid_body") and not target.has_solid_body():
		return false
	var before: int = target.hp
	if before <= 0:
		return false

	direction = axis.normalized()
	point = _near_face(target, source)
	var interrupted := false
	if flow >= 0.0 and target.has_method("register_player_melee_hit"):
		interrupted = target.register_player_melee_hit(flow)
	# Keepers report whether this blow consumed their opening. A strike
	# behind a raised shield can create and consume it in the same tick.
	counter = target.call("take_damage", amount, source) == true
	damage = before - target.hp
	if damage <= 0:
		# A solid guard stops even piercing ice; invulnerable transitions do not.
		if target.has_method("blocks_blade") and target.blocks_blade():
			kind = Kind.ARMOUR
			return true
		return false
	lethal = target.hp <= 0
	if interrupted:
		kind = Kind.BREAK
	elif counter or damage > amount:
		kind = Kind.ANSWER
	elif damage < amount:
		kind = Kind.ARMOUR
	else:
		kind = Kind.CUT
	return true


func _near_face(target: Node2D, source: Vector2) -> Vector2:
	var core := target.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if core == null or core.shape == null:
		return target.global_position
	# Aim along the grade, clamped to the torso even on a descending jump.
	var box := core.shape.get_rect()
	var side := -signf(direction.x)
	var face := box.get_center().x + side * box.size.x * 0.43
	var ray := core.to_local(source)
	var slope := direction.y / maxf(0.1, absf(direction.x))
	var y := ray.y + slope * absf(face - ray.x) - 5.0
	return core.to_global(Vector2(face, clampf(y, box.position.y + box.size.y * 0.20, box.end.y - box.size.y * 0.26)))
