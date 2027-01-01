extends Node2D

# The strike, water wheel and lowering drum share painted bearings. No
# gameplay state depends on an animation or its distance to the camera.
const SHEET := preload("res://assets/generated/foregrounds/sky_engines.png")
const BLADE := Rect2(122, 2, 517, 511)
const BASE := Rect2(760, 159, 717, 356)
const MALLET := Rect2(19, 616, 688, 299)
const WINCH := Rect2(750, 553, 772, 431)
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const HEIGHTS := {"sun_knocker": 164.0, "bronze_eclipse": 202.0, "moon_descender": 90.0}
const HUB := Vector2(0, -110)
const COPPER := Color("#fca847")
const STRIKE := 0.38

var _job: String
var _base: Sprite2D
var _rotor: Sprite2D
var _face: Sprite2D
var _eye: Sprite2D
var _lamp: PointLight2D
var _front := Node2D.new()
var _clock := 0.0
var _elapsed := 0.0
var _gold := 0.0
var _turn := 0.0
var _running := false
var _water := false
var _lit := false
var _rider: Node2D


func mount(stop) -> Sprite2D:
	name = "SkyEngine"
	stop.add_child(self)
	_rider = stop.rider
	_job = stop.data.flag
	match _job:
		"sun_knocker":
			_base = Goods.at(self, Goods.GONG, Vector2.DOWN * 4, 134)
			_rotor = _cut(MALLET, Vector2(675, 772), Vector2(76, -67), 0.137)
			_face = Goods.at(self, Goods.SUN, Vector2(0, -42), 49)
		"bronze_eclipse":
			_base = _cut(BASE, Vector2(1123, 497), Vector2.DOWN * 3, 0.242)
			_rotor = _cut(BLADE, Vector2(380, 258), HUB, 0.344)
			_face = Goods.at(self, Goods.SUN, HUB + Vector2.DOWN * 31, 62)
			_eye = Tray.part(self, "sun_seed", 27, HUB + Vector2.DOWN * 13)
			_lamp = Lamp.spill(self, HUB, Vector2(582, 523), COPPER, 0.0, -6, -2)
		"moon_descender":
			_base = _cut(WINCH, Vector2(1138, 966), Vector2.DOWN * 2, 0.202)
			_rotor = Sprite2D.new()
			_rotor.position = Vector2(0, -28)
			add_child(_rotor)
			for i in 2:
				var half := Gear.new()
				half.part = Gear.Part.SUN_PLATE if i == 0 else Gear.Part.MOON_PLATE
				_rotor.add_child(half)
				half.scale *= 0.534
				half.position = Vector2(-7.4 + i * 14.8, 15)
				if not i:
					_face = half
	add_child(_front)
	_front.draw.connect(_light)
	return _base


func _cut(rect: Rect2, pin: Vector2, site: Vector2, ratio: float) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = SHEET
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = rect
	piece.centered = false
	piece.offset = rect.position - pin
	piece.scale = Vector2.ONE * ratio
	piece.position = site
	add_child(piece)
	return piece


func refresh(ready: bool, opened: bool) -> void:
	_running = opened
	_lit = opened
	_elapsed = 2.5 if opened else 0.0
	_base.modulate = Color.WHITE if ready or opened else Color("#9aa9bf")
	if not opened:
		_turn = 0.0
	match _job:
		"sun_knocker":
			_rotor.modulate = Color.WHITE if ready or opened else Color("#99b2cb")
		"bronze_eclipse":
			_water = opened or GameManager.has_story_flag("water_echo")
			_face.visible = opened or GameManager.has_story_flag("sun_knocker")
			_eye.visible = opened or GameManager.has_story_flag("iris_set")
		"moon_descender":
			_face.visible = ready or opened
	_pose()
	set_physics_process(opened or _water)


func start() -> void:
	_lit = false
	_elapsed = 0.0
	_pose()
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	_elapsed += dt
	if _running and not _lit and _elapsed >= STRIKE:
		_lit = true
		if _job == "sun_knocker":
			SoundManager.play_home_bell(false)
		elif _job == "bronze_eclipse":
			SoundManager.play_narrative_chime()
		else:
			SoundManager.play_clasp()
	if _job == "bronze_eclipse":
		if _elapsed > 2.3 and _rider.global_position.distance_squared_to(global_position) > 1300 * 1300:
			return
		_clock = fposmod(_clock + dt, 160.0)
		_turn = fposmod(_turn + _gold * dt * 0.82, TAU)
	elif _elapsed >= 1.5:
		set_physics_process(false)
	_pose()


func _pose() -> void:
	_gold = smoothstep(STRIKE, 1.12, _elapsed) if _lit else 0.0
	match _job:
		"sun_knocker":
			var angle := 0.83
			if _running:
				var swing := smoothstep(0.084, STRIKE, _elapsed)
				var rebound := smoothstep(STRIKE, 0.79, _elapsed)
				angle += sin(PI * swing) * 0.26 - swing * 0.83 + rebound * 0.54
			_rotor.rotation = angle
			_face.visible = _lit
		"bronze_eclipse":
			_lamp.energy = _gold * 0.59
			_rotor.rotation = _turn
			_rotor.self_modulate = Color("#618099").lerp(Color(1.35, 1.09, 0.87), _gold)
			_eye.self_modulate = Color("#f6c689").lerp(Color(1.68, 1.39, 0.79), _gold)
		"moon_descender":
			_rotor.rotation = -TAU * smoothstep(0.08, 0.85, _elapsed)
			_rotor.modulate = Color("#9ba8d6").lerp(Color(1.44, 1.41, 1.27), _gold)
	queue_redraw()
	_front.queue_redraw()


func _draw() -> void:
	if _job == "sun_knocker":
		draw_line(Vector2(74, -65), Vector2(57, -9), Color("#493140"), 8.0)
		draw_line(Vector2(74, -65), Vector2(57, -9), COPPER, 2.6, true)
		if _lit:
			Glow.glow(self, Vector2(0, -64), Vector2(174, 135), Color(COPPER, 0.48))
		return
	if _job != "bronze_eclipse":
		return
	draw_line(Vector2(0, -66), HUB, Color("#453549"), 31.0)
	draw_line(Vector2(0, -66), HUB, Color("#ad6b39"), 24.0)
	if _gold < 0.02:
		return
	# Reflected light reaches the vault before the wheel gains full speed.
	for i in 13:
		var theta := i * TAU / 13 + _turn * 0.29
		var radius := _gold * (212.0 + 42.0 * sin(i * 23.1 + _clock))
		var a := Color(1, 0.68, 0.24, 0.21 * _gold)
		var end := Color(a, 0)
		draw_polygon(PackedVector2Array([HUB, HUB + Vector2.from_angle(theta - 0.17) * radius,
				HUB + Vector2.from_angle(theta + 0.17) * radius]), PackedColorArray([a, end, end]))
	Glow.glow(self, HUB, Vector2(257, 218), Color(1, 0.46, 0.06, 0.68 * _gold))
	Glow.glow(self, HUB, Vector2(147, 141), Color(1, 0.94, 0.55, 0.77 * _gold))


func _light() -> void:
	if _job == "sun_knocker" and _lit and _elapsed < 1.45:
		for i in 3:
			var t := clampf((_elapsed - STRIKE - 0.11 * i) / 0.68, 0, 1)
			_front.draw_arc(Vector2(0, -65), 18 + 115 * t, 0, TAU, 76,
					Color(1, 0.84, 0.45, sin(t * PI) * 0.68), 2.6 - 1.5 * t, true)
	elif _job == "bronze_eclipse":
		if _water:
			for i in 38:
				var side := 1 if i % 2 else -1
				var t := fposmod(_clock * 1.42 + i * 0.422, 1.0)
				var spray := Vector2(side * (63 + 54 * t), -14 - (20 + i % 6 * 7) * sin(t * PI) + 12 * t)
				_front.draw_line(spray, spray + Vector2(side, t * 3 - 1) * 3,
						Color(0.59, 0.89, 1, 0.7 * sin(PI * t)), 2.1, true)
		if _lit:
			Glow.glow(_front, HUB, Vector2(37, 37), Color(1, 0.92, 0.65, 0.87 * _gold))
	elif _job == "moon_descender" and _lit:
		Glow.glow(_front, _rotor.position, Vector2(62, 51), Color(0.47, 0.89, 1, 0.41 * _gold))
