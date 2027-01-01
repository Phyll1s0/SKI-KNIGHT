extends Node2D

const WOOL := preload("res://assets/generated/foregrounds/story_brocade.png")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const EDGE := Color("ffc673")
const DARK := Color("472630")
const SHAFT := Color("995537")
const WIDTH := 235.0
const HEIGHT := 216.0
const COLS := 14
const ROWS := 17
const RULER := COLS + 1
const CELL := 627.0

var _design: int
var _feet: PackedVector2Array
var _joints := PackedVector2Array()
var _stitches := PackedInt32Array()
var _dye := PackedColorArray()
var _yarn := PackedVector2Array()
var _clock := 0.0
var _open := 0.0
var _hue := 0.0
var _burn := 0.0
var _motion := 0.0


func hang(animal: int, feet: PackedVector2Array, tension: float) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_design = animal
	_feet = feet
	_open = tension
	for i in ROWS + 1:
		for j in COLS + 1:
			_joints.append(Vector2.ZERO)
			_dye.append(Color.WHITE)
			_yarn.append(Vector2.ZERO)
			if i == 0 or j == 0:
				continue
			var k := i * RULER + j
			_stitches.append_array([k-RULER-1, k-1, k, k-RULER-1, k, k-RULER])
	_clock = animal * 0.77


func pull(dt: float, length: float, colour: float, wind: float, shine: float) -> void:
	_clock = fposmod(_clock + dt, 120)
	_open = move_toward(_open, length, dt * 1.69)
	_hue = move_toward(_hue, colour, dt * 2.1)
	_motion = move_toward(_motion, wind, 3.7 * dt)
	_burn = move_toward(_burn, shine, 2.95 * dt)
	queue_redraw()


func _draw() -> void:
	# Two anchored uprights. No horizontal white edge that could be
	# mistaken for an ice shelf. The hanging row pays out from the roll.
	var rod := WIDTH / 2 + 34
	for i in 2:
		var side := i * 2 - 1
		var head := Vector2(rod * side, -14)
		var line := Vector2(rod * side, 6)
		draw_line(_feet[i], head, DARK, 11, true)
		draw_line(_feet[i] - Vector2(2,0), head - Vector2(2,0), SHAFT, 5, true)
		draw_line(head + Vector2.DOWN * 4, line + Vector2(-side * 49, 25), DARK, 4, true)
		draw_circle(head, 8, DARK, true, -1, true)
		draw_circle(head, 6, EDGE, true, -1, true)
		draw_circle(head + Vector2(-2,-2), 2, Color.WHITE, true, -1, true)
		for y in [0,5,47,51]:
			draw_line(line + Vector2(-6,y), line + Vector2(6,y), EDGE, 3, true)
	draw_line(Vector2(-rod-13,0), Vector2(rod+13,0), DARK, 14, true)
	draw_line(Vector2(-rod-13,-1), Vector2(rod+13,-1), SHAFT, 7, true)
	draw_line(Vector2(-rod-13,-4), Vector2(rod+13,-4), EDGE, 2, true)
	if _burn > 0.01:
		Light.glow(self, Vector2(0,118), Vector2(256,245), Color(1,0.65,0.12,_burn * 0.45))
	_weave()
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _stitches, _joints, _dye,
			_yarn, PackedInt32Array(), PackedFloat32Array(), WOOL.get_rid())
	for j in range(0, 2 * COLS, 1):
		var k := ROWS * RULER + floori(j * 0.5)
		var loop := _joints[k].lerp(_joints[k+1], 0.32 + 0.41 * (j % 2))
		var tip := loop + Vector2(9 * sin(_clock * 4 - j * 0.3) + _motion * 18, 21 - 6 * (j % 3))
		draw_line(loop, tip, DARK, 3.7, true)
		draw_line(loop, tip, EDGE, 1.88, true)
		draw_circle(tip, 2.0 + _burn, EDGE, true, -1, true)


func _weave() -> void:
	var offset := Vector2(_design % 2, floori(_design / 2.0)) * CELL + Vector2(3,3)
	var cloth := Color("b7bdd3").lerp(Color.WHITE, _hue)
	# Attach the selvage to the wooden roller. Each row swings a fixed
	# length below its neighbour, with the gust reaching the hem last.
	for j in COLS + 1:
		var u := j / float(COLS)
		var knot := Vector2((u - 0.5) * WIDTH, 2 + 3.8 * sin(PI * u))
		var fold := sin(24 * u + 0.45 * sin(_clock * 2.35))
		for i in ROWS + 1:
			var v := i / float(ROWS)
			var loose := v * _open
			var gust := sin(2.64 * _clock - loose * 4.0 - u * 1.2)
			var k := i * RULER + j
			if i:
				var pitch := loose * (gust * 0.21 + fold * 0.071 + _motion * 0.66)
				knot += Vector2(sin(pitch),cos(pitch)) * (HEIGHT * _open / ROWS)
			_joints[k] = knot
			_yarn[k] = (offset + Vector2(u, 1.0 - (1-v) * _open) * (CELL - 6.0)) / WOOL.get_size()
			var shade := 0.76 + 0.17 * _hue + 0.08 * fold + 0.085 * loose * gust
			var tint := Color(cloth * shade, 1)
			tint.r += _burn * 0.29
			tint.g += _burn * 0.16
			_dye[k] = tint
