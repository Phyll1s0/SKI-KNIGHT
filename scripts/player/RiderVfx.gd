extends RefCounted

const _SKI_SPRAY_TEXTURE := preload("res://assets/generated/effects/ski_spray_effect.png")
const _BRAKE_SPRAY_TEXTURE := preload("res://assets/generated/effects/brake_spray_effect.png")
const _LANDING_PUFF_TEXTURE := preload("res://assets/generated/effects/landing_puff_effect.png")
const HUB := Vector2(128, 100)
const TIP_PIXELS := [Vector2(121,14),Vector2(198,36),Vector2(226,99),Vector2(207,156)]
const GLIDE_TIPS := {68:Vector2(115,7),78:Vector2(133,3),79:Vector2(174,20),
	80:Vector2(223,50),81:Vector2(235,78),69:Vector2(241,104),82:Vector2(225,133),70:Vector2(208,179)}

var ribbon := Node2D.new()
var rider: CharacterBody2D
var sprite: Sprite2D

func _init(body: CharacterBody2D, image: Sprite2D) -> void:
	rider = body
	sprite = image
	ribbon.z_index = 6
	ribbon.hide()
	rider.add_child(ribbon)

# The live ribbon, the ski camera and the projector all read the tip
# from the painted cel, including the low glide cut and the in-betweens.
static func blade_tip(frame: int) -> Vector2:
	var index := frame-11
	var halfway := frame in [57,58,59]
	if halfway: index = frame-57
	if not GLIDE_TIPS.has(frame) and (index < 0 or index > 3): return Vector2.ZERO
	var tip: Vector2 = GLIDE_TIPS[frame] - HUB if GLIDE_TIPS.has(frame) else TIP_PIXELS[index] - HUB
	if halfway:
		tip = tip.slerp(TIP_PIXELS[index + 1] - HUB, 0.5)
	return tip


func draw_blade(t: float, facing: int, powered: bool, contact_age: float, point: Vector2) -> void:
	var weight := sin(PI*t)
	if weight < 0.02: return
	var tip := blade_tip(sprite.frame)
	if tip == Vector2.ZERO:
		return
	var hub_local := sprite.get_rect().position + HUB
	var line := PackedVector2Array()
	var lights := PackedColorArray()
	var inside := PackedVector2Array()
	for i in 19:
		var u := i/18.0
		var ray := tip.rotated(-(1.0-u)*minf(t*4.6,1.32))
		ray.x *= facing
		var edge := hub_local+ray
		line.append(sprite.transform*edge)
		lights.append(Color(1.0,0.83,0.49,weight*u) if powered else Color(0.83,0.97,1.0,weight*u))
		inside.append(sprite.transform*(edge-ray.normalized()*(0.3+14.0*sin(PI*u)*weight)))
	inside.reverse()
	var tint := lights.duplicate()
	for pt in inside: tint.append(Color(0.20,0.72,0.98,0))
	ribbon.draw_polygon(line+inside,tint)
	ribbon.draw_polyline_colors(line,lights,1.8,true)
	if contact_age >= 0.0:
		_contact_fan(line[-1], facing, contact_age, point)


# Let the last sliver of snow travel from the painted blade to the actual
# impact, even for long-reach goggles. Never draw toward a prospective target.
func _contact_fan(tip: Vector2, facing: int, elapsed: float, point: Vector2) -> void:
	var flash := 1.0 - smoothstep(0.015, 0.065, elapsed)
	var strike := rider.to_local(point)
	var span := strike - tip
	if flash <= 0.0 or span.x * facing <= 2.0 or span.length() > 82.0:
		return
	var normal := span.orthogonal().normalized() * facing
	var width := minf(6.0, 0.16 * span.length()) * flash
	var belly := tip.lerp(strike, 0.44)
	ribbon.draw_colored_polygon(PackedVector2Array([
		tip, belly + normal * width, strike, belly - normal * width * 0.22,
	]), Color(0.91, 0.98, 1.0, flash * 0.81))

func spray(strength: float, burst: bool, grade: float, facing: int, braking: bool, icy: bool) -> void:
	var parent := rider.get_parent()
	if parent == null:
		return
	var speed := absf(rider.velocity.x)
	var travel_dir := signf(rider.velocity.x)
	if is_zero_approx(travel_dir):
		travel_dir = float(facing)
	var spray_dir := -travel_dir
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	var surface: int = rider.snow_contact.surface
	var wet := surface == Patch.SLUSH
	var grit := surface == Patch.SCREE
	# At full speed a new plume starts every three ticks. Shorten the wake,
	# not the burst that signals a landing or an edge bite.
	var glide := smoothstep(320.0, 580.0, speed) if not (burst or braking or wet or grit) else 0.0
	if not wet and not grit:
		snow_plume(parent, rider.global_position + Vector2(0,21), strength, burst, spray_dir,
				grade, braking and speed > 16.0, icy, glide)
	var count := roundi(lerpf(1.0, 9.0 if burst else 5.0, clampf(strength, 0.0, 1.0)))
	var base_color := Color(0.78, 0.95, 1.0, 0.76) if icy else Color(0.92, 0.98, 1.0, 0.82)
	if wet:
		base_color = Color("#b4f1f5c8")
	elif grit:
		base_color = Color("#ecbb8ac4")
		count = 5 if rider.snow_contact.shoulder > 0.25 else 1
	var life := lerpf(0.22, 0.16, glide)
	for _index in range(count):
		var fleck := Line2D.new()
		fleck.name = "PlayerSnowFleck"
		fleck.width = randf_range(1.0, 2.4)
		fleck.default_color = base_color
		fleck.z_index = -1
		fleck.rotation = grade
		var local_end := Vector2(
			spray_dir * randf_range(10.0, 34.0 + speed * 0.025),
			randf_range(-18.0, 7.0)
		)
		if wet:
			local_end.x *= lerpf(1.2, 1.9, strength)
			local_end.y = minf(-3, local_end.y)
			fleck.points = PackedVector2Array([Vector2.ZERO, local_end * 0.4 + Vector2.UP * 5, local_end])
		elif grit:
			fleck.width = randf_range(1.7, 3.4)
			fleck.points = PackedVector2Array([Vector2.ZERO, local_end * 0.11])
		else:
			fleck.points = PackedVector2Array([Vector2.ZERO, local_end])
		parent.add_child(fleck)
		fleck.global_position = rider.global_position + Vector2(0, 21) + Vector2(
			spray_dir * randf_range(14.0, 26.0), randf_range(-2.0, 2.0)).rotated(grade)
		var tween := fleck.create_tween()
		tween.tween_property(fleck, "position", fleck.position + Vector2(spray_dir * randf_range(10.0, 28.0), randf_range(-10.0, 5.0)), life)
		tween.parallel().tween_property(fleck, "modulate:a", 0.0, life)
		tween.tween_callback(fleck.queue_free)

# Unlike the loose spray, the two cuts stay on the bank as the tails sweep past.
func edge_marks(sole: float, grade: float, icy: bool, carving: bool) -> void:
	var span := clampf(absf(rider.velocity.x) * 0.11, 15.0, 56.0)
	if carving:
		span *= 0.58
	var tail := -signf(rider.velocity.x)
	for rail in 2:
		var mark := Line2D.new()
		mark.name = "EdgeMark"
		mark.width = 2.0 if carving else 1.25
		mark.default_color = Color("#f1ffff") if icy else Color("#78acbeae")
		mark.antialiased = true
		for i in 9:
			var t := i / 8.0
			mark.add_point(Vector2(tail * (8.0 + t * span), 1.0 + rail * 3.0 - t * t * 4.0))
		rider.get_parent().add_child(mark)
		mark.global_position = rider.global_position + Vector2.DOWN * sole
		mark.rotation = grade
		var fade := mark.create_tween()
		fade.tween_property(mark, "modulate:a", 0.0, 0.48)
		fade.tween_callback(mark.queue_free)

static func snow_plume(parent: Node, at: Vector2, strength: float, burst: bool, spray_dir: float, grade: float,
		is_braking: bool, icy: bool, glide := 0.0) -> void:
	var visual := Sprite2D.new()
	visual.name = "GeneratedSnowInteraction"
	visual.texture = _LANDING_PUFF_TEXTURE if burst else (_BRAKE_SPRAY_TEXTURE if is_braking else _SKI_SPRAY_TEXTURE)
	visual.flip_h = spray_dir > 0.0
	visual.z_index = -1
	visual.rotation = grade
	var base_scale := lerpf(0.11, 0.35, clampf(strength, 0.0, 1.0))
	var size := visual.texture.get_size()
	if burst:
		# The source is a ring seen from above. Project its near lip onto the slope.
		visual.region_enabled = true
		visual.region_rect = Rect2(0, size.y * 0.52, size.x, size.y * 0.48)
		visual.offset.y = -size.y * 0.18
		visual.scale = Vector2(1.2, 0.58) * base_scale
	else:
		visual.offset = Vector2(spray_dir * size.x * 0.34, -size.y * (0.39 if is_braking else 0.27))
		visual.scale = Vector2(1.0, 0.79 if is_braking else 0.60) * base_scale
	visual.modulate = Color(0.82, 0.96, 1.0, 0.72) if icy else Color(1.0, 1.0, 1.0, 0.82)
	parent.add_child(visual)
	visual.modulate.a *= clampf(strength * 0.9 + 0.22, 0.30, 1.0)
	visual.global_position = at + Vector2(0 if burst else spray_dir * 20.0, 0).rotated(grade)
	var tween := visual.create_tween().set_parallel(true)
	var life := lerpf(0.28, 0.18, glide)
	tween.tween_property(visual, "scale", visual.scale * 1.18, life)
	tween.tween_property(visual, "modulate:a", 0.0, life)
	tween.chain().tween_callback(visual.queue_free)
