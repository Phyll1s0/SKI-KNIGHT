extends "res://scripts/systems/InteractionTarget.gd"

# The same axle can be turned from below the bridge. A passing ski,
# a held button at rest or a return to camp cannot pay out the rope.
const Grip := preload("res://scripts/effects/HaulGrip.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const PULL := "按住闸绳，向左滑"
const STROKE := 142.0
const REACH := 105.0
var _body: CharacterBody2D
var _bed: PackedVector2Array
var _grip := Grip.new()
var _armed := false
var _held := false
var _catch := INF
var _load := 0.0


static func mount(turn) -> void:
	var pull := new()
	pull.name = "ValvePull"
	pull._body = turn._body
	pull._bed = turn.get_parent().ground
	pull.position = Land.foot(pull._bed, turn.WHEEL) + Vector2.UP * 39
	pull.collision_layer = 0
	pull.collision_mask = 0
	var label := Label.new()
	label.name = "PromptLabel"
	label.text = PULL
	pull.add_child(label)
	turn.add_child(pull)
	pull.add_child(pull._grip)
	pull._grip.fasten(turn._stop - pull.position, Vector2.ZERO, false, false)


func stow(open: bool) -> void:
	visible = not open
	_release()
	_grip.reset()


func _release() -> void:
	_held = false
	_armed = false
	_catch = INF
	_load = 0.0


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_inside_tree():
		_release()


func calls_ahead() -> bool:
	return false


# The prompt appears on the run-in. Keep an early, continuous press
# for this rope only. The grip still needs contact on the lower lane.
func approach_radius() -> float:
	if not visible or _held or not is_instance_valid(_body) or not _body.is_on_floor():
		return 0.0
	var gap := to_local(_body.global_position)
	if gap.x >= 0 and gap.x < 480 and _body.velocity.x < 0 and absf(gap.y) < 64:
		return 420.0
	return REACH


func can_focus() -> bool:
	return is_visible_in_tree() and not _held and is_instance_valid(_body) and _body.is_on_floor() \
			and _body.can_take_trail_action() and within_reach(_body, REACH)


func use_focused() -> void:
	if is_visible_in_tree() and not _held and _body.can_take_trail_action():
		_armed = true


func mark(foot: Vector2) -> Dictionary:
	if foot.x > position.x + 556 or foot.y < Land.foot(_bed, foot.x).y - 69: return {}
	return {"at": global_position, "kind":"gate_rope", "title":"桥下闸绳", "action":"interact",
			"tip":"在轮子下按住闸绳，向左滑，拉开分流闸。错过了就沿地面往左扳闸柄。"}


func draw_out(foot: Vector2, intent: float, live: bool, dt: float) -> void:
	if not visible: return
	var turn := get_parent()
	var dx := foot.x - position.x
	var low: bool = live and absf(dx) < 580 and turn._on(foot, _bed)
	if _armed or _held:
		if not low or not Input.is_action_pressed("interact") or _body._is_attacking or intent > 0.1:
			_release()
		elif _armed and dx < -REACH:
			_release()
		elif _armed and can_focus():
			_armed = false
			_held = true
			_catch = minf(_body.global_position.x, global_position.x)
		elif _held and intent < -0.1 and not _body._brake_held:
			_load = clampf((_catch - _body.global_position.x) / STROKE, 0.0, 1.0)
			turn._wheel.rotation = -_load * PI * 0.78
			if _load >= 1.0:
				turn._press(foot, _bed)
				return
		elif _held and _catch - _body.global_position.x > STROKE:
			_release()
	if not _held:
		turn._wheel.rotation = move_toward(turn._wheel.rotation, 0.0, dt * 6.3)
		if absf(dx) > 620:
			if _grip._taut: _grip.reset()
			return
	var hand := to_local(_body.hold_bar()) if _held else Vector2.INF
	_grip.reach(dt, dx if low and absf(dx) <= REACH else INF, hand)
	var lesson = turn.get_parent().world.lesson
	if _held:
		lesson.fork(self, "interact", "抓稳闸绳，往左拉")
	elif low and dx > -REACH and dx < 408 and intent < -0.1:
		lesson.fork(self, "interact", PULL)
