extends Node2D

# Both shoulders follow the same real axle. Mirroring the hinge rather
# than the illustration's centre keeps the joint in its socket.
const Sheet := preload("res://assets/generated/foregrounds/watchmaker_owl.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Firn := preload("res://scripts/systems/Firn.gd")
enum { OWL, WING, PILLAR, QUILL }
const CUTS := [Rect2(125, 1, 303, 607), Rect2(470, 110, 779, 384),
		Rect2(85, 615, 372, 625), Rect2(580, 610, 664, 600)]
const CENTRES := [Vector2(273, 226), Vector2(534, 198),
		Vector2(268, 1220), Vector2(892, 902)]
const AMBER := Color("#ffa42b")
const RIME := Color("#85edff")
const TIPS := 367.0
const SLEEP := Color("#6882a6")

var _head: Sprite2D
var _wings: Array[Sprite2D] = []
var _beam: Node2D
var _quill: Sprite2D
var _clock := 0.0
var _heat := 0.0
var _weight := 0.0
var _flurry := 0.0
var _target := Vector2.ZERO
var _left := false


static func piece(parent: Node2D, kind: int, at: Vector2, size: float) -> Sprite2D:
	var prop := Sprite2D.new()
	prop.texture = Sheet
	prop.region_enabled = true
	prop.region_filter_clip_enabled = true
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.region_rect = CUTS[kind]
	prop.centered = false
	prop.offset = CUTS[kind].position - CENTRES[kind]
	prop.scale = Vector2.ONE * size
	prop.position = at
	parent.add_child(prop)
	return prop


func build(axle: Node2D, snow: Vector2, plume: Vector2, taken: bool) -> void:
	_beam = axle
	piece(self, PILLAR, snow + Vector2.DOWN * 6, 0.18).z_index = -1
	_head = piece(self, OWL, Vector2.DOWN * 23, 0.46)
	for hand in [-1, 1]:
		var wing := piece(axle, WING, Vector2(53 * hand, 25), 0.445)
		wing.scale.x *= hand
		_wings.append(wing)
	_beam.draw.connect(_rail)
	_target = plume
	_left = plume.x < 0
	_quill = piece(self, QUILL, plume, 0.11)
	_quill.flip_h = _left
	if taken:
		_quill.hide()


func collect() -> void:
	_quill.hide()
	_flurry = 1


func pose(dt: float, opened: float, pressure: float) -> void:
	_clock += dt
	_heat = smoothstep(0.0, 0.8, opened)
	_weight = pressure
	_flurry = maxf(0, _flurry - dt)
	var warm := SLEEP.lerp(Color.WHITE, _heat)
	_head.modulate = warm
	var swing := 1.13 * (1.0 - smoothstep(0, 1, opened)) - 0.08 * sin(opened * PI * 2)
	for i in 2:
		_wings[i].rotation = swing if i == 0 else -swing
		_wings[i].self_modulate = warm
	_quill.self_modulate = Color("#b9e4ff").lerp(Color(1.5, 1.36, 1.08), _heat)
	_quill.rotation = sin(_clock * 2.5) * 0.18
	_quill.position = _target + Vector2(4 * sin(_clock * 2), 10 * cos(_clock * 2.7))
	_beam.queue_redraw()
	queue_redraw()


func _rail() -> void:
	if _heat < 1:
		return
	Firn.crest(_beam, PackedVector2Array([Vector2.LEFT * TIPS, Vector2.RIGHT * TIPS]), 6)
	var tint := AMBER if _weight != 0 else RIME
	for d in [-1, 1]:
		var load: float = _weight * d
		var tip := Vector2(d * (TIPS - 42), 8)
		var t := 0.45 + 0.2 * sin(_clock * 5)
		if load >= 0:
			Wash.glow(_beam, tip, Vector2(100, 53), Color(tint, t + 0.18 * load))
			for j in 8:
				var a := fposmod(j * 0.375 + _clock * 0.74, 1)
				var p := tip + Vector2(d * (j * 12 - 67), -a * (32 + 66 * load))
				_beam.draw_line(p, p + Vector2(d * 2.7, -5), Color(tint, sin(a * PI)), 1.8, true)
	if _weight != 0:
		var at := Vector2(fposmod(_clock * 650, 630) - 315, 12)
		at.x *= signf(_weight)
		Wash.glow(_beam, at, Vector2(104, 31), Color(AMBER, 0.7))


func _draw() -> void:
	if _heat > 0:
		for d in [-1, 1]:
			var eye := Vector2(d * 21, -22)
			var blink := 0.67 + 0.12 * sin(_clock * 3)
			Wash.glow(self, eye, Vector2(39, 39), Color(AMBER, blink * _heat))
	if _quill.visible:
		var p := _quill.position
		Wash.glow(self, p, Vector2(125, 115), Color(RIME.lerp(AMBER, _heat), 0.47))
		for j in 13:
			var t := fposmod(_clock * 0.34 + j * 0.235, 1)
			var offset := Vector2(51 * cos(_clock * 1.86 + j * 4.4), 65 - t * 116)
			draw_circle(p + offset, 1.6, Color("#fbf9d3", sin(t * PI)))
	if _flurry > 0:
		for j in 27:
			var v := Vector2.from_angle(j * 2.4)
			var end := _target + v * (1 - _flurry * _flurry) * (62 + j * 3.4)
			draw_line(end, end - v * 11 * _flurry, Color(AMBER if j % 2 else RIME, _flurry), 2, true)
