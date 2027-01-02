extends "res://scripts/systems/InteractionTarget.gd"

# A belay over the narrow opening between the ice ridge and the fallen
# serac. The glove swings over the notch, then pays out onto the moraine.
# Both snow lips are solid throughout. The existing climb still works.
const Cord := preload("res://scripts/effects/HaulGrip.gd")
const Beacon := preload("res://scripts/systems/PassLantern.gd")
const LABEL := "红帐篷的绳环"
var _rider: CharacterBody2D
var _grip := Cord.new()
var _west: Vector2
var _east: Vector2
var _drop: Vector2
var _last := Vector2.INF
var _time := -1.0


static func span(ice: Node2D, player: CharacterBody2D) -> void:
	var belay := new()
	belay.name = "TentRope"
	belay._rider = player
	belay.process_physics_priority = player.process_physics_priority + 3
	var lip: Vector2 = ice.RIDGE_W[-1]
	var step: Vector2 = ice.SERAC[0]
	belay.position = lip.lerp(step, 0.5)
	belay.collision_layer = 0
	belay.collision_mask = 0
	belay.approach_name = LABEL
	var prompt := Label.new()
	prompt.name = "PromptLabel"
	prompt.text = "拉绳下到冰台"
	belay.add_child(prompt)
	ice.add_child(belay)


func _lamp(at: Vector2) -> Vector2:
	var lamp := Sprite2D.new()
	Beacon.fit(lamp, Beacon.BRASS, 121, Vector2(106, 579))
	lamp.position = at + Vector2.DOWN * 6
	add_child(lamp)
	Beacon.spill(lamp, Beacon.glass(lamp), Vector2(154, 133), Beacon.AMBER, 0.47, -8, -1)
	return lamp.position + Vector2.UP * 106


func _ready() -> void:
	z_index = -2
	var ice := get_parent()
	var left: float = ice.RIDGE_W[-1].x - 73.0
	var right: float = ice.RIDGE_M[0].x + 48.0
	_west = _lamp(Vector2(left, ice._height(ice.RIDGE_W, left)) - position)
	_east = _lamp(Vector2(right, ice._height(ice.RIDGE_M, right)) - position)
	_drop = Vector2(0, minf(_west.y, _east.y) + 35)
	add_child(_grip)
	_grip.fasten(_drop, Vector2(0, -64), false, false)


func _draw() -> void:
	Cord.braid(self, _west, _drop)
	Cord.braid(self, _east, _drop)


func calls_ahead() -> bool:
	return _time < 0.0 and is_instance_valid(_rider) and _rider.global_position.y < global_position.y + 51


func can_focus() -> bool:
	if not calls_ahead() or not _rider.is_on_floor() or not _rider.can_take_trail_action():
		return false
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	return absf(foot.x) < 216 and foot.y < 48 and foot.y > -125


func use_focused() -> void:
	if not can_focus(): return
	_time = 0.0
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	_last = foot
	var push := clampf(-foot.x * 3.6, -621, 621)
	_rider.launch_from_sling(Vector2(push, -181))
	SoundManager.play_clasp()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider): return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x) > 1090 or absf(foot.y) > 626:
		if _last.is_finite():
			_time = -1.0
			_last = Vector2.INF
			_grip.reset()
		return
	if _time >= 0:
		if not _rider.can_link_trail_action(_last, foot) or _rider._is_attacking \
				or Input.is_action_just_pressed("jump") or _time >= 1.18:
			_time = -1.0
		elif _time > 0.09 and _rider.is_on_floor() and foot.y > 76:
			_rider.velocity.x = 0.0
			_rider.warm_runners()
			_time = -1.0
			SoundManager.play_clasp()
		elif _time >= 0.01:
			_rider.velocity.x = clampf(-foot.x * 14.0, -585, 585)
			_rider.ease_descent(315, true)
		if _time >= 0: _time += dt
	_last = foot
	var hand: Vector2 = _rider.hold_bar() if _time >= 0 else Vector2.INF
	_grip.reach(dt, foot.x if can_focus() else INF, to_local(hand) if hand.is_finite() else hand)
