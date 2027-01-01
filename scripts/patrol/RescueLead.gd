extends Node2D

# A rescue bell is caught on the broken stretcher. Free the line with
# the sword or thaw the clasp with the lamp from the forest. The cord
# repaired in the next room lets the same dog tow the skier uphill.
const Land := preload("res://scripts/patrol/Relief.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Hound := preload("res://scripts/effects/RescueDog.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const FREE := "stretcher_dog_free"
const STOPS := {
	"lost_train": Vector2(4170, 6510),
	"folded_wing": Vector2(9460, 11320),
	"camp_cloth": Vector2(7410, 9520),
	"empty_cage": Vector2(15910, 17600),
	"lens_cell": Vector2(5830, 8460),
}

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _dog := Hound.new()
var _start: Vector2
var _end: Vector2
var _knot: Vector2
var _station := ""
var _satchel: Sprite2D
var _clock := 0.0
var _flash := 0.0
var _thaw := 0.0
var _loose := false
var _hitched := false
var _pull := 0.0
var _buried := true
var _dig := 0.0
var _shine := 0.0
var _velocity := 0.0
var _facing := 1
var _wait := 0.0
var _hinted := false


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not STOPS.has(key) or (key != "lost_train" and not GameManager.has_story_flag(FREE)):
		return
	var post := new()
	post.name = "RescueLead"
	post._rider = wing.rider
	post._station = key
	post._bed = wing.ground
	post._start = Land.foot(wing.ground, STOPS[key].x)
	post._end = Land.foot(wing.ground, STOPS[key].y)
	post._loose = GameManager.has_story_flag(FREE)
	post.process_physics_priority = wing.rider.process_physics_priority + 1
	post.z_index = -1
	wing.add_child(post)
	post._mount()


func _mount() -> void:
	if _station == "lost_train":
		var wreck := Timber.mail_sled(self, Land.foot(_bed, _start.x - 205), true)
		wreck.z_index = -1
		_knot = _start + Vector2(-109, -38)
	add_child(_dog)
	_dog.position = _start
	_satchel = Timber.plant(self, Timber.MEDICINE, _end, 61, -1)
	_satchel.visible = false
	_buried = not GameManager.has_story_flag(_kit_flag())


func _kit_flag() -> String:
	return "hound_kit_" + _station


func _harness() -> bool:
	return GameManager.has_story_flag("swallow_haul") or GameManager.has_story_flag("rescue_kite")


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not _rider.can_take_trail_action():
		_drop()
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if foot.x < _start.x - 1320 or foot.x > _end.x + 1320:
		_drop()
		return
	_clock += dt
	_flash = maxf(0, _flash - 1.52 * dt)
	_shine = maxf(0, _shine - dt)
	var skiing := _rider.is_on_floor() and absf(foot.y - Land.foot(_bed, foot.x).y) < 9
	if not _hinted and TrailOptions.values.input_hints:
		_explain(foot, skiing, dt)
	if not _loose:
		_untie(foot, skiing, dt)
	else:
		_tow(foot, skiing, dt)
		_guide(foot, skiing, dt)
		_supply(foot, skiing, dt)
	var x := _dog.position.x
	var grade := Land.foot(_bed, x + 28) - Land.foot(_bed, x - 28)
	var rest := Hound.STAND
	if not _loose:
		rest = Hound.CALL
	elif _buried and _dig > 0 and _dig < 1 and _dog.position.x > _end.x - 84:
		rest = Hound.DIG
	elif not _hitched and absf(_velocity) < 12:
		rest = Hound.SIT
	_dog.move(Land.foot(_bed, x) + Vector2.DOWN * 2, grade.angle(), _facing, absf(_velocity), rest, dt)
	queue_redraw()


func _explain(foot: Vector2, skiing: bool, dt: float) -> void:
	# One short hint if somebody pauses at the unfamiliar hardware.
	if not skiing or absf(_rider.velocity.x) > 60 or absf(foot.x - _start.x) > 331:
		_wait = 0
		return
	_wait += dt
	if _wait < 0.85 or _hitched:
		return
	var line := ""
	if not _loose:
		line = "劈开断橇上的红扣。" if not Gifts.active(Gifts.LAMP) else "靠近红扣刹车，用灯融开冰。"
	elif _harness() and _station == "folded_wing":
		line = "在救援犬身边刹住，系绳上坡。"
	if line.is_empty():
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(line)
	_hinted = true


func _untie(foot: Vector2, skiing: bool, dt: float) -> void:
	var lit: bool = skiing and absf(foot.x - _knot.x) < 123 and _rider._brake_held and Gifts.active(Gifts.LAMP)
	_thaw = move_toward(_thaw, 1 if lit else 0, dt * 2.4)
	if _thaw < 1 and not Blade.cut_reaches(_rider, to_global(_knot)):
		return
	_loose = true
	_flash = 1
	GameManager.set_story_flag(FREE)
	SoundManager.play_clasp()
	SaveSystem.save()


func _drop() -> void:
	if _hitched:
		queue_redraw()
	_hitched = false
	_pull = 0
	_thaw = 0


func _tow(foot: Vector2, skiing: bool, dt: float) -> void:
	var gap := _dog.position.x - foot.x
	var along := Input.get_axis("move_left", "move_right")
	if not _hitched:
		if skiing and along >= -0.22 and _harness() and _rider._brake_held and absf(_rider.velocity.x) < 96 \
				and gap >= -45 and gap < 254 and _dog.position.x < _end.x - 365:
			_hitched = true
			SoundManager.play_clasp()
		return
	if not skiing or gap < -95 or gap > 385 or along < -0.22 or _dog.position.x >= _end.x - 90:
		_drop()
		return
	# Only supply the pull on a deliberate push. Braking, changing
	# direction, jumping and releasing the stick retain their usual feel.
	if _rider._brake_held or along <= 0.25 or gap < 102:
		_pull = 0
		return
	# The dog keeps its stride over powder. Do not build up a second
	# burst while the line is slack or the skier is holding still.
	var pace := 495 if GameManager.has_story_flag("cotton_reel") else 401
	_pull = move_toward(_pull, pace * along, 851.0 * dt)
	_rider.velocity.x = maxf(_pull, _rider.velocity.x)


func _guide(foot: Vector2, skiing: bool, dt: float) -> void:
	var x := _dog.position.x
	var lead := 252 if _hitched else 162
	var target := clampf(foot.x + lead, _start.x, _end.x - 78)
	if _buried and absf(foot.x - _end.x) < 465:
		target = _end.x - 52
	# Re-enter from offscreen on a long detour or a return by cable.
	if absf(x - foot.x) > 1350 and absf(x - target) > 1170:
		x = target - signf(target - x) * 805
		_velocity = signf(target - x) * 430
	if not skiing and absf(_rider.velocity.x) < 45 and foot.y < _dog.position.y - 130:
		target = x
	var desired := clampf((target - x) * 5.3, -594, 718)
	_velocity = move_toward(_velocity, desired, dt * 1780.0)
	_dog.position.x = clampf(x + _velocity * dt, _start.x, _end.x - 45)
	if absf(_velocity) > 40 and not _hitched:
		_facing = 1 if _velocity > 0 else -1
	elif _hitched or _dog.position.x >= _end.x - 84:
		_facing = 1
	else:
		_facing = -1 if foot.x < x else 1


func _supply(foot: Vector2, skiing: bool, dt: float) -> void:
	if not _buried or (_dig <= 0 and _dog.position.x < _end.x - 84):
		return
	_dig = minf(1.0, _dig + dt * 1.25)
	_satchel.visible = true
	_satchel.position.y = _end.y + 7 + 38 * (1.0 - _dig) - 18 * sin(_dig * PI)
	_satchel.modulate.a = _dig
	if _dig < 1 or not skiing or absf(foot.x - _end.x) > 103 or not _rider._brake_held:
		return
	# No ration is spent on a full health bar.
	if GameManager.player_hp >= GameManager.player_max_hp:
		return
	_buried = false
	_satchel.hide()
	_shine = 1.0
	GameManager.set_story_flag(_kit_flag())
	GameManager.heal(16)
	SoundManager.play_pickup()
	SaveSystem.save()


func _draw() -> void:
	if not _loose:
		_rope(_knot, to_local(_dog.hitch()), 6)
		Wash.glow(self, _knot, Vector2(78, 72), Color(1, 0.36, 0.16, 0.57 + _thaw * 0.4))
		draw_circle(_knot, 12, Color("#6a292d"), true, -1, true)
		draw_circle(_knot, 9, Color("#d63820"), true, -1, true)
		draw_arc(_knot, 10.2, 0, TAU, 19, Color("#ffd896"), 2.1, true)
		draw_arc(_knot, 15, -PI / 2, -PI / 2 + _thaw * TAU, 25, Color("#fff3dc"), 2.3, true)
	elif _hitched:
		_rope(to_local(_rider.global_position), to_local(_dog.hitch()), 2 if _rider.velocity.x > 100 else 12)
	elif _harness() and _dog.position.x < _end.x - 365:
		var end := to_local(_dog.hitch())
		_rope(end, end + Vector2(-64 * _facing, 26), 5)
	if _flash > 0.0:
		draw_arc(_knot, 12 + 63 * (1 - _flash), 0, TAU, 36, Color(1, 0.88, 0.51, _flash), 2, true)
	if _shine > 0 or _satchel.visible:
		var factor := _shine + _dig * (0.44 + 0.17 * sin(5 * _clock)) * float(_satchel.visible)
		Wash.glow(self, _end + Vector2.UP * 32, Vector2(75, 65), Color(0.4, 1, 0.74, factor))


func _rope(start: Vector2, end: Vector2, sag: float) -> void:
	var rope := PackedVector2Array()
	for i in 11:
		var t := i / 10.0
		rope.append(start.lerp(end, t) + Vector2.DOWN * sag * sin(t * PI))
	draw_polyline(rope, Color("#4e2334"), 4.4, true)
	draw_polyline(rope, Color("#f37947"), 2.2, true)
