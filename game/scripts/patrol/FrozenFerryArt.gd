extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/frozen_ferry.webp")
const RIG := preload("res://assets/generated/foregrounds/quarry_rig.webp")
const Land := preload("res://scripts/patrol/Relief.gd")
const HULL := Rect2(11, 96, 1516, 326)
const POST := Rect2(13, 517, 336, 471)
const KNOT := Rect2(352, 583, 580, 395)
const FLOE := Rect2(930, 632, 598, 250)
const PLANK := Rect2(8, 147, 912, 121)
const UNDERSIDE := Rect2(8, 195, 912, 73)


static func piece(parent: Node2D, cut: Rect2, at: Vector2, height: float, layer := -4,
		pivot := Vector2(0.5, 1.0)) -> Sprite2D:
	var ink := Sprite2D.new()
	ink.region_enabled = true
	ink.region_filter_clip_enabled = true
	ink.region_rect = cut
	ink.texture = SHEET
	ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ink.position = at
	ink.offset = (Vector2(0.5, 0.5) - pivot) * cut.size
	ink.scale = Vector2.ONE * height / cut.size.y
	ink.z_index = layer
	parent.add_child(ink)
	return ink


static func timber(board: Sprite2D, span: float, landed: bool) -> void:
	# The hinge and braces stay put. Only a collision-bearing deck has a snow lip.
	board.texture = RIG
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.region_enabled = true
	board.region_filter_clip_enabled = true
	board.region_rect = PLANK if landed else UNDERSIDE
	var hinge := Vector2(66, 167)
	board.offset = board.region_rect.get_center() - hinge
	board.scale = Vector2.ONE * (span + 1) / (PLANK.end.x - hinge.x)


static func tracks(canvas: Node2D, bed: PackedVector2Array, start: float, length: float,
		braking := false) -> void:
	for runner in 2:
		var cut := PackedVector2Array()
		var shadow := PackedColorArray()
		var frost := PackedColorArray()
		for i in 35:
			var t := i / 34.0
			var at := Land.foot(bed, start + length * t)
			var skid := t * t * 9 if braking else sin(t * 6.5) * 1.7
			cut.append(at + Vector2.DOWN * (3 + runner * 5 + skid))
			var wear := 0.55 + 0.4 * sin(27 * t + runner + start)
			var alpha := smoothstep(0, 0.16, t) * (1.0 - smoothstep(0.83, 1.0, t)) * wear
			shadow.append(Color("#294c70", alpha * 0.75))
			frost.append(Color("#edffff", alpha))
		canvas.draw_polyline_colors(cut, shadow, 1.8, true)
		canvas.draw_polyline_colors(Transform2D(0, Vector2.DOWN * 1.4) * cut, frost, 1.4, true)


static func splinters(parent: Node2D, at: Vector2, spread: float) -> void:
	for i in 7:
		var chip := piece(parent, FLOE, at, spread * (0.048 + 0.036 * (i % 3)), 1, Vector2(0.5, 0.5))
		chip.flip_h = i % 2 == 0
		chip.rotation = i * 0.75
		var offset := Vector2((i - 3) * spread * 0.21, -spread * (0.08 + 0.04 * (i % 4)))
		var flight := chip.create_tween().set_trans(Tween.TRANS_QUAD)
		flight.tween_property(chip, "position", at + offset, 0.13).set_ease(Tween.EASE_OUT)
		flight.parallel().tween_property(chip, "rotation", i * 1.42, 0.33)
		var drop := at + Vector2(offset.x * 1.6, 62)
		flight.parallel().tween_property(chip, "position", drop, 0.25).set_delay(0.13).set_ease(Tween.EASE_IN)
		flight.parallel().tween_property(chip, "modulate:a", 0.0, 0.17).set_delay(0.20)
		flight.tween_callback(chip.queue_free)
