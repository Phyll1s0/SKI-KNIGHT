extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Mill := preload("res://scripts/effects/MailMill.gd")
const Flock := preload("res://scripts/effects/PostFlock.gd")
const Swallows := preload("res://scripts/patrol/SwallowPost.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
# Every press sits below a real deck, between two collection boxes.
# The deep trough opens onto the bag vent. The westbound return on
# White Mail reaches the way back to the bell hare.
const BAYS := {
	"rescue_post_sort": [3700, 2930, 4565, 198, 364],
	"white_mail": [13525, 12970, 14290, 161, 318],
	"spout_run": [18825, 18122, 19590, 137, 253],
}
var _rider: CharacterBody2D
var _press := Mill.new()
var _birds: Flock
var _rise := 0.0
var _time := 0.0
var _fall := false
var _ready_here := false
var _wait := 0.0
var _stamped := false
var _rest := 0.0
var _last := Vector2.INF


static func dress(wing) -> void:
	if BAYS.has(wing.route.id):
		mount(wing, wing.route.id)


static func mount(wing, key: String) -> void:
	var bay: Array = BAYS[key]
	var trough := new()
	trough.name = "SortingPress"
	trough._rider = wing.rider
	trough.process_physics_priority = wing.rider.process_physics_priority + 2
	trough.position = Land.foot(wing.ground, bay[0])
	trough.z_index = -1
	trough._rise = bay[4]
	trough._press.mount(bay[3], Land.foot(wing.ground, bay[1]) - trough.position,
			Land.foot(wing.ground, bay[2]) - trough.position, bay[4])
	trough.add_child(trough._press)
	var count := Swallows.stamps()
	if count > 0:
		trough._birds = Flock.perch(trough, count + 1, 0.87)
	wing.add_child(trough)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	visible = absf(foot.x) < 1590 and absf(foot.y) < 1110
	var active: bool = visible and _rider.can_take_trail_action()
	if not active or _last.distance_to(foot) > 95:
		_ready_here = false
		_fall = false
		_wait = 0
		_stamped = false
	_last = foot
	if not active:
		return
	_time = fposmod(_time + dt, TAU * 60)
	_rest = maxf(_rest - dt, 0)
	# The skis press the snow, never the bridge above it. The paper birds
	# can carry an earlier launch out to the edges of the powder.
	var on_snow := _rider.is_on_floor()
	var live := on_snow and absf(foot.y) < 56 and absf(foot.x) < (296 if _birds else 183)
	if on_snow:
		_fall = false
		if live:
			_wait += dt
			if _wait >= 0.27 and not _stamped:
				_stamp()
		else:
			_wait = 0
			_stamped = false
	elif _ready_here and _rider.velocity.y < -462 and Input.is_action_pressed("jump"):
		if not _stamped or _rest <= 0:
			_stamp()
		_launch()
	elif _fall:
		_rider.ease_descent(341)
	_ready_here = live
	_press.turn(dt, live)
	if _birds:
		var spread := 0.94 if _fall or live else 0.53
		var at := Vector2(146 * sin(_time * 2.3), -_rise * 0.61 + 18 * cos(_time * 5))
		if _fall:
			at = foot + Vector2(75, -76)
		_birds.turning = signf(cos(_time * 2.3)) if not _fall else 1.0
		_birds.wheel(dt, _birds.position.lerp(at, minf(dt * 6, 1)), spread)


func _stamp() -> void:
	_stamped = true
	_rest = 0.58
	_press.strike(_rider.velocity.x < 0)
	Patch.pack_drifts(get_parent(), position.x - 490, position.x + 490)
	SoundManager.play_clasp()


func _launch() -> void:
	_fall = true
	_rider._wind_foot = Vector2.INF
	_rider.velocity.y = -sqrt(2.0 * _rider.gravity * (_rise + 56))
	_rider.velocity.x = clampf(_rider.velocity.x, -288.0, 288.0)
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_page()
