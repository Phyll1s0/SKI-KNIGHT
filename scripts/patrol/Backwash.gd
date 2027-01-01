extends Node2D

# Water falls below the existing spans. A cut to the brass governor
# reverses it. Keep jump held to stay in the jet; the wet banks and
# the original west-facing sails remain usable in either direction.
const Land := preload("res://scripts/patrol/Relief.gd")
const Bow := preload("res://scripts/effects/SprayBow.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const AQUEDUCT := "upstream_aqueduct"
const SPILLWAY := "upstream_spillway"
# Valve x, takeoff lip above, upstream regulator and outflow.
const FALLS := {
	"hollow_aqueduct": [5780, 849, "", AQUEDUCT],
	"pendulum": [19374, 653, AQUEDUCT, ""],
	"rescue_sails_vale": [1556, 544, AQUEDUCT, SPILLWAY],
	"melt_nave": [10073, 822, SPILLWAY, ""]
}
var _rider: CharacterBody2D
var _bow := Bow.new()
var _site := ""
var _height := 0.0
var _pressure := 0.0
var _turn := false
var _rising := false
var _carried := false
var _planted := false
var _launched := false
var _bank := 0.0
var _last := Vector2.INF
var _fed := false
var _primed := false


static func dress(wing) -> void:
	if FALLS.has(wing.route.id):
		install(wing, wing.route.id)


static func install(wing, key: String) -> void:
	var line := new()
	line.name = "Backwash"
	line._site = key
	line._rider = wing.rider
	line.position = Land.foot(wing.ground, FALLS[key][0])
	line._height = line.position.y - FALLS[key][1]
	line._fed = FALLS[key][2] != "" and GameManager.has_story_flag(FALLS[key][2])
	line._primed = FALLS[key][3] != "" and GameManager.has_story_flag(FALLS[key][3])
	line.z_index = -1
	line.process_physics_priority = wing.rider.process_physics_priority + 3
	wing.add_child(line)
	line.add_child(line._bow)
	line._bow.pour(line._height, line._fork(), key == "melt_nave")


func _fork() -> bool:
	return _site == "melt_nave"


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	visible = absf(foot.x) < 1140 and absf(foot.y) < _height + 805
	var active: bool = visible and _rider.can_take_trail_action()
	var reset := _last.distance_to(foot) > 100
	_last = foot
	if not active or reset:
		_pressure = 0
		_carried = false
		_rising = false
		_turn = false
		_launched = false
		_planted = false
	if not visible:
		return
	_pressure = maxf(0, _pressure - dt)
	if active:
		_sluice(dt, foot)
		_planted = _rider.is_on_floor()
	_bow.move(dt, _pressure > 0 or _rising, float(_fed or _primed))


func _sluice(dt: float, foot: Vector2) -> void:
	var running := Input.is_action_pressed("jump")
	var stroke := absf(foot.x) < 169 and absf(foot.y) < 153 and Blade.cut_reaches(
			_rider, to_global(Vector2(0, -45)), Vector2(46, 49))
	if stroke and not _turn:
		_open()
	_turn = stroke
	if _rider.is_on_floor():
		_launched = false
		if _carried and foot.y < -_height + 86:
			_arrive()
		_rising = false
		_carried = false
		return
	if _carried:
		if _rising and running and foot.y > -_height + 57 and absf(foot.x) < 299:
			_ascend(dt, foot)
		else:
			_rising = false
		_rider.ease_descent(330)
		return
	# A fall from the bridge is not a launch, even when the player is
	# still holding jump. Re-enter only after putting a ski on a bank.
	if _planted:
		_launched = foot.y > -_height + 94 and _rider.velocity.y < -377
	if not running:
		_launched = false
	if not _launched or foot.y < -_height + 94 or foot.y > 37:
		return
	# A good jump from either lip of the spillway can turn the wheel
	# by momentum. A float or an upstream regulator works from rest.
	var vault := _site == "rescue_sails_vale" and foot.y < -147 and absf(_rider.velocity.x) > 337
	var float_ready := Gifts.active(Gifts.FLOAT_RING)
	var reach := 242 if vault or float_ready else 175
	if absf(foot.x) > reach or (_pressure <= 0 and not (vault or float_ready or _fed or _primed)):
		return
	if _pressure <= 0:
		_open()
	_rising = true
	_carried = true
	_bank = signf(Input.get_axis("move_left", "move_right"))
	if _bank == 0:
		_bank = -1 if foot.x < -24 else 1
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	_ascend(dt, foot)


func _open() -> void:
	if _pressure <= 0:
		SoundManager.play_ice_strike()
	_pressure = 4.5


func _ascend(dt: float, foot: Vector2) -> void:
	# Aim between the columns on the first two runs. At the foundry
	# the shaft is open at the top: choose the left or right spill.
	var steer := Input.get_axis("move_left", "move_right")
	var target := steer * 103
	var split := _fork()
	if split:
		if absf(steer) > 0.4:
			_bank = signf(steer)
		target = _bank * 278
	var x := clampf((target - foot.x) * 2.8, -341, 341)
	_rider.velocity.x = move_toward(_rider.velocity.x, x, 2550 * dt)
	_rider.velocity.y = minf(_rider.velocity.y, -594 if split else -555)


func _arrive() -> void:
	if not _primed and FALLS[_site][3] != "":
		_primed = true
		GameManager.set_story_flag(FALLS[_site][3])
		SaveSystem.save()
	_rider.warm_runners()
	SoundManager.play_home_bell(false)
