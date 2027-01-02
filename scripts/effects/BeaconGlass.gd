extends Node2D

# One set of lamps travels from the ridge to the three signal flags. The
# plate belongs to the lamp, so the address doesn't change in flight.
const Calf := preload("res://scripts/effects/StarWhale.gd")
const Lamp := preload("res://scripts/effects/DoorLight.gd")
const Bird := preload("res://scripts/effects/WellMirror.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Chart := preload("res://scripts/effects/StarChart.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const HAMLET := preload("res://assets/generated/foregrounds/village_beacons.png")
const POST := preload("res://assets/generated/foregrounds/postal_rest_house.png")
const CABIN := preload("res://assets/generated/foregrounds/foothill_cabin.webp")
const GLASS := preload("res://scripts/effects/BeaconGlass.gdshader")
const FORGE := Rect2(6, 4, 1275, 679)
const HOOK := Rect2(1372, 2, 344, 682)
const PIN := Rect2(1781, 27, 390, 685)
const SCENES := [POST, HAMLET, CABIN]
const BLUE := Color("#7ce6ff")
const FLIGHT := [
	[Calf.COAST, Vector2(0.385, 0.385), Vector2(51, -112)],
	[Calf.SURGE, Vector2(-0.352, 0.352), Vector2(-42, -109)],
	[Calf.BREACH, Vector2(0.404, 0.404), Vector2(48, -129)]
]
const HEIGHT := 88.0
const CENTER := Vector2(0, 36)
const STOP := Vector2(92, -94)
const FACING := Vector2(266, -154)

var _id := 0
var _lantern := Lamp.new()
var _vane: Sprite2D
var _window: Sprite2D
var _film := ShaderMaterial.new()
var _sign: Node2D
var _gate: Vector2
var _clock := 0.0
var _lit := 0.0
var _on := false
var _link := Vector2.INF
var _swing := 0.0
var _unhook := Vector2.INF
var _chase := 0.0
var _home := 0.0
var _onboard := false
var _free := false
var _bearer: Sprite2D
var _calf: Calf
var _berth: Vector2
var _transit := 0.0
var _reach := 0.0
var pick: Vector2


static func medal(host: Node2D, at: Vector2, size: float) -> Sprite2D:
	var button := Tray.sprite(host, PIN, size, at, HAMLET)
	button.offset.y = PIN.size.y * 0.37
	return button


func hang(ground: PackedVector2Array, number: int, catch_at: Vector2, flag: Vector2,
		flock: bool, packed: bool, lit: bool) -> void:
	_id = number
	_gate = flag
	_link = _post(ground, catch_at - CENTER)
	_sign = Lamp.signboard(self, _gate + STOP + Vector2(0, 43), number, 29)
	Lamp.piece(self, Lamp.MAST, Land.foot(ground, flag.x + STOP.x) + Vector2.DOWN * 4,
			Land.foot(ground, flag.x + STOP.x).y - flag.y + 95).z_index = -1
	_onboard = packed or lit
	_free = flock
	_lit = float(lit)
	_on = lit
	_home = float(lit)
	_chase = float(_onboard)
	_vane = medal(self, _link, 40.0 if number == 1 else 65.0)
	_lantern.hang(self, number, HEIGHT)
	if flock:
		_bearer = Bird.sunbird(self, 95)
		_bearer.z_index = 1
	_mirage()


func _post(ground: PackedVector2Array, ring: Vector2) -> Vector2:
	# On a downhill, the base is uphill of the hook. Solve for the
	# snow under the base while keeping the ring at its playable height.
	var scale_y := 0.30
	var toe: Vector2
	for i in 5:
		toe = Land.foot(ground, ring.x - 219 * scale_y) + Vector2.DOWN * 4
		scale_y = (toe.y - ring.y) / 533.0
	var upright := Tray.sprite(self, HOOK, HOOK.size.y * scale_y, toe, HAMLET)
	upright.offset = HOOK.get_center() - Vector2(1452, 674)
	upright.z_index = -1
	return toe + Vector2(219, -533) * scale_y


func _mirage() -> void:
	var sheet: Texture2D = SCENES[_id]
	var cut := FORGE if _id == 1 else Rect2(Vector2.ZERO, sheet.get_size())
	var arch := _gate + FACING
	if _id == 1:
		arch.y += 52
	_window = Tray.sprite(self, cut, 164 if _id == 1 else 184, arch, sheet)
	_window.z_index = -3
	_film.shader = GLASS
	var pt := cut.position / sheet.get_size()
	var extent := cut.size / sheet.get_size()
	_film.set_shader_parameter("bounds", Vector4(pt.x, pt.y, extent.x, extent.y))
	_window.material = _film


# There is only one numbered lamp. A calf carries a missed one down
# the mountain, then waits just uphill of the matching post. On the
# way back the hook is still usable, even with the original goggles.
func lend_fin(ground: PackedVector2Array) -> void:
	if _onboard:
		return
	_calf = Calf.new()
	_calf.scale = FLIGHT[_id][1]
	add_child(_calf)
	_berth = Land.foot(ground, _gate.x - 429) + Vector2.UP * 168.0 - CENTER


func _carry(foot: Vector2, center: Vector2, swing: float, dt: float) -> Vector2:
	_transit = smoothstep(_link.x + 693, _berth.x - 718, foot.x)
	var bank := _berth + Vector2(32 * sin(_clock * 2.0), 11 * swing)
	# The calf can rise with a jump on the steep final bend. Its
	# lowest pass still clears a skier coasting underneath it.
	var lift := clampf(bank.y + CENTER.y - (foot.y - 54), 0.0, 158.0)
	lift *= 1.0 - smoothstep(146, 375, absf(foot.x - bank.x))
	_reach = move_toward(_reach, lift, 568 * dt)
	bank.y -= _reach
	var sky := center.lerp(bank, _transit)
	sky.y -= sin(PI * _transit) * 682
	_calf.visible = _transit > 0
	if _calf.visible:
		_calf.modulate.a = smoothstep(0.0, 0.17, _transit)
		_calf.position = sky + FLIGHT[_id][2]
		_calf.swim(_clock, 0.065 * swing, FLIGHT[_id][0])
	return sky


func returned() -> bool:
	return _transit >= 1.0 and not _onboard


func rest_y() -> float:
	return _link.y + CENTER.y


func take() -> void:
	_unhook = _lantern.position
	if _calf and _calf.visible:
		var lift := create_tween().set_parallel()
		var exit := Vector2(267 * signf(_calf.scale.x), -172)
		lift.tween_property(_calf, "position", _calf.position + exit, 0.72)
		lift.tween_property(_calf, "modulate:a", 0, 0.72).set_trans(Tween.TRANS_QUAD)
	_transit = 0.0
	_onboard = true
	_chase = 0.0


func deliver() -> void:
	_unhook = _lantern.position
	_on = true
	_home = 0.0


func ride(dt: float, foot: Vector2, side: int, seat: int, tug: float) -> void:
	_clock = fposmod(_clock + dt, 10 * TAU)
	var swing := sin(_clock * 2.5 + _id * 1.2)
	var center := _link
	_vane.visible = _onboard and _free
	if not _onboard:
		_swing = move_toward(_swing, tug, 7.8 * dt)
		center.y += _swing * [85, 0, 168][_id]
		center.x -= 11 * _swing
		_lantern.rotation = 0.1 * swing
	elif not _on:
		_chase = minf(1.0, _chase + dt * 4.8)
		var back := 82.0 + 74.0 * seat
		var follow := foot + Vector2(-back * side, -112 - 19 * seat + 10 * swing)
		var from := _unhook if _chase < 1.0 else _lantern.position
		if _unhook == Vector2.INF or from.distance_to(foot) > 534:
			from = follow
			_unhook = follow
		center = from.lerp(follow, smoothstep(0, 1, _chase) if _chase < 1.0 else 1.0-exp(-20*dt))
		_lantern.rotation = side * 0.17 + 0.09 * swing
	else:
		_home = minf(1.0, _home + dt * 3.4)
		var to := _gate + STOP
		center = _unhook.lerp(to, smoothstep(0, 1, _home)) if _home < 1.0 else to
		center.y -= 96 * sin(PI * _home)
		_lantern.rotation = (1.0 - _home) * 0.76 * swing
		_lit = move_toward(_lit, 1.0, dt * 2.2)
	if _calf and not _onboard:
		center = _carry(foot, center, swing, dt)
	_sign.visible = not _on or _home < 0.75
	_sign.modulate = Color("#b8eafa") if not _onboard else Color.WHITE
	pick = center + CENTER.rotated(_lantern.rotation)
	_lantern.position = center
	_lantern.scale = Vector2.ONE * (1.0 if not _onboard or _on else 0.81)
	_lantern.light(1.0 + 0.2 * swing if not _onboard or _on else 0.82)
	if _bearer:
		_bearer.visible = not _on and _transit <= 0.0
		_bearer.position = center + Vector2(0, -14 if _onboard else -44.0 + swing * 12)
		_bearer.flip_h = side < 0
		_bearer.rotation = 0.17 * swing
	_window.visible = _on and absf(foot.x - _gate.x) < 1530.0
	if _window.visible:
		_film.set_shader_parameter("light", _lit)
		_film.set_shader_parameter("sweep", _clock)
	queue_redraw()


func _draw() -> void:
	if not _onboard and _transit > 0:
		draw_line(_lantern.position, _lantern.position + Vector2.UP * 52, Lamp.GILT, 2.1, true)
	elif not _onboard and _swing > 0:
		draw_line(_link, _lantern.position, Lamp.GILT, 2.1, true)
	var source := _gate + STOP
	var light := BLUE.lerp(Lamp.FIRE, _lit)
	if _onboard and not _on:
		Glow.glow(self, source + CENTER, Vector2(71, 85), Color(light, 0.54))
	if not _window.visible or _lit <= 0.0:
		return
	var target := _window.position + Vector2.UP * 60
	# Fit the aurora to the sill. A dim fan joins it to the numbered
	# post so it reads as a projection rather than a floating platform.
	var edge := _window.region_rect.size.x * _window.scale.x * 0.50
	for j in 22:
		var a := (float(j) / 21.0 - 0.5) * edge * 2.0
		var reach := target + Vector2(a, -0.21 * absf(a))
		var spectral := 0.63 + 0.34 * sin(_clock * 2.6 + j)
		var color := Lamp.GILT.lerp(BLUE, spectral * 0.77)
		Glow.glow(self, reach, Vector2(34, 116), Color(color, 0.095 * _lit * spectral))
		draw_line(source, reach, Color(color, 0.077 * _lit * spectral), edge / 10.2, true)
	Glow.glow(self, target, Vector2(277, 117), Color(light, 0.32 * _lit))
	var angle := -1.4 + _id * 0.59
	for j in 18:
		var t := fposmod(_clock * 0.73 + j / 18.0, 1.0)
		var ray := source.lerp(target, t)
		ray.x += t * 198 * sin(j * 3.62 + angle)
		ray.y -= 72 * sin(t * PI)
		Chart.star(self, ray, sin(PI*t) * _lit * 5.7, Lamp.GILT, _clock + j)
