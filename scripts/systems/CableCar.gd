extends AnimatableBody2D
# 缆车 — 在两点之间缓起缓停，speed 表示全程的平均速度
# travel_offset: 相对起始位置的终点偏移（通常为水平方向）
# 玩家站在平台上时，move_and_slide 自动继承平台速度

const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const BACK := "再按返程"
const SUMMIT := "summit_cable_winch_started"
const DRUM := "ice_cave_drum_coupled"
const WHEEL_RADIUS := 23.0

@export var travel_offset: Vector2 = Vector2(400.0, 0.0)
@export var speed: float = 110.0       # 像素 / 秒
@export var wait_time: float = 1.6     # 到达端点后停留秒数
@export var activation_flag: String = ""
@export var pass_from_below := false
@export var first_boarding_time := 0.0
@export var await_rider := false
@export var two_way_call := false
@export var relay_lamp := false
@export var upper_station_offset := 0.0
@export var lower_station_offset := 0.0
@export var lower_headframe := true
@export var postal_hoist := false
@export var shore_winch := false
var wait_for_release := false
var wait_for_exit := false
var arrival_lesson: Lesson
var _arrived := false
var _boarded := 0.0
var _elapsed := 0.0
var _recalled := false
var _hook: Sprite2D
var _lantern: Sprite2D
var _spill: PointLight2D
var observatory_rail := false
var _wheel: Sprite2D
var _shaft: Node2D
var _axle: Vector2
var _mooring: Sprite2D
var _dock_light: PointLight2D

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
	_build_rig()
	_apply_active_visual()

func _physics_process(delta: float) -> void:
	if not _stations_seated:
		_seat_stations()
		_stations_seated = true
	if not _active:
		return
	if _arrived:
		# An arriving passenger is not another call. Leave the car, jump,
		# or make a fresh brake press to ask for the return journey.
		var passenger := get_tree().get_first_node_in_group("player") as CharacterBody2D
		if not is_instance_valid(passenger) or not _on_deck(passenger):
			_arrived = false
		elif Input.is_action_just_pressed("brake"):
			_arrived = false
			if arrival_lesson:
				arrival_lesson.learned(BACK)
		elif arrival_lesson and _wait <= wait_time - 0.55:
			arrival_lesson.suggest(self, "brake", BACK)
	if _wait > 0.0:
		_wait -= delta
		return
	if _arrived:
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
	if _wheel:
		_wheel.rotation = (_start.y - next.y) / WHEEL_RADIUS
	else:
		_hook.rotation = _dir * signf(t - 0.5) * impulse * 0.09
	if _lantern:
		_lantern.rotation = -_hook.rotation * 0.78
	global_position = next
	if _shaft:
		_shaft.queue_redraw()
	if _elapsed >= duration:
		_arrived = wait_for_exit and not _recalled
		_wait = minf(wait_time,0.18) if _recalled else wait_time
		_recalled = false
		_dir *= -1.0
		_elapsed = 0.0
		_boarded = 0.0
		if _lantern:
			_lantern.self_modulate = Color("#acbdca")

func _on_deck(rider: CharacterBody2D) -> bool:
	var offset := rider.global_position - global_position
	var half_deck: Vector2 = $Col.shape.size * $Col.global_scale.abs() * 0.5
	return rider.is_on_floor() and absf(offset.x) < half_deck.x - 4.0 \
		and absf(offset.y + half_deck.y + 24.0) < 7.0

func _ready_to_depart(rider: CharacterBody2D, delta: float) -> bool:
	var aboard := _on_deck(rider) and absf(rider.velocity.x) < 85.0
	# The spillway buffer can stop the skis while the rider still holds
	# forward. Don't carry that input over the low rail as the deck rises.
	if wait_for_release and not Input.is_action_pressed("brake"):
		aboard = aboard and is_zero_approx(Input.get_axis("move_left", "move_right"))
	_boarded = _boarded + delta if aboard else 0.0
	# At the downhill stop the tail of a stationary ski can still
	# overlap the cliff. Bring it just inside the cable before release.
	if _boarded > 0.07 and travel_offset.y * _dir > absf(travel_offset.x) \
			and (Input.is_action_pressed("brake") or is_zero_approx(Input.get_axis("move_left", "move_right"))):
		var seat: float = $Col.shape.size.x * absf($Col.global_scale.x) * 0.31
		var offset := rider.global_position.x - global_position.x
		if absf(offset) > seat:
			var tuck := minf(absf(offset) - seat, 170.0 * delta)
			rider.move_and_collide(Vector2.LEFT * signf(offset) * tuck)
	_lantern.self_modulate = Color("#acbdca").lerp(Color(1.6,1.3,0.84),clampf(_boarded/0.32,0,1))
	return _boarded >= 0.32

func is_active() -> bool:
	return _active

func hoist_head() -> Vector2:
	return _shaft.to_global(_axle)

func survey_track() -> PackedVector2Array:
	return PackedVector2Array([_start, _end])

func _on_story_flag_changed(flag_name: String, value: bool) -> void:
	if flag_name == activation_flag and value != _active:
		_active = value
		_wait = first_boarding_time
		_apply_active_visual()

func _apply_active_visual() -> void:
	if postal_hoist or activation_flag in [SUMMIT, DRUM] or relay_lamp:
		# A stopped lift is still a solid object. Only the lamp goes out.
		modulate = Color.WHITE if _active else Color("#93a1b8")
		if _spill:
			_spill.enabled = _active
			(_lantern as Hardware).set_lit(_active)
			if _mooring:
				_mooring.material = _lantern.material
				_dock_light.enabled = _active
		return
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
	if observatory_rail:
		_build_rail(track)
		return
	var head := Vector2.UP * height
	var span := _end - _start
	# Only through cableways keep a fixed line below the moving deck.
	# The mail hoists start at opposite ends of the same kind of shaft.
	if postal_hoist or shore_winch or activation_flag == SUMMIT or (has_node("UpperMount") and is_zero_approx(span.x)):
		_shaft = track
		_axle = head + (span if span.y < 0 else Vector2.ZERO)
		track.draw.connect(_draw_hoist)
	else:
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
			if activation_flag == DRUM:
				Lantern.spill(mount, Vector2(914, 375), Vector2(121, 116), Lantern.AMBER, 0.34)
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
	if postal_hoist:
		# The skier can pass up through the planks from the lower road.
		$Visual.z_index = -1
		hanger.z_index = -2
	elif activation_flag == SUMMIT:
		$Visual.z_index = -3
		hanger.z_index = -3
	if postal_hoist or await_rider or relay_lamp:
		# Pivot at the top link, on the actual strap even on a narrow car.
		if postal_hoist or activation_flag in [SUMMIT, DRUM] or relay_lamp:
			var pendant := Hardware.new()
			pendant.part = Hardware.Part.PENDANT
			hanger.add_child(pendant)
			Lantern.fit(pendant, Lantern.PENDANT, 42, Vector2(158, 10))
			_lantern = pendant
			_spill = Lantern.spill(pendant, Lantern.glass(pendant), Vector2(106, 86), Lantern.AMBER, 0.52)
		else:
			_lantern = Art.piece(hanger, Rect2(798, 10, 288, 610), Vector2(19, 40),
				preload("res://assets/generated/foregrounds/mine_beacons.webp"))
			_lantern.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_lantern.offset.y = _lantern.region_rect.size.y * 0.5
		_lantern.name = "BoardingLamp"
		_lantern.position = (head + Vector2.DOWN * 14).lerp(-reach, 0.45)

# The crown lifts travel along fixed brass rails, not a suspended cable.
# Keep the axle in world space and the snow on the moving collision edge.
func _build_rail(track: Node2D) -> void:
	const SHEET := preload("res://assets/generated/foregrounds/astral_hoist.webp")
	const Art := preload("res://scripts/systems/TrailEdges.gd")
	_stations_seated = true
	track.z_index = -5
	var cap := travel_offset.y - 168.0
	var column := Art.piece(track, Rect2(84, 0, 195, 1024), Vector2(122, 624), SHEET)
	column.name = "Rail"
	column.position = Vector2(-6.5, cap + 312)
	column.self_modulate = Color("#c3cbdf")
	_wheel = Art.piece(track, Rect2(640, 63, 574, 574), Vector2.ONE * (WHEEL_RADIUS * 574 / 279), SHEET)
	_wheel.name = "Capstan"
	_wheel.position = Vector2(0, cap + 126)
	var deck := $Visual as Sprite2D
	deck.texture = SHEET
	deck.region_rect = Rect2(334, 792, 1181, 143)
	deck.centered = false
	deck.offset = Vector2(-590, -11)
	deck.scale = Vector2($Col.shape.size.x / 1157.0, 0.245)
	deck.position = Vector2.UP * $Col.shape.size.y * 0.5
	deck.z_index = -2
	for sprite in [column, _wheel, deck]:
		sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# Wait for static terrain and one-way decks to enter the physics space.
func _seat_stations() -> void:
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	for anchor: Marker2D in $LiftTrack.get_children():
		if anchor.has_node("UpperMount"): continue
		if not lower_headframe and anchor.position.y == maxf(0, travel_offset.y): continue
		var upper := anchor.position.y == minf(0,travel_offset.y)
		var first := upper_station_offset if upper else lower_station_offset
		if activation_flag == SUMMIT:
			first = maxf(132, first) if upper else 71.0
		var probes := [first, 32, -32, 72, -72, 132, -132, 164, -164]
		if activation_flag == SUMMIT and upper:
			probes = [first, 144, 132, 164]
		for dx: float in probes:
			var at := anchor.global_position + Vector2.RIGHT * dx
			var ray := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 42, at + Vector2.DOWN * 64, 1, [get_rid()])
			var hit := get_world_2d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y > -0.5 or hit.collider is AnimatableBody2D: continue
			if hit.collider.is_in_group("fracture_ice"): continue
			var depth: float = hit.position.y - at.y
			if activation_flag == SUMMIT or (shore_winch and upper and dx > 0.0):
				_fit_return_stop(anchor, dx, depth, upper)
				break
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

func _fit_return_stop(anchor: Node2D, dx: float, depth: float, upper: bool) -> void:
	const Stop := preload("res://assets/generated/foregrounds/home_windlass.webp")
	const Art := preload("res://scripts/systems/TrailEdges.gd")
	# Set the crane pivot on the final hook position. Its plinth sits
	# further inland on the real upper bank, even where that bank slopes.
	if upper:
		var cut := Rect2(5, 4, 1243, 790)
		var scale_to_bank := Vector2(dx / 974.0, (96.0 + depth + 7.0) / 548.0)
		var arm := Art.piece(anchor, cut, cut.size * scale_to_bank, Stop)
		arm.name = "Windlass"
		arm.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		arm.position.y = -96.0
		arm.centered = false
		arm.offset = cut.position - Vector2(68, 238)
	else:
		_mooring = Art.piece(anchor, Rect2(250, 911, 736, 339), Vector2(94, 43), Stop)
		_mooring.name = "Mooring"
		_mooring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_mooring.position = Vector2(dx, depth - 13)
		_dock_light = Lantern.spill(anchor, _mooring.position + Vector2(-38, -4), Vector2(91, 56), Lantern.AMBER, 0.36)
		_apply_active_visual()

func _draw_arm(anchor: Node2D, dx: float) -> void:
	var hook := Vector2.UP * 96
	var cap := hook + Vector2.RIGHT * dx
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	var span := Rect2(minf(dx,0)-7,hook.y-6,absf(dx)+14,13)
	anchor.draw_texture_rect_region(Art.SHEET,span,Art.PLANK)
	anchor.draw_line(hook,cap+Vector2.DOWN*35,Color("#544945"),5,true)
	anchor.draw_line(hook,cap+Vector2.DOWN*35,Color("#907352"),2,true)

func _draw_hoist() -> void:
	var hook := _shaft.to_local(_hook.global_position)
	if hook.y > _axle.y + 1.0:
		_draw_rope(_shaft, _axle, hook)

func _draw_rope(canvas: Node2D, a: Vector2, b: Vector2) -> void:
	canvas.draw_line(a, b, Color("#263040"), 4.5, true)
	var edge := (b - a).normalized().orthogonal()
	canvas.draw_line(a + edge, b + edge, Color("#b1a391"), 1.2, true)

func _draw_straps(canvas: Node2D, hook: Vector2, reach: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(hook, reach * side, Color("#32333e"), 3, true)
		canvas.draw_line(hook + Vector2.RIGHT, reach * side + Vector2.RIGHT, Color("#987e5e"), 1, true)
