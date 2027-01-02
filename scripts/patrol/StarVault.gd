extends Node2D

# A pair of stars leads to the lower bank. Each expedition can restore
# a third star above it. There is no floor in the projection: every
# contact is a single impulse, still subject to steering, cuts and gravity.
const Chart := preload("res://scripts/effects/StarChart.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Story := preload("res://scripts/patrol/TrailMotif.gd")
const Duet := preload("res://scripts/patrol/GongEcho.gd")
const ROOMS := ["hearth_bend", "undertone", "empty_cage"]
const RIDE := "按住踏星"
const CUT := "敲锣踏星"
# Projection, first two stars, ordinary bank, restored star, high bank.
const CHARTS := {
	"return_glow": [Chart.STAG, Vector2(10645,797), Vector2(11144,705), Vector2(11655,652),
			Vector2(11650,549), Vector2(12395,516)],
	"red_angle": [Chart.CRANE, Vector2(6460,802), Vector2(6980,711), Vector2(7615,743),
			Vector2(7500,566), Vector2(8132,513)],
	"ring_seat": [Chart.FISH, Vector2(18070,806), Vector2(17835,619), Vector2(17466,525),
			Vector2(17409,412), Vector2(16705,330)],
	"lens_cell": [Chart.FISH, Vector2(3510,735), Vector2(4090,659), Vector2(4730,951),
			Vector2(4635,681), Vector2(5390,864)],
}

var _rider: CharacterBody2D
var _chart := Chart.new()
var _plan: Array
var _side: int
var _seen := false
var _bonus := false
var _step := 0
var _move := 0.0
var _away := 0.0
var _clock := 0.0
var _last := Vector2.INF
var _flash := Vector2.ZERO
var _heat := 0.0
var _last_star := 0
var _trail := PackedVector2Array()
var _disc: Sprite2D
var _shade: Duet.Shade
var _echoing := false


static func lay(room: Dictionary) -> void:
	if not CHARTS.has(room.id) or room.has("projection"):
		return
	var plan: Array = CHARTS[room.id]
	var side := signf(plan[2].x - plan[1].x)
	var center: Vector2 = plan[1] + Vector2(side * 230, -135 if plan[0] == Chart.STAG else -154)
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(center + Vector2.UP * (98 if plan[0] == Chart.CRANE else 72))
	room.vistas = views
	room.projection = center


static func dress(wing) -> void:
	if not wing.route.has("projection"):
		return
	var vault := new()
	vault.name = "StarVault"
	vault._rider = wing.rider
	vault._plan = CHARTS[wing.route.id]
	vault.process_physics_priority = wing.rider.process_physics_priority + 2
	vault.z_index = -1
	wing.add_child(vault)
	vault._align(wing.ground, wing.route.projection)


func _align(bed: PackedVector2Array, center: Vector2) -> void:
	var first: Vector2 = _plan[1]
	_side = int(signf(_plan[2].x - first.x))
	var base := Land.foot(bed, first.x - _side * 106)
	add_child(_chart)
	_chart.project(_plan[0], base, center, _side, 416 if _plan[0] == Chart.STAG else 441)
	_seen = Story.recalled(_plan[0])
	if GameManager.has_story_flag(Duet.mark(ROOMS[_plan[0]])):
		_disc = Duet.Horn.disc(self, 46)
		_disc.position = base + Vector2(-7 * _side, -45)
		_shade = Duet.Shade.new()
		add_child(_shade)


func _restored() -> bool:
	return _seen or Gifts.active([Gifts.LAMP, Gifts.FLOAT_RING, Gifts.KITE][_plan[0]])


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var lead: Vector2 = _plan[1]
	var dx := (foot.x - lead.x) * _side
	visible = dx > -1240 and dx < 3150 and absf(foot.y - lead.y) < 1330
	var live: bool = _rider.can_link_trail_action(_last, foot, 155)
	_last = foot
	if not visible or not live:
		_reset()
		_away = 0
		if _shade:
			_shade.clear()
		return

	_clock = fposmod(_clock + dt, 100)
	_heat = maxf(0, _heat - dt * 1.6)
	_away = maxf(0, _away - dt)
	if _rider.is_on_floor():
		_reset()
		_away = 0
	elif _away > 0:
		_rider.ease_descent(604)
	if _step == 0:
		_bonus = _restored()
		_guide(foot, dx)
		_take_echo(foot, lead)
	var against := Input.get_axis("move_left", "move_right") * _side < -0.4
	if _echoing and (against or _rider._brake_held):
		_echoing = false
		_step = 3
	var jump := Input.is_action_pressed("jump") or _echoing
	if _shade:
		_shade.trace(_rider, dt, 0.46, 0.66 if _echoing else 0.0)
	if _step == 0 and _away <= 0 and jump and not against and not _rider.is_on_floor():
		var offset := foot - lead
		if _rider.velocity.y < 120 and _rider.velocity.x * _side > -35 and absf(offset.x) < 103 \
				and absf(offset.y) < 42:
			if not _echoing:
				get_parent().world.lesson.learned(RIDE)
			_bound(1, 2, foot, dt)
	elif _step > 0 and _step < 3:
		if not jump or against:
			_step = 3
		elif _rider.velocity.y > 0:
			var target := 2 if _step == 1 else 4
			var dist: Vector2 = foot - _plan[target]
			if absf(dist.x) < 70 and absf(dist.y) < 52:
				var goal := 4 if _bonus else 3
				_bound(target, goal if target == 2 else 5, foot, dt)
			elif dist.x * _side > 82:
				_step = 3

	if _away > 0:
		_trail.append(foot)
		if _trail.size() > 24:
			_trail.remove_at(0)
	_move = move_toward(_move, 1.0 if _away > 0 else 0.0, dt * 4)
	var nearby := 1.0 - smoothstep(122, 669, absf(dx))
	_chart.develop(dt, maxf(_move, nearby * (1.0 if _bonus else 0.8)), foot + Vector2.UP * 28)
	queue_redraw()


# The instrument for each animal takes the matching disc from the foundry.
# A downhill cut can call the image even without a held jump. Memories
# and equipped gifts still decide whether the third star is in the sky.
func _guide(foot: Vector2, dx: float) -> void:
	if not _rider.is_on_floor() or dx < -510 or dx > 74:
		return
	if absf(foot.y - Land.foot(get_parent().ground, foot.x).y) > 13:
		return
	var forward := _rider.velocity.x * _side
	if dx < -110 and forward <= 15:
		return
	var lesson = get_parent().world.lesson
	if _disc and not lesson.knows(CUT) and forward > 65.0:
		if dx < -116:
			lesson.suggest(self, "attack", CUT)
	elif dx >= -387 and forward > -35:
		lesson.suggest(self, "jump", RIDE)


func _take_echo(foot: Vector2, lead: Vector2) -> void:
	if not _disc or not _rider.is_on_floor() or _rider._brake_held:
		return
	if _rider.velocity.x * _side < 65 or _rider._strike_facing != _side:
		return
	var dx := (_disc.position.x - foot.x) * _side
	if dx < -11 or dx > 140 or absf(foot.y - Land.foot(get_parent().ground, foot.x).y) > 12:
		return
	if not Duet.Blade.cut_reaches(_rider, _disc.global_position, Vector2(19, 20)):
		return
	_echoing = true
	get_parent().world.lesson.learned(CUT)
	# The first step must still intersect the star. Leave a clear gap
	# above the moving nose of the skis as they pass over the lens.
	var span := maxf(0.39, absf(lead.x - foot.x) / 521.0)
	_rider.launch_from_sling((lead - foot) / span + Vector2.UP * _rider.gravity * span * 0.5)
	SoundManager.play_home_bell(false)


func _reset() -> void:
	_last_star = 0
	_echoing = false
	_step = 0
	_trail.clear()


func _bound(star: int, goal: int, foot: Vector2, dt: float) -> void:
	_flash = _plan[star]
	_heat = 1
	_step = 3 if goal in [3, 5] else star
	_last_star = star
	_away = 2.9
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	# Godot applies gravity before the next move. The extra dt keeps a
	# clean jump centred on its shelf without snapping the skier to it.
	var dist: Vector2 = _plan[goal] - foot
	var span := maxf(0.87, absf(dist.x) / 529.0)
	_rider.velocity = dist / span + Vector2.UP * _rider.gravity * (span + dt) * 0.5
	if star == 4:
		SoundManager.play_narrative_chime()
	else:
		SoundManager.play_clasp()


func _draw() -> void:
	var mark: Vector2 = _plan[1]
	for i in [1, 2, 4]:
		if i == 4 and not _bonus:
			continue
		var tone := Chart.AMBER if i == 4 else Chart.ICE
		var star: Vector2 = _plan[i]
		if i > 1:
			for j in 16:
				var t := fposmod(j / 16.0 + _clock * 0.34, 1)
				var p := mark.lerp(star, t) + Vector2.UP * (119 * t * (1 - t) * 4)
				draw_circle(p, 1.28 + _move, Color(tone, sin(t * PI)), true, -1, true)
		mark = star
		var size := 27.0 if not _step or _last_star < i else 11.0
		Wash.glow(self, star, Vector2.ONE * 54, Color("#031541cb"))
		draw_arc(star, size + 7, 0.25, PI - 0.25, 24, Color("#091737"), 5.2, true)
		draw_arc(star, size + 7, 0.25, PI - 0.25, 24, tone, 2.6, true)
		Chart.star(self, star, size, tone, _clock + i)
	for j in range(1, _trail.size()):
		var f := j / float(_trail.size())
		draw_line(_trail[j-1], _trail[j], Color(Chart.AMBER, f), 3.7 * f, true)
	if _heat > 0:
		var spread := 116 * (1 - _heat)
		for j in 13:
			var p := _flash + Vector2.RIGHT.rotated(j * TAU / 13) * spread * (1 + (j % 3) * 0.25)
			Chart.star(self, p, 7.5 * _heat, Color(Chart.AMBER, _heat), _clock + j)
