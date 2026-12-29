extends Node2D

# The same five station signals illuminate the trail and the village receiving line.
const FLAGS := [
	"entry_route_marker_repaired", "glacier_melt_beacon_lit", "highland_wind_vane_calibrated",
	"ice_cave_blue_lantern_relit", "summit_cable_winch_started",
]
const STATIONS := ["山口", "营地", "风门", "矿井", "缆车"]
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const HANG_AT := Vector2.ZERO
const FLASH := Color(1.60, 1.38, 1.12)
const MOON := Color("#a0dbff")
const AMBER := Color("#ffc157")
var lamp: Hardware
var station := 0
var hanging := false
var lit := false
var _gleam: Sprite2D
var _swing: Tween
var _spill: PointLight2D

func _ready() -> void:
	lit = GameManager.has_story_flag(FLAGS[station])
	GameManager.story_flag_changed.connect(_on_flag_changed)
	lamp = Hardware.new()
	lamp.part = Hardware.Part.PENDANT if hanging else Hardware.Part.POST
	lamp.grounded = not hanging
	lamp.position = HANG_AT if hanging else Vector2(-22, 45)
	add_child(lamp)
	if hanging:
		# The ring is the pivot. Both the painted chain and its light swing with it.
		Lantern.fit(lamp, Lantern.PENDANT, 53, Vector2(158, 10))
		_spill = Lantern.spill(lamp, Lantern.glass(lamp), Vector2(102, 118),
			Lantern.AMBER, 0.46, -5, -4)
	_apply_lamp()

func _apply_lamp() -> void:
	lamp.set_lit(lit)
	if _spill:
		_spill.enabled = lit
		_spill.color = Lantern.AMBER
		_spill.energy = 0.46

func _on_flag_changed(flag: String, value: bool) -> void:
	if flag == FLAGS[station]:
		lit = value
		if not _swing or not _swing.is_running():
			_apply_lamp()

# A lit station still needs to answer visibly. The lamp moves about its hook,
# while the permanent light remains a property of the station, not the tune.
func answer(moonlight: bool) -> void:
	if not hanging:
		return
	if not _gleam:
		_gleam = Sprite2D.new()
		_gleam.texture = preload("res://assets/generated/effects/story_chime_motes_effect.png")
		_gleam.region_enabled = true
		_gleam.region_rect = Rect2(107, 88, 48, 38)
		_gleam.region_filter_clip_enabled = true
		_gleam.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_gleam)
	if _swing:
		_swing.kill()
	lamp.set_lit(true)
	_gleam.modulate = MOON if moonlight else AMBER
	_spill.enabled = true
	_spill.color = _gleam.modulate
	_ring(0.0, moonlight)
	_gleam.show()
	_swing = create_tween()
	_swing.tween_method(_ring.bind(moonlight), 0.0, 1.0, 0.46)
	_swing.tween_callback(_settle)

func _ring(t: float, moonlight: bool) -> void:
	var angle := sin(t * TAU) * (1.0 - t) * (-0.29 if moonlight else 0.39)
	lamp.rotation = angle
	modulate = FLASH.lerp(Color.WHITE, t)
	_spill.energy = lerpf(1.08, 0.46 if lit else 0.0, t)
	_gleam.position = lamp.transform * Lantern.glass(lamp)
	_gleam.scale = Vector2.ONE * (1.0 + sin(t * PI) * 0.56)
	_gleam.modulate.a = 0.92 * (1.0 - smoothstep(0.18, 1.0, t))

func _settle() -> void:
	_gleam.hide()
	lamp.rotation = 0.0
	lamp.position = HANG_AT
	modulate = Color.WHITE
	_apply_lamp()
