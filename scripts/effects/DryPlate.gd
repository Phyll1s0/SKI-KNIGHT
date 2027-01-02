extends Node2D

# A live preview on the ground glass until the shutter closes. Retain
# just the registered skier cell; no extra actor or offscreen viewport.
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Skis := preload("res://scripts/player/TwinSkis.gd")
const Glass := preload("res://assets/generated/foregrounds/winter_exposure.png")
const GOLD := Color("#ffcb6b")
const CYAN := Color("#8de8ff")
const INK := Color("#301e32")
const SIZE := Vector2(246, 164)
var _frame := Sprite2D.new()
var _print := Node2D.new()
var _seal: Sprite2D
var _center := Vector2.ZERO
var _roof := 0.0
var _photo: Texture2D
var _clip := Rect2()
var _left := false
var _hold := false
var _delay := 0.0
var _jump := false
var _step := Vector2.ZERO
var _heat := 0.0
var _preview := 0.0
var _clock := 0.0
var _flash := 0.0
var _width := 0.0
var _next := false


func mount(level: float) -> void:
	_roof = level
	_center.y = level + 170
	add_child(_frame)
	_frame.texture = Glass
	_frame.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_frame.position = _center
	_frame.scale = SIZE / Glass.get_size()
	add_child(_print)
	_print.draw.connect(_draw_portrait)
	_seal = Art.mount(_print, "afterlight_post", _center + Vector2(85, 79), 39)
	_seal.rotation = 0.18


func release() -> void:
	_hold = false
	_flash = 0.0


func _read(body: Sprite2D) -> void:
	_photo = body.texture
	_left = body.flip_h
	var size := body.get_rect().size
	_clip = Rect2(Vector2(body.frame_coords) * size, size)


func catch_pose(body: Sprite2D, jump := false) -> void:
	# Wait for the painted brake or airborne cell, not the ski pose
	# still showing on the first tick of a press.
	_jump = jump
	_delay = 0.15 if jump else 0.067
	_read(body)
	_hold = true
	_flash = 1.0


func show_pose(body: Sprite2D, dx: float, rise: float, reach: float, dt: float,
		active: bool, second: bool, postmark: bool) -> void:
	_clock = fposmod(_clock + dt, TAU * 5)
	_flash = maxf(0, _flash - 2.55 * dt)
	_width = reach
	_next = second
	_seal.visible = postmark and _hold
	var target := 1.0 if _hold or second else 0.0
	if active:
		target = maxf(target, 1.0 - smoothstep(reach * 0.67, reach + 215, absf(dx)))
	_heat = move_toward(_heat, target, 6 * dt)
	_frame.modulate = Color("#6c809c").lerp(Color.WHITE, _heat)
	if not _hold:
		if active:
			_read(body)
			_step = Vector2(39 * clampf(dx / reach, -1, 1), -24 * smoothstep(0, 168, rise))
		_preview = move_toward(_preview, float(active) * (1.0 - smoothstep(reach, reach + 98, absf(dx))), dt * 9)
	else:
		if _delay > 0:
			_delay -= dt
			_read(body)
		_step = _step.move_toward(Vector2.UP * 17 if _jump else Vector2.ZERO, dt * 182)
		_preview = 1.0
	_print.queue_redraw()
	queue_redraw()


func _draw() -> void:
	for side in [-1, 1]:
		var pin := _center + Vector2(side * 97, -73)
		var joint := Vector2(pin.x + side * 7, _roof + 59)
		draw_line(joint, pin, Color("#32212d"), 4.0, true)
		draw_line(joint, pin, Color("#b9764b"), 1.5, true)
		draw_circle(joint, 6, Color("#302539"), true, -1, true)
		draw_arc(joint, 4.3, 0, TAU, 20, Color("#ad7947"), 2.2, true)
		draw_circle(joint + Vector2(-1, -2), 1.6, Color("#f3d893"), true, -1, true)
	var color := CYAN if _next else GOLD
	Glow.glow(self, _center, Vector2(199, 137), Color(color, _heat * 0.36))
	var pulse := 0.77 + 0.16 * sin(4 * _clock)
	Glow.glow(self, Vector2.ZERO, Vector2(_width, 25), Color(color, pulse * _heat * 0.73))
	if _heat > 0:
		for i in 13:
			var t := fposmod(_clock * 0.4 + float(i) / 13.0, 1)
			var spot := Vector2(_width * sin(i * 8.2) * (0.81 - t * 0.54), -t * 77)
			draw_circle(spot, 1.8, Color(color, sin(t * PI) * _heat), true, -1, true)


func _draw_portrait() -> void:
	if _photo and _preview > 0:
		var side := -1 if _left else 1
		var foot := _center + Vector2(0, 43) + _step
		var opacity := _preview * (0.98 if _hold else 0.78)
		_print.draw_set_transform(foot, 0.0, Vector2(side, 1) * 0.39)
		var rect := Rect2(Vector2(-_clip.size.x * 0.5, -Skis.CONTACT_ROW), _clip.size)
		_print.draw_texture_rect_region(_photo, rect, _clip, Color(0.29, 0.18, 0.27, opacity))
		_print.draw_polyline(PackedVector2Array([Vector2(-92, -5), Vector2(-84, 0),
				Vector2(80, 0), Vector2(96, -9)]), Color(INK, opacity), 7.0, true)
		_print.draw_set_transform(Vector2.ZERO)
	for side in [-1, 1]:
		var lamp := _center + Vector2(side * 104, 0)
		Glow.glow(_print, lamp, Vector2.ONE * 35, Color(CYAN if _next else GOLD, _heat * 0.9))
	if _flash > 0:
		Glow.glow(_print, _center, Vector2(166, 122), Color("#fff4ce", _flash * 0.92))
