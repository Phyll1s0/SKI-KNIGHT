extends Node2D

# All the pins are in coordinates on the same copper and ice sheet.
# Both views of the flower register on the amber stud at the foot.
const PLATE := preload("res://assets/generated/foregrounds/frost_lotus.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Sun := preload("res://scripts/effects/SunBrass.gd")
const Transfer := preload("res://scripts/effects/InHand.gd")
enum { BUD, BLOOM, BLUE, BRASS, PETAL, SUN }
const CELLS := [
	Rect2(60, 51, 284, 448), Rect2(376, 140, 633, 347),
	Rect2(16, 696, 415, 86), Rect2(451, 691, 560, 90),
	Rect2(132, 875, 185, 611), Rect2(554, 995, 350, 353)]
const PINS := [Vector2(203, 460), Vector2(696, 451), Vector2(224, 702),
		Vector2(730, 697), Vector2(221, 1464), Vector2(730, 1171)]
const ICE := Color("#92f6fe")
const SUNLIGHT := Color("#ffac43")

var _bud: Sprite2D
var _bloom: Sprite2D
var _globe: Sprite2D
var _stamp: Sprite2D
var _leaves: Array[Sprite2D] = []
var _hook: Sprite2D
var _rivets: Array[Sprite2D] = []
var _hinges: Array[Sprite2D] = []
var _pressure := 0.0
var _phase := 0.0
var _warm := 0.0
var _pulse := 0.0


static func cut(on: Node2D, id: int, at: Vector2, width: float, layer := 0) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = PLATE
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.region_enabled = true
	part.region_rect = CELLS[id]
	part.region_filter_clip_enabled = true
	part.centered = false
	part.offset = part.region_rect.position - PINS[id]
	part.position = at
	part.scale = Vector2.ONE * width / part.region_rect.size.x
	part.z_index = layer
	on.add_child(part)
	return part


func fit(rails: Array, half: Array, crown: Vector2) -> void:
	var foot := Vector2(0, -14)
	_bud = cut(self, BUD, foot, 103)
	for side in [-1, 1]:
		for i in 3:
			var blade := cut(self, PETAL, Vector2(side * 11, -17), 59 + 9 * i, -1)
			blade.flip_h = side < 0
			# The petal is hinged at one end, rather than centred.
			if side < 0:
				blade.offset.x = -blade.region_rect.size.x - blade.offset.x
			_hinges.append(blade)
	_bloom = cut(self, BLOOM, foot, 382)
	_hook = Sun.piece(self, Sun.LOOP, crown + Vector2.UP * 40, 25)
	_globe = cut(self, SUN, crown, 87)
	_stamp = Tray.sprite(self, Tray.CAST, 56, crown)
	_stamp.offset = Vector2.ZERO
	for i in rails.size():
		_rivets.append(Sun.piece(self, Sun.STUD, Vector2.ZERO, 25))
		_leaves.append(cut(rails[i], BRASS if i == 2 else BLUE, Vector2.ZERO, half[i] * 2.0 + 6.0))


func give(rider: CharacterBody2D) -> void:
	var spark := Transfer.new()
	add_child(spark)
	spark.collect(rider, _globe, SUNLIGHT)


func pose(dt: float, rise: float, next: float, warm: float, trigger: float, taken: bool) -> void:
	_phase = fposmod(_phase + dt, TAU * 10.0)
	_pressure = rise
	_warm = warm
	_pulse = trigger
	_bud.visible = rise < 1.0
	_bud.modulate.a = 1.0 - smoothstep(0.26, 0.92, rise)
	_bloom.visible = rise > 0
	_bloom.modulate.a = smoothstep(0.19, 0.82, rise)
	for i in _hinges.size():
		var piece := _hinges[i]
		piece.rotation = (-1.0 if i < 3 else 1.0) * (0.12 + rise * (1.31 - (i % 3) * 0.43))
		piece.scale.y = lerpf(0.15, 0.48, rise)
		piece.modulate.a = smoothstep(0.05, 0.51, rise)
	for i in [1, 2]:
		var leaf := _leaves[i]
		var t := rise if i == 1 else next
		leaf.modulate.a = smoothstep(0.0, 0.44, t)
		leaf.rotation = (-0.68 if i == 1 else 0.68) * (1.0 - t)
	_hook.position.y = _globe.position.y - 40 - (smoothstep(0.0, 1.0, 1.0 - trigger) * 162 if taken else 0.0)
	_globe.visible = not taken
	_globe.rotation = _phase * 0.4
	_globe.self_modulate = Color(0.54, 0.48, 0.54).lerp(Color(1.77, 1.34, 0.81), warm)
	_stamp.visible = not taken and GameManager.has_story_flag("sun_brace")
	_stamp.self_modulate = Color(0.8, 0.85, 0.94).lerp(Color(1.79, 1.25, 0.56), warm)
	for i in _rivets.size():
		var leaf := _leaves[i]
		_rivets[i].position = _knuckle(_tip(leaf), i)
		_rivets[i].modulate.a = leaf.modulate.a
	queue_redraw()


func _tip(leaf: Sprite2D) -> Vector2:
	return to_local(leaf.to_global(Vector2(0, 65)))


func _knuckle(tip: Vector2, i: int) -> Vector2:
	return Vector2(0, -29).lerp(tip, 0.61) + Vector2(-38 if i == 1 else 47, -31)


func _draw() -> void:
	Sun.chain(self, _hook.position, 840)
	var shimmer := sin(_phase * 3.6) * 0.09
	Glow.glow(self, Vector2.UP * 81, Vector2(431, 309),
			Color(ICE.lerp(SUNLIGHT, _pressure), 0.39 + shimmer + 0.22 * _pressure))
	for i in _leaves.size():
		var leaf := _leaves[i]
		if leaf.modulate.a < 0.01:
			continue
		var bottom := Vector2(0, -29)
		var pivot := _tip(leaf)
		var elbow := _knuckle(pivot, i)
		var opacity := leaf.modulate.a
		for joint in [[bottom, elbow], [elbow, pivot]]:
			draw_line(joint[0], joint[1], Color("#1a1528", opacity), 10, true)
			draw_line(joint[0], joint[1], Color("#9b6146", opacity), 6, true)
			draw_line(joint[0], joint[1], Color("#ffcf78", opacity), 1.4, true)
		Glow.glow(self, elbow, Vector2.ONE * 46, Color(SUNLIGHT if _pressure > 0 else ICE, opacity * 0.30))
	if _globe.visible:
		Glow.glow(self, _globe.position, Vector2(208, 184), Color(SUNLIGHT, 0.21 + 0.47 * _warm + shimmer))
	if _pulse > 0:
		for i in 16:
			var a := (float(i) + _phase / 7.0) * TAU / 16.0
			var dust := Vector2.from_angle(a) * (1.0 - _pulse) * (95 + (i * 43) % 129)
			draw_circle(_globe.position + dust, 2.8 * _pulse, Color("#ffdf9a", _pulse), true, -1, true)
