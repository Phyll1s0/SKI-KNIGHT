extends Node2D

# The orange ring has a fish in it. A cut from this bank frees the
# fish, whose wake joins two real lips. Either the skier or the current
# may reach the gap first. Wait for both skis to leave before draining.
const Land := preload("res://scripts/patrol/Relief.gd")
const Fish := preload("res://scripts/effects/ArcticChar.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Water := preload("res://scripts/patrol/SkimmingWater.gd")
const CUE := "挥剑引水"
const MARK := "trout_released"
# Pick a point well inside the receiving ice, not the edge of the mesh.
const BANKS := {"rime_tail": 3540, "horsehead": 11485, "standpipe": 1510,
	"vent_gorge": 8180, "rime_flume": 18266}
var _rider: CharacterBody2D
var _ring: Sprite2D
var _lip := Vector2.ZERO
var _far := Vector2.ZERO
var _bridge: Water
var _fish := Fish.new()
var _clock := 0.0
var _age := -1.0
var _channel := PackedVector2Array()
var _bank := PackedVector2Array()
var _side := 1
var _crossed := false
var _near := 0.0
var _knot: Vector2
var _float: Vector2
var _inlet := false
var _caught := false


static func tie(wing, pool, ring: Sprite2D) -> Node2D:
	var key: String = wing.route.id
	if not BANKS.has(key):
		return null
	var x: int = BANKS[key]
	for deck in wing.route.decks:
		var edge: PackedVector2Array = deck.surface
		if edge[0].x > x or edge[-1].x < x:
			continue
		var race := new()
		race.name = "SpringLink"
		race._rider = wing.rider
		race._inlet = key == "rime_tail"
		race._bank = edge
		race._side = pool._way
		race._lip = pool._roof[-1 if pool._way > 0 else 0]
		race._far = edge[0 if pool._way > 0 else -1]
		race._channel = PackedVector2Array([race._lip, race._far])
		if pool._way < 0:
			race._channel.reverse()
		race._bridge = Water.stretch(wing, race._lip, race._far)
		race._ring = ring
		race._float = Land.foot(pool._roof, pool._rim.x - pool._way * (181 if race._inlet else 132)) + Vector2.UP * 26
		race._knot = Land.foot(pool._roof, pool._rim.x + pool._way * 67) + Vector2.UP * 27
		pool.add_child(race)
		race._fish.golden = true
		race.add_child(race._fish)
		return race
	return null


func interrupt(foot: Vector2) -> void:
	_caught = false
	_crossed = false
	if _age >= 0 and not _over_water(foot):
		drain()


func _over_water(foot: Vector2) -> bool:
	# A hop, a stagger or a slow slide over the far seam is still part
	# of this crossing. Keep the plank under the full length of a ski.
	if foot.x < _channel[0].x - 60 or foot.x > _channel[-1].x + 60:
		return false
	var height := Land.foot(_channel, clampf(foot.x, _channel[0].x, _channel[-1].x)).y - foot.y
	return height >= -21 and height < 485


func drain() -> void:
	if _age >= 0:
		_bridge.open(false)
		_age = -1.0
		_ring.rotation = 0.0
		_ring.modulate = Color.WHITE
	_caught = false
	_crossed = false


func flow(dt: float, foot: Vector2, shelf: PackedVector2Array, rim: Vector2, landing: bool) -> void:
	_clock = fposmod(_clock + dt, TAU * 4)
	var approach := (rim.x - foot.x) * _side
	var on := _on(foot, shelf)
	var ahead: bool = Input.get_axis("move_left", "move_right") * _side > 0.14 and not _rider._brake_held
	if landing:
		_caught = on
	_near = 1.0 - smoothstep(170, 630, foot.distance_to(rim))
	var lesson = get_parent().get_parent().world.lesson
	if _age < 0:
		if approach < 352 and approach > -34 and on:
			if _inlet:
				lesson.fork(self, "attack", "挥剑割绳，救出金鳟")
			else:
				lesson.suggest(self, "attack", CUE)
		if on and (Blade.cut_reaches(_rider, to_global(rim + Vector2.UP * 37), Vector2(35, 32)) \
				or Blade.cut_reaches(_rider, to_global(_float), Vector2(25, 21)) \
				or Blade.cut_reaches(_rider, to_global(_knot), Vector2(18, 20))):
			_age = 0
			_caught = true
			if not _inlet: lesson.learned(CUE)
			SoundManager.play_ice_strike()
			_bridge.open(true)
	if _age >= 0:
		_age += dt
		var ice := _on(foot, _channel)
		if ice:
			_crossed = true
		if _crossed and _on(foot, _bank) and (foot.x - _far.x) * _side > 35:
			_crossed = false
			_caught = false
			_rider.warm_runners()
			SoundManager.play_clasp()
			if not GameManager.has_story_flag(MARK):
				GameManager.set_story_flag(MARK)
				SaveSystem.save_trail_mark(MARK)
		if (_age > 5.5 and not _over_water(foot)) or foot.y > maxf(_lip.y, _far.y) + 83 or approach > 466:
			drain()
	if not ahead or (not on and not (_age >= 0 and _on(foot, _channel))):
		_caught = false
	if _inlet and _caught and _age < 0 and approach > -28:
		# Let the first cut breathe, without holding someone who turns
		# around or wants to leave the shelf by jumping.
		_rider.velocity.x = minf(_rider.velocity.x, 360.0)
	elif _caught and (approach > 125 or _age >= 0):
		var speed := 483.0 if _age >= 0 else 372.0
		var vx: float = _rider.velocity.x * _side
		if vx >= 0:
			_rider.velocity.x = _side * maxf(vx, move_toward(vx, speed, 2300 * dt))
	_swim(rim)
	queue_redraw()


func _on(foot: Vector2, rail: PackedVector2Array) -> bool:
	return _rider.is_on_floor() and foot.x >= rail[0].x - 12 and foot.x <= rail[-1].x + 12 \
			and absf(Land.foot(rail, foot.x).y - foot.y) < 11


func _swim(rim: Vector2) -> void:
	var start := rim + Vector2.UP * 41
	if _age < 0:
		_fish.show()
		var beat := _clock * 3.25
		_fish.modulate.a = 0.64 + 0.36 * _near
		_fish.scale = Vector2.ONE * 0.48
		_fish.swim(start + Vector2(3 * cos(beat), 4 * sin(beat)), _side, 4 * beat, 0.13 * cos(beat), 0.0)
		_ring.rotation = 0.035 * _near * sin(beat)
		return
	_ring.rotation = _side * 0.38 * sin(_age * 15.0) * exp(-_age * 3.1)
	_ring.modulate = Color("#a8dbf9")
	var t := minf(1.0, _age * 817 / start.distance_to(_lip))
	_fish.visible = t < 1.0
	if _fish.visible:
		var at := start.lerp(_lip, t) + Vector2.UP * 141 * sin(t * PI)
		_fish.scale = Vector2.ONE * lerpf(0.48, 1.14, smoothstep(0, 0.42, t))
		_fish.swim(at, _side, _age * 17, -0.76 * cos(t * PI), 0)


func _draw() -> void:
	if _age < 0:
		var rope := PackedVector2Array([_float + Vector2.DOWN * 28, _float,
				_float.lerp(_fish.position, 0.44) + Vector2.DOWN * 13, _fish.position - Vector2(_side * 27, -11)])
		draw_polyline(rope, Color("#843329"), 5.0, true)
		draw_polyline(rope, Color("#ffc478"), 2.0, true)
		draw_circle(_float, 10, Color("#96392d"), true, -1, true)
		draw_circle(_float, 6, Color("#ffcf68"), true, -1, true)
		var cord := PackedVector2Array([_fish.position + Vector2(_side * 27, 12),
				_fish.position.lerp(_knot, 0.72) + Vector2.DOWN * 11, _knot, _knot + Vector2.DOWN * 28])
		draw_polyline(cord, Color("#803428"), 5.0, true)
		draw_polyline(cord, Color("#ffc579"), 2.0, true)
		draw_circle(_knot, 7, Color("#983424"), true, -1, true)
		draw_circle(_knot, 4, Color("#ffe486"), true, -1, true)
		Glow.glow(self, _fish.position, Vector2(44, 45), Color(1.0, 0.71, 0.22, 0.44 + 0.33 * _near))
	elif _fish.visible:
		for j in 13:
			var t := float(j) / 13.0
			var drop := _fish.position + Vector2(-_side * (29 + t * 106), sin(j * 9 + _clock * 14) * 13 + 28 * t)
			draw_circle(drop, 3.8 - 2.9 * t, Color(0.6, 0.94, 1.0, 0.74 * (1.0 - t)), true, -1, true)
