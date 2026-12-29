extends Area2D

var target: CharacterBody2D
var cooldown: Timer
var damage: int

static func install(boss: CharacterBody2D, core: Vector2, amount: int) -> void:
	var touch := new()
	touch.name = "ArmoredBody"
	touch.collision_layer = 0
	touch.collision_mask = 2
	touch.monitorable = false
	touch.damage = amount
	var hit := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = core
	hit.shape = rectangle
	var solid := boss.get_node("CollisionShape2D") as CollisionShape2D
	hit.position.y = solid.position.y+solid.shape.get_rect().end.y-core.y/2
	touch.add_child(hit)
	boss.add_child(touch)

func _ready() -> void:
	cooldown = Timer.new()
	cooldown.wait_time = 1.35
	add_child(cooldown)
	cooldown.timeout.connect(_pulse)
	body_entered.connect(_touch)
	body_exited.connect(_leave)

func _touch(body: Node2D) -> void:
	if not body.is_in_group("player") or not body.has_method("take_damage"): return
	target = body as CharacterBody2D
	if cooldown.is_stopped():
		_pulse()
		cooldown.start()

func _leave(body: Node2D) -> void:
	if body==target: target=null

func _pulse() -> void:
	if not is_instance_valid(target):
		cooldown.stop()
		return
	var boss = get_parent()
	if boss._is_dead or boss._narrative_intro_active or boss._combat_grace_timer>0: return
	if boss.has_method("has_solid_body") and not boss.has_solid_body(): return
	target.take_damage(damage,boss.global_position,"守锁者碰撞",RiderImpact.LIGHT,boss)
