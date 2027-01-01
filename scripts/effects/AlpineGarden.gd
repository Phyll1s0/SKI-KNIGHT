extends Node2D

# Each root carries a dried stamen and a living one. The bulbs keep
# their registration in the snow while the heads rise in the wind.
const Sheet := preload("res://assets/generated/foregrounds/alpine_bloom.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const DRY := [Rect2(59, 12, 408, 457), Rect2(559, 35, 397, 431), Rect2(1060, 12, 384, 461)]
const LIVE := [Rect2(33, 488, 438, 515), Rect2(509, 488, 485, 515), Rect2(1042, 488, 431, 515)]
const PINS := [282, 764, 1231, 257, 748, 1232]
const SUN := [Color("#ffc545"), Color("#ff5736"), Color("#7be8ff")]

var root := Vector2.ZERO
var tint: Color
var _plants: Array[Vector2] = []
var _sizes: Array[float] = []
var _clock := 0.0
var _kind := 0
var _way := 1
var _wave := -1.0
var _span := 0.0


func plant(snow: PackedVector2Array, x: float, kind: int, length: float, height: float, count: int) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root = Land.foot(snow, x)
	position = root
	_span = length * 0.5
	_kind = kind
	tint = SUN[kind]
	for i in count:
		var t := float(i) / (count - 1)
		var off := (t - 0.5) * length
		if i != (count >> 1):
			off += 12.0 * sin(i * 1.7)
		_plants.append(Land.foot(snow, x + off) - root + Vector2.DOWN * 4)
		var h := 0.30 + 0.16 * cos(i * 2.07) + 0.10 * sin(i * 0.9)
		_sizes.append(height * (1.0 if i == (count >> 1) else h + 0.13 * sin(t * PI)))


func flower(way: int, settled := false) -> void:
	_way = way
	_wave = 4.0 if settled else 0.0


func sway(dt: float, x: float) -> void:
	_clock = fposmod(_clock + dt, TAU * 9)
	if _wave >= 0:
		_wave = minf(4.0, _wave + dt)
	visible = absf(x - root.x) < _span + 990
	if visible:
		queue_redraw()


func _draw() -> void:
	for i in _plants.size():
		var at := _plants[i]
		var h := _sizes[i]
		var delay := absf(at.x) / (1590.0 if at.x * _way > 0 else 810.0)
		var opening := smoothstep(0, 0.32, _wave - delay)
		var fall := sin(opening * PI)
		var sway_angle := sin(_clock * 2.0 + i * 0.87) * 0.056 + cos(i * 3.0) * 0.09
		var face := -1 if i % 3 == 0 else 1
		if opening < 1:
			_draw_stalk(at, h * (0.76 - fall * 0.17), face, sway_angle, 1 - opening, false)
		if opening > 0:
			_draw_stalk(at, h * (0.73 + 0.27 * opening + 0.21 * fall), face,
					sway_angle + fall * _way * 0.20, opening, true)
		if i % 2 or h < 58:
			continue
		var eye := at - Vector2(0, h * (0.55 + opening * 0.2))
		var beat := 0.5 + 0.32 * sin(_clock * 3 + i)
		Wash.glow(self, eye, Vector2.ONE * h * (0.64 + fall), Color(tint, 0.55 * beat + 0.38 * fall))
		for j in 4:
			var t := fposmod(_clock * 0.61 + 0.23 * j + i * 0.7, 1.0)
			var p := eye + Vector2(17 * sin(i + j + t * 5) + 36 * t * _way, 13 - t * h)
			draw_circle(p, 2.1 + 1.3 * fall, Color(tint.lightened(0.5), sin(t * PI)))
	if _wave >= 0 and _wave < 2.2:
		_shower()


func _draw_stalk(at: Vector2, h: float, face: int, angle: float, opacity: float, alive: bool) -> void:
	var src: Rect2 = LIVE[_kind] if alive else DRY[_kind]
	var shift := Vector2(src.position.x - PINS[_kind + (3 if alive else 0)], -src.size.y + 12)
	draw_set_transform(at, angle, Vector2(face, 1) * h / src.size.y)
	draw_texture_rect_region(Sheet, Rect2(shift, src.size), src, Color(1, 1, 1, opacity))
	draw_set_transform(Vector2.ZERO)


func _shower() -> void:
	var small := _span < 120
	for i in (13 if small else 50):
		var t := (_wave - (i % 9) * 0.043) / (1.12 + (i % 7) * 0.10)
		if t <= 0 or t >= 1:
			continue
		var reach := (84 + 29 * (i % 7)) if small else (239 + 76 * (i % 8))
		var at := Vector2((t * reach - 97 * sin(i)) * _way, -74 - sin(t * PI) * (91 + 19 * (i % 9)))
		if small:
			at.y *= 0.53
		var out := Vector2.from_angle(t * 8 + i) * ((3 if small else 5) + i % 3)
		var vein := out.orthogonal() * (0.14 + 0.28 * absf(cos(i + 11 * t)))
		var tinting := tint.lightened(0.21 * (i % 4))
		var petal := PackedVector2Array([at - out, at - vein, at + 0.66 * out - 0.77 * vein, at + out,
				at + 0.63 * out + 0.73 * vein, at + vein])
		draw_colored_polygon(petal, Color(tinting, sin(PI * t)))
		draw_line(at - out, at + out * 0.7, Color(Color.WHITE, sin(PI * t) * 0.65), 1.2, true)
