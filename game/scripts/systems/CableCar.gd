extends AnimatableBody2D
# 缆车 — 在两点之间缓起缓停，speed 表示全程的平均速度
# travel_offset: 相对起始位置的终点偏移（通常为水平方向）
# 玩家站在平台上时，move_and_slide 自动继承平台速度

@export var travel_offset: Vector2 = Vector2(400.0, 0.0)
@export var speed: float = 110.0       # 像素 / 秒
@export var wait_time: float = 1.6     # 到达端点后停留秒数
@export var activation_flag: String = ""
@export var pass_from_below := false
@export var first_boarding_time := 0.0
@export var await_rider := false
@export var two_way_call := false
@export var upper_station_offset := 0.0
@export var lower_headframe := true
var _boarded := 0.0
var _elapsed := 0.0
var _recalled := false
var _hook: Sprite2D
var _lantern: Sprite2D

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

	if await_rider and (_dir > 0 or two_way_call) and _elapsed == 0.0:
		var rider := get_tree().get_first_node_in_group("player") as CharacterBody2D
		if not is_instance_valid(rider):
			return
		var other := _end if _dir > 0 else _start
		var offset := rider.global_position - other
		var recall := two_way_call and rider.is_on_floor() and absf(offset.x) < 240 and absf(offset.y) < 85
		_recalled = recall
		if not recall and not _ready_to_depart(rider, delta):
			return
	# A short acceleration ramp at each end keeps the old crossing time.
	var pace := speed*1.55 if _recalled else speed
	var duration := travel_offset.length() / maxf(pace, 1.0)
	if duration <= 0.0:
		return
	_elapsed = minf(_elapsed + delta, duration)
	var t := _elapsed / duration
	var ramp := minf(0.24 / duration, 0.25)
	var edge := minf(t, 1.0 - t)
	var fraction := (edge * edge / (2.0 * ramp) if edge < ramp else edge - ramp * 0.5) / (1.0 - ramp)
	if t > 0.5:
		fraction = 1.0 - fraction
	var next := _start.lerp(_end, fraction if _dir > 0 else 1.0 - fraction)
	# The illustrated pulley includes a hook, so let it swing about the axle.
	var impulse := sin(PI * clampf(edge / ramp, 0.0, 1.0))
	_hook.rotation = _dir * signf(t - 0.5) * impulse * 0.09
	if _lantern:
		_lantern.rotation = -_hook.rotation * 0.78
	global_position = next
	if _elapsed >= duration:
		_wait = minf(wait_time,0.18) if _recalled else wait_time
		_recalled = false
		_dir *= -1.0
		_elapsed = 0.0
		_boarded = 0.0
		if _lantern:
			_lantern.self_modulate = Color("#acbdca")

func _ready_to_depart(rider: CharacterBody2D, delta: float) -> bool:
	var offset := rider.global_position - global_position
	var half_deck: Vector2 = $Col.shape.size * $Col.global_scale.abs() * 0.5
	var aboard := rider.is_on_floor() and absf(offset.x) < half_deck.x - 4.0 \
		and absf(offset.y + half_deck.y + 24.0) < 7.0 and absf(rider.velocity.x) < 85.0
	_boarded = _boarded + delta if aboard else 0.0
	_lantern.self_modulate = Color("#acbdca").lerp(Color(1.6,1.3,0.84),clampf(_boarded/0.32,0,1))
	return _boarded >= 0.32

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
		# A wall bracket is drawn around its axle, not the moving deck.
		if foot.y == minf(0, span.y) and has_node("UpperMount"):
			var mount := get_node("UpperMount") as Sprite2D
			mount.reparent(anchor, false)
			mount.position = head
	var hanger := Node2D.new()
	hanger.name = "Hanger"
	hanger.z_as_relative = false
	hanger.z_index = -1
	add_child(hanger)
	hanger.global_scale = Vector2.ONE
	hanger.global_position = track.global_position
	var reach := Vector2.RIGHT * deck.x * 0.44
	hanger.draw.connect(_draw_straps.bind(hanger, head + Vector2.DOWN * 14, reach))

	_hook = Art.piece(hanger, Art.PULLEY, Vector2(37, 33))
	_hook.position = head
	if await_rider:
		# Pivot at the top link, on the actual strap even on a narrow car.
		_lantern = Art.piece(hanger, Rect2(798, 10, 288, 610), Vector2(19, 40),
			preload("res://assets/generated/foregrounds/mine_beacons.webp"))
		_lantern.name = "BoardingLamp"
		_lantern.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_lantern.offset.y = _lantern.region_rect.size.y * 0.5
		_lantern.position = (head + Vector2.DOWN * 14).lerp(-reach, 0.45)

# Wait for static terrain and one-way decks to enter the physics space.
func _seat_stations() -> void:
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	for anchor: Marker2D in $LiftTrack.get_children():
		if anchor.has_node("UpperMount"): continue
		if not lower_headframe and anchor.position.y == maxf(0, travel_offset.y): continue
		var first := upper_station_offset if anchor.position.y == minf(0,travel_offset.y) else 0.0
		for dx: float in [first, 32, -32, 72, -72, 132, -132, 164, -164]:
			var at := anchor.global_position + Vector2.RIGHT * dx
			var ray := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 42, at + Vector2.DOWN * 64, 1, [get_rid()])
			var hit := get_world_2d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y > -0.5 or hit.collider is AnimatableBody2D: continue
			if hit.collider.is_in_group("fracture_ice"): continue
			var depth: float = hit.position.y - at.y
			# The axle is 22% below the cap in the painted terminal.
			var height := (102.0 + depth) / 0.78
			Art.place(anchor,"Headframe",Art.TOWER,Vector2(dx,depth+6),
				Vector2(height*0.71,height),Color("#cbd8e2"))
			Art.place(anchor,"StationSilk",Art.STREAMER,Vector2(dx+37,-78),
				Vector2(46,24),Color(1.45,0.95,0.8))
			if dx != 0:
				anchor.draw.connect(_draw_arm.bind(anchor, dx))
				anchor.queue_redraw()
			break

func _draw_arm(anchor: Node2D, dx: float) -> void:
	var hook := Vector2.UP * 96
	var cap := hook + Vector2.RIGHT * dx
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	var span := Rect2(minf(dx,0)-7,hook.y-6,absf(dx)+14,13)
	anchor.draw_texture_rect_region(Art.SHEET,span,Art.PLANK)
	anchor.draw_line(hook,cap+Vector2.DOWN*35,Color("#544945"),5,true)
	anchor.draw_line(hook,cap+Vector2.DOWN*35,Color("#907352"),2,true)

func _draw_rope(canvas: Node2D, a: Vector2, b: Vector2) -> void:
	canvas.draw_line(a, b, Color("#263040"), 4.5, true)
	var edge := (b - a).normalized().orthogonal()
	canvas.draw_line(a + edge, b + edge, Color("#b1a391"), 1.2, true)

func _draw_straps(canvas: Node2D, hook: Vector2, reach: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(hook, reach * side, Color("#32333e"), 3, true)
		canvas.draw_line(hook + Vector2.RIGHT, reach * side + Vector2.RIGHT, Color("#987e5e"), 1, true)
