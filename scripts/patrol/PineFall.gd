extends Node2D

const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Cone := preload("res://scripts/effects/AmberCone.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Trees := preload("res://assets/generated/foregrounds/alpine_treeline.webp")
const Land := preload("res://scripts/patrol/Relief.gd")
const Press := preload("res://scripts/patrol/ResinRun.gd")
const Post := preload("res://scripts/patrol/NutPost.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
# Hang low on the first straight and above the lip on later runs.
# Each roll runs out before the next rack, gate or patrol.
const PINES := {
	"white_mail": [[3540, 48, 1510]],
	"amber_west": [[10400, 50, 3020]],
	"spout_run": [[3750, 49, 1100], [20180, 152, 1930]],
	"sap_kiln": [[6120, 137, 2570]],
	"pink_pitch": [[5700, 49, 2610]],
	"frost_hand": [[7450, 53, 1660]],
	"sun_tree": [[4950, 149, 1940]],
	"long_wick": [[4490, 155, 3390]],
	"forage": [[14940, 51, 1730]],
}
const RADIUS := 25.0
var _rider: CharacterBody2D
var _ground: PackedVector2Array
var _cone := Cone.new()
var _post: Post
var _branch: Vector2
var _rest: Vector2
var _clock := 0.0
var _time := -1.0
var _length := 0.0
var _side := 1
var _stop := 0.0
var _trail := PackedVector2Array()


static func dress(wing) -> void:
	for p in PINES.get(wing.route.id, []):
		var pine := new()
		pine._rider = wing.rider
		pine._ground = wing.ground
		pine._length = p[2]
		pine.z_index = -1
		wing.add_child(pine)
		pine._hang(Land.foot(wing.ground, p[0]), p[1])
		pine._post = Post.hang(wing, p[0], p[2])


func _hang(at: Vector2, rise: float) -> void:
	_rest = at + Vector2.UP * rise
	var pine := Sprite2D.new()
	pine.texture = Trees
	pine.hframes = 3
	pine.vframes = 2
	pine.frame = 3
	pine.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pine.flip_h = get_parent().route.id in ["white_mail", "amber_west", "sun_tree", "forage"] or at.x > 19000
	var branch_side := -1 if pine.flip_h else 1
	var size := (0.86 if rise < 90 else 1.05) + fmod(at.x, 123) * 0.0016
	pine.position = Land.foot(_ground, at.x - branch_side * 118 * size) + Vector2.DOWN * 29
	pine.offset.y = -205
	pine.scale = Vector2.ONE * size
	pine.modulate = Color("#cad9fb") if pine.flip_h else Color("#fff1d5")
	pine.z_index = -4
	add_child(pine)
	_branch = pine.position + Vector2(123 * branch_side, -286) * size
	_cone.position = _rest
	add_child(_cone)


func _ready_to_roll() -> bool:
	return is_instance_valid(_rider) and not _rider._is_dead and not _rider.is_traversing_depth() \
			and not _rider.aboard_balloon and not SceneManager.is_world_input_blocked()


func _drop(side: int) -> void:
	_side = side
	_time = 0.0
	_stop = clampf(_rest.x + _side * _length, 94.0, _ground[-1].x - 94.0)
	_rider.warm_runners()
	SoundManager.play_clasp()


func _physics_process(dt: float) -> void:
	if not _ready_to_roll():
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if _time < 0.0:
		if absf(foot.x - _rest.x) > 1160:
			return
		_clock += dt
		var sway := sin(_clock * 1.95 + _rest.x)
		_cone.position = _rest + Vector2(7.0 * sway, 2.0 * sway * sway)
		_cone.rotation = 0.105 * sway
		if _post and absf(foot.x - _rest.x) < 390 and _rider.can_take_trail_action():
			_post.offer(foot - _rest, _rest.y < Land.foot(_ground, _rest.x).y - 85)
		if Blade.cut_reaches(_rider, _cone.global_position, Vector2(21, 27)) \
				and (_cone.position.x - foot.x) * _rider._strike_facing >= 0:
			_drop(_rider._strike_facing)
		elif absf(foot.x - _rest.x) < 143 and _rider.is_on_floor() and absf(_rider.velocity.x) > 155 \
				and not _rider._brake_held and GameManager.has_story_flag(Press.WAX) \
				and absf(foot.y - Land.foot(_ground, foot.x).y) < 8:
			_drop(signi(int(_rider.velocity.x)))
	else:
		_roll(dt)
	queue_redraw()


func _roll(dt: float) -> void:
	_time += dt
	var was := _cone.position.x
	var x := move_toward(was, _stop, 852 * dt)
	var foot := Land.foot(_ground, x)
	var bounce := absf(sin(_time * 8.1)) * maxf(0, 59 - 48 * _time)
	var air := _rest.y - 135 * _time + 920 * _time * _time
	_cone.position = Vector2(x, minf(air, foot.y - RADIUS - bounce))
	_cone.rotation += (x - was) / RADIUS
	var drift := foot + Vector2.UP * 3
	if _trail.is_empty() or absf(_trail[-1].x - x) > 14:
		_trail.append(drift)
		if _trail.size() > 58:
			_trail.remove_at(0)
	Patch.pack_drifts(get_parent(), minf(was, x) - 495, maxf(was, x) + 495)
	if x == _stop:
		if _post and _post.receive(_side):
			_cone.modulate.a = 0.0
		_cone.modulate.a = maxf(0.0, _cone.modulate.a - dt * 2.0)
		if _cone.modulate.a <= 0.0:
			set_physics_process(false)


func _draw() -> void:
	if _time < 0:
		var knot := _cone.position + Vector2.UP * 23
		var tie := _branch.lerp(knot, 0.58) + Vector2.RIGHT * 4 * sin(_clock * 1.96)
		var cord := PackedVector2Array([_branch,tie,knot])
		draw_polyline(cord, Color("#573244"), 3.4, true)
		draw_polyline(cord, Color("#fad394"), 1.1, true)
		for side in [-1, 1]:
			var pennant := Vector2(side * 22, -10 + side * 3 * sin(_clock * 4))
			draw_line(knot, knot + pennant, Color("#cb3024"), 4.5, true)
			draw_line(knot + pennant, knot + pennant * 1.4 + Vector2.DOWN * 6, Color("#eb5738"), 3, true)
		for i in 9:
			var t := fposmod(_clock * 1.31 + i * 0.216, 1)
			var p := _cone.position + Vector2(24 * sin(i * 5.3 + t * 3), t * 65 - 35)
			draw_circle(p, 1.8, Color(1, 0.8, 0.35, sin(t * PI)), true, -1.0, true)
		return
	var fade := _cone.modulate.a
	if fade <= 0:
		return
	var n := _trail.size()
	for i in range(1, n):
		var t := float(i) / n
		var gold := Color(1, 0.73, 0.27, t * fade)
		var point := _trail[i]
		draw_line(_trail[i - 1], point, gold, 3.5, true)
		if i % 3 == 0:
			Wash.glow(self, point, Vector2(61, 24), Color(gold, gold.a * 0.47))
		var phase := _time + i * 4.75
		draw_circle(point + Vector2(7 * cos(phase), -absf(sin(phase)) * t * 52),
				1 + t * 2, gold, true, -1.0, true)
