extends Node2D

# Each of these tools is the item from its own shelf. In particular, the
# punch leaves an impression, the mould stays in the furnace and the sun
# still has a dark central socket until the copper lens is fitted.
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Foundry := preload("res://scripts/effects/Foundry.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Console := preload("res://scripts/patrol/WindChest.gd")
const Seat := preload("res://scripts/effects/BrassSocket.gdshader")
const HEIGHTS := {"ore_tally": 121.0, "molten_gold": 91.0, "iris_set": 128.0, "whistle_free": 192.0}
const CONTACT := 0.407

var _socket: ShaderMaterial
var _job: String
var _rider: CharacterBody2D
var _stand: Sprite2D
var _tool: Sprite2D
var _tag: Sprite2D
var _pin: Vector2
var _palm: Vector2
var _size: Vector2
var _elapsed := 0.0
var _seated := false
var _warm := 0.0
var _printing := false
var _flash := Node2D.new()


func mount(stop) -> Sprite2D:
	name = "ForgeBench"
	_job = stop.data.flag
	_rider = stop.rider
	if _job == "whistle_free":
		_stand = Console.new()
		stop.add_child(_stand)
	stop.add_child(self)
	match _job:
		"whistle_free":
			_pin = Vector2(0, -37)
			_tool = Goods.at(self, Goods.PIPE, Vector2.ZERO, 27)
		"ore_tally":
			_stand = Tray.sprite(self, Tray.ANVIL, 58, Vector2(0, 4))
			_tag = Tray.sprite(self, Rect2(131, 817, 259, 145), 22, Vector2(-4, -51))
			_pin = Vector2(-4, -97)
			_tool = Tray.sprite(self, Tray.PUNCH, 50, Vector2.ZERO)
		"molten_gold":
			_stand = Foundry.piece(self, Foundry.HEARTH, Vector2(0, 3), 89)
			_pin = Vector2(0, -41)
			_seat(_stand, true)
			_tool = Tray.sprite(self, Tray.CAST, 51, Vector2.ZERO)
		"iris_set":
			_stand = Tray.sprite(self, Tray.BASE, 46, Vector2(0, 3))
			_pin = Vector2(0, -81)
			_seat(Goods.at(self, Goods.SUN, Vector2(0, -36), 90), false)
			_tool = Tray.part(self, "sun_seed", 42, Vector2.ZERO)
	# Draw the uncovered socket above the housing, below the hand.
	add_child(_flash)
	_flash.draw.connect(_face)
	_tool.name = "Tool"
	_tool.z_index = 1
	_tool.offset = Vector2.ZERO
	_size = _tool.scale
	return _stand


func _seat(body: Sprite2D, furnace: bool) -> void:
	_socket = ShaderMaterial.new()
	_socket.shader = Seat
	_socket.set_shader_parameter("pin", _pin - body.position)
	_socket.set_shader_parameter("scale_px", body.scale.x)
	_socket.set_shader_parameter("furnace", furnace)
	body.material = _socket


func refresh(ready: bool, fitted: bool) -> void:
	if _stand is Console:
		_stand.refresh()
	else:
		_stand.self_modulate = Color.WHITE if ready or fitted else Color("#91a7b9")
	if not fitted or not _printing:
		_printing = false
		_seated = fitted
		_elapsed = 1.5
		_place(1.0)
		set_physics_process(false)


# Progress is already persistent. Nothing in the animation can operate
# a latch, spend an item or award the result for a second time.
func fit() -> void:
	_printing = true
	_seated = false
	_elapsed = 0.0
	_palm = to_local(_rider.global_position) + Vector2.UP * 12
	_place(0.0)
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	_elapsed += dt
	if _elapsed < 0.26 and is_instance_valid(_rider):
		var hand: Vector2 = _rider.work_grip("fit")
		if hand.is_finite() and hand.distance_to(global_position) < 136.0:
			_palm = to_local(hand)
	if _elapsed >= CONTACT and not _seated:
		_seated = true
		if _job == "whistle_free":
			_stand.listen()
		elif _job == "ore_tally":
			SoundManager.play_clasp()
		else:
			SoundManager.play_narrative_chime()
	if _elapsed >= 1.4:
		_printing = false
		set_physics_process(false)
	_place(smoothstep(0.10, CONTACT, _elapsed))


func _place(t: float) -> void:
	var arc := 46.0 if _job == "ore_tally" else 17.0
	_tool.visible = _seated or _printing
	_tool.position = _palm.lerp(_pin, t) + Vector2.UP * arc * sin(PI * t)
	_tool.scale = _size * lerpf(0.48, 1.0, t)
	_tool.rotation = -0.48 * (1.0 - t)
	_tool.modulate.a = smoothstep(0.052, 0.128, _elapsed)
	_warm = smoothstep(CONTACT, 0.73, _elapsed) if _seated else 0.0
	if _socket:
		_socket.set_shader_parameter("fitted", _warm)
	match _job:
		"ore_tally":
			_tag.self_modulate = Color(1.52, 1.30, 1.03) if _seated else Color("#9d9698")
			# After stamping, withdraw the die to reveal the mountain crest.
			var lift := smoothstep(0.52, 0.72, _elapsed) if _seated else 0.0
			_tool.position += Vector2(12, -29) * lift
			_tool.modulate.a *= 1.0 - lift
			_tool.visible = _printing and lift < 1.0
		"molten_gold":
			_tool.self_modulate = Color.WHITE.lerp(Color(1.9, 1.24, 0.5), _warm)
		"iris_set":
			_tool.self_modulate = Color(1.34, 1.02, 0.68).lerp(Color(1.95, 1.47, 0.77), _warm)
		"whistle_free":
			_stand.brass.set_shader_parameter("reed", _warm)
	_flash.queue_redraw()
	queue_redraw()


func _face() -> void:
	match _job:
		"ore_tally":
			if not _seated:
				# The plate is cut from the face of the actual die. Before
				# the strike show smooth beaten metal over its engraving.
				_flash.draw_texture_rect_region(_stand.texture, Rect2(-19, -69.5, 30, 14),
						Rect2(714, 722, 80, 37), Color("#a59177"))
			else:
				Glow.glow(_flash, Vector2(-4, -63), Vector2(38, 19), Color(1, 0.73, 0.35, 0.12))
		"whistle_free":
			_flash.draw_rect(Rect2(-24, -46, 48, 18), Color("#442636"))
			_flash.draw_rect(Rect2(-24, -46, 48, 18), Color("#b0774c"), false, 2.0)
	if not _seated:
		return
	var hit := Vector2(-4, -72) if _job == "ore_tally" else _pin
	var t := clampf((_elapsed - CONTACT) / 0.65, 0.0, 1.0)
	if t >= 1.0:
		return
	for i in 11:
		var angle := -PI * (0.12 + 0.076 * i)
		var speed := 35.0 + (i * 23) % 57
		var to := hit + Vector2.from_angle(angle) * t * speed + Vector2.DOWN * t * t * 75
		_flash.draw_line(to, to + Vector2.from_angle(angle) * (1.0 - t) * 7,
				Color(Color("#ffdf87"), 1.0 - t), 2.2, true)


func _draw() -> void:
	if _seated and _job != "whistle_free":
		Glow.glow(self, _pin, Vector2(126, 107),
				Color(1, 0.46, 0.12, (0.23 if _job == "ore_tally" else 0.54) * _warm))
