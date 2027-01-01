extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Cut := preload("res://scripts/patrol/SnowCut.gd")
const HALF := 285.0
enum { POWDER, ICE, TRACK, SCREE, SLUSH }
var kind: int
var runout := false
var engaged := true
var joint := false
var moored_ring := false
var bed: PackedVector2Array
var half_width := HALF
var skier: CharacterBody2D
var relief: ArrayMesh


static func place(parent: Node2D, rider: CharacterBody2D, path: PackedVector2Array,
		x: float, width: float, surface: int, carry := false) -> Node2D:
	var strip := new()
	strip.bed = path
	strip.skier = rider
	strip.position = Land.foot(path, x)
	strip.half_width = width * 0.5
	strip.kind = surface
	strip.runout = carry
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	strip.material = Cut.glaze()
	strip.z_index = -2
	parent.add_child(strip)
	return strip


# Keep the bank's existing relief and registration. A bridge over a
# drift must never turn into a speed strip along with the snow below it.
static func pack_drifts(wing, left: float, right: float) -> void:
	for bank in wing.rider.snow_patches:
		var at: Vector2 = wing.to_local(bank.global_position)
		if bank.kind == POWDER and at.x >= left and at.x <= right \
				and absf(at.y - Land.foot(wing.ground, at.x).y) < 5:
			bank.kind = TRACK
			bank.queue_redraw()


func _enter_tree() -> void:
	skier.snow_patches.append(self)


func _exit_tree() -> void:
	if is_instance_valid(skier):
		skier.snow_patches.erase(self)


# Sample the same profile we draw, before the brake, pose and stored strike.
# An overhead shelf can share every x coordinate with the valley floor.
func touches(foot: Vector2, tolerance := 16.0) -> bool:
	if not engaged:
		return false
	var at := to_local(foot)
	return absf(at.x) < half_width and absf(at.y + position.y - Land.foot(bed, at.x + position.x).y) < tolerance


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
	elif kind == ICE and along > 140:
		var pull := 335.0
		if runout and skier.get_floor_normal().x * signf(speed) < -0.08:
			pull = 1590.0
		skier.velocity.x = move_toward(speed, signf(speed) * limit, pull * delta)


func _draw() -> void:
	Cut.paint(self)
