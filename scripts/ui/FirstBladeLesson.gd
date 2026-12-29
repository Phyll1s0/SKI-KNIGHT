extends "res://scripts/ui/TrailGesture.gd"

var foe: CharacterBody2D
var _braked := false
var _counter := false

func _ready() -> void:
	super._ready()
	_counter = foe.has_signal("counter_answered")
	if _counter:
		foe.counter_answered.connect(queue_free, CONNECT_ONE_SHOT)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(foe) or not is_instance_valid(rider) or foe._is_dead:
		queue_free()
		return
	if SceneManager.is_world_input_blocked() or rider._is_dead or not foe.is_visible_in_tree():
		_offer("")
	elif _counter:
		var opening: float = foe.counter_time_left()
		_offer("attack" if opening > 0.0 and rider.can_land_cut(foe, opening) else "")
	else:
		_offer(_approach())

func _approach() -> String:
	var gap := foe.global_position - rider.global_position
	if gap.x < 0.0 or foe.hp < foe.max_hp:
		queue_free()
		return ""
	if not rider.is_on_floor() or absf(gap.y) > 150.0 or gap.x > 540.0:
		return ""
	var speed := maxf(rider.velocity.x, 0.0)
	if Input.is_action_pressed("brake"):
		_braked = true
	# Leave time to see the key and come down to the soldier's speed.
	if not _braked and speed > 210.0 and gap.x <= 90.0 + speed * 0.65:
		return "brake"
	return "attack" if rider.can_land_cut(foe, INF, 0.22) else ""
