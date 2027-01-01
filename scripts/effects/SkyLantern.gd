extends Node2D

# A paper balloon, pinched around the fire hoop. The side ribs turn
# with the wind, the wire basket lags behind the paper.
const LACQUER := Color("#992d25")
const INK := Color("#562039")
const GOLD := Color("#ffcf74")
const FLAME := Color("#ffffcc")
const BANDS := [Vector2(20,-39), Vector2(30,-31), Vector2(31,-21), Vector2(26,9), Vector2(15,29)]
const PAPER := [Color("#a93429"), Color("#e85824"), Color("#ff9830"), Color("#ffdb64"), Color("#ffae35")]
const Wash := preload("res://scripts/effects/ReflectedLight.gd")

var _clock := 0.0
var _fire := 0.0
var _lift := 0.0
var _tail := 0.0


func float_on(at: Vector2, t: float, fire: float, lift: float, size := 1.0) -> void:
	position = at
	scale = Vector2.ONE * size
	rotation = 0.061 * sin(t * 1.95) + 0.16 * lift
	_clock = t
	_fire = fire
	_lift = lift
	_tail = 4 * sin(3.5 * t) + lift * 7
	queue_redraw()


func _point(row: int, rib: int) -> Vector2:
	var v: Vector2 = BANDS[row]
	var angle := PI * (rib / 8.0 - 0.5)
	var phase := angle + cos(angle) * 0.17 * sin(_clock * 1.2)
	return Vector2(v.x * sin(phase), v.y + cos(phase) * (3.1 if row != 4 else 2.2))


func _draw() -> void:
	Wash.glow(self, Vector2.ZERO, Vector2(104, 113), Color(1, 0.42, 0.09, 0.29 + _fire * 0.39))
	for rib in 8:
		var rim := 0.27 * absf((rib - 3.5) / 3.5)
		for i in 4:
			var a := _point(i, rib)
			var b := _point(i, rib + 1)
			var c := _point(i + 1, rib + 1)
			var d := _point(i + 1, rib)
			var red: Color = PAPER[i].darkened(rim)
			var amber: Color = PAPER[i + 1].darkened(rim)
			draw_polygon(PackedVector2Array([a,b,c,d]), PackedColorArray([red,red,amber,amber]))
			draw_line(a, d, Color(0.51, 0.13, 0.09, 0.46), 0.82, true)
			if rib == 7:
				draw_line(b, c, LACQUER, 0.9, true)
			if i == 0 or i == 3:
				var edge := 0 if i == 0 else 4
				draw_line(_point(edge, rib), _point(edge, rib + 1), INK, 2.8, true)
				var bias := Vector2(0, 2.6 if i == 0 else -3.0)
				draw_line(_point(edge, rib) + bias, _point(edge, rib + 1) + bias, GOLD, 1.4, true)
	draw_set_transform(Vector2(0, -39), 0, Vector2(1, 0.14))
	draw_circle(Vector2.ZERO, 20, LACQUER, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	for side in [-1, 1]:
		var tie := Vector2(side * 16, 28)
		draw_line(tie, Vector2(_tail * 0.45, 43), INK, 1.3, true)
		var ribbon := PackedVector2Array([tie, tie + Vector2(_tail * 0.47, 12),
				tie + Vector2(_tail * 0.8, 23), tie + Vector2(_tail + side * 3, 27 - side * 5)])
		draw_polyline(ribbon, LACQUER, 2.5, true)
		draw_circle(tie, 2.1, GOLD, true, -1.0, true)
	var wick := Vector2(_tail * 0.45, 41)
	draw_line(wick - Vector2(5, 0), wick + Vector2(5, 0), INK, 3.7, true)
	Wash.glow(self, Vector2(0, 10), Vector2(27, 31), Color(1.0, 0.92, 0.42, 0.7 + _fire * 0.29))
	Wash.glow(self, wick, Vector2(21, 28), Color(1, 0.51, 0.06, 0.9))
	draw_line(wick, wick + Vector2(0, -6 + 1.7 * sin(13 * _clock)), FLAME, 3.3, true)
	if _lift > 0:
		for i in 15:
			var t := fposmod(_clock * 1.12 + i * 0.217, 1)
			var p := wick + Vector2(28 * sin(t * 4.3 + i) * t - 6 * t, 102 * t)
			draw_line(p, p + Vector2(0, 3.2), Color(GOLD, sin(t * PI) * _lift), 1.5, true)
