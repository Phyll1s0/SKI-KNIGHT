extends Node2D

# The lip at (0, 0) is the ski contact. Wheels and seasonal cargo hang
# below it. The same stock can be seen on the distant valley viaduct.
const SHEET := preload("res://assets/generated/foregrounds/highland_rail.png")
const Coach := preload("res://scripts/patrol/ReturnCoach.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Firn := preload("res://scripts/systems/Firn.gd")
enum { POST, BAGGAGE, ORE, GLASS, ENGINE }
const CUTS := [Rect2(28, 74, 712, 426), Rect2(778, 93, 744, 407),
		Rect2(24, 559, 712, 421), Rect2(760, 554, 765, 426)]
const HUBS := [[Vector2(179, 442), Vector2(594, 442)], [Vector2(927, 442), Vector2(1372, 442)],
		[Vector2(187, 921), Vector2(588, 921)], [Vector2(902, 921), Vector2(1375, 921)]]
const CLEARANCE := [116.0, 98.0, 104.0, 116.0, 107.0]
const HALF := [94.0, 99.0, 93.0, 103.0, 82.0]
const COUPLING := 233.0

var _type: int
var _driving: Coach
var _wheels: Array[Polygon2D] = []
var _lamp: PointLight2D


func mount(kind: int, way: int) -> void:
	_type = kind
	if kind == ENGINE:
		_driving = Coach.new()
		_driving.position = Vector2(-way * 59, CLEARANCE[kind])
		_driving.scale.x = -way
		add_child(_driving)
		_driving.z_as_relative = true
		_driving.z_index = 0
		return
	var art := Sprite2D.new()
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = CUTS[kind]
	art.centered = false
	var centre: Vector2 = (HUBS[kind][0] + HUBS[kind][1]) * 0.5
	art.offset = art.region_rect.position - centre - Vector2.DOWN * 51
	art.scale = Vector2.ONE * 0.285
	art.position.y = CLEARANCE[kind]
	add_child(art)
	for axle: Vector2 in HUBS[kind]:
		var disk := Polygon2D.new()
		var circle := PackedVector2Array()
		var tex := PackedVector2Array()
		for i in 24:
			var spoke := Vector2.from_angle(i * TAU / 24) * 43
			circle.append(spoke)
			tex.append(axle + spoke)
		disk.position = axle - centre - Vector2.DOWN * 51
		disk.polygon = circle
		disk.uv = tex
		disk.texture = SHEET
		art.add_child(disk)
		_wheels.append(disk)
	var color := Lamp.BLUE if kind == ORE or kind == GLASS else Lamp.AMBER
	_lamp = Lamp.spill(self, Vector2(0, 35), Vector2(265, 153), color, 0.38, -5, -1)
	queue_redraw()


func turn(travel: float, speed: float) -> void:
	if _driving:
		for wheel in _driving._wheels:
			wheel.rotation = travel * _driving.scale.x / 13
		_driving._steam.speed_scale = 0.48 + 0.68 * speed
		return
	for wheel in _wheels:
		wheel.rotation = travel / 14.4
	_lamp.energy = 0.36 + 0.16 * speed


func _draw() -> void:
	var half: float = HALF[_type]
	var crown := PackedVector2Array([Vector2.LEFT * half, Vector2.RIGHT * half])
	if _type == BAGGAGE or _type == ORE:
		draw_polyline(crown, Color("#422b2d"), 9, true)
		draw_line(crown[0], crown[1], Color("#be7644"), 5, true)
	Firn.crest(self, crown, 7.2)
