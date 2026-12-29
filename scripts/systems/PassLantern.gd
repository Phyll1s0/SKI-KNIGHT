extends RefCounted

const PLATE := preload("res://assets/generated/foregrounds/relay_lanterns.webp")
const BRASS := Rect2(184, 14, 288, 595)
const PIT := Rect2(667, 43, 457, 562)
const PENDANT := Rect2(157, 635, 318, 605)
const ARROW := Rect2(706, 648, 466, 590)
const AMBER := Color("#ffb355")
const BLUE := Color("#75dbff")

static func fit(art: Sprite2D, cut: Rect2, height: float, pin: Vector2) -> void:
	art.texture = PLATE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = cut
	art.centered = false
	art.offset = -pin
	art.scale = Vector2.ONE * height / cut.size.y

# Positions in the painting, measured from the shaft foot (or top chain link).
static func glass(art: Sprite2D) -> Vector2:
	var center := Vector2(240, 178)
	if art.region_rect == PIT: center = Vector2(393, 264)
	if art.region_rect == PENDANT: center = Vector2(158, 404)
	if art.flip_h: center.x = art.region_rect.size.x - center.x
	return art.offset + center

static var _falloff: GradientTexture2D

# Illuminate the receiving surfaces, not the sky or the rider. Range is
# specified in world pixels even when the parent is scaled from an atlas.
static func spill(parent: Node2D, at: Vector2, diameter: Vector2, tint: Color,
		energy: float, back := -5, front := -2) -> PointLight2D:
	if not _falloff:
		_falloff = GradientTexture2D.new()
		_falloff.width = 128
		_falloff.height = 128
		_falloff.fill = GradientTexture2D.FILL_RADIAL
		_falloff.fill_from = Vector2(0.5, 0.5)
		_falloff.fill_to = Vector2(1, 0.5)
		_falloff.gradient = Gradient.new()
		_falloff.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_falloff.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var light := PointLight2D.new()
	light.name = "ReflectedLight"
	light.texture = _falloff
	light.color = tint
	light.energy = energy
	light.range_z_min = back
	light.range_z_max = front
	light.position = at
	parent.add_child(light)
	light.global_scale = diameter / _falloff.get_size()
	return light
