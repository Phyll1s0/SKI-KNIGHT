extends Node2D

# The spillway and the hot rib use the same pair of cast bells.
const SPRITES := preload("res://assets/generated/foregrounds/chain_spillway.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const MASK := Rect2(2, 1, 625, 552)
const DRUM := Rect2(669, 17, 545, 540)
const GRIP := Rect2(2, 594, 602, 645)
const FISH := Rect2(694, 576, 506, 618)
const PALE := Color("#a4c0cb")
const BRASS := Color("#e4ac5f")
const LIGHT := Color("#f8dd95")


func _part(cell: Rect2, height: float, at: Vector2, pin: Vector2, layer: int) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = SPRITES
	part.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.region_enabled = true
	part.region_rect = cell
	part.region_filter_clip_enabled = true
	part.position = at
	part.offset = (Vector2(0.5, 0.5) - pin) * cell.size
	part.scale = Vector2.ONE * height / cell.size.y
	part.z_index = layer
	add_child(part)
	return part


func _links(a: Vector2, b: Vector2, size: float, colour: Color) -> void:
	var steps := maxi(1, roundi(a.distance_to(b) / size))
	var along := (b - a) / steps
	var side := along.orthogonal()
	draw_line(a, b, Color("#1f2430"), size * 0.35, true)
	for i in steps:
		var waist := side * (0.11 if i % 2 else 0.26)
		var p := a + along * i
		var q := p + along
		var start := p - along * 0.08
		var end := q + along * 0.08
		var loop := PackedVector2Array([start, p.lerp(q, 0.17) + waist, p.lerp(q, 0.83) + waist,
				end, p.lerp(q, 0.83) - waist, p.lerp(q, 0.17) - waist, start])
		draw_polyline(loop, Color("#222032"), 0.28 * size, true)
		draw_polyline(loop, colour.darkened(0.19 if i % 2 else 0.0), 0.147 * size, true)
		draw_line(loop[1], loop[2], Color("#fff2cc"), size * 0.065, true)
