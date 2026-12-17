extends Sprite2D

const Parts := preload("res://scripts/systems/TrailRelics.gd")
const ATLAS := preload("res://assets/generated/foregrounds/rime_valves.webp")
const COLUMN := Rect2(111, 10, 410, 588)
const JUNCTION := Rect2(625, 108, 629, 485)
const WHEEL := Rect2(48, 658, 530, 550)
const CRADLE := Rect2(642, 816, 579, 335)

var dial: Sprite2D
var wheel: Sprite2D
var _pressure: ShaderMaterial
var _turn: Tween
var _running := false
var _seated := false


static func _piece(piece: Sprite2D, cut: Rect2, pivot: Vector2, size_y: float) -> void:
	piece.texture = ATLAS
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.centered = false
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = cut
	piece.offset = cut.position - pivot
	piece.scale = Vector2.ONE * size_y / cut.size.y


# The brass fork stays when the gauge leaves. It uses the same footprint
# on a return visit, even when the pickup sprite has already disappeared.
static func cradle(cache: Area2D, icon: Sprite2D) -> void:
	var stand := Sprite2D.new()
	stand.name = "GaugeSeat"
	_piece(stand, CRADLE, Vector2(930, 1149), 57)
	stand.position = Vector2.DOWN * 26
	stand.z_index = -1
	cache.add_child(stand)
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.offset = Vector2.ZERO
	icon.scale = Vector2.ONE * 48.0 / icon.region_rect.size.y
	icon.position = stand.position + Vector2.UP * 43


func _ready() -> void:
	var twin: bool = get_parent().data.flag == "rime_balanced"
	_pressure = ShaderMaterial.new()
	_pressure.shader = preload("res://scripts/effects/RimeGlass.gdshader")
	_pressure.set_shader_parameter("twin", twin)
	material = _pressure
	position.y = 5
	if twin:
		_piece(self, JUNCTION, Vector2(935, 592), 119)
		_pressure.set_shader_parameter("cascade", preload("res://scripts/patrol/RidgeDrive.gd").ATLAS)
		wheel = Sprite2D.new()
		_piece(wheel, WHEEL, Vector2(310, 935), 298)
		wheel.position = Vector2(0, -273)
		add_child(wheel)
	else:
		_piece(self, COLUMN, Vector2(316, 597), 150)
		dial = Parts.mount(self, Parts.DIAL, Vector2.ZERO, 157)
		dial.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func refresh(ready_part: bool, active: bool) -> void:
	var move := _seated and active and not _running
	_seated = true
	_running = active
	if _turn:
		_turn.kill()
	self_modulate = Color.WHITE if ready_part else Color("#a2b2c2")
	if move:
		_set_opening(0.0)
		_turn = create_tween()
		_turn.tween_method(_set_opening, 0.0, 1.0, 0.93)
	else:
		_set_opening(1.0 if active else 0.0)


func _set_opening(t: float) -> void:
	if wheel:
		var turn := smoothstep(0.05, 0.90, t)
		wheel.rotation = -0.14 + turn * TAU * 0.77 - 0.078 * sin(t * TAU * 2.0)
		wheel.modulate = Color("#aa9790").lerp(Color.WHITE, turn)
	else:
		dial.visible = _running
		var inserted := smoothstep(0.0, 0.53, t)
		dial.position = Vector2(0, -358) + Vector2(-104, 68) * (1.0 - inserted)
		dial.rotation = -0.56 * (1.0 - inserted)
		dial.modulate.a = smoothstep(0.0, 0.17, t)
	_pressure.set_shader_parameter("pressure", smoothstep(0.27 if wheel else 0.52, 1.0, t))
