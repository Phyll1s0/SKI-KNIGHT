extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const SHEET := preload("res://assets/generated/foregrounds/amber_hearths.png")
enum { OVEN, COPPER, BRAZIER }
const CUTS := [Rect2(47, 2, 670, 508), Rect2(944, 0, 462, 508), Rect2(191, 532, 388, 486)]
const FEET := [Vector2(387, 495), Vector2(1163, 498), Vector2(384, 1002)]
const COALS := [Vector2(391, 444), Vector2(1164, 379), Vector2(384, 624)]
const FLUES := [Vector2(205, 25), Vector2(1029, 69), Vector2(396, 611)]
const FLAME := Color("#ff7c18")

var kind := 0
var _clock := 0.0
var _flare := 0.0
var _hot := false
var _heat := 0.0


static func plant(wing: Node2D, at: Vector2, part: int, height: float, burning: bool) -> Node2D:
	var house := new()
	house.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	house.kind = part
	house.position = at + Vector2.DOWN * 4
	house.scale = Vector2.ONE * height / CUTS[part].size.y
	house.z_index = -3
	house._hot = burning
	house._heat = 1.0 if burning else 0.0
	wing.add_child(house)
	return house


func fire() -> void:
	_hot = true
	_flare = 1.0
	set_physics_process(true)


func light() -> Vector2:
	return position + (COALS[kind] - FEET[kind]) * scale


func _physics_process(dt: float) -> void:
	if not _hot:
		set_physics_process(false)
		return
	_flare = maxf(0, _flare - dt * 0.72)
	_clock = fposmod(_clock + dt, 200.0)
	_heat = move_toward(_heat, 1.0, dt * 1.9)
	if visible:
		queue_redraw()


func _draw() -> void:
	var tile: Rect2 = CUTS[kind]
	var tint := Color("#9cacc4").lerp(Color.WHITE, _heat)
	draw_texture_rect_region(SHEET, Rect2(tile.position - FEET[kind], tile.size), tile, tint)
	if _heat <= 0:
		return
	var center: Vector2 = COALS[kind] - FEET[kind]
	var width := 101.0 if kind == OVEN else (48.0 if kind == COPPER else 128.0)
	var luma := 0.87 + 0.08 * sin(_clock * 11.2) + 0.05 * sin(_clock * 15)
	draw_set_transform(center, 0, Vector2.ONE * width)
	Wash.glow(self, Vector2(0, -0.17), Vector2(2.3, 2.7), Color(0.99, 0.24, 0.01, 0.78 * _heat * luma))
	for i in 23:
		var x := (i - 11) * 0.084
		var c := 1 - x * x
		var height := (0.29 + c * (0.59 + 0.24 * sin(_clock * 9.1 + 2.1 * i) +
				0.29 * cos(_clock * 6.4 + i * 1.3))) * _heat
		var sway := 0.074 * sin(_clock * 5 + i * 0.78)
		var a := Vector2(x, -0.08 * c)
		var b := Vector2(x + sway, -0.53 * height)
		var d := Vector2(x - sway * 1.2, -height)
		var base := Color(1.0, 0.94, 0.42, _heat)
		var top := Color(1.0, 0.16 + c * 0.26, 0.02, _heat * 0.6)
		draw_polygon(PackedVector2Array([a + Vector2.LEFT * 0.17, a + Vector2.RIGHT * 0.17, d]),
				PackedColorArray([FLAME,FLAME,top]))
		draw_line(a, b, base, 0.11)
	Wash.glow(self, Vector2(0, -0.14), Vector2(1.6, 1.14), Color(1, 0.73, 0.05, 0.84 * _heat))
	draw_set_transform(Vector2.ZERO)
	var vent: Vector2 = FLUES[kind] - FEET[kind]
	if kind != BRAZIER:
		for i in 9:
			var t := fposmod(_clock * 0.55 + i * 0.113, 1)
			var puff := vent + Vector2(110 * t + 14 * cos(4 * t + _clock), -347 * t)
			Wash.glow(self, puff, Vector2.ONE * (55 + t * 124), Color(0.89, 0.87, 0.94, 0.26 * sin(t * PI) * _heat))
	for i in 27:
		var s := fposmod(_clock * (0.67 + i % 3 * 0.19) + i * 0.405, 1.0)
		var point := vent + Vector2(24 * sin(i * 2.4 + s * 6) + 132 * s, -s * (185 + i % 4 * 41))
		var spark := Color(1.0, 0.82, 0.29, _heat * sin(s * PI))
		draw_line(point, point + Vector2(4, -9), spark, 2.3 + i % 4)
	if _flare > 0:
		Wash.glow(self, center, Vector2(551, 447), Color(1, 0.5, 0.03, _flare))
