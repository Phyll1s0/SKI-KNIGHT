extends Node2D

# The scene in the glass is the actual village at the start of the
# journey. The bronze bearings extend below the snow on both banks.
const PLATE := preload("res://assets/generated/foregrounds/sunrise_mirror.png")
const HOME := preload("res://assets/generated/backgrounds/foothill_homes.webp")
const IMAGE := preload("res://scripts/effects/DawnGlass.gdshader")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const BIRD := Rect2(962, 291, 527, 318)
const LENS := Rect2(1067, 634, 342, 335)
const RAFT := Rect2(915, 107, 610, 165)
const GOLD := Color("#ffbc62")
const ICE := Color("#83e1ff")
const CENTER := Vector2(22790, 638)

var _ring: Polygon2D
var _glass := ShaderMaterial.new()
var _plates: Array[Sprite2D] = []
var _gems: Array[Sprite2D] = []
var _roots := PackedVector2Array()
var _heat := 0.0
var _glow := 0.0
var _phase := 0.0
var _echo := false
var _source: Vector2
var _pulse: Array[float] = [0.0, 0.0, 0.0]


static func sunbird(on: Node2D, span: float) -> Sprite2D:
	var bird := Tray.sprite(on, BIRD, span * BIRD.size.y / BIRD.size.x, Vector2.ZERO, PLATE)
	bird.offset.y = -21.0
	return bird


static func bezel(host: Node2D, at: Vector2, size: float) -> Polygon2D:
	var rim := Polygon2D.new()
	rim.texture = PLATE
	rim.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rim.polygon = PackedVector2Array([Vector2.ZERO, Vector2(911, 0), Vector2(911, 784),
			Vector2(997, 1018), Vector2(0, 1018)])
	rim.uv = rim.polygon
	rim.offset = Vector2(-484, -497)
	rim.scale = Vector2.ONE * size
	rim.position = at
	rim.z_index = -1
	host.add_child(rim)
	return rim


func frame(wing, source: Vector2, berths: Array, half: float) -> void:
	_source = source
	_glass.shader = IMAGE
	var view := Sprite2D.new()
	view.texture = HOME
	view.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.material = _glass
	view.z_index = -1
	view.position = CENTER
	view.scale = Vector2.ONE * 525.0 / HOME.get_size()
	add_child(view)
	_ring = bezel(self, CENTER, 0.719)
	for at: Vector2 in berths:
		var scale_y := (half * 2.0 + 34.0) / RAFT.size.x
		var vessel := Tray.sprite(self, RAFT, RAFT.size.y * scale_y, at, PLATE)
		vessel.offset = Vector2(0, RAFT.size.y * 0.5 - 45)
		vessel.z_index = 4
		_plates.append(vessel)
		var jewel := Tray.sprite(vessel, LENS, 88, Vector2(0, 54), PLATE)
		jewel.offset = Vector2.ZERO
		_gems.append(jewel)
		_roots.append(Land.foot(wing.ground, at.x))


func splash(index: int) -> void:
	_pulse[index] = 1.0


func pose(dt: float, level: float, rider: Vector2, echo: bool, present: bool) -> void:
	_echo = echo
	_phase = fposmod(_phase + dt, 40.0 * TAU)
	_heat = smoothstep(0.63, 1.53, level)
	_glow = move_toward(_glow, 1 if present else 0, dt * 1.4)
	_ring.self_modulate = Color("#637d9a").lerp(Color.WHITE, _heat)
	_glass.set_shader_parameter("dawn", _heat)
	_glass.set_shader_parameter("warmth", _glow)
	_glass.set_shader_parameter("rider", rider - CENTER)
	_glass.set_shader_parameter("look", clampf((rider.x - CENTER.x) / 7600.0, -0.029, 0.033))
	_glass.set_shader_parameter("clock", _phase)
	for i in _plates.size():
		var hull := _plates[i]
		var raised := smoothstep(0.18 + i * 0.23, 0.65 + i * 0.23, level)
		hull.visible = raised > 0
		hull.modulate.a = raised
		_pulse[i] = maxf(0, _pulse[i] - dt * 1.41)
		var inset := _gems[i]
		inset.visible = _echo or _pulse[i] > 0
		inset.self_modulate = Color(1.2 + _pulse[i], 1.09, 0.75)
	queue_redraw()


func _draw() -> void:
	if _heat > 0:
		Glow.glow(self, CENTER, Vector2(1006, 908), Color(GOLD, _heat * 0.109))
		for i in 21:
			var at := CENTER + Vector2.from_angle(4.68 + (i - 10) * 0.148)
			var ray := at - CENTER
			var t := fposmod(0.16 * _phase + i * 0.129, 1.0)
			var glint := sin(t * PI) * _heat
			draw_circle(at + ray * (290 + 138 * t), 3.8 * glint, Color(GOLD, 0.78 * glint), true, -1, true)
	for i in _plates.size():
		if not _plates[i].visible:
			continue
		_stream(i)


func _stream(i: int) -> void:
	var hull := _plates[i]
	var amount := hull.modulate.a
	var color := ICE.lerp(GOLD, minf(1, 0.83 * _pulse[i] + (0.46 if _echo else 0.0)))
	var head := hull.position + Vector2.DOWN * 30.0
	var foot := _roots[i] + Vector2.DOWN * 12.0
	var flow := _pulse[i] + 0.4
	Glow.glow(self, head, Vector2(417, 217), Color(color, (0.23 + 0.24 * flow) * amount))
	# Two distinct plumes of return water under the pressure chamber.
	for way: int in [-1, 1]:
		var base := foot + Vector2.RIGHT * 92 * way
		var tip := head + Vector2.RIGHT * 88 * way
		Glow.glow(self, base.lerp(tip, 0.5), Vector2(124, base.y - tip.y + 100), Color(color, 0.38 * amount))
		for j in 11:
			var time := _phase * 3.6 + j + i
			var bend := (j - 5) * 5.7 + 5.4 * sin(time)
			var thread := PackedVector2Array()
			for k in 8:
				var t := float(k) / 7.0
				var wave := 4 * sin(2.5 * time - t * 10)
				var off := (bend + wave) * (0.4 + pow(1.0 - t, 2.0))
				thread.append(base.lerp(tip, t) + Vector2(way * off, 0))
			draw_polyline(thread, Color(color, amount * (0.085 + 0.09 * flow)), 5.5, true)
			var dot := fposmod(time * 0.41, 1.0)
			var droplet := tip.lerp(base, dot) + Vector2(way * (bend * (1.0 + dot)), -41 * sin(dot * PI))
			draw_circle(droplet, 2.4, Color("#fff3d8", amount * sin(dot * PI) * 0.84), true, -1, true)
	if i == 0:
		for j in 17:
			var t := fposmod(j * 0.0588 + _phase * 0.91, 1.0)
			var fleck := _source.lerp(head, t) + Vector2.UP * (85 + 9 * sin(j)) * sin(t * PI)
			draw_circle(fleck, 3.0 * sin(t * PI), Color(GOLD, amount * 0.65), true, -1, true)
