extends Node2D

# The west leaf takes the jump over the old pennant. The east leaf
# finishes before the ship's knot. The low snow is always a through line.
const Land := preload("res://scripts/patrol/Relief.gd")
const Leaf := preload("res://scripts/effects/DrawLeaf.gd")
const Flock := preload("res://scripts/effects/PostFlock.gd")
const Post := preload("res://scripts/patrol/SwallowPost.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const JOB := "moon_descender"
const MARKS := ["moon_quay_west", "moon_quay_east"]
const FEET := [Vector2(17185, 1013), Vector2(17582, 922)]
const TIPS := [Vector2(17556, 984), Vector2(18090, 892)]

var _rider: CharacterBody2D
var _drum: Vector2
var _leaves: Array[Leaf] = []
var _tops: Array[CollisionShape2D] = []
var _unwinding := false
var _clock := 0.0
var _flock: Flock
var _flight := 0.0
var _draft := 0.0
var _from: Vector2
var _way := 1


static func lay(room: Dictionary) -> void:
	if room.id != "wane_dock" or room.has("quay"):
		return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(FEET[0] + Vector2(168, -359))
	views.append(TIPS[1] + Vector2(-220, -417))
	room.vistas = views
	room.quay = { "job": JOB, "runs": [
		PackedVector2Array([FEET[0], TIPS[0]]),
		PackedVector2Array([FEET[1], TIPS[1]]),
	] }


static func dress(hill) -> void:
	if hill.route.id != "wane_dock":
		return
	var bridge := new()
	bridge.name = "MoonBridge"
	bridge._drum = hill.marks[JOB].position + Vector2(46, -63)
	bridge._rider = hill.rider
	bridge.z_index = -3
	bridge.process_physics_priority = hill.rider.process_physics_priority + 1
	hill.add_child(bridge)
	bridge._build(hill.ground)


func _build(ground: PackedVector2Array) -> void:
	var opened := GameManager.has_story_flag(JOB)
	for i in 2:
		var bar: Vector2 = TIPS[i] - FEET[i]
		var leaf := Leaf.new()
		_leaves.append(leaf)
		add_child(leaf)
		var line := _drum if i == 0 else Land.foot(ground, TIPS[1].x)
		leaf.build(ground, FEET[i], TIPS[i], 1 - 2 * i, line)
		leaf.light(GameManager.has_story_flag(MARKS[i]))

		var body := StaticBody2D.new()
		body.position = FEET[i]
		body.rotation = bar.angle()
		var rail := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(bar.length(), 14)
		rail.shape = shape
		rail.position = shape.size * 0.5
		rail.one_way_collision = true
		rail.one_way_collision_margin = 4.0
		rail.disabled = not opened
		body.add_child(rail)
		add_child(body)
		_tops.append(rail)
		_leaves[i].lower(1.0 if opened else 0.0)
	GameManager.story_flag_changed.connect(_changed)
	set_physics_process(opened)


func survey_crossing(paper, id: String) -> void:
	for rail in _tops:
		paper.add_ice(id, rail)


func _changed(key: String, active: bool) -> void:
	if key in MARKS:
		_leaves[MARKS.find(key)].light(active)
	if key != JOB:
		return
	_clock = 0
	_unwinding = active
	_draft = 0.0
	if not active and _flock:
		_flock.queue_free()
		_flock = null
	for i in 2:
		_tops[i].disabled = true
		_leaves[i].lower(0)
	set_physics_process(active)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	if _unwinding:
		_clock += dt
		for i in 2:
			var t := smoothstep(0.08 + 0.35 * i, 0.66 + 0.41 * i, _clock)
			_leaves[i].lower(t)
			if t >= 1.0 and _tops[i].disabled:
				_tops[i].disabled = false
				SoundManager.play_clasp()
		_unwinding = _tops[1].disabled
	if _rider.can_take_trail_action():
		_cross(dt)
	else:
		_draft = 0.0
	if _flock:
		_flight += dt
		var t := clampf(_flight / 2.39, 0, 1)
		var aim := _from + Vector2(1016 * t * _way, -39 - 201 * sin(PI * 0.72 * t))
		_flock.wheel(dt, aim, smoothstep(0, 0.42, t))
		_flock.modulate.a = 1.0 - smoothstep(0.68, 1.0, t)
		if t >= 1:
			_flock.queue_free()
			_flock = null


# The two high tips are close enough for a fast crossing. A ski can
# brush the lantern, or the lamp goggles can reflect it from higher up.
# Below deck it must never fire, even with both lenses equipped.
func _cross(dt: float) -> void:
	var boot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if _rider.is_on_floor():
		_draft = 0.0
	elif _draft > 0:
		_draft = maxf(0, _draft - dt)
		_rider.ease_descent(535)
	if boot.x < FEET[0].x - 145 or boot.x > TIPS[1].x + 145:
		return
	for i in 2:
		if _tops[i].disabled:
			continue
		var near := Geometry2D.get_closest_point_to_segment(boot, FEET[i], TIPS[i])
		var on_top := _rider.is_on_floor() and boot.distance_squared_to(near) < 64
		var high := boot - _leaves[i].window()
		var brush := false
		if not _rider.is_on_floor() and high.y < 40 and absf(high.x) < 108:
			brush = high.length() < 66 or (high.length() < 184 and Gifts.active(Gifts.LAMP))
		if on_top or brush:
			_draft = 2.0
			if not GameManager.has_story_flag(MARKS[i]):
				_land(i)


func _land(i: int) -> void:
	GameManager.set_story_flag(MARKS[i])
	SoundManager.play_home_bell(i == 1)
	if GameManager.has_story_flag(MARKS[1 - i]):
		var birds := Post.stamps()
		var extra := birds > 0 or GameManager.has_story_flag("night_baton")
		GameManager.heal(28 if extra else 14)
		_rider.hp = GameManager.player_hp
		_way = 1 if i == 1 else -1
		_from = _leaves[i].window() + Vector2.DOWN * 35
		_flock = Flock.perch(self, birds + 3, 1.09, _way)
		_flight = 0.0
	SaveSystem.save()
