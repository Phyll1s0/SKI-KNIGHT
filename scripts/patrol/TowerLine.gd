extends "res://scripts/systems/InteractionTarget.gd"

# The two mill spindles tension the cable only after the pivot works.
# This ride leads back to the original valve. It cannot turn the wind,
# bypass an item check or set a camp in the air.
const Kites := preload("res://scripts/effects/SilkKite.gd")
const PIVOT := "wind_pivot_free"
const TOWER := "abbey_veered"
const LABEL := "云燕风索"
const HOLD := "按住滑向风塔"
const WAIT := 0.095
var pair: Node2D
var body: CharacterBody2D
var kite := Kites.new()
var _last := Vector2.INF
var _catch := -1.0
var _pace := 0.0
var _held := false
var _safety := 0.0
var _slide := 0.0
var _return := 0.0
var _coast := false


static func rig(sails) -> void:
	if sails._key != "weather_tower":
		return
	var line := new()
	line.pair = sails
	line.body = sails._rider
	line.name = "TowerLine"
	line.position = sails._posts[0]
	line.process_physics_priority = sails.process_physics_priority + 1
	line.collision_layer = 0
	line.collision_mask = 0
	line.approach_name = LABEL
	var key := Label.new()
	key.name = "PromptLabel"
	key.text = HOLD
	line.add_child(key)
	sails.add_child(line)


func _ready() -> void:
	add_child(kite)
	var wheel: Sprite2D = pair._wheels[0]
	var drive = pair.get_parent().marks[TOWER].main
	kite.rig(to_local(wheel.global_position), to_local(drive.gear.global_position))
	visible = powered()
	if visible:
		kite.open = 1.0


func powered() -> bool:
	return pair.joined(pair._key) and GameManager.has_story_flag(PIVOT)


func can_focus() -> bool:
	if not visible or _held or _return > 0.0 or not is_instance_valid(body) or not body.is_on_floor():
		return false
	var foot := to_local(body.global_position) + Vector2.DOWN * 24
	var reach := 202 if _catch >= 0 else 171
	return absf(foot.x) <= reach and absf(foot.y) < 35 and within_reach(body, reach + 7)


func _tow_path() -> PackedVector2Array:
	var route := PackedVector2Array()
	if not _held: route.append(global_position)
	for i in 33:
		var t := lerpf(_slide if _held else 0.0, 1.0, i / 32.0)
		route.append(to_global(kite.line(t)))
	return route


func guide(sign: Dictionary, preview := false) -> void:
	if not GameManager.has_story_flag(PIVOT): return
	var view: Dictionary = pair.get_node("SailPost").bearing()
	if not view.is_empty(): sign.action = ""
	if view.get("kind") == "wind_reel":
		sign.tip = "沿桥下向左找风塔。也可以在红绸旁向左跳上桥。"
	elif view.get("kind") == "bridge_mill":
		sign.tip = view.tip
		sign.action = "jump"
		if preview: sign.arc = pair.over_gap(view.bank)
	elif view.get("kind") == "wind_spar":
		sign.tip = "沿桥下向左找风塔。想走高处，可以在帆下起跳。"
	if not powered(): return
	if preview and (_held or view.get("kind") == "kite_line"):
		sign.arc = _tow_path()
	if _held:
		sign.tip = "继续按住，松手就落下。到了风塔，落地后再按一次转动塔轮。"
		sign.action = "interact"
	elif can_focus():
		sign.tip = "按住，搭风索滑到左边的风塔。落地松手，再按一次转动塔轮。"
		sign.action = "interact"
	elif view.get("kind") == "kite_line":
		sign.tip = view.tip


func calls_ahead() -> bool:
	return can_focus() or (visible and not _held and _return <= 0.0 and is_instance_valid(body)
			and absf(body.global_position.y - global_position.y) < 95)


func use_focused() -> void:
	if can_focus() and _catch < 0.0:
		_catch = 0.0
		body.velocity.x = clampf(body.velocity.x, -135.0, 135.0)


func _drop() -> void:
	_catch = -1.0
	if not _held: return
	_held = false
	_safety = 2.25
	_return = _slide
	_slide = 0.0
	_coast = false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_inside_tree():
		_catch = -1.0


func _physics_process(dt: float) -> void:
	if not is_instance_valid(body): return
	var foot := to_local(body.global_position) + Vector2.DOWN * 24
	var live: bool = body.can_link_trail_action(_last, foot)
	_last = foot
	visible = powered()
	if not visible or not live:
		_drop()
		_safety = 0.0
		_return = 0.0
		if not visible: return
	var grip := Input.is_action_pressed("interact")
	if live and _catch >= 0:
		if not grip or not can_focus():
			if not grip: InteractionFocus.observe(self, "按住互动，松手就落下")
			_catch = -1.0
		else:
			_catch += dt
			if _catch >= WAIT:
				_catch = -1.0
				_held = true
				_coast = true
				_pace = 340.0
				body.face_passage_exit(true)
				body.launch_from_sling(Vector2(-_pace, -328.0))
				body.trail_imprint.take_wind(body)
				SoundManager.play_clasp()
	if _held:
		if not grip or Input.is_action_just_pressed("jump") or Input.is_action_pressed("attack") \
				or Input.get_axis("move_left", "move_right") > 0.23:
			_drop()
		elif _coast:
			_coast = false
		elif body.is_on_floor():
			_drop()
		else:
			_pull(dt, foot)
	if not _held and _safety > 0:
		_safety = 0.0 if body.is_on_floor() else maxf(0.0, _safety - dt)
		body.ease_descent(358)
	_return = maxf(0.0, _return - dt * 0.76)
	if foot.x > 800 or foot.x < kite.finish.x - 1150:
		kite.hide()
		return
	kite.show()
	var hand := to_local(body.hold_bar()) if _held else kite.line(_return) + Vector2.DOWN * 29
	kite.set_load(dt, hand, _held, can_focus())


func _pull(dt: float, foot: Vector2) -> void:
	var remaining := foot.x - kite.finish.x
	_slide = clampf(foot.x / kite.finish.x, 0.0, 1.0)
	if remaining < 42:
		body.velocity.x = -87
		_drop()
		return
	var speed := 447.0 if body._brake_held else 922.0
	speed = minf(speed, maxf(140, remaining * 2.95))
	_pace = move_toward(_pace, speed, dt * 2070)
	var ahead := clampf((foot.x - 0.078 * _pace) / kite.finish.x, 0.0, 1.0)
	var height := kite.line(ahead).y + 57
	var lift := clampf((height - foot.y) * 12.0, -465.0, 327.0)
	body.velocity.x = -_pace
	body.velocity.y = move_toward(body.velocity.y, lift, dt * 3190)
	body.ease_descent(306, true)
