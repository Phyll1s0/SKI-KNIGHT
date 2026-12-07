extends AnimatableBody2D
# 缆车 — 在两点间匀速往返的移动平台
# travel_offset: 相对起始位置的终点偏移（通常为水平方向）
# 玩家站在平台上时，move_and_slide 自动继承平台速度

@export var travel_offset: Vector2 = Vector2(400.0, 0.0)
@export var speed: float = 110.0       # 像素 / 秒
@export var wait_time: float = 1.6     # 到达端点后停留秒数
@export var activation_flag: String = ""
@export var pass_from_below := false
@export var first_boarding_time := 0.0

var _start: Vector2
var _end: Vector2
var _dir: float = 1.0      # 1.0 = 向终点，-1.0 = 向起点
var _wait: float = 0.0
var _active := true
var _stations_seated := false

func _ready() -> void:
	$Col.one_way_collision = pass_from_below
	_start = global_position
	_end   = global_position + travel_offset
	_active = activation_flag.is_empty() or GameManager.has_story_flag(activation_flag)
	_wait = first_boarding_time
	GameManager.story_flag_changed.connect(_on_story_flag_changed)
	_apply_active_visual()
	_build_rig()

func _physics_process(delta: float) -> void:
	if not _stations_seated:
		_seat_stations()
		_stations_seated = true
	if not _active:
		return
	if _wait > 0.0:
		_wait -= delta
		return

	var target: Vector2 = _end if _dir > 0.0 else _start
	var to_target: Vector2 = target - global_position
	if to_target.length() <= speed * delta:
		global_position = target
		_wait = wait_time
		_dir *= -1.0
	else:
		global_position += to_target.normalized() * speed * delta

func is_active() -> bool:
	return _active

func survey_track() -> PackedVector2Array:
	return PackedVector2Array([_start, _end])

func _on_story_flag_changed(flag_name: String, value: bool) -> void:
	if value and flag_name == activation_flag:
		_active = true
		_wait = first_boarding_time
		_apply_active_visual()

func _apply_active_visual() -> void:
	modulate = Color.WHITE if _active else Color(0.50, 0.58, 0.66, 0.72)

func _build_rig() -> void:
	const Art := preload("res://scripts/systems/TrailEdges.gd")
	var deck: Vector2 = $Col.shape.size * $Col.global_scale.abs()
	var height := 96.0
	var track := Node2D.new()
	track.name = "LiftTrack"
	# Both anchors stay in world coordinates, including on narrow scaled cars.
	track.top_level = true
	track.z_as_relative = false
	track.z_index = -3
	add_child(track)
	track.global_position = _start + Vector2.UP * deck.y * 0.5
	var head := Vector2.UP * height
	var span := _end - _start
	track.draw.connect(_draw_rope.bind(track, head, head + span))
	for foot: Vector2 in [Vector2.ZERO, span]:
		var anchor := Marker2D.new()
		anchor.position = foot
		track.add_child(anchor)
	var hanger := Node2D.new()
	hanger.name = "Hanger"
	hanger.z_as_relative = false
	hanger.z_index = -1
	add_child(hanger)
	hanger.global_scale = Vector2.ONE
	hanger.global_position = track.global_position
	var reach := Vector2.RIGHT * deck.x * 0.39
	hanger.draw.connect(_draw_straps.bind(hanger, head + Vector2.DOWN * 14, reach))

	var wheel := Art.piece(hanger, Art.PULLEY, Vector2(37, 33))
	wheel.position = head + Vector2.DOWN * 5

# Wait for static terrain and one-way decks to enter the physics space.
func _seat_stations() -> void:
	const Art := preload("res://scripts/systems/TrailEdges.gd")
	for anchor: Marker2D in $LiftTrack.get_children():
		for dx: float in [0, 24, -24, 64, -64, 116, -116]:
			var at := anchor.global_position + Vector2.RIGHT * dx
			var ray := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 42, at + Vector2.DOWN * 64, 1, [get_rid()])
			var hit := get_world_2d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y > -0.5 or hit.collider is AnimatableBody2D: continue
			var depth: float = hit.position.y - at.y
			var height := 114.0 + depth
			var post := Art.piece(anchor, Art.POST, Vector2(87, height))
			post.position = Vector2(dx + 17, depth + 3 - height * 0.5)
			if dx != 0:
				anchor.draw.connect(_draw_arm.bind(anchor, dx))
			break

func _draw_arm(anchor: Node2D, dx: float) -> void:
	var hook := Vector2.UP * 96
	var cap := hook + Vector2.RIGHT * dx
	anchor.draw_line(hook, cap, Color("#493c38"), 7, true)
	anchor.draw_line(hook, cap, Color("#b59366"), 2, true)
	anchor.draw_line(hook, cap + Vector2.DOWN * 35, Color("#564a40"), 4, true)

func _draw_rope(canvas: Node2D, a: Vector2, b: Vector2) -> void:
	canvas.draw_line(a, b, Color("#263040"), 4.5, true)
	var edge := (b - a).normalized().orthogonal()
	canvas.draw_line(a + edge, b + edge, Color("#b1a391"), 1.2, true)

func _draw_straps(canvas: Node2D, hook: Vector2, reach: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(hook, reach * side, Color("#32333e"), 3, true)
		canvas.draw_line(hook + Vector2.RIGHT, reach * side + Vector2.RIGHT, Color("#987e5e"), 1, true)
