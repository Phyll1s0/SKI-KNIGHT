extends Node2D

# The two runners sit on the slope. The mast and the sail move separately
# so a tug on the brake can bring the canvas down to the boom.
const PLATE := preload("res://assets/generated/foregrounds/ice_cutter.png")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const BOAT := Rect2(4,700,1246,386)
const POLE := Rect2(14,1152,1225,65)
const BUOY := Rect2(979,115,265,489)
const RING := Rect2(597,208,363,366)
const SAIL := [Vector2(3,1), Vector2(591,1), Vector2(591,547),
		Vector2(665,630), Vector2(665,691), Vector2(3,691)]
const HOOK := Vector2(104,-48)
var _canvas := Polygon2D.new()
var _clock := 0.0
var _height := 0.0
var _wind := 0.0
var _moon := false
var _cargo := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canvas.texture = PLATE
	_canvas.uv = PackedVector2Array(SAIL)
	_canvas.polygon = Transform2D(0, -Vector2(31,666)) * _canvas.uv
	_canvas.position = Vector2(-48,-67)
	add_child(_canvas)


func set_sail(bed: PackedVector2Array, x: float, way: int, dt: float,
		hoist: float, speed: float, rings: int, moon: bool) -> void:
	var west := Land.foot(bed, x - 68)
	var east := Land.foot(bed, x + 68)
	position = west.lerp(east, 0.5) + Vector2.DOWN * 2
	transform = Transform2D((east - west).angle(), Vector2(-way, 1) * 0.88, 0, position)
	_clock = fposmod(_clock + dt, 120.0)
	_wind = clampf(speed / 550.0, 0, 1)
	_height = move_toward(_height, hoist, 4.6 * dt)
	_cargo = rings
	_moon = moon
	var fill := sin(_clock * (4.0 + _wind * 2.0))
	_canvas.scale = Vector2(0.23 + fill * 0.009, (0.36 + fill * 0.008) * _height)
	_canvas.rotation = -0.023 + 0.022 * sin(_clock * 2.7)
	_canvas.modulate = Color(1,1.5,2.3) if moon else Color.WHITE
	queue_redraw()


func _draw() -> void:
	var top := Vector2(-48, -325)
	var mast := Vector2(-48, -48)
	var lamps := Color(1,0.67,0.16,0.48) if not _moon else Color(0.25,0.94,1,0.58)
	Light.glow(self, Vector2(-22,-84), Vector2(190,110), Color(lamps,0.19))
	draw_line(top, Vector2(-115,-69), Color("6e4e3b"), 1.6, true)
	draw_line(top, Vector2(110,-45), Color("feda93"), 1.8, true)
	draw_set_transform(mast, PI * 0.5)
	draw_texture_rect_region(PLATE, Rect2(-286,-6,289,12), POLE)
	draw_set_transform(Vector2.ZERO)
	var last := top
	for i in range(1, 22):
		var tip := top + Vector2(i * (2.9 + _wind * 0.8),
				sin(_clock * 6.9 - i * 0.43) * 0.32 * i + i * 0.46 * (1 - _wind))
		draw_line(last, tip, Color("fff1ad") if _moon else Color("f84b19"), 14.5 - 0.55 * i, true)
		last = tip
	draw_texture_rect_region(PLATE, Rect2(-125,-76,250,78), BOAT)
	Light.glow(self, Vector2(-116,-49), Vector2(64,74), lamps)
	for i in mini(_cargo, 4):
		draw_texture_rect_region(PLATE, Rect2(71 - i * 31,-51,35,35), RING)
	if _wind < 0.07:
		return
	for j in 26:
		var t := fposmod(_clock * 2.8 + j * 0.618, 1)
		var point := Vector2((109 if j % 3 else -56) + t * (53 + j * 2) * _wind,
				-4 - t * (1.0 - t) * (j * 5 + 23) * _wind)
		draw_line(point, point + Vector2(1 + 11 * _wind, -3 * t),
				Color(0.84,1,1,(1-t) * _wind), 1.0 + j % 3, true)


static func signal_at(host: Node2D, origin: Vector2, high: bool, tick: float, state: int) -> void:
	var light := Color(1,0.76,0.2,0.59) if high else Color(0.1,0.81,1,0.8)
	var tint := Color.WHITE
	if state < 0:
		tint = Color(0.73,0.81,0.94,0.53)
	elif state > 0:
		light = Color(0.61,1,0.68,0.58)
	if high:
		if state > 0:
			return
		var lift := origin + Vector2.UP * (129 + 6 * sin(tick * 3.6))
		if state == 0:
			Light.glow(host, lift, Vector2.ONE * 114, light)
		host.draw_texture_rect_region(PLATE, Rect2(lift - Vector2.ONE * 40, Vector2.ONE * 80), RING, tint)
		return
	host.draw_texture_rect_region(PLATE, Rect2(origin - Vector2(25,84),Vector2(50,92)), BUOY, tint)
	if state < 0:
		return
	var head := origin + Vector2.UP * 56
	Light.glow(host, head, Vector2(169,77), light)
	for i in 3:
		var arc := PackedVector2Array()
		for j in range(-16,17):
			arc.append(head + Vector2(j * 7, i * 6 + 7 * sin(tick * 3.9 + j * 0.23 + i)))
		host.draw_polyline(arc, light.lightened(0.31), 2, true)
