extends StaticBody2D

# When the float is fitted the crest spills over the break between
# two real ice lips. This is also the line the live survey reads.
const Pool := preload("res://scripts/effects/TroutPool.gd")
const Trout := preload("res://scripts/effects/ArcticChar.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
var _trout := Trout.new()
var _west: Vector2
var _east: Vector2
var _face := CollisionShape2D.new()
var _clock := 0.0
var _direction := 1


static func stretch(wing, from: Vector2, to: Vector2) -> StaticBody2D:
	var sheet := new()
	sheet.name = "SkimmingWater"
	sheet._direction = 1 if to.x > from.x else -1
	sheet._west = from if sheet._direction > 0 else to
	sheet._east = to if sheet._direction > 0 else from
	sheet.z_index = -1
	var along := sheet._east - sheet._west
	var slab := RectangleShape2D.new()
	slab.size = Vector2(along.length() + 6, 10)
	sheet._face.shape = slab
	sheet._face.rotation = along.angle()
	sheet._face.position = from.lerp(to, 0.5) + Vector2.DOWN.rotated(along.angle()) * 5
	sheet._face.one_way_collision = true
	sheet._face.one_way_collision_margin = 4
	sheet.add_child(sheet._face)
	wing.add_child(sheet)
	# The pool and the fast water use the same glaze. Let reflected
	# light spill a little beyond each lip and onto the snow below.
	var frost := Vector2.UP * 7.0
	var surface := PackedVector2Array([sheet._west + frost, sheet._east + frost])
	var glaze := Pool.inlet(sheet, surface, from.lerp(to, 0.5),
			along.x * 0.5 + 36, sheet._direction, 98.0)
	glaze.set_shader_parameter("rise", 0.55)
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
	var flow := _west.lerp(_east, t if _direction > 0 else 1.0 - t) + Vector2.DOWN * (22 + 14 * sin(t * TAU))
	_trout.modulate.a = 0.88 * sin(t * PI)
	_trout.swim(flow, _direction, 11 * _clock, 0.33 * cos(t * TAU), 0.26)
	queue_redraw()


func _draw() -> void:
	var shore := _east - _west
	var width := shore.length()
	draw_set_transform(_west, shore.angle())
	var surface := PackedVector2Array()
	var tail := Vector2(0, 22)
	var blue := Color("#256f96", 0.6)
	for i in 41:
		var t := i * 0.025
		var wave := sin(11 * t - 4.8 * _clock * _direction) + 0.64 * sin(17 * t + 4 * _clock * _direction)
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
	# Spray travels in little bursts. Avoid an even row of ticks
	# suggesting a marked route across the sky.
	for i in 29:
		var age := fposmod(_clock * (1.42 + 0.37 * sin(i * 2.2)) + i * 0.414, 1.0)
		var t := fposmod(0.5 + 0.42 * sin(i * 13) + age * _direction * 77 / width, 1.0)
		var splash := (5 + 10 * absf(cos(i * 2.4))) * 4.0 * age * (1.0 - age)
		var p := Vector2(t * width, -splash + 3 + 4 * sin(i * 7.94))
		var light := Color(0.87, 0.99, 1, sin(t * PI) * sin(age * PI) * 0.85)
		draw_circle(p, 1 + 1.4 * (1 - age), light, true, -1, true)
	for p in [Vector2.ZERO, Vector2(width, 0)]:
		Wash.glow(self, p, Vector2(52, 44), Color(0.36, 0.94, 1, 0.73))
	draw_set_transform(Vector2.ZERO)
