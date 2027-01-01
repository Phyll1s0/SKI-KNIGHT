extends Node2D

# The loose spool turns on its own spindle. The lit glass projects the
# actual cel on the hanging print, with a short ghost of the next move.
const SHEET := preload("res://assets/generated/foregrounds/moon_cinema.png")
const BOX := Rect2(125, 2, 687, 633)
const REEL := Rect2(875, 51, 543, 544)
const SLEIGH := Rect2(2, 648, 1532, 366)
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Skis := preload("res://scripts/player/TwinSkis.gd")
const Rider := preload("res://scripts/player/RiderVisuals.gd")
const BLUE := Color("#8eeeff")
const GOLD := Color("#ffce68")
enum { GLIDE, LEAP, SWING }

var _reel: Sprite2D
var _slide: Texture2D
var _left: bool
var _pose := 0
var _move := GLIDE
var _clock := 0.0
var _warm := 0.0
var _glow := 0.0
var _iris: Vector2
var _lower: Vector2
var _touch := 0.0
var _near := 0.0
var _reach: float
var _floor := PackedVector2Array()


static func cut(host: Node2D, area: Rect2, pin: Vector2, at: Vector2, width: float) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_rect = area
	art.region_filter_clip_enabled = true
	art.centered = false
	art.offset = area.position - pin
	art.position = at
	art.scale = Vector2.ONE * width / area.size.x
	host.add_child(art)
	return art


func mount(base: Vector2, grade: float, ground: Vector2, floor_points: PackedVector2Array,
		width: float, move: int, pose: Dictionary, won: bool) -> void:
	_lower = ground
	_floor = floor_points
	_reach = width
	var camera := cut(self, BOX, Vector2(396, 622), base + Vector2.DOWN * 2, 124.0)
	camera.rotation = grade
	_iris = camera.transform * Vector2(380, -307)
	_reel = cut(camera, REEL, Vector2(1146, 324), Vector2(-119, -478), 274)
	_move = move
	_warm = float(won)
	if not pose.is_empty():
		_left = pose.left
		_pose = pose.frame
		_slide = load(Rider.DAWN if pose.dawn else Rider.FROST)
	else:
		camera.modulate = Color("#969ec4")


func strike() -> void:
	_glow = 1.0


func turn(dt: float, foot: Vector2, won: bool, lamp: bool) -> void:
	visible = absf(foot.x) < 1330
	if not visible:
		return
	_clock += dt
	_near = 1.0 - smoothstep(_reach, 726, absf(foot.x))
	_touch = move_toward(_touch, 1.0 if lamp else 0.0, dt * 4.0)
	_warm = move_toward(_warm, float(won), dt * 2.5)
	_glow = maxf(0, _glow - dt * 1.39)
	if _slide:
		_reel.rotation += dt * (0.32 + _near * 1.49 + 4.0 * _glow)
	queue_redraw()


func _draw() -> void:
	if not _slide:
		return
	var tint := BLUE.lerp(GOLD, _warm)
	var gain := 0.29 + _near * 0.49 + _glow * 0.21
	var t := fposmod(_clock * 0.68, 1.0)
	var way := -1.0 if _left else 1.0
	var pass_by := 1.0 - smoothstep(0.29, 0.49, absf(t - 0.5))
	var sole := Vector2((t - 0.5) * 102 * way, -82)
	if _move == LEAP:
		sole.y -= 96 * sin(PI * t)
	elif _move == SWING:
		sole.x *= 0.4
	var middle := sole + Vector2.UP * 37
	var normal := (_iris - middle).orthogonal().normalized() * 79
	draw_polygon(PackedVector2Array([_iris, middle + normal, middle - normal]),
			PackedColorArray([Color(tint, gain * 0.39), Color(tint, 0.025), Color(tint, 0.025)]))
	Glow.glow(self, _iris, Vector2.ONE * 83, Color(tint, gain))
	Glow.glow(self, middle, Vector2(189, 152), Color(tint, gain * 0.45))
	var lower := _lower + Vector2.UP * 6
	Glow.glow(self, lower, Vector2(181, 51), Color(tint, _near * 0.51))
	for i in 14:
		var u := fposmod(0.59 * _clock + i * 0.08, 1.0)
		var p := lower.lerp(Vector2.ZERO, u) + Vector2(sin(4.23 * i) * 40, 0)
		draw_circle(p, 1.85, Color(tint, _near * sin(u * PI)))
	draw_polyline(_floor, Color(tint, gain * 0.79), 3.35, true)
	if _glow > 0.0:
		draw_arc(middle, 28 + 144 * (1 - _glow), 0, TAU, 68, Color(tint, 0.76 * _glow), 3.0, true)
	var light := (0.46 + 0.52 * pass_by) * minf(1.0, gain + _touch * 0.37)
	var size := _slide.get_size() / Vector2(12, 7)
	var clip := Rect2(Vector2(_pose % 12, floori(_pose / 12.0)) * size, size)
	draw_set_transform(sole, 0, Vector2(way, 1) * 0.60)
	draw_texture_rect_region(_slide, Rect2(Vector2(-size.x * 0.5, -Skis.CONTACT_ROW), size),
			clip, Color(tint, light))
	draw_polyline(PackedVector2Array([Vector2(-74, -3), Vector2(-67, 0), Vector2(62, 0),
			Vector2(77, -3), Vector2(87, -12)]), Color(tint, light), 5.4, true)
	if _move == SWING:
		if preload("res://scripts/player/RiderVfx.gd").blade_tip(_pose) != Vector2.ZERO:
			preload("res://scripts/effects/SkiPrint.gd").glint(self, _pose, light * (0.54 + 0.46 * pass_by))
		else:
			draw_arc(Vector2(3, -77), 113, -1.3, 0.68, 17, Color(Color.WHITE, pass_by * light), 7.0, true)
	draw_set_transform(Vector2.ZERO)
