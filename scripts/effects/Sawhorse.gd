extends Node2D

# The top edge of the snow cap runs from heel to toe when the arm
# settles. The axle turns through the centre of the timber beneath it.
const ART := preload("res://assets/generated/foregrounds/drawbeam.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const PINE := Rect2(4, 43, 1528, 216)
const BEAM := Rect2(2, 273, 1531, 197)
const TRESTLE := Rect2(14, 481, 501, 532)
const FORK := Rect2(516, 472, 507, 542)
const KNOT := Rect2(1032, 481, 478, 531)
const BRASS := Color("#e8b466")
const GOLD := Color("#ffe8a7")
const IRON := Color("#352134")
const DEPTH := 16.0
var _arm: Sprite2D
var _seal: Sprite2D
var _joint: Vector2
var _foot: Vector2
var _shore: Vector2
var _tip: Vector2
var _lash: Vector2
var _reach := 0.0
var _side := 1.0
var _angle := 0.0
var _powder := 0.0
var _ready_glow := 0.0
var _rested := false


func rig(heel: Vector2, toe: Vector2, rest: Vector2, shore: Vector2, dressed: bool) -> void:
	_side = signf(toe.x - heel.x)
	_reach = heel.distance_to(toe)
	_angle = (toe - heel).angle() if _side > 0 else (heel - toe).angle()
	_foot = rest
	_joint = heel + Vector2.DOWN.rotated(_angle) * DEPTH
	_tip = toe
	_shore = shore
	_lash = rest + Vector2.UP * 44
	_stand(_joint, rest, true)
	_stand(toe + Vector2.DOWN * (DEPTH + 8), shore, false)
	var pivot := Vector2(47, 352) if dressed else Vector2(45, 140)
	_arm = _part(BEAM if dressed else PINE, pivot, _joint)
	_arm.scale = Vector2(_side * _reach / 1451.0, DEPTH / (48.0 if dressed else 54.0))
	_arm.modulate = Color("#d4e1ec") if dressed else Color("#c1d2ed")
	_seal = _part(KNOT, Vector2(1269, 659), _lash)
	_seal.scale = Vector2.ONE * 0.127
	_seal.z_index = 2
	var cap := Node2D.new()
	add_child(cap)
	cap.draw.connect(_hub.bind(cap))


func _part(cut: Rect2, peg: Vector2, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ART
	sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = cut
	sprite.centered = false
	sprite.offset = cut.position - peg
	sprite.position = at
	add_child(sprite)
	return sprite


func _stand(head: Vector2, base: Vector2, pivot: bool) -> void:
	var wide := pivot or base.y - head.y < 108
	var leg := _part(TRESTLE if wide else FORK, Vector2(270, 970) if wide else Vector2(744, 959),
			base + Vector2.DOWN * 9)
	var dy := base.y + 9 - head.y
	var sy := dy / (246 if wide else 317)
	leg.scale = Vector2(clampf(sy, 0.19, 0.38), sy)
	leg.modulate = Color("#a3bbcfe7") if not wide else Color("#b9c8db")
	leg.z_index = -1


func set_arm(amount: float, clock: float, puff: float, gleam: float) -> void:
	_rested = amount >= 1.0
	_powder = puff
	_ready_glow = gleam
	_arm.rotation = _angle - _side * (1.0 - amount) * 0.485
	_seal.visible = amount < 0.09
	_seal.rotation = -0.075 * sin(clock * 3.05)
	queue_redraw()


func _hub(parent: Node2D) -> void:
	# Reuse the copper bolt from the trestle. Only the head sits over the arm.
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 8:
		var dir := Vector2.from_angle((i + 0.5) * TAU / 8.0)
		points.append(_joint + dir * 14)
		uv.append((Vector2(275, 734) + dir * 28) / ART.get_size())
	parent.draw_circle(_joint + Vector2.DOWN * 2, 14.5, Color(IRON, 0.78), true, -1, true)
	parent.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, ART)


func _draw() -> void:
	for p in [_foot, _shore]:
		Glow.glow(self, p, Vector2(112, 17), Color(IRON, 0.6))
	if not _rested:
		Glow.glow(self, _lash, Vector2.ONE * 105, Color(GOLD, _ready_glow * 0.62))
		if _seal.visible:
			for sign_x in [-1, 1]:
				var tie := _lash + Vector2(sign_x * 21, -3)
				draw_line(tie, _joint, IRON, 4.2, true)
				draw_line(tie, _joint, BRASS, 2.0, true)
	elif _powder > 0:
		var t := 1.0 - _powder
		for i in 35:
			var h := fposmod(5.421 * i, 1)
			var dust := _tip.lerp(_joint, h * h * 0.86)
			dust += Vector2(cos(9.4 * i) * t * 113, t * (163 * t - 89 - 110 * h))
			var ice := Color("#e0f5ff", minf(1, _powder * 1.4))
			draw_circle(dust, lerpf(1.0, 4.4, h), ice, true, -1, true)
			Glow.glow(self, dust, Vector2.ONE * (32 + 48 * h), Color(ice, _powder * 0.38))
