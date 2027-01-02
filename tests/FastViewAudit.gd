extends "res://tests/SkiTraversalAudit.gd"

const Rider := preload("res://scripts/player/Player.gd")
const SPRAY := preload("res://assets/generated/effects/ski_spray_effect.png")
const FAST := 570.0

var hill
var rider: Rider
var camera: Camera2D
var way := 0
var last_pose := Vector2.INF
var last_scroll := 0.0
var steps: Array[float] = []
var peak_lag := 0.0
var peak_dy := 0.0
var scroll_error := 0.0
var peak_spray := 0
var longest_draw := 0.0
var steady_lens := true
var slow_follow := true


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_priority = 100 # Read the displayed pose after Camera2D scrolls.
	_run.call_deferred()


func _run() -> void:
	TrailOptions.values.titles = false
	hill = preload("res://scenes/maps/TestMap.tscn").instantiate()
	hill.area_title = ""
	get_tree().root.add_child(hill)
	get_tree().current_scene = hill
	rider = hill.get_node("Player")
	camera = rider.get_node("Camera2D")
	await _frames(8)
	_expect(not GameManager.developer_mode_enabled and rider.max_ski_speed == 580.0, "ordinary starting skis")
	await _descend(1, Vector2(1724, 380), KEY_D)
	await _descend(-1, Vector2(1631, 378), KEY_A)
	await _see_guard()
	get_tree().current_scene = self
	hill.queue_free()
	await _frames(4)
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("FAST_VIEW_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _descend(direction: int, crest: Vector2, key: Key) -> void:
	var label := "east: " if direction > 0 else "west: "
	_key(KEY_S, true)
	rider.travel_rescue_passage(crest)
	hill._refresh_room_membership()
	camera.reset_smoothing()
	camera.force_update_scroll()
	await _frames(40)
	_expect(rider.is_on_floor() and is_zero_approx(rider.velocity.x), label + "start at rest on the ridge")
	steps.clear()
	last_pose = Vector2.INF
	peak_lag = 0.0
	peak_dy = 0.0
	scroll_error = 0.0
	peak_spray = 0
	longest_draw = 0.0
	steady_lens = true
	slow_follow = true
	way = direction
	_key(KEY_S, false)
	_key(key, true)
	var ticks := 0
	var poses := {}
	for tick in 142:
		await get_tree().physics_frame
		if rider.velocity.x * way >= FAST:
			ticks += 1
			if rider._current_anim_name == "ski" and rider.sprite.is_visible_in_tree():
				poses[rider.sprite.frame] = true
	_key(key, false)
	_key(KEY_S, true)
	await _frames(90)
	_key(KEY_S, false)
	way = 0
	_expect(ticks >= 44 and poses.size() >= 9, label + "sustain a fast run with a full stride")
	_expect(steady_lens and slow_follow, label + "room framing and low-speed response")
	_expect(is_zero_approx(rider.velocity.x) and absf(rider.position.x - camera.get_screen_center_position().x) < 1.0,
			label + "brake and settle")
	_expect(steps.size() >= 5, label + "too few consecutive fast draws")
	if steps.is_empty():
		return
	steps.sort()
	var p95 := steps[floori(0.95 * steps.size())]
	print("FAST_VIEW ", label, "ticks=", ticks, " poses=", poses.size(), " pairs=", steps.size(),
			" lag_px=", peak_lag, " dx95_px=", p95, " dx_max_px=", steps.back(),
			" dy_max_px=", peak_dy, " scroll_error=", scroll_error, " plumes=", peak_spray)
	_expect(peak_lag > 10.0 and peak_lag < 85.0, label + "follow without snapping or lagging a full rider width")
	_expect(p95 < 1.0 + 36.0 * longest_draw and steps.back() < 6.0, label + "no alternating jumps at cruise")
	_expect(peak_dy < 12.0, label + "no vertical snap across the lip")
	_expect(scroll_error < 0.30, label + "the slope scrolls on every draw, including between physics ticks")
	_expect(peak_spray >= 2 and peak_spray <= 5, label + "visible but short-lived powder wake")


# Keep the target and its cue in the same frame on the actual approach.
func _see_guard() -> void:
	const Lesson := preload("res://scripts/ui/FirstBladeLesson.gd")
	var lesson: Lesson
	for child in hill.get_children():
		if child is Lesson:
			lesson = child
	var enemy: CharacterBody2D = hill.get_node("Enemy5")
	_key(KEY_S, true)
	rider.travel_rescue_passage(Vector2(1724, 380))
	hill._refresh_room_membership()
	camera.reset_smoothing()
	camera.force_update_scroll()
	await _frames(40)
	_key(KEY_S, false)
	_key(KEY_D, true)
	var visible_at_cue := false
	for n in 250:
		await get_tree().physics_frame
		if is_instance_valid(lesson) and lesson._action == "brake":
			var at := enemy.get_global_transform_with_canvas().origin
			var screen := get_viewport().get_visible_rect()
			print("GUARD_CUE ", at, " ahead ", camera.position.x, " speed ", rider.velocity.x)
			visible_at_cue = screen.grow(-18).has_point(at) and rider.velocity.x > 210.0
			break
	_key(KEY_D, false)
	_expect(visible_at_cue, "see the approaching guard when the first brake cue appears")


func _process(delta: float) -> void:
	if way == 0:
		return
	steady_lens = steady_lens and camera.is_current() and camera.zoom == Vector2(1.5, 1.5) \
			and is_zero_approx(camera.position.y) and camera.offset == Vector2(0, -16)
	if way > 0 and rider.position.x > 1610.0 and rider.position.x < 3770.0:
		steady_lens = steady_lens and camera.position.x >= 0 and camera.position.x <= 132.0
	else:
		steady_lens = steady_lens and is_zero_approx(camera.position.x)
	if absf(rider.velocity.x) <= 210.0:
		slow_follow = slow_follow and camera.position_smoothing_speed == 6.5
	if rider.velocity.x * way < FAST:
		last_pose = Vector2.INF
		return
	longest_draw = maxf(longest_draw, delta)
	var pose := rider.sprite.get_global_transform_with_canvas().origin
	var scroll := camera.get_screen_center_position().x
	if last_pose.is_finite():
		steps.append(absf(pose.x - last_pose.x))
		peak_dy = maxf(peak_dy, absf(pose.y - last_pose.y))
		# A stationary pose can hide duplicated frames if the whole view stops with it.
		var expected := rider.velocity.x * delta
		scroll_error = maxf(scroll_error, absf((scroll - last_scroll) / expected - 1.0))
	last_pose = pose
	last_scroll = scroll
	var lag := (rider.global_position.x - scroll) * camera.zoom.x
	peak_lag = maxf(peak_lag, absf(lag))
	var plumes := 0
	for child in hill.get_children():
		if child is Sprite2D and child.texture == SPRAY and child.is_visible_in_tree() and child.modulate.a > 0.0:
			plumes += 1
	peak_spray = maxi(peak_spray, plumes)
