extends Node2D

# Cast three short runners in the old meltwater. Each trough can be
# worked locally, or skimmed with the ring from the glacier. The casts
# stay in place on the way back from the tongue of the great bell.
const Iron := preload("res://scripts/effects/Foundry.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
enum { STRIKE, LOAD, LEAP }
const CASTS := [
	[14423, "forge_striker", Vector2(149, -39)],
	[12725, "forge_treadle", Vector2(59, -6)],
	[11142, "forge_crown", Vector2(155, -157)],
]
const MOVES := ["attack", "brake", "jump"]
const CUES := ["敲钟浇轨", "压住铜轮", "跳起撞钟"]
const SKIM := "踏水浇轨"
const HEAT := Color("#ff7628")
const COOL := Color("#74e9ec")

var kind: int
var bank: Patch
var target: Vector2
var _rider: CharacterBody2D
var _pot: Sprite2D
var _jet: Polygon2D
var _mould: Sprite2D
var _handle: Sprite2D
var _light: PointLight2D
var _strip := PackedVector2Array()
var _clock := 0.0
var _age := -1.0
var _load := 0.0
var _lit := false


static func complete() -> bool:
	for entry in CASTS:
		if not GameManager.has_story_flag(entry[1]):
			return false
	return true


static func dress(wing) -> void:
	if wing.route.id != "ladle_yard":
		return
	for patch in wing.rider.snow_patches:
		if patch.get_parent() != wing or patch.kind != Patch.SLUSH or patch.bed != wing.ground:
			continue
		for i in CASTS.size():
			if absf(patch.position.x - CASTS[i][0]) > 32:
				continue
			var mould := new()
			mould.name = "Casting" + str(i)
			mould._rider = wing.rider
			mould.bank = patch
			mould.kind = i
			mould.position = patch.position
			mould.z_index = -1
			mould.process_physics_priority = wing.rider.process_physics_priority + 1
			wing.add_child(mould)
			mould._fit(wing)


func _fit(wing) -> void:
	var offset: Vector2 = CASTS[kind][2]
	target = Land.foot(bank.bed, position.x + offset.x) - position + Vector2.DOWN * offset.y
	var short := kind == LOAD
	_mould = Iron.piece(self, Iron.HEARTH, Vector2.DOWN * 4, 44 if short else 78)
	wing.lamps.append(_mould)
	_light = Lamp.spill(self, Vector2(0, -44), Vector2(298, 242), Lamp.AMBER, 0.76, -6, -1)
	if short:
		_handle = Iron.piece(self, Iron.DRUM, target + Vector2.UP * 18, 37)
	else:
		_jet = Polygon2D.new()
		_jet.visible = false
		_jet.vertex_colors = PackedColorArray([Color.BLACK, Color.RED, Color.YELLOW, Color.GREEN])
		_jet.material = ShaderMaterial.new()
		_jet.material.shader = preload("res://scripts/effects/MoltenCopper.gdshader")
		add_child(_jet)
		_pot = Iron.piece(self, Iron.LADLE, Vector2(19, -242), 119)
		_handle = Brass.piece(self, Brass.CHIME, target - Vector2.DOWN * 35, 64, Vector2(0.5, 0.04))
	for i in 45:
		var x := position.x + bank.half_width * (i / 22.0 - 1.0)
		_strip.append(Land.foot(bank.bed, x) - position)
	if GameManager.has_story_flag(CASTS[kind][1]):
		_age = 3
		_quench()


func _quench() -> void:
	bank.kind = Patch.TRACK
	bank.queue_redraw()
	_mould.modulate = Color("#8eceeb")
	_light.color = COOL
	_handle.modulate = Color("#a7def4")
	if _pot:
		_pot.modulate = Color("#8ba0bf")


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x) > 1330 and (_age < 0 or _age >= 3):
		return
	_clock += dt
	if _age < 0:
		_waiting(foot, dt)
	else:
		_age = minf(3, _age + dt)
	var pour := _stream()
	if _pot:
		_pot.rotation = -0.88 * pour
		_flow(pour)
		_handle.rotation = sin(_clock * 6.75) * (0.07 + 0.68 * pour)
	else:
		_handle.rotation = _load * 1.2 + maxf(0, _age) * 2
		_handle.position.y = target.y - 18 + 10 * _load
	_light.energy = 0.68 + 0.06 * sin(_clock * 4.4) + 0.89 * pour + 0.31 * _load
	if _age >= 0:
		_light.color = Lamp.AMBER.lerp(COOL, smoothstep(0.68, 1.75, _age))
	queue_redraw()


func _waiting(foot: Vector2, dt: float) -> void:
	if not _rider.can_take_trail_action():
		_load = 0.0
		return
	var gap := foot - target
	var on_bank := _rider.is_on_floor() and bank.touches(_rider.global_position + Vector2.DOWN * 24)
	var skipped: bool = _rider._parcel_moves.water_takeoff == bank.get_instance_id() and not _rider.is_on_floor()
	var release := skipped
	_lit = Gifts.active(Gifts.LAMP) and _rider._brake_held and on_bank
	match kind:
		STRIKE:
			release = release or Brass.cut_reaches(_rider, to_global(target), Vector2(22, 25))
		LOAD:
			var pressed: bool = on_bank and absf(gap.x) <= 79 and _rider._brake_held
			# The refitted helmet can bank the impact in one deliberate brake.
			var bite: bool = pressed and _rider._brake_started and absf(_rider.velocity.x) >= 150.0 \
					and Gifts.active(Gifts.WHEEL)
			_load = 1.0 if bite else move_toward(_load, 1.0 if pressed else 0.0, 3.0 * dt)
			release = release or _load >= 1
		LEAP:
			if not _rider.is_on_floor() and absf(gap.x) < 67 and gap.y > -29 and gap.y < 70:
				release = true
	var lesson = get_parent().world.lesson
	if release:
		lesson.learned(SKIM if skipped else CUES[kind])
		_cast()
	elif on_bank and _rider._parcel_moves.skim_pool(_rider) == bank:
		lesson.suggest(self, "jump", SKIM)
	elif _rider.is_on_floor() and absf(gap.x) < 392 \
			and (absf(gap.x) < 115 or gap.x * _rider.velocity.x < 0.0):
		# The moulds are visible from the return bridge. Teach the gesture
		# on the approach to this bank, never on the lane above it.
		var snow := Land.foot(bank.bed, foot.x + position.x)
		if absf(snow.y - position.y - foot.y) < 14:
			lesson.suggest(self, MOVES[kind], CUES[kind])


func _cast() -> void:
	_age = 0
	_lit = false
	_quench()
	GameManager.set_story_flag(CASTS[kind][1])
	SoundManager.play_home_bell(complete())
	SaveSystem.save()


func _stream() -> float:
	return smoothstep(0.0, 0.25, _age) * (1.0 - smoothstep(0.79, 1.33, _age))


func _draw() -> void:
	var pour := _stream()
	var done := _age >= 0
	if _pot:
		var pivot := _handle.position
		Iron.chain(self, pivot + Vector2.UP * 440, pivot, 5)
		for pin in Iron.EYES:
			var eye: Vector2 = _pot.position + ((pin - Iron.PINS[Iron.LADLE]) * _pot.scale).rotated(_pot.rotation)
			Iron.chain(self, Vector2(eye.x, -622), eye)
		if pour > 0.12:
			_sparks(pour)
	else:
		draw_line(target + Vector2(-76, 0), target + Vector2(70, 0), Color("#48243a"), 11, true)
		draw_line(target + Vector2(-76, 0), target + Vector2(70, 0), Color("#f5bd67"), 5, true)
	if done:
		_runner()
	else:
		var heat := 0.53 + 0.14 * sin(5.4 * _clock)
		Wash.glow(self, target, Vector2(87, 75), Color(HEAT, heat))
		if _lit:
			draw_arc(target, 48 + 7 * sin(_clock * 5), 0, TAU, 32, Color("#fff6c6"), 2.2, true)
	Wash.glow(self, Vector2.UP * 36, Vector2(153, 107), Color(COOL if done and _age > 1.22 else HEAT, 0.4 + 0.45 * pour))


func _runner() -> void:
	var reach := clampi(ceili(_age * 22.0), 1, 22)
	var edge := _strip.slice(22 - reach, 23 + reach)
	var metal := Color("#ffda80").lerp(COOL, smoothstep(0.88, 1.52, _age))
	draw_polyline(edge, Color("#904428"), 7, true)
	draw_polyline(edge, metal, 2.2, true)
	for i in range(0, edge.size(), 3):
		draw_line(edge[i], edge[i] + Vector2.DOWN * 8, Color("#edaa65"), 4, true)
	if _age < 2.3:
		for i in 55:
			var t := fposmod(_age * 1.39 + i * 0.056, 1)
			var at := edge[(i * 7) % edge.size()] + Vector2(32 * t * sin(i * 5), -79 * t)
			draw_line(at, at + Vector2(3 * sin(2.1 * i), 4 * t + 2),
					Color(metal, sin(t * PI) * (1 - _age / 2.3)), 1.2 + sin(i * 21) * 0.46, true)


func _flow(strength: float) -> void:
	_jet.visible = strength > 0.1
	if not _jet.visible:
		return
	var lip := _pot.position + ((Iron.SPOUT - Iron.PINS[Iron.LADLE]) * _pot.scale).rotated(_pot.rotation)
	var end := Vector2(-36, -62)
	var half := Vector2.RIGHT * 45
	_jet.polygon = PackedVector2Array([lip - half, lip + half, end + half, end - half])
	_jet.material.set_shader_parameter("elapsed", _age)
	_jet.material.set_shader_parameter("strength", strength)


func _sparks(strength: float) -> void:
	Wash.glow(self, Vector2(-36, -62), Vector2(110, 78), Color(1, 0.49, 0.06, strength))
	for i in 47:
		var t := fposmod(i * 0.237 + 1.63 * _clock, 1)
		var at := Vector2(-36, -62) + Vector2(t * 109 * sin(3.6 * i), -sin(t * PI) * (19 + 37 * absf(cos(i))))
		draw_line(at, at + Vector2(4 * sin(3.6 * i), -5 * cos(t * PI)),
				Color(1, 0.82, 0.36, strength * sin(PI * t)), 1.46, true)
