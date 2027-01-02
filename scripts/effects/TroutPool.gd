extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const CharFish := preload("res://scripts/effects/ArcticChar.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const LENS := preload("res://scripts/effects/IceCurrent.gdshader")
const DEPTH := 204.0

var _ice := PackedVector2Array()
var _hole: Vector2
var _way := 1
var _run := 1.0
var _shoal: Array[CharFish] = []
var _glaze: ShaderMaterial
var _clock := 0.0
var _power := 0.0
var _glint := 0.0
var _path := 0.0
var _running := false


func channel(bed: PackedVector2Array, hole: Vector2, way: int, width: float) -> void:
	_ice = bed
	_hole = hole
	_way = way
	_run = width
	_glaze = inlet(self, bed, hole, width, way)
	for i in 9:
		var fish := CharFish.new()
		fish.golden = i == 0 or i == 4
		fish.scale = Vector2.ONE * (1.29 if i == 0 else 0.65 - (i % 3) * 0.13)
		add_child(fish)
		_shoal.append(fish)


static func inlet(parent: Node2D, ice: PackedVector2Array, hole: Vector2, width: float,
		way: int, depth := DEPTH) -> ShaderMaterial:
	var glaze := ShaderMaterial.new()
	glaze.shader = LENS
	glaze.set_shader_parameter("bearing", float(way))
	var verts := PackedVector2Array()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 91:
		var t := i / 90.0
		var x := hole.x + (t * 2 - 1) * width
		var at := Land.foot(ice, x)
		verts.append(at)
		verts.append(at + Vector2.DOWN * depth)
		coords.append(Vector2(t, 0))
		coords.append(Vector2(t, 1))
		var j := i * 2
		if i > 0:
			indices.append_array(PackedInt32Array([j-2, j, j-1, j-1, j, j+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	var bank := MeshInstance2D.new()
	bank.mesh = ArrayMesh.new()
	bank.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bank.material = glaze
	parent.add_child(bank)
	return glaze


func breach() -> void:
	_path = 24
	_running = true
	spray()


func spray() -> void:
	_glint = 1.0


func pass_under(dt: float, ahead: float, height: float, reach: float, still := false) -> void:
	_clock += dt
	_glint = maxf(0.0, _glint - dt * 1.51)
	# The school keeps swimming if the rider brakes mid-leap. Only its
	# approach follows the skis, so the leading fish is in view on arrival.
	if absf(ahead) > _run + 100:
		_running = false
	if not _running:
		_path = clampf(ahead + 228, -_run, 219)
		_running = _path > -30
	else:
		_path += dt * (231 if still else 556)
		if _path > _run + 686:
			_path = -_run
	_power = 0 if still else 1.0 - smoothstep(150, 454, absf(ahead - 90))
	_glaze.set_shader_parameter("rise", maxf(_power, _glint))
	for i in _shoal.size():
		var beat := _clock * 10.36 + i * 2.11
		var d := _path - i * 78 + 21 * sin(beat * 0.34)
		var t := clampf(d / reach, 0.0, 1.0)
		var high := height * (1.0 if i == 0 else 0.72 - 0.08 * (i % 6))
		if still or i % 3 == 2:
			high = 0
		var foot := Land.foot(_ice, _hole.x + d * _way)
		var deep := 62.0 + (i % 4) * 23 + sin(beat * 0.63) * 10
		var arc := 4 * t * (1 - t)
		var y := deep - arc * high
		var tilt := 0.18 * sin(beat * 0.47)
		if arc > 0:
			tilt += atan(4 * high / reach * (2 * t - 1))
		var body := _shoal[i]
		var ice := smoothstep(-14, 21, y)
		body.modulate.a = (1.0 - smoothstep(_run * 0.68, _run, absf(d))) * (1 - 0.28 * ice)
		body.swim(foot + Vector2.DOWN * y, _way, beat, tilt, ice)
	queue_redraw()


func _draw() -> void:
	for i in 44:
		var t := fposmod(_clock * 0.44 + i * 0.713, 1)
		var drift := _run * 0.76 * sin(i * 3.41) + 20 * sin(i * 2 + t * 4)
		var bubble := Land.foot(_ice, _hole.x + drift) + Vector2.DOWN * (138 * (1 - t) + 13)
		draw_circle(bubble, 1.3 + 1.5 * t, Color(0.65, 0.93, 1, 0.57 * sin(PI * t)), false, 1, true)
	var crest := maxf(_power, _glint)
	if crest <= 0:
		return
	Wash.glow(self, _hole, Vector2(159, 102), Color(0.23, 0.93, 1, 0.52 * crest))
	for i in 33:
		var t := fposmod(_clock * 1.37 + i * 0.057, 1)
		var height := (24 + i % 8 * 16 + _glint * 111) * crest
		var dx := (i % 9 - 4.0) * (t * 41 + 4) + 52 * t * _way
		var p := _hole + Vector2(dx, -4 * t * (1 - t) * height)
		var flow := Vector2(dx * 0.04, (t - 0.5) * height * 0.19)
		var tint := Color(0.64, 0.94, 1, 0.79 * sin(t * PI) * crest)
		draw_line(p - flow, p, tint, 1.9, true)
		draw_circle(p, 2.8 if i % 3 == 0 else 1.5, Color(0.96, 1, 1, tint.a), true, -1, true)
