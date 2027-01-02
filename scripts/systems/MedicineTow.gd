extends Node2D

# There is a return to the inscription under the icy lip. The next
# line is driven by the very same brake as the main basket, never by
# the first lift. A repaired twin loop also reaches the camera loft.
const Grip := preload("res://scripts/effects/HaulGrip.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Snow := preload("res://scripts/systems/UpperSnowfields.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const Sail := preload("res://scripts/patrol/SkiffRun.gd")
const CUES := ["攀绳上桥", "借索上檐", "双环上楼"]
enum { FREE = -1, TRESTLE, SLED, TWIN }
var _lesson: Lesson
var _rider: CharacterBody2D
var _grips: Array[Grip] = []
var _banks: Array[PackedVector2Array] = []
var _left: Array[PackedVector2Array] = []
var _right: Array[PackedVector2Array] = []
var _goal := PackedVector2Array()
var _last := Vector2.INF
var _offer := FREE
var _lift := FREE
var _drive := 0.0
var _pressed := 0.0
var _held := false


func mount(hall, lesson: Lesson) -> void:
	_lesson = lesson
	_rider = hall.rider
	name = "MedicineTow"
	process_physics_priority = _rider.process_physics_priority + 3
	hall.add_child(self)
	var bridge := Snow.rail_edge(hall.get_node("SledWay"))
	var ice := Snow.rail_edge(hall.get_node("IceWindow"))
	var loft := Snow.rail_edge(hall.get_node("CameraLoft"))
	var vista: Sprite2D = hall.get_node("Panorama")
	var clasp := vista.transform * (vista.texture.get_size() * (Vector2(0.5428, 0.389) - Vector2(0.5, 0.5)))
	_tie(hall.ground, 1874, ice[0] + Vector2(42, 8), bridge, ice)
	_tie(ice, 2460, clasp, Snow.rail_edge(hall.get_node("OverheadRail")),
			Snow.rail_edge(hall.get_node("Capstan")))
	_tie(hall.ground, 4300, loft[0] + Vector2(37, 7), loft, loft)
	_refresh(hall.RELEASE, false)
	GameManager.story_flag_changed.connect(_refresh)


func _tie(bank: PackedVector2Array, x: float, pin: Vector2, left: PackedVector2Array, right: PackedVector2Array) -> void:
	var grip := Grip.new()
	add_child(grip)
	grip.fasten(pin, Land.foot(bank, x) + Vector2.UP * 68, _grips.size() == TWIN, _grips.size() == SLED)
	_grips.append(grip)
	_banks.append(bank)
	_left.append(left)
	_right.append(right)


func _refresh(key: String, _on: bool) -> void:
	var brake: String = get_parent().RELEASE
	if key != brake and not key.begins_with(Grip.KNOT):
		return
	_grips[SLED].visible = GameManager.has_story_flag(brake)
	_grips[TWIN].visible = _grips[SLED].visible and Grip.Art.complete(Grip.KNOT)


func _clear() -> void:
	_lift = FREE
	_offer = FREE
	_held = false
	_drive = 0.0


func _above(deck: PackedVector2Array, foot: Vector2) -> bool:
	return foot.x > deck[0].x - 9 and foot.x < deck[-1].x + 9 and absf(foot.y - Land.foot(deck, foot.x).y) < 10


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not get_parent().view.has_point(_rider.global_position):
		if _last.is_finite():
			_last = Vector2.INF
			_clear()
			for grip in _grips:
				grip.reset()
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	var lean := Input.get_axis("move_left", "move_right")
	if not live:
		_clear()
	elif _rider.is_on_floor():
		if _lift != FREE and _above(_goal, foot):
			_lesson.learned(CUES[_lift])
			if absf(lean) < 0.18:
				_rider.velocity.x = 0
				_rider.hold_at_station()
			if _lift == TWIN:
				_rider.warm_runners()
		_clear()
		for i in _grips.size():
			var radius := 268 if i == TRESTLE and GameManager.has_story_flag(Sail.TOW) else 148
			if _grips[i].visible and absf(foot.x - _grips[i].position.x) <= radius and _above(_banks[i], foot):
				_offer = i
				_lesson.suggest(self, "jump", CUES[i])
				break
	elif _offer != FREE:
		if _rider.snow_takeoff and not _rider._is_attacking and _grips[_offer].visible:
			_hoist(foot, lean)
		_offer = FREE
	elif _drive > 0:
		_drive -= dt
		if _rider._is_attacking or _rider._brake_started or Input.is_action_just_pressed("jump") \
				or (absf(lean) > 0.18 and _pressed * lean <= 0):
			_drive = 0.0
		if _drive <= 0 or _rider.velocity.y >= 0.0 or _grips[_lift].at_pulley(foot):
			_held = false
	if _drive > 0 and absf(lean) > 0.18:
		_rider.air_drift = _rider.velocity.x - signf(lean) * 264
	var hand := to_local(_rider.hold_bar()) if _held else Vector2.INF
	for i in _grips.size():
		var reach := foot.x - _grips[i].position.x if _offer == i else INF
		_grips[i].reach(dt, reach, hand if _lift == i else Vector2.INF)


func _hoist(foot: Vector2, lean: float) -> void:
	_lift = _offer
	_pressed = lean
	_held = true
	var west := lean < -0.18 or (absf(lean) < 0.18 and _lift == SLED)
	_goal = _left[_lift] if west else _right[_lift]
	var x: float
	match _lift:
		TRESTLE: x = 1412 if west else 2171
		SLED: x = 2110 if west else 2860
		TWIN: x = 4360
	var end := Land.foot(_goal, x)
	var g: float = _rider.gravity
	var lift := sqrt(2.0 * g * (foot.y - end.y + 76))
	var flight := (lift + sqrt(152.0 * g)) / g
	_drive = flight + 0.25
	_rider.launch_from_sling(Vector2((end.x - foot.x) / flight, -lift))
	SoundManager.play_clasp()
