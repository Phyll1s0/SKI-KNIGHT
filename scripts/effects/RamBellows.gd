extends Node2D

# The two vents on the casting run share a hot grate. The first has
# a leather pump on the wet side and a second grate on the dry rail.
const BRONZE := preload("res://assets/generated/foregrounds/furnace_bellows.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const HEAT := Color("#ffb13c")
const FROST := Color("#8ee2fe")
const RAM := Rect2(31,74,1192,821)
const SILL := Rect2(41,1021,1172,181)
const JETS := [Vector2(-240, -745), Vector2(240, -745)]
var _ram: Sprite2D
var _deck: Sprite2D
var _grate: Sprite2D
var _pitch := 0.0
var _heat := 0.0
var _top := 0.0
var _beat := 0.0
var _clock := 0.0
var _blow := Vector2.INF


func fit(base: Vector2, pitch: float, upper := Vector2.INF, rake := 0.0) -> void:
	position = base
	_pitch = pitch
	_grate = _sill(Vector2.ZERO, pitch, 269.0)
	if upper.is_finite():
		_ram = _piece(RAM, Vector2(627,872), Vector2(0,4), 0.178)
		_ram.rotation = pitch
		_deck = _sill(upper - base, rake, 302.0)
		_deck.z_index = 1
		_ram.move_to_front()
	wake(0.0, 0.0, 0.0)


func _sill(point: Vector2, angle: float, width: float) -> Sprite2D:
	var bar := _piece(SILL, Vector2(627,1068), point, width / 1124.0)
	bar.rotation = angle
	return bar


func _piece(region: Rect2, anchor: Vector2, at: Vector2, zoom: float) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = BRONZE
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = region
	piece.centered = false
	piece.offset = region.position - anchor
	piece.position = at
	piece.scale = Vector2.ONE * zoom
	add_child(piece)
	return piece


func hiss(high: bool) -> void:
	_blow = _deck.position if high and _deck else Vector2.ZERO
	_beat = 1.0


func wake(dt: float, low: float, high: float) -> void:
	_clock = fposmod(_clock + dt, 20.0)
	_beat = maxf(0.0, _beat - dt * 1.56)
	_heat = move_toward(_heat, low, dt * 6)
	_top = move_toward(_top, high, dt * 5)
	var cold := Color("#8a9fc3")
	var hot := Color(1.23,1.12,1.03)
	_grate.modulate = cold.lerp(hot, _heat)
	if _ram:
		_deck.modulate = cold.lerp(hot, _top)
		_ram.modulate = cold.lerp(hot, maxf(_heat,_top))
		var load := smoothstep(0.48,1,_heat) * (1.0 - _beat)
		_ram.scale.y = _ram.scale.x * (1.0 - 0.155 * load + 0.08 * _beat)
	queue_redraw()


func _draw() -> void:
	if _ram:
		for jet in JETS:
			var mouth: Vector2 = _ram.transform * jet
			Glow.glow(self, mouth, Vector2.ONE * 82, Color(HEAT, 0.39 * _heat))
			_sparks(mouth, _heat, 16)
		_sparks(_deck.position, _top, 102)
		Glow.glow(self, _deck.position, Vector2(320,68), Color(HEAT, _top * 0.6))
	else:
		_sparks(Vector2.ZERO, _heat, 92)
	Glow.glow(self, Vector2.ZERO, Vector2(315,93), Color(HEAT, _heat * 0.49))
	if _beat <= 0:
		return
	for i in 26:
		var t := 1.0 - _beat
		var a := Vector2((t + 0.4) * 115 * sin(i * 7.5), -t * (325 + 187 * sin(i * 3.97)))
		var vapor := _blow + a
		Glow.glow(self, vapor, Vector2(67,158) * (1.0 + t), Color(FROST, 0.23 * _beat))
		draw_line(vapor, vapor - 0.17 * a, Color(HEAT.lerp(Color.WHITE, t), _beat), 1.9, true)


func _sparks(source: Vector2, pressure: float, spread: float) -> void:
	for i in 15:
		var f := fposmod(_clock * 1.25 + i * 0.13, 1.0)
		var p := source + Vector2(spread * sin(i * 9.71) + 11 * sin(f*6+i), -138 * f * pressure)
		var lit := pressure * sin(PI*f)
		var flicker := Vector2(1.9 * cos(i + 6*f), -3.2 - 2.2 * sin(i))
		Glow.glow(self, p, Vector2(10,17), Color(HEAT, 0.28 * lit))
		draw_line(p, p + flicker, Color(HEAT, lit), 1.45, true)
