extends Node2D

const Bird := preload("res://scripts/effects/PaperSwallow.gd")
const BENDS := [
	Vector2(0, 0), Vector2(-61, -30), Vector2(-92, 19), Vector2(-139, -58),
	Vector2(-161, 28), Vector2(-198, -15), Vector2(-234, -67),
]
var _birds: Array[Bird] = []
var _clock := 0.0
var _spread := 0.0
var perched := 1
var turning := 1.0


static func perch(host: Node2D, number: int, size := 1.0, way := 1.0) -> Node2D:
	var flock := new()
	flock.scale = Vector2(size * way, size)
	flock.z_index = -1
	for i in mini(BENDS.size(), number):
		var wing := Bird.new()
		var ratio := 1.0 if i == 0 else 0.68 - 0.044 * i
		wing.scale = Vector2.ONE * ratio
		wing.modulate = Color.WHITE.darkened(i * 0.038)
		flock._birds.append(wing)
		flock.add_child(wing)
	host.add_child(flock)
	return flock


# Let the wake follow the wingbeats but keep the lead fold under the skis.
func carry(dt: float, boot: Vector2, spread: float, pitch: float) -> void:
	wheel(dt, boot, spread, pitch)
	position -= transform.basis_xform(_birds[0].position)


func wheel(dt: float, aim: Vector2, spread: float, pitch := 0.0) -> void:
	position = aim
	_spread = spread
	queue_redraw()
	_clock = fposmod(_clock + dt, TAU * 64)
	var phase := _clock * 10.0
	for i in _birds.size():
		var beat := phase - 1.45 * i
		var rest := Vector2(-36 * (i % perched), 1.5 * sin(_clock * 1.6 + i))
		_birds[i].modulate.a = 1.0 if i < perched else smoothstep(0.24, 0.72, spread)
		_birds[i].scale.x = _birds[i].scale.y * turning
		var at: Vector2 = rest.lerp(BENDS[i], spread)
		at.x -= 8.0 * spread * sin(_clock * 1.7 - 1.3 * i)
		at.y += spread * (3.7 * sin(beat) + 8.0 * sin(_clock * 3.1 + i))
		at.x *= turning
		_birds[i].pose(at, beat, pitch * turning + 0.085 * cos(beat), spread)


# A swirl of chaff and red thread. Keep the rail and the skier visible
# through it, even on the nearest bend.
func _draw() -> void:
	if _spread < 0.03:
		return
	for i in 24:
		var t := fmod(_clock * 0.95 + 0.17 * i, 1.0)
		var at := Vector2((-45 - 245 * t) * turning, sin(i * 5.7 + 7.0 * t) * (46 * t + 8) - 11)
		var tint := Color("#ffd27c") if i % 4 else Color("#ff6737")
		tint.a = 0.72 * _spread * sin(PI * t)
		draw_line(at - Vector2((10 - t * 8) * turning, 1), at, tint, 1.6, true)
