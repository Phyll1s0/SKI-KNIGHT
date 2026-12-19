extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const HALF := 285.0
var ice := false
var runout := false
var bed: PackedVector2Array
var half_width := HALF
var skier: CharacterBody2D


static func place(parent: Node2D, rider: CharacterBody2D, path: PackedVector2Array,
		x: float, width: float, frozen: bool, carry := false) -> Node2D:
	var strip := new()
	strip.bed = path
	strip.skier = rider
	strip.position = Land.foot(path, x)
	strip.half_width = width * 0.5
	strip.ice = frozen
	strip.runout = carry
	strip.z_index = -2
	parent.add_child(strip)
	return strip


func _physics_process(delta: float) -> void:
	if not is_instance_valid(skier) or not skier.is_on_floor() or skier.is_traversing_depth() \
			or skier._is_dead or skier._hurt_control_timer > 0 or Input.is_action_pressed("brake"):
		return
	var point := to_local(skier.global_position)
	if absf(point.x) >= half_width or absf(point.y + 24 + position.y - Land.foot(bed, position.x + point.x).y) > 16:
		return
	if ice:
		skier.skim_ice(delta)
	var along := Input.get_axis("move_left", "move_right") * skier.velocity.x
	if runout and along > 140 and skier.get_floor_normal().x * signf(skier.velocity.x) < -0.08:
		# Preserve a committed uphill approach until the takeoff. Braking or
		# turning still ends the effect immediately.
		skier.velocity.x = move_toward(skier.velocity.x, signf(skier.velocity.x) * skier.trail_speed(), 1590 * delta)
	elif along >= 0:
		skier.velocity.x = glide(skier.velocity.x, skier.trail_speed(), delta)


# Fit a patch between landmarks. A speed change must never be necessary
# to make a jump, stop at a door, or finish a timed signal.
static func fit(room: Dictionary, activities: Array) -> float:
	var best := 1160.0
	var center := -1.0
	for segment in room.sections:
		if segment.has("signal") or segment.has("rise") or segment.has("bridge") or segment.has("steps") or segment.has("lower"):
			continue
		for part: float in [0.3, 0.5, 0.7]:
			var x: float = segment.start + segment.length * part
			var free := minf(x, room.width - x)
			for site in room.ports + room.stops:
				free = minf(free, absf(site.place.x - x))
			if free <= best:
				continue
			if activities.any(func(check): return absf(check.pos.x - x) < HALF + 160):
				continue
			if room.decks.any(func(deck): return deck.surface[0].x < x + HALF and deck.surface[-1].x > x - HALF):
				continue
			best = free
			center = x
	return center


func glide(speed: float, limit: float, delta: float) -> float:
	if absf(speed) < 145:
		return speed
	if ice:
		return move_toward(speed, signf(speed) * limit, 335.0 * delta)
	return move_toward(speed, signf(speed) * 145, 580.0 * delta)


func _draw() -> void:
	# Trace the actual snow edge with a tapered glaze or wind-packed ripples.
	for layer in 3:
		var strip := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 73:
			var t := i / 72.0
			var x := lerpf(-half_width, half_width, t)
			var at := Land.foot(bed, position.x + x) - position
			var fade := sin(PI * t)
			var tint := Color("#8de9fc") if ice else Color("#ecf6fa")
			if layer == 0:
				at.y += 7 if ice else 4
				tint = Color("#3685bc88") if ice else Color("#94b6d892")
			elif ice:
				at.y += layer * 5.0 - 6 + 2 * sin(14*t + layer)
				if layer == 2:
					tint = Color("#efffff")
					fade *= smoothstep(-0.4, 0.5, sin(t * 37))
			else:
				at.y += 4 - fade * (6 + 3 * sin(38*t) + 2 * cos(21*t)) * layer
			tint.a *= fade
			strip.append(at)
			colors.append(tint)
		draw_polyline_colors(strip, colors, 21.0 if layer == 0 else (2.3 if ice else 8.0), true)
