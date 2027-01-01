extends StaticBody2D

# When the float is fitted the crest spills over the break between
# two real ice lips. This is also the line the live survey reads.
const Trout := preload("res://scripts/effects/ArcticChar.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
var _trout := Trout.new()
var _west: Vector2
var _east: Vector2
var _face := CollisionShape2D.new()
var _clock := 0.0


static func stretch(wing, west: Vector2, east: Vector2) -> StaticBody2D:
	var sheet := new()
	sheet.name = "SkimmingWater"
	sheet._west = west
	sheet._east = east
	sheet.z_index = -1
	var along := east - west
	var slab := RectangleShape2D.new()
	slab.size = Vector2(along.length() + 6, 10)
	sheet._face.shape = slab
	sheet._face.rotation = along.angle()
	sheet._face.position = west.lerp(east, 0.5) + Vector2.DOWN.rotated(along.angle()) * 5
	sheet._face.one_way_collision = true
	sheet._face.one_way_collision_margin = 4
	sheet.add_child(sheet._face)
	wing.add_child(sheet)
	sheet._trout.golden = true
	sheet._trout.scale = Vector2.ONE * 0.68
	sheet.add_child(sheet._trout)
	sheet.open(false)
	return sheet


func open(flowing: bool) -> void:
	visible = flowing
	_face.disabled = not flowing
	set_physics_process(flowing)


func survey_crossing(paper, id: String) -> void:
	paper.add_ice_span(id, _face, to_global(_west), to_global(_east))


func _physics_process(dt: float) -> void:
	_clock += dt
	var t := fposmod(_clock * 0.77, 1)
	var flow := _west.lerp(_east, t) + Vector2.DOWN * (22 + 14 * sin(t * TAU))
	_trout.modulate.a = 0.88 * sin(t * PI)
	_trout.swim(flow, 1, 11 * _clock, 0.33 * cos(t * TAU), 0.26)
	queue_redraw()


func _draw() -> void:
	var shore := _east - _west
	var width := shore.length()
	draw_set_transform(_west, shore.angle())
	var surface := PackedVector2Array()
	var tail := Vector2(0, 22)
	var blue := Color("#177bac")
	for i in 41:
		var t := i * 0.025
		var wave := sin(11 * t - 4.8 * _clock) + 0.64 * sin(17 * t + 4 * _clock)
		var drop := Vector2(width * t, 32 + 21 * sin(t * PI) + 8 * wave)
		var crest := Vector2(width * t, -2.5 * wave * sin(t * PI))
		if i > 0:
			var tip := Color("#77dcfe")
			var shade := Color(blue, 0.13)
			draw_polygon(PackedVector2Array([surface[-1], crest, drop, tail]),
					PackedColorArray([tip,tip,shade,shade]))
		surface.append(crest)
		tail = drop
	draw_polyline(surface, Color("#123f72"), 7, true)
	draw_polyline(surface, Color("#9dedff"), 4, true)
	for i in 53:
		var t := fposmod(i * 0.138 + _clock * 0.43, 1)
		var p := Vector2(t * width, 2 * sin(13 * t - 2.2 * _clock))
		if i % 2:
			p.y += 9 + 14 * sin(t * PI) * (0.73 + sin(i * 8.0))
		else:
			p.y -= 7 * sin(PI * t) * absf(sin(i * 1.3 + t * 10))
		draw_line(p, p + Vector2(13, 0), Color(0.89, 0.98, 1, 0.88 * sin(t * PI)), 1.9, true)
	for p in [Vector2.ZERO, Vector2(width, 0)]:
		Wash.glow(self, p, Vector2(52, 44), Color(0.36, 0.94, 1, 0.73))
	draw_set_transform(Vector2.ZERO)
