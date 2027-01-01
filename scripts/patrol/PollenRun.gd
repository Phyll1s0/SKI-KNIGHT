extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Flowers := preload("res://scripts/effects/AlpineGarden.gd")
const Post := preload("res://scripts/patrol/SwallowPost.gd")
const Flock := preload("res://scripts/effects/PostFlock.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const BULBS := ["sun_cup", "high_poppy", "glacier_lilies"]
const MEDICINE := "dried_bouquet"

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _rows: Array[Flowers] = []
var _notes: Array
var _flock: Flock
var _carry := -1.0
var _clock := 0.0
var _east := false
var _draft := false
var _glow := 0.0
var _gust := 0.0
var _seed := Vector2.ZERO


static func complete() -> bool:
	for bulb in BULBS:
		if not GameManager.has_story_flag(bulb):
			return false
	return true


static func dress(wing) -> void:
	var east: bool = wing.route.id == "blue_rise"
	if (not east and wing.route.id != "long_gaze") or (east and not complete()):
		return
	var meadow := new()
	meadow.name = "PollenRun"
	meadow._rider = wing.rider
	meadow._bed = wing.ground
	meadow.z_index = -1
	meadow.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(meadow)
	meadow._grow(wing, east)


func _grow(wing, east: bool) -> void:
	_east = east
	if east:
		_plant(_bed, 880, 2, 532, 121, 13, true)
		return
	_notes = wing.activities.filter(func(a): return a.kind == "star" and a.has("tone"))
	_plant(_bed, 1300, 0, 1050, 161, 19, GameManager.has_story_flag(BULBS[0]))
	_plant(_bed, 3570, 1, 884, 136, 15, GameManager.has_story_flag(BULBS[1]))
	_plant(wing.route.high_span, 6410, 2, 544, 145, 11, GameManager.has_story_flag(BULBS[2]))
	_plant(_bed, 7750, 0, 783, 143, 15, complete())
	_seed = _rows[1].root + Vector2.UP * 138
	var birds := Post.stamps()
	if birds and not GameManager.has_story_flag(BULBS[1]):
		_flock = Flock.perch(self, birds)
		_flock.perched = birds


func _plant(snow: PackedVector2Array, x: float, kind: int, span: float, height: float, count: int, alive: bool) -> void:
	var row := Flowers.new()
	row.plant(snow, x, kind, span, height, count)
	add_child(row)
	_rows.append(row)
	if alive:
		row.flower(1, true)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var at := to_local(_rider.global_position)
	for row in _rows:
		row.sway(dt, at.x)
	if not _rider.can_take_trail_action():
		_draft = false
		return
	_clock += dt
	_glow = maxf(0, _glow - dt)
	_gust = maxf(0, _gust - dt)
	if _east:
		_lift(at)
	else:
		_meadow(at, dt)
	queue_redraw()


func _meadow(at: Vector2, dt: float) -> void:
	var grounded := _rider.is_on_floor() and absf(at.y + 24 - Land.foot(_bed, at.x).y) < 8
	if grounded and absf(at.x - _rows[0].root.x) < 187:
		_open(0)
	if _flock:
		_fetch(at, dt)
	if not _rider.is_on_floor() and at.distance_to(_seed) < 72:
		_open(1)
	if _notes.size() == 2 and _notes[0].down and _notes[1].down:
		_open(2)
	if grounded and absf(at.x - _rows[3].root.x) < 166 and complete() and not GameManager.has_story_flag(MEDICINE) \
			and GameManager.player_hp < GameManager.player_max_hp:
		GameManager.heal(20)
		GameManager.set_story_flag(MEDICINE)
		_glow = 1.1
		SoundManager.play_pickup()
		SaveSystem.save()


func _open(i: int) -> void:
	if GameManager.has_story_flag(BULBS[i]):
		return
	var way := -1 if _rider.velocity.x < 0 else 1
	_rows[i].flower(way)
	GameManager.set_story_flag(BULBS[i])
	if complete():
		_rows[3].flower(way)
		SoundManager.play_narrative_chime()
	else:
		SoundManager.play_page()
	SaveSystem.save()


func _fetch(at: Vector2, dt: float) -> void:
	var start := Land.foot(_bed, 3030) + Vector2.UP * 40
	if _carry < 0 and absf(at.x - start.x) < 238 and absf(at.y - start.y) < 249:
		_carry = 0
	if _carry >= 0:
		_carry += dt
	var s := smoothstep(0, 0.97, _carry)
	var p := start.lerp(_seed, s) + Vector2.UP * sin(PI * s) * 115
	var leave := maxf(0, _carry - 0.97)
	p += Vector2(415, -238) * leave
	_flock.wheel(dt, p, smoothstep(0.0, 0.2, _carry), -0.45 * cos(s * PI))
	_flock.modulate.a = 1.0 - smoothstep(0.6, 1.4, leave)
	if leave > 0:
		_open(1)
	if leave > 1.5:
		_flock.queue_free()
		_flock = null


# Carry pollen across the pass. Only a deliberate uphill jump on the
# lower drift catches the column, never a step off the old high route.
func _lift(at: Vector2) -> void:
	if _rider.is_on_floor():
		_draft = false
	if _draft:
		_rider.ease_descent(484)
		return
	if not Input.is_action_pressed("jump") or _rider.velocity.y > -420 or _rider._brake_held:
		return
	var foot := to_local(_rider._wind_foot)
	if not foot.is_finite() or absf(foot.x - _rows[0].root.x) > 153 or absf(foot.y - Land.foot(_bed, foot.x).y) > 6 \
			or _rider.velocity.x <= 70 or at.distance_to(foot) > 84:
		return
	_rider._wind_foot = Vector2.INF
	_rider.velocity.y = -sqrt(2.0 * _rider.gravity * (foot.y - 622))
	_rider.velocity.x = clampf(1270 - foot.x, 252, 483)
	_rider.trail_imprint.take_wind(_rider)
	_draft = true
	_gust = 1.4
	_rows[0].flower(1)
	SoundManager.play_page()


func _draw() -> void:
	if not _east:
		if not GameManager.has_story_flag(BULBS[1]):
			Wash.glow(self, _seed, Vector2(77, 72), Color("#ff854694"))
			for i in 23:
				var t := _clock * 2.2 + i * 2.4
				var at := _seed + Vector2(cos(t) * (11 + i), sin(t) * 17 - i * cos(t * 0.5))
				draw_circle(at, 2.4 + (i % 4), Color("#fff9bd") if i % 3 else Color("#ff6337"))
		if _glow > 0:
			Wash.glow(self, _rows[3].root + Vector2.UP * 48, Vector2(242, 164), Color(1, 0.91, 0.34, _glow * 0.69))
		return
	for i in 50:
		var t := fposmod(_clock * 0.72 + 0.134 * i, 1.0)
		var p := _rows[0].root + Vector2(t * t * 351 + 76 * sin(t * 5 + i), -340 * t)
		var c := Color(0.66, 0.94, 1.0, sin(t * PI) * (0.58 + 0.30 * _gust))
		draw_line(p, p + Vector2(5 * sin(t * 8 + i), -3 - 6 * _gust), c, 2.3 + (i % 3), true)
