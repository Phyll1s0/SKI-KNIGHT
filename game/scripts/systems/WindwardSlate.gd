extends RefCounted

const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const PLATE := preload("res://assets/generated/foregrounds/windward_slate.webp")
const PIERS := preload("res://assets/generated/foregrounds/crown_piers.webp")
const TERRACES := preload("res://assets/generated/foregrounds/crown_terraces.webp")
const STRATA := Rect2(8, 49, 890, 389)
const RUIN := Rect2(935, 6, 594, 430)
const PINE := Rect2(11, 625, 857, 361)
const NEEDLE := Rect2(890, 444, 574, 554)
const ICE := Rect2(542, 33, 976, 968)
const CRYSTALS := Rect2(621, 749, 632, 337)
const WORKS := preload("res://assets/generated/foregrounds/frozen_works.webp")
const CASCADE := Rect2(10, 190, 754, 250)
const FLYWHEEL := Rect2(771, 95, 756, 345)
const COLUMN := Rect2(10, 523, 754, 441)
const SIPHON := Rect2(773, 628, 756, 336)

# Bed the back layer in the actual bank without tilting the masonry. These
# silhouettes never become a second snowline or take part in collision.
static func bed(parent: Node2D, bank: PackedVector2Array, x: float, crop: Rect2,
		width: float, reverse := false) -> Sprite2D:
	var rock := Sprite2D.new()
	rock.name = "WindwardSlate"
	rock.texture = PLATE
	if crop == ICE: rock.texture = preload("res://assets/generated/foregrounds/slate_icewall.webp")
	if crop == CRYSTALS: rock.texture = preload("res://assets/generated/foregrounds/mine_beacons.webp")
	if crop in [CASCADE, FLYWHEEL, COLUMN, SIPHON]: rock.texture = WORKS
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rock.region_enabled = true
	rock.region_filter_clip_enabled = true
	rock.region_rect = crop
	rock.offset.y = -crop.size.y * 0.42
	rock.scale = Vector2.ONE * width / crop.size.x
	rock.flip_h = reverse
	var y := Ridge.height_at(bank, x)
	for side: float in [-0.49, -0.33, -0.16, 0.16, 0.33, 0.49]:
		y = maxf(y, Ridge.height_at(bank, x + side * width))
	rock.position = Vector2(x, y)
	rock.z_index = -6
	rock.self_modulate = Color("#b7c2d6")
	parent.add_child(rock)
	return rock

# Keep the masonry at its natural aspect ratio, even in a low camera.
# Only the base of the rock recedes into the valley haze.
static func crown(parent: Node2D, cell: int, wide: bool, width: float, depth: float) -> void:
	var cut := Rect2(cell * 384 + 5, 37, 371, 972)
	var center: float = [205, 585, 963, 1340][cell]
	var cap := 313.0
	if wide:
		cut = Rect2(304, 52, 696, 516) if cell == 0 else Rect2(14, 640, 1277, 505)
		center = cut.get_center().x
		cap = 670.0 if cell == 0 else 1252.0
	var face := Polygon2D.new()
	face.name = "Outcrop"
	face.texture = TERRACES if wide else PIERS
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.z_index = -4
	var points := PackedVector2Array()
	var coords := PackedVector2Array()
	var tint := PackedColorArray()
	var factor := width / cap
	var natural := minf(cut.size.y * factor, depth)
	for v: float in [0.0, 0.69, 0.88, 1.0]:
		var y := minf(depth, natural * 1.26) if v == 1.0 else natural * v
		var fog := smoothstep(0.69, 1.0, v)
		for x: float in [cut.position.x, cut.end.x]:
			points.append(Vector2(width * 0.5 + (x - center) * factor, y))
			coords.append(Vector2(x, cut.position.y + cut.size.y * v))
			tint.append(Color("#ebdddf").lerp(Color("#697aa300"), fog))
	face.polygon = points
	face.uv = coords
	face.vertex_colors = tint
	face.polygons = [PackedInt32Array([0,1,3,2]), PackedInt32Array([2,3,5,4]), PackedInt32Array([4,5,7,6])]
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://scripts/effects/Underpass.gdshader")
	face.material = veil
	parent.add_child(face)
