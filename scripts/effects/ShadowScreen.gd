extends Node2D

# Render the rider's live cells on paper, without a second player, weapon
# hitbox or animator. The silhouettes are anchored at the boot contact.
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Star := preload("res://scripts/effects/StarChart.gd")
const Skis := preload("res://scripts/player/TwinSkis.gd")
const Sheet := preload("res://assets/generated/foregrounds/moon_theatre.png")
const SCREENS := [Rect2(15, 0, 598, 630), Rect2(660, 0, 570, 630)]
const CUTS := [Rect2(0, 675, 636, 510), Rect2(650, 637, 594, 589)]
const LIGHT := [Color("#ffcf6b"), Color("#7ff6ff")]
const HEIGHT := [320, 354]
const KNOT := Vector2(0, -45)

var print_at: Vector2
var _face: Sprite2D
var _sprite: Sprite2D
var _ink := Node2D.new()
var _kind: int
var _center: Vector2
var _clock := 0.0
var _offset: Vector2
var _power := 0.0
var _glint := 0.0
var _free := false


static func cutout(host: Node2D, kind: int, height: float) -> Sprite2D:
	var art := _part(host, CUTS[kind], height)
	art.name = "PaperSwallow" if kind else "BellHare"
	return art


static func _part(host: Node2D, cut: Rect2, height: float) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = Sheet
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = cut
	art.scale = Vector2.ONE * height / cut.size.y
	host.add_child(art)
	return art


func stand(kind: int, actor: Sprite2D, lit: bool) -> void:
	_kind = kind
	_sprite = actor
	_power = float(lit)
	_face = _part(self, SCREENS[kind], HEIGHT[kind])
	_face.position = Vector2.UP * (HEIGHT[kind] * 0.5 - 10)
	_center = _face.position + (Vector2(-2, -17) if kind else Vector2(0, -2))
	print_at = _center + (Vector2(45, -10) if kind else Vector2(36, -40))
	add_child(_ink)
	_ink.draw.connect(_project)


func focus(dt: float, offset: Vector2, lit: bool, free: bool) -> void:
	_clock = fposmod(_clock + dt, TAU * 30.0)
	_power = move_toward(_power, float(lit), dt * 4.0)
	_offset = offset
	if free and not _free:
		_glint = 1.0
	_free = free
	_glint = maxf(0, _glint - dt * 1.7)
	_face.modulate = Color("#536284").lerp(Color.WHITE, _power)
	_ink.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var tint: Color = LIGHT[_kind]
	Glow.glow(self, _center, Vector2.ONE * 248, Color(tint, 0.31 * _power + _glint * 0.39))
	Glow.glow(self, Vector2.ZERO, Vector2(206, 19), Color(tint, 0.44 * _power))


# A continuous thread across the loose tassels gives a passing sword
# the same physical span as the bright portion of the tie.
static func _bow() -> PackedVector2Array:
	var points := PackedVector2Array()
	for j in range(-14, 15):
		var t := float(j) / 14.0
		points.append(KNOT + Vector2(t * 129, -32.0 * t * t + 6.0 * sin(absf(t) * PI)))
	return points


func _project() -> void:
	var tint: Color = LIGHT[_kind]
	if _kind == 1 and not _free:
		var tied := Color("#af3344").lerp(Color("#ff5049"), _power)
		var cord := PackedVector2Array([print_at, _center + Vector2(22, 45), KNOT, Vector2(0, -5)])
		for line in [cord, _bow()]:
			_ink.draw_polyline(line, Color("#572543"), 4.3, true)
			_ink.draw_polyline(line, tied, 2.1, true)
		for side in [-1, 1]:
			var loop := PackedVector2Array()
			for i in 19:
				var step := i * TAU / 18
				loop.append(KNOT + Vector2(side * 16 * sin(step * 0.5), sin(step) * 6 - 3))
			_ink.draw_polyline(loop, Color("#681136"), 5, true)
			_ink.draw_polyline(loop, Color("#f96243"), 2, true)
		Star.star(_ink, KNOT, 9, Color(tint, _power), _clock)
	if _power <= 0:
		return
	var opacity := _power * (1.0 - smoothstep(140, 302, absf(_offset.x)))
	if opacity > 0 and _sprite.visible:
		var lift := smoothstep(0, 128, -_offset.y)
		var boot := _center + Vector2(-19 + clampf(_offset.x * 0.16, -23, 23),
				lerpf(50, -4, lift) if _kind else lerpf(68, -9, lift))
		var side := -1.0 if _sprite.flip_h else 1.0
		var size := _sprite.get_rect().size
		var clip := Rect2(Vector2(_sprite.frame_coords) * size, size)
		var scale_px := 0.35 if _kind else 0.43
		_ink.draw_set_transform(boot, _sprite.rotation, Vector2(side, 1) * scale_px)
		var dye := Color(0.20, 0.15, 0.27, opacity * 0.92)
		_ink.draw_texture_rect_region(_sprite.texture,
				Rect2(Vector2(-size.x * 0.5, -Skis.CONTACT_ROW), size), clip, dye)
		_ink.draw_polyline(PackedVector2Array([Vector2(-76, -2), Vector2(-64, 0),
				Vector2(69, 0), Vector2(82, -8)]), Color("#291937", opacity), 7.0, true)
		_ink.draw_set_transform(Vector2.ZERO)
	if not _free:
		Star.star(_ink, print_at + Vector2(-26, -21), 5.6, Color.WHITE, _clock)
	if _glint > 0:
		for j in 15:
			var p := print_at + Vector2.from_angle(TAU * j / 15) * (1.0 - _glint) * (110 + 22 * (j % 3))
			Star.star(_ink, p, 8.0 * _glint, tint, _clock + j)
