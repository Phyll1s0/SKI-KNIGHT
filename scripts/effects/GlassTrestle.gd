extends Node2D

# The two shorter beams meet at a bronze collar. The visible snow
# cap of each beam follows the very same segment as the ski contact.
const Glass := preload("res://scripts/effects/RoseLight.gd")
const Sheet := preload("res://assets/generated/foregrounds/sunlit_trestles.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const TOP := [163, 455, 748]
const WIDTH := 1480.0
var _seam := 0.0
var _pin := 0.0
var _tiles: Array[Sprite2D] = []
var _seal: Sprite2D
var _color := Color.WHITE
var _foot := Vector2.INF
var _time := 0.0


func build(rail: PackedVector2Array, center: float) -> void:
	var span := rail[1] - rail[0]
	position = rail[0]
	rotation = span.angle()
	_seam = span.length()
	_pin = _seam * center
	var count := roundi(_seam / 462)
	var width := _seam / count
	for i in count:
		var tile := Sprite2D.new()
		tile.texture = Sheet
		tile.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tile.region_enabled = true
		tile.region_filter_clip_enabled = true
		tile.centered = false
		tile.position = Vector2(i * width - 3, -2)
		tile.scale = Vector2((width + 2) / WIDTH, 0.27)
		add_child(tile)
		_tiles.append(tile)
	_seal = Glass.disc(self, 0, Vector2(_pin,20), 53.0)


func tint(pane: int) -> void:
	_color = Glass.LIGHT[pane]
	var center: Vector2 = Glass.CENTERS[pane]
	_seal.region_rect.position = center - _seal.region_rect.size * 0.5
	_seal.material.set_shader_parameter("center", center)
	for tile in _tiles:
		tile.region_rect = Rect2(18, TOP[pane] - 12, 1500, 178)
	queue_redraw()


func stroke(dt: float, point: Vector2, burst: float) -> void:
	_time = fposmod(_time + dt, 12)
	_foot = to_local(point) if point.is_finite() else Vector2.INF
	var wake := 1.0 if _foot.is_finite() else burst
	_seal.material.set_shader_parameter("sweep", _time)
	_seal.material.set_shader_parameter("pulse", 0.56 * wake)
	for tile in _tiles:
		tile.modulate = Color("#c3d2ee").lerp(Color(1.19,1.20,1.21), 0.78 * wake)
	queue_redraw()


func _draw() -> void:
	var t := fposmod(_time * 0.33, 1.0)
	Glow.glow(self, Vector2(_pin, 19), Vector2(93, 71), Color(_color, 0.45))
	Glow.glow(self, Vector2(_seam * t, 16), Vector2(147,56), Color(_color, 0.26 * sin(PI*t)))
	if not _foot.is_finite():
		return
	Glow.glow(self, _foot, Vector2(185,82), Color(_color,0.47))
	for j in 17:
		var beat := fposmod(_time * 1.5 + j * 0.23,1)
		var bit := _foot + Vector2(97 * sin(j * 3.19 + beat), -63 * beat)
		draw_line(bit, bit + Vector2(3,-7), Color(_color.lerp(Color.WHITE,0.42), sin(beat * PI)), 2.7, true)
