extends Node2D

# The mouth ring is tied to the post. Short bamboo stays form the bellows
# behind it. In the river the long dorsal stay is a stationary ski rail,
# so only the skirt and the forked tail can flutter above the ice.
const SILK := preload("res://assets/generated/foregrounds/lantern_carp.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Stars := preload("res://scripts/effects/StarChart.gd")
const CUTS := [Rect2(5, 4, 2146, 239), Rect2(5, 252, 2146, 241), Rect2(5, 499, 2146, 220)]
const HUES := [Color("#6beaff"), Color("#ffb14f"), Color("#ffd7b8")]
const LEFT := 0.231
const RIGHT := 0.962
const MOUTH := Vector2(0.993, 0.56)
const BAYS := 56

var _id := 0
var _rail := false
var _width := 0.0
var _height := 0.0
var _rib := 0.0
var _time := 0.0
var _firing := 0.0
var _shine := 0.0
var _under := Vector2.INF
var _seam := PackedInt32Array()
var _spine := PackedVector2Array()
var _warp := PackedVector2Array()
var _colors := PackedColorArray()


func paint(id: int) -> void:
	_id = id
	var piece: Rect2 = CUTS[_id]
	for j in BAYS + 1:
		for k in 2:
			var p := Vector2(j / float(BAYS), k)
			_warp[j*2+k] = (piece.position + piece.size * p) / SILK.get_size()
	queue_redraw()


func cut(id: int, length: float, beam := false) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_id = id
	_rail = beam
	_rib = length
	_time = _id * 1.7
	_width = length / (RIGHT - LEFT) if beam else length
	_height = clampf(0.107 * _width, 81, 163) if beam else length * 0.142
	_spine.resize(2 * (BAYS + 1))
	_colors.resize(_spine.size())
	_warp.resize(_spine.size())
	paint(id)
	for j in BAYS:
		var t := 2 * j
		_seam.append_array([t, t+2, t+3, t, t+3, t+1])


func swim(dt: float, light: float, pulse: float, body := Vector2.INF) -> void:
	_under = body
	_time = fposmod(_time + dt, 10 * TAU)
	_shine = light
	_firing = pulse
	queue_redraw()


func _draw() -> void:
	if _width <= 0:
		return
	var phase := _time * 3.0
	var shimmer := _shine * (0.44 + sin(phase) * 0.08) + _firing * 0.43
	var mid := Vector2(_rib * 0.02, _height * 0.37) if _rail else Vector2(-_width * 0.37, 0)
	Glow.glow(self, mid, Vector2(_width * 0.58, _height * 1.21), Color(HUES[_id], shimmer))
	var hook := Vector2((LEFT + RIGHT) * 0.5, 0.347) if _rail else MOUTH
	var color := Color("#9aabc4").lerp(Color.WHITE, 0.22 + _shine * 0.78)
	for j in BAYS + 1:
		var u := float(j) / BAYS
		var v := (u - hook.x) * _width
		var tail := 1.0 - smoothstep(0.04, 0.36, u)
		var bend := sin(phase + u * 8.0) * (1.0 - u) * 0.15
		var fin := (sin(u * 17 + phase) + 0.3 * sin(phase * 2 + u * 29)) * tail
		var flutter := 0.045 * sin(phase * 1.6 + u * 17) * (1.0 - u)
		var back := _height * (0.26 * fin + (_firing + 0.67) * (0.0 if _rail else bend))
		var low := _height * (flutter + 0.16 * fin)
		if _rail:
			# The hanging fins curl away from a passing skier. The
			# bamboo spar and the collision edge above stay taut.
			back -= 0.20 * _height * tail
			if _under.y > 35 and _under.y < 174:
				low -= 29 * (1.0 - smoothstep(29, 188, absf(_under.x - v)))
		_spine[j*2] = Vector2(v, back - hook.y * _height)
		_spine[j*2+1] = Vector2(v, back + (1.0 - hook.y) * _height + low)
		var flame := maxf(0.0, sin(_time * 4.0 - TAU * u)) * _shine
		var hot := 0.095 * sin(phase + u * 36.0) + flame * 0.19 + _firing * 0.32
		_colors[j*2] = color * Color(1.0+hot, 1.0+hot, 1.0+hot, 1)
		_colors[j*2+1] = _colors[j*2].darkened(0.12)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _seam, _spine, _colors,
			_warp, PackedInt32Array(), PackedFloat32Array(), SILK.get_rid())
	var end := (_spine[0] + _spine[1]) * 0.5
	for i in 13:
		var a := fposmod(0.65 * _time + i / 13.0, 1.0)
		var pt := end + Vector2(-122 * a, sin(i * 43.1 + phase + a * 1.2) * (35.0 + a * 46.0))
		Stars.star(self, pt, sin(PI*a) * (3.0 + _shine * 2.2), HUES[_id], _time + i)
	if _rail:
		var tip := Vector2.RIGHT * _rib * 0.5
		draw_line(-tip, tip, Color("#442633"), 6.6, true)
		draw_line(-tip, tip, Color("#ffedc6"), 3.4, true)
		for side in [-1, 1]:
			var brace: Vector2 = tip * side
			for knot in 3:
				var lash := brace - Vector2(side * (9 + knot * 5), 0)
				draw_line(lash - Vector2(2, 5), lash + Vector2(2, 5), Color("#b4472a"), 3.2, true)
			var tether := brace + Vector2(64 if side < 0 else -42, 35)
			draw_line(brace, tether, Color("#5b2326"), 6.0, true)
			draw_line(brace, tether, Color("#ffd78c"), 2.6, true)
			draw_circle(tether, 4.3, Color("#663730"), true, -1, true)
