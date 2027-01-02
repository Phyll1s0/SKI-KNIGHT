extends StaticBody2D

# A low one-way timber shoe. A late jump or a save on the far side must
# never leave the skier trapped between the buffer and the mountain.
const Timber := preload("res://scripts/patrol/Timber.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const FRONT := 63.0
const HALF := 48.0
var _rider: CharacterBody2D
var _direction: float
var _shoe: Sprite2D


# Side passes can end at the actual rock face. Keep the mouth usable all
# the way to the wall, and draw a physical stop at the real collision.
static func at_edge(side: Node2D, gate: Area2D) -> void:
	var port: Dictionary = gate.connection
	if port.has("instrument") or port.has("coach") or port.has("tram"):
		return
	var edge := 0.0
	if port.place.is_equal_approx(side.book.base(side.route, side.book.RIGHT)):
		edge = side.route.width
		gate.right_reach = edge - port.place.x
	elif port.place.is_equal_approx(side.book.base(side.route, side.book.LEFT)):
		gate.left_reach = port.place.x
	else:
		return
	if port.deep or port.has("turn") or port.has("chute") or side.route.has("switchback"):
		return
	var at := Land.foot(side.ground, 15.0 if edge == 0.0 else edge - 15.0)
	var mark := Timber.plant(side, Timber.BUFFER, at + Vector2.DOWN * 4, 71, -2)
	if side.book.chapter == 2:
		mark.self_modulate = Color("#bddeef")


static func at_door(side: Node2D, gate: Area2D) -> void:
	var port: Dictionary = gate.connection
	var latch: String = port.get("buffer_until", "")
	var direction := 1.0
	# Beyond end doors there is only a short dead-end. A skier who
	# clears the beam can enter on landing or turn around freely.
	if is_equal_approx(port.place.x, side.book.right(side.route)):
		gate.right_reach = side.route.width - port.place.x
	elif is_equal_approx(port.place.x, side.book.base(side.route, side.book.LEFT).x):
		gate.left_reach = port.place.x
		direction = -1.0
	elif latch.is_empty() or GameManager.has_story_flag(latch):
		return
	new().fit(side, port.place, direction, latch)


func fit(side: Node2D, sill: Vector2, direction: float, latch: String) -> void:
	mount(side, side.rider, side.ground, sill.x, direction, latch, side.book.chapter == 2)


func mount(host: Node2D, rider: CharacterBody2D, ground: PackedVector2Array, door_x: float,
		direction: float, latch: String, frosted: bool, car: AnimatableBody2D = null) -> void:
	_rider = rider
	_direction = direction
	position = Land.foot(ground, door_x + direction * (FRONT + HALF))
	# The hoist carries its own timber backstop. Keep braking on the
	# approach, but never leave a collision behind on the empty dock.
	var support: PhysicsBody2D = car if car else self
	var foot := position - car.position if car else Vector2.ZERO
	var face := CollisionShape2D.new()
	var timber := RectangleShape2D.new()
	timber.size = Vector2(72.0, HALF * 2)
	face.shape = timber
	face.position = foot + Vector2.UP * 32
	face.rotation = -direction * PI * 0.5
	face.one_way_collision = true
	support.add_child(face)
	_shoe = Timber.plant(support, Timber.BUFFER, foot + Vector2.DOWN * 5, 73, -2)
	if frosted:
		_shoe.self_modulate = Color("#bddeef")
	_shoe.rotation = (Land.foot(ground, position.x + HALF) - Land.foot(ground, position.x - HALF)).angle()
	host.add_child(self)
	if not latch.is_empty():
		GameManager.story_flag_changed.connect(_lower.bind(latch))


func _lower(flag: String, done: bool, latch: String) -> void:
	if flag != latch or not done: return
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	var drop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(_shoe, "scale:y", _shoe.scale.y * 0.18, 0.34)
	drop.parallel().tween_property(_shoe, "position:y", 18.0, 0.34)
	drop.tween_callback(queue_free)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_rider) or not _rider.is_on_floor() or _rider.is_traversing_depth():
		return
	var gap := (global_position.x - _rider.global_position.x) * _direction - HALF - 14.0
	if gap < 0.0 or gap > 340.0 or absf(_rider.global_position.y - global_position.y) > 78.0:
		return
	# Shed speed in the runout. Never apply throttle or fight a turn back.
	var limit := sqrt(1700.0 * gap + 70.0 * 70.0)
	if _rider.velocity.x * _direction > limit:
		_rider.velocity.x = _direction * limit
