extends Node2D

# A lesson belongs to the save. Its short opening belongs to this landing.
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Snow := preload("res://scripts/patrol/SnowPatch.gd")
const SILK_TIME := 0.72
const KITE_DRAG := 2.1
const SETTLE_SPEED := 146.0
const BRACE_TIME := 0.24
const STEP_TIME := 0.48
const AMBER := Color("#ffdb82")

var water_takeoff := 0
var brace := 0.0
var foothold := 0.0
var _stepped := false
var _unfurled := false
var _tacked := false
var _silk := 0.0
var _kite: Sprite2D
var _cord := Vector2.ZERO
var _flash := 0.0
var _origin := Vector2.ZERO
var _water := false


func reset() -> void:
	_stepped = false
	_unfurled = false
	_flash = 0.0
	interrupt()
	queue_redraw()


func interrupt() -> void:
	water_takeoff = 0
	if brace > 0.0 or foothold > 0.0:
		queue_redraw()
	brace = 0.0
	foothold = 0.0
	_silk = 0.0
	_hide_kite()


func update(rider: CharacterBody2D, dt: float) -> void:
	var redraw := _flash > 0.0 or brace > 0.0 or foothold > 0.0
	_flash = maxf(0.0, _flash - dt)
	brace = maxf(0.0, brace - dt)
	foothold = maxf(0.0, foothold - dt)
	if rider.is_on_floor():
		water_takeoff = 0
		_stepped = false
		_unfurled = false
		_silk = 0.0
		foothold = 0.0
		if rider._brake_started and not rider._is_attacking and rider._stagger_timer <= 0.0 \
				and Gifts.active(Gifts.WHEEL):
			brace = BRACE_TIME
	else:
		brace = 0.0
	if not rider._brake_held:
		brace = 0.0
	if redraw or brace > 0.0:
		queue_redraw()


# A guard turns one incoming contact into a banked edge. Holding
# the brake before the encounter, facing away or crossing a boss cannot do it.
func catch_impact(rider: CharacterBody2D, at: Vector2) -> bool:
	var dx := at.x - rider.global_position.x
	if brace <= 0.0 or rider._is_attacking or dx * rider._facing <= 0.0 or not Gifts.active(Gifts.WHEEL):
		return false
	brace = 0.0
	_burst(Vector2(rider._facing * 20, -12))
	return true


# Share the same takeoff with the foundry prompt. A borrowed ring belongs
# to the exact pool at the boots, even under an overlapping return bridge.
func skim_pool(rider: CharacterBody2D) -> Snow:
	if rider.snow_contact.surface != Snow.SLUSH or rider._brake_held or absf(rider.velocity.x) < 175.0:
		return null
	var pool: Snow = rider._underfoot()
	if not pool or pool.kind != Snow.SLUSH or not Gifts.earned(Gifts.FLOAT_RING):
		return null
	if not pool.moored_ring and not EquipmentManager.refit_equipped(Gifts.FLOAT_RING.slot):
		return null
	return pool


func skip_water(rider: CharacterBody2D) -> bool:
	var pool := skim_pool(rider)
	if not pool:
		return false
	var speed := absf(rider.velocity.x)
	water_takeoff = pool.get_instance_id()
	rider.snow_contact.wet = 0.0
	rider.velocity.x = signf(rider.velocity.x) * minf(rider.trail_speed(), speed + 120.0)
	_burst(Vector2(-signf(rider.velocity.x) * 9.0, 22), true)
	return true


# A clean air cut opens one step. A second enemy on the same swing
# cannot refresh it, even if the player has already spent the step.
func find_foothold() -> void:
	if _stepped or not Gifts.active(Gifts.FLAG):
		return
	_stepped = true
	foothold = STEP_TIME
	queue_redraw()


func leap() -> bool:
	if foothold <= 0.0 or not Input.is_action_just_pressed("jump") or not Gifts.active(Gifts.FLAG):
		return false
	foothold = 0.0
	_burst(Vector2(0, 20))
	return true


# Unfurl on a fresh press during the descent, never on a planted
# takeoff. Keep the normal Carving impulse if that chord began a dash.
func glide(rider: CharacterBody2D, dt: float) -> void:
	if rider.is_on_floor() or rider.velocity.y <= 0.0 or not rider._brake_held or rider._hurt_control_timer > 0.0:
		_silk = 0.0
		_hide_kite()
		return
	if rider._brake_started and not _unfurled and Gifts.active(Gifts.KITE):
		_tacked = false
		_silk = SILK_TIME
		_unfurled = true
	if _silk <= 0 or not Gifts.active(Gifts.KITE):
		_silk = 0.0
		_hide_kite()
		return
	# The weaver's lining turns the kite once per flight. Reverse only
	# on deliberate countersteering and give up some of the carried speed.
	var steer := Input.get_axis("move_left", "move_right")
	if not _tacked and absf(steer) > 0.55 and steer * rider.velocity.x < -120 \
			and rider._carving_dash_timer <= 0 and rider._stagger_timer <= 0 and Gifts.can_tack():
		_tacked = true
		rider.velocity.x *= -0.8
		_burst(Vector2(0, -20))
		SoundManager.play_clasp()
	# Bring the line overhead to settle on a short shelf. Leaning into
	# the jump keeps the carry, including the speed left after a tack.
	if rider._carving_dash_timer <= 0:
		var pull := 1.0 - smoothstep(0.0, 0.55, absf(steer))
		rider.velocity.x *= exp(-KITE_DRAG * pull * minf(_silk, dt))
	var old := rider.velocity.y
	if old > SETTLE_SPEED:
		rider.velocity.y = move_toward(old, SETTLE_SPEED, 2550.0 * dt)
		# Only forgive the fall energy the line has actually absorbed.
		var dissipated: float = (old * old - rider.velocity.y * rider.velocity.y) / (2.0 * rider.gravity)
		rider._airborne_peak_y = minf(rider.global_position.y, rider._airborne_peak_y + dissipated)
	_silk = maxf(0.0, _silk - dt)
	_fly(rider, dt)


func _hide_kite() -> void:
	if _kite and _kite.visible:
		_kite.hide()
		queue_redraw()


func _fly(rider: CharacterBody2D, dt: float) -> void:
	if not _kite:
		_kite = Goods.at(self, Goods.FLIER, Vector2.ZERO, 58, -1)
		_kite.hide()
	var age := SILK_TIME - _silk
	var lean := clampf(rider.velocity.x / 620.0, -1.0, 1.0)
	var draft := Vector2(-50 * lean + sin(age * 10) * 7, -95 - cos(age * 11) * 5)
	if not _kite.visible:
		_kite.show()
		_cord = Vector2(0, -18)
	_cord = _cord.lerp(draft, 1.0 - exp(-20.0 * dt))
	_kite.position = _cord
	_kite.rotation = -0.31 * lean + sin(age * 12) * 0.11
	_kite.modulate.a = minf(smoothstep(0.0, 0.09, age), smoothstep(0.0, 0.09, _silk))
	queue_redraw()


func _burst(at: Vector2, water := false) -> void:
	_origin = global_position + at
	_water = water
	_flash = 0.26
	queue_redraw()


func _draw() -> void:
	if _kite and _kite.visible:
		var string := PackedVector2Array([Vector2(0, -6), _cord * 0.47 + Vector2(1, 1), _cord + Vector2(1, -13)])
		draw_polyline(string, Color("#493549", _kite.modulate.a * 0.65), 2.3, true)
		draw_polyline(string, Color("#ffe3ac", _kite.modulate.a), 1.15, true)
	if brace > 0.0:
		var side: int = get_parent()._facing
		var axis := 0.0 if side > 0 else PI
		draw_arc(Vector2(0,-9), 24, axis - 0.93, axis + 0.93, 12, Color(AMBER, brace / BRACE_TIME), 2.4, true)
	if foothold > 0.0:
		var tint := Color(AMBER, smoothstep(0.0, 0.18, foothold))
		draw_arc(Vector2(0,-31), 57, 1.08, 2.06, 16, tint, 2.4, true)
		draw_circle(Vector2(0, 31), 2.2, tint)
	if _flash > 0.0:
		var t := 1.0 - _flash / 0.26
		var at := to_local(_origin)
		var tint := Color(Color("#b2faff") if _water else AMBER, 1.0 - t)
		for i in 11:
			var ray := Vector2.from_angle(PI + (i + 0.5) * PI / 11) * (32 + 8 * (i % 4))
			var end := at + ray * t + Vector2.DOWN * (t * t * 22.0)
			draw_line(end - ray * 0.14, end, tint, 2.5, true)
