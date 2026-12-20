extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const HALF := 285.0
enum { POWDER, ICE, TRACK }
var kind: int
var runout := false
var engaged := true
var bed: PackedVector2Array
var half_width := HALF
var skier: CharacterBody2D


static func place(parent: Node2D, rider: CharacterBody2D, path: PackedVector2Array,
		x: float, width: float, surface: int, carry := false) -> Node2D:
	var strip := new()
	strip.bed = path
	strip.skier = rider
	strip.position = Land.foot(path, x)
	strip.half_width = width * 0.5
	strip.kind = surface
	strip.runout = carry
	strip.z_index = -2
	parent.add_child(strip)
	return strip


func _enter_tree() -> void:
	skier.snow_patches.append(self)


func _exit_tree() -> void:
	if is_instance_valid(skier):
		skier.snow_patches.erase(self)


# Sample the same profile we draw, before the brake, pose and stored strike.
# An overhead shelf can share every x coordinate with the valley floor.
func touches(foot: Vector2) -> bool:
	if not engaged:
		return false
	var at := to_local(foot)
	return absf(at.x) < half_width and absf(at.y + position.y - Land.foot(bed, at.x + position.x).y) < 16


func carry_speed(delta: float, direction: float, incoming: float) -> void:
	var speed: float = skier.velocity.x
	var along := direction * speed
	var limit: float = skier.trail_speed()
	if kind == POWDER:
		# A soft runout must still catch a skier holding forward. At low
		# speed the ordinary stride can always climb back out.
		if absf(speed) > 145:
			var cap := maxf(145.0, absf(incoming) - (485.0 if along > 0 else 950.0) * delta)
			skier.velocity.x = signf(speed) * minf(absf(speed), cap)
	elif kind == TRACK:
		# Ordinary uphill stride aims for walking speed. Recover the
		# incoming momentum, but never drive against braking or a turn.
		if along > 0 and incoming * direction >= 0:
			var base := maxf(absf(incoming), absf(speed))
			skier.velocity.x = signf(speed) * minf(limit, base + 640.0 * delta)
	elif along > 140:
		var pull := 335.0
		if runout and skier.get_floor_normal().x * signf(speed) < -0.08:
			pull = 1590.0
		skier.velocity.x = move_toward(speed, signf(speed) * limit, pull * delta)


func _draw() -> void:
	# The surface fades into the existing slope at its ends and into the
	# section below. Don't paint a second shelf over a one-way bridge.
	var rim := PackedVector2Array()
	var fade := PackedFloat32Array()
	var shape := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var ice := kind == ICE
	var grain := preload("res://assets/generated/terrain/training_powder_surface.png")
	if ice:
		grain = preload("res://assets/generated/terrain/glacier_cracked_surface.png")
	var tones := [Color("#f6fbff"), Color("#80e4fe"), Color("#eedbbe")]
	var samples := clampi(ceili(half_width * 0.23), 16, 104)
	var depth := minf(half_width * 0.3, 23 if runout else 63) if ice else 28.0
	for i in samples + 1:
		var t := float(i) / samples
		var x := lerpf(-half_width, half_width, t)
		var at := Land.foot(bed, position.x + x) - position
		var weight := smoothstep(0.0, 0.18, minf(t, 1.0 - t))
		if kind == POWDER:
			at.y -= weight * (10.0 + 3.6 * sin(x * 0.074) + 2.2 * cos(x * 0.13))
		at.y -= 2.0
		rim.append(at)
		fade.append(weight)
		shape.append(at)
		colors.append(Color(tones[kind], weight))
		uv.append(Vector2(0.035 + 0.86 * t, 0.31 + 0.22 * t))
	for i in range(samples, -1, -1):
		shape.append(rim[i] + Vector2.DOWN * (4 + depth * fade[i]))
		colors.append(Color(tones[kind], 0))
		uv.append(uv[i] + Vector2.DOWN * 0.14)
	draw_polygon(shape, colors, uv, grain)
	match kind:
		TRACK:
			for y in [3, 10]:
				_ridge(rim, fade, y + 1.8, 2.2, Color("#fffbecdf"))
				_ridge(rim, fade, y, 2.6, Color("#866346d9"))
		ICE:
			_ridge(rim, fade, 2, 4.4, Color("#66d3f8"))
			_ridge(rim, fade, 0, 2.2, Color("#e8ffff"))
			for i in range(3, samples - 2, 6):
				draw_line(rim[i] + Vector2(2, 6), rim[i + 2] + Vector2(-2, 4),
						Color("#ffffff", fade[i] * 0.75), 1.6, true)
		POWDER:
			_ridge(rim, fade, 6, 7.0, Color("#c9deefa8"))
			_ridge(rim, fade, 0, 4.8, Color("#f6fcff"))


func _ridge(rim: PackedVector2Array, alpha: PackedFloat32Array, y: float, width: float, tint: Color) -> void:
	var line := PackedVector2Array()
	var colors := PackedColorArray()
	for i in rim.size():
		line.append(rim[i] + Vector2.DOWN * y)
		colors.append(Color(tint, tint.a * alpha[i]))
	draw_polyline_colors(line, colors, width, true)
