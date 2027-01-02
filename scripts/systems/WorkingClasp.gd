extends Node2D

# A tender can still release the clasp instantly. Otherwise keep a hand on
# this specific latch for a short opening. Progress never enters the save.
const SECONDS := 0.90
const RAIL := Color("#112032")
const BRASS := Color("#ffcf77")
const GLINT := Color("#fff3d2")
var _rider: CharacterBody2D
var _last := Vector2.INF
var _finish: Callable
var _elapsed := 0.0
var _hp := 0
var _radius := 0.0


static func start(target: Area2D, body: CharacterBody2D, reach: float, take: Callable) -> void:
	if not Input.is_action_pressed("interact") or not is_instance_valid(body) or not body.can_take_trail_action() \
			or not body.is_on_floor() or not target.within_reach(body, reach) or target.has_node("WorkingClasp"):
		return
	var clasp := new()
	clasp.name = "WorkingClasp"
	clasp._rider = body
	clasp._radius = reach
	clasp._last = body.global_position
	clasp._hp = GameManager.player_hp
	clasp._finish = take
	clasp.position = Vector2.UP * 103
	clasp.z_as_relative = false
	clasp.z_index = 13
	clasp.process_physics_priority = body.process_physics_priority + 2
	target.add_child(clasp)
	body.hold_at_station(clasp)
	body.reach_for_keepsake(target.global_position, "fit")


func _input(event: InputEvent) -> void:
	if event.is_action_released("interact"):
		_cancel()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_inside_tree():
		_cancel()


func _cancel() -> void:
	set_physics_process(false)
	hide()
	queue_free()


func _physics_process(delta: float) -> void:
	var box := get_parent()
	if not is_instance_valid(_rider) or not Input.is_action_pressed("interact") or not box.is_visible_in_tree() \
			or box._opened or GameManager.player_hp < _hp or not _rider.is_on_floor() \
			or not _rider.can_link_trail_action(_last, _rider.global_position) \
			or not box.within_reach(_rider, _radius) or Input.is_action_pressed("attack") \
			or Input.is_action_pressed("jump") or not _finish.is_valid():
		_cancel()
		return
	_last = _rider.global_position
	_hp = GameManager.player_hp
	_elapsed += delta
	if _elapsed >= SECONDS:
		_cancel()
		SoundManager.play_clasp()
		_finish.call()
		return
	queue_redraw()


func _draw() -> void:
	var end := Vector2(98.0 * minf(_elapsed / SECONDS, 1.0) - 49.0, 0)
	draw_line(Vector2.LEFT * 52, Vector2.RIGHT * 52, RAIL, 10, true)
	draw_line(Vector2.LEFT * 49, Vector2.RIGHT * 49, Color("#54636e"), 4, true)
	draw_line(Vector2.LEFT * 49, end, BRASS, 4, true)
	draw_circle(end, 4.5, GLINT, true, -1, true)
