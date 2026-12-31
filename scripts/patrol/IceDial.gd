extends "res://scripts/systems/InteractionTarget.gd"

# Two independent sightings on the same ice. A passing skier moves the
# reflection, but only holding an edge lets the image settle in its ring.
const Land := preload("res://scripts/patrol/Relief.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const MOTES := preload("res://assets/generated/effects/story_chime_motes_effect.png")
const WEST := "mercury_brass"
const EAST := "mercury_lens"
const OPEN := "mercury_mirror"
const SECONDS := 0.36

var _west := false
var _key: String
var _rider: CharacterBody2D
var _star: Sprite2D
var _light: PointLight2D
var _tint: Color
var _focus: Vector2
var _aligned := false
var _hold := 0.0


static func mount(wing, x: float, west: bool) -> void:
	var dial := new()
	dial._west = west
	dial._key = WEST if west else EAST
	dial.name = dial._key
	dial.position = Land.foot(wing.ground, x)
	dial._rider = wing.rider
	wing.add_child(dial)


func _init() -> void:
	var prompt := Label.new()
	prompt.name = "PromptLabel"
	add_child(prompt)
	collision_layer = 0
	collision_mask = 0
	z_index = -1


func _ready() -> void:
	_tint = Lamp.AMBER if _west else Lamp.BLUE
	var glass := Goods.at(self, Goods.SCOPE, Vector2.DOWN * Goods.bury(Goods.SCOPE), 100)
	glass.flip_h = not _west
	_focus = Vector2(152 if _west else -152, -119)
	_star = Sprite2D.new()
	_star.texture = MOTES
	_star.region_enabled = true
	_star.region_rect = Rect2(111, 87, 40, 40)
	_star.scale = Vector2.ONE * 1.3
	_star.modulate = _tint
	add_child(_star)
	_light = Lamp.spill(self, Vector2.UP * 26, Vector2(264, 164), _tint, 0.72)
	if GameManager.has_story_flag(_key):
		_lock()
		return
	_light.enabled = false
	_star.visible = false
	if _equipped():
		prompt_label.text = "靠近镜架，按住刹车"
	else:
		prompt_label.text = "镜筒在恒星台" if _west else "镜片在裂镜穴"
		glass.modulate = Color("#a9b3c9")


func _equipped() -> bool:
	return GameManager.has_story_flag("gather_brass" if _west else "night_lens")


func offers_action() -> bool:
	return false


func can_focus() -> bool:
	return not _aligned and is_instance_valid(_rider) and _rider.is_on_floor() \
			and within_reach(_rider, 190)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var gap := to_local(_rider.global_position)
	if not _equipped() or absf(gap.x) > 510 or absf(gap.y) > 305:
		if _star.visible:
			_star.hide()
			_hold = 0.0
			queue_redraw()
		return
	var steady: bool = absf(gap.x) <= 96 and absf(_rider.velocity.x) < 55 and Input.is_action_pressed("brake") \
			and not _rider._is_dead and not _rider.is_traversing_depth() and not _rider.aboard_balloon \
			and not SceneManager.is_world_input_blocked() and can_focus()
	_hold = minf(SECONDS, _hold + dt) if steady else 0.0
	var offset := (1.0 - _hold / SECONDS) * clampf(gap.x * 0.56, -155, 155)
	_star.position = _focus + Vector2(offset, offset * offset * 0.0016 - 24 * (1.0 - _hold / SECONDS))
	_star.modulate.a = 1.0 - smoothstep(345.0, 510.0, absf(gap.x))
	_star.show()
	queue_redraw()
	if _hold < SECONDS:
		return
	_lock()
	GameManager.set_story_flag(_key)
	if GameManager.has_story_flag(EAST if _west else WEST):
		GameManager.set_story_flag(OPEN)
		SoundManager.play_home_bell(true)
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		if hud:
			hud.show_echo("通往早星楼的镜门亮了。")
	else:
		SoundManager.play_ice_strike()
	SaveSystem.save()


func _lock() -> void:
	_aligned = true
	_star.position = _focus
	_star.modulate.a = 1.0
	_star.show()
	_light.enabled = true
	set_physics_process(false)
	queue_redraw()


func _draw() -> void:
	if not _star.visible:
		return
	# Pick up the painted barrel angle. The sight stays in the sky,
	# clear of the ice and the skier's silhouette.
	var lens := Vector2(35 if _west else -35, -75)
	var strength := _star.modulate.a
	var edge := Vector2(0, 12)
	draw_colored_polygon(PackedVector2Array([lens, _focus - edge, _focus + edge]),
			Color(_tint, strength * (0.16 if _aligned else 0.07)))
	var ink := Color(_tint, strength * (0.86 if _aligned else 0.52))
	for angle in [0.0, PI]:
		draw_arc(_focus, 19, angle + 0.4, angle + PI - 0.4, 24, ink, 1.55, true)
		draw_circle(_focus + Vector2.from_angle(angle) * 19, 2.1, ink)
	if _hold > 0 and not _aligned:
		draw_arc(_focus, 23, -PI * 0.5, TAU * _hold / SECONDS - PI * 0.5, 36, _tint, 2.4, true)
