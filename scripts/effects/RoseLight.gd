extends Node2D

# Each pane sits in its own hanging frame. The striking bell, the
# fish's open hoop and the wind spindle are all measured from the snow.
const Sheet := preload("res://assets/generated/foregrounds/abbey_lights.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const CENTERS := [Vector2(265,506), Vector2(766,506), Vector2(1269,506)]
const LIGHT := [Color("#ffae38"), Color("#4ee7ff"), Color("#ff8bf2")]
const BEAD := Color("#ffe29b")
const INK := Color("#3d2a32")
enum { STAG, FISH, CRANE }
var kind := 0
var grip := Vector2.ZERO
var cord := Vector2.ZERO
var _feet := PackedVector2Array()
var _head := Vector2.ZERO
var _ring: Sprite2D
var _weight: Sprite2D
var _clock := 0.0
var _heat := 0.0
var _response := 0.0
var _energy := 0.0
var _arc := 0.0
var _push := 1.0


static func disc(parent: Node2D, index: int, center: Vector2, diameter: float) -> Sprite2D:
	var pane := Sprite2D.new()
	pane.texture = Sheet
	pane.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pane.region_enabled = true
	pane.region_filter_clip_enabled = true
	pane.region_rect = Rect2(CENTERS[index] - Vector2(249,249), Vector2(498,498))
	pane.scale = Vector2.ONE * diameter / 492.0
	pane.position = center
	var face := ShaderMaterial.new()
	face.shader = preload("res://scripts/effects/RoseLight.gdshader")
	face.set_shader_parameter("center", CENTERS[index])
	face.set_shader_parameter("warm", 1.0)
	pane.material = face
	parent.add_child(pane)
	return pane


func hang(index: int, on: bool, bed: PackedVector2Array) -> void:
	kind = index
	const Land := preload("res://scripts/patrol/Relief.gd")
	for dx in [-38.0, 38.0]:
		_feet.append(Land.foot(bed, position.x + dx) - position)
	_head = Vector2.UP * [214,277,228][kind]
	_ring = disc(self, index, _head, 198.0)
	_heat = 1.0 if on else 0.0
	if kind == STAG:
		_weight = Brass.piece(self, Brass.CHIME, Vector2.ZERO, 67.0, Vector2(0.5,0.1))
	elif kind == CRANE:
		_weight = Brass.piece(self, Brass.WHEEL, Vector2.ZERO, 65.0)
	shine(0, on, 0, 0)


func answer(direction: float) -> void:
	_response = 1.0
	_push = -1.0 if direction < 0 else 1.0


func shine(dt: float, on: bool, attention: float, recall: float) -> void:
	_clock = fposmod(_clock + dt, TAU * 4)
	_energy = move_toward(_energy, attention, dt * 5)
	_heat = move_toward(_heat, 1.0 if on else 0.0, dt * 2.45)
	_response = maxf(0.0, _response - dt * 0.59)
	_arc = 0.029 * sin(_clock * 2.0 + kind) + sin((1.0 - _response) * 16) * _response * _response * _push
	_ring.rotation = 0.067 * _arc
	_ring.material.set_shader_parameter("warm", maxf(_heat, 0.24 * _energy))
	_ring.material.set_shader_parameter("sweep", _clock)
	_ring.material.set_shader_parameter("pulse", _response)
	match kind:
		STAG:
			_weight.position = _head + Vector2.DOWN * 96
			_weight.rotation = -_arc * 1.15
			grip = _weight.position + Vector2.DOWN.rotated(_weight.rotation) * 53
			# The bell pull trails down the slope and swings with the brass.
			cord = grip + Vector2(-76 - 33 * recall, 55 + 6 * sin(_clock * 4))
		FISH:
			grip = Vector2(5 * sin(2 * _clock), -129 + 4 * sin(3 * _clock) + recall * 22)
		CRANE:
			grip = Vector2.UP * 74
			_weight.position = grip
			_weight.rotation += dt * (1.2 + 5.3 * _energy + 16.0 * _response)
	queue_redraw()


func _metal(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, INK, 5.0, true)
	draw_line(a, b, Color("#b28759"), 2.4, true)
	draw_line(a, b, BEAD, 0.85, true)


func _draw() -> void:
	var dye: Color = LIGHT[kind]
	var amount := _response + _energy * 0.22 + _heat * 0.41
	Glow.glow(self, _head, Vector2.ONE * 191, Color(dye, 0.31 * amount))
	for way in [-1.0,1.0]:
		var ear := _head + Vector2(way * 95,0).rotated(_ring.rotation)
		_metal(ear, ear + Vector2(way * 36,-790))
		for y in [24,48,123,154]:
			var pin := ear + Vector2(way * 36 * y / 790,-y)
			draw_circle(pin, 5.5, INK, true, -1, true)
			draw_circle(pin, 3.4, BEAD, true, -1, true)
	if _heat > 0.05:
		_lightfall(dye)
	if kind == STAG:
		var knot := grip.lerp(cord, 0.47) + Vector2.DOWN * (11 + 3 * sin(_clock * 5))
		var lash := PackedVector2Array([grip, grip.lerp(knot, 0.5) + Vector2.DOWN * 5, knot, cord])
		draw_polyline(lash, INK, 5.0, true)
		draw_polyline(lash, Color("#f78b51"), 2.5, true)
		draw_circle(cord, 7.8, INK, true, -1, true)
		draw_circle(cord, 5.7, BEAD, true, -1, true)
		for dx in [-4,0,4]:
			draw_line(cord + Vector2.DOWN * 6, cord + Vector2(dx - 7,18), Color("#df3833"), 3.5, true)
	if kind == FISH:
		_metal(_head + Vector2.DOWN * 96, grip + Vector2.UP * 41)
		var radius := 42 + 8 * _response
		draw_arc(grip, radius, 0, TAU, 52, INK, 8.0, true)
		draw_arc(grip, radius, 0, TAU, 52, BEAD, 4.7, true)
		draw_arc(grip, radius, 0, TAU, 52, dye, 2.2, true)
		for i in 12:
			var pin := grip + Vector2.RIGHT.rotated(i * TAU / 12 + _clock * 0.5) * radius
			draw_circle(pin, 3.1, BEAD, true, -1, true)
	elif kind == CRANE:
		_metal(_head + Vector2.DOWN * 94, grip)
		for i in 2:
			var way := -1 if i == 0 else 1
			var tip := grip + Vector2(16 * way, 28)
			var seat := _feet[i]
			_metal(tip, seat)
			_metal(seat + Vector2(-10,0), seat + Vector2(10,0))
			draw_circle(seat + Vector2.UP * 4, 6.1, INK, true, -1, true)
			draw_circle(seat + Vector2.UP * 4, 4.5, BEAD, true, -1, true)
	Glow.glow(self, grip, Vector2.ONE * 84, Color(dye, 0.20 + 0.35 * _energy + _response * 0.3))


func _lightfall(dye: Color) -> void:
	# Alternating pieces of coloured glass cast broken light onto the bank.
	var end := Vector2(128, 11)
	for i in range(-4, 5):
		var start := _head + Vector2(i * 15,0)
		var finish := end + Vector2(38 * i,0)
		var radius := Vector2.RIGHT * (15 + cos(_clock * 3.0 + i) * 3)
		var tone := BEAD if (i & 1) else dye
		var light := Color(tone, _heat * (0.14 + 0.15 * _response))
		var dim := Color(tone, 0.0)
		draw_polygon(PackedVector2Array([start - radius * 0.48, start + radius * 0.48,
				finish + radius, finish - radius]), PackedColorArray([light, light, dim, dim]))
	Glow.glow(self, Vector2(97,-16), Vector2(241,67), Color(dye, 0.26 * _heat))
	for i in 22:
		var t := fposmod(_clock * (0.39 + (i % 5) * 0.08) + i * 0.31, 1.0)
		var p := _head.lerp(end, t) + Vector2(116 * sin(i * 3.67 + 1.6 * t), 0)
		draw_circle(p, 2.4 * sin(t * PI), Color(BEAD, _heat), true, -1, true)
