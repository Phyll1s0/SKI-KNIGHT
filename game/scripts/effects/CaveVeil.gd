extends CanvasLayer

const VEIL := preload("res://scripts/effects/CaveVeil.gdshader")
const OPENING_SPEED := 780.0

var shade := ShaderMaterial.new()
var _elapsed := 0.0
var _window := Vector3.ZERO
var _last_position := Vector2.INF
var _centered := false

func _ready() -> void:
	layer = 4
	var hud := get_parent().get_node_or_null("HUD") as CanvasLayer
	if hud:
		hud.layer = maxi(hud.layer, 8)
		# The HUD owns weather settings, but flakes belong behind the veil.
		var snow := hud.get_node_or_null("SnowParticles") as GPUParticles2D
		if snow:
			snow.reparent(self, false)
			snow.modulate = Color("#afcfe55e")
	shade.shader = VEIL
	shade.set_shader_parameter("darkness_color", Color.BLACK)
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = shade
	add_child(veil)

func follow(rider: Node2D, delta: float, half_size: Vector2, feather: float, arena := false,
		look := Vector2.ZERO) -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var pin := (rider.get_global_transform_with_canvas().origin + look) / view
	if not arena and SnowOathManager.is_equipped("echo_lens"):
		half_size *= 1.2
	var target := Vector3(half_size.x, half_size.y, feather)
	# Ease the aperture across a continuous slope. Snap at tunnel transfers
	# and at either side of an arena boundary; never lag behind the rider.
	if arena or _centered or delta <= 0.0 or rider.global_position.distance_to(_last_position) > 150.0:
		_window = target
	else:
		_window = _window.move_toward(target, OPENING_SPEED * delta)
	_last_position = rider.global_position
	_centered = arena
	_elapsed += delta
	shade.set_shader_parameter("time", _elapsed)
	shade.set_shader_parameter("center_uv", Vector2(0.5, 0.5) if arena else pin.clamp(Vector2.ZERO, Vector2.ONE))
	shade.set_shader_parameter("viewport_size", view)
	shade.set_shader_parameter("half_size", Vector2(_window.x, _window.y))
	shade.set_shader_parameter("feather", _window.z)
