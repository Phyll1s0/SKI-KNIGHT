extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/bell_clearing.webp")
const POST := Rect2(123, 36, 382, 581)
const SHELTER := Rect2(560, 32, 670, 590)
const PINE := Rect2(14, 643, 610, 540)
const LEDGE := Rect2(560, 860, 680, 246)
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const HUTS := preload("res://assets/generated/foregrounds/first_valley_huts.webp")
const MARKS := preload("res://assets/generated/foregrounds/first_valley_marks.webp")
# Crop, foot measured from the left edge, and height on the piste.
const SIGNS := {
	&"StorySteleIntro": [Rect2(92, 110, 410, 395), 193, 73],
	&"StorySteleGlacierPass": [Rect2(640, 5, 560, 496), 271, 71],
	&"RepairFirstLockRouteMarker": [Rect2(67, 594, 425, 637), 153, 98],
	&"TraverseTestMap": [Rect2(622, 509, 530, 721), 208, 117]
}
# Opposite thresholds share a silhouette; the light inside faces the far room.
const DOORS := {
	&"PostArch": 0, &"PostArchReturn": 0,
	&"TrailMouth": 1, &"WayBack": 1, &"RoofDispatch": 1, &"RoofDispatchReturn": 1,
	&"DeepMouth": 2, &"RearEntry": 2, &"LoftMouth": 2, &"RearExit": 2,
	&"InsideLatch": 3, &"Shutter": 3
}


static func set_mark(mark: Sprite2D, key: StringName) -> void:
	var cut: Rect2 = SIGNS[key][0]
	var pivot: float = SIGNS[key][1]
	mark.texture = MARKS
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.centered = false
	mark.region_enabled = true
	mark.region_filter_clip_enabled = true
	mark.region_rect = cut
	mark.offset = Vector2(pivot - cut.size.x if mark.flip_h else -pivot, -cut.size.y + 6)
	mark.scale = Vector2.ONE * float(SIGNS[key][2]) / cut.size.y


static func install(map: Node2D, floor_at: Callable) -> void:
	var camp := map.get_node("SavePoint1") as Area2D
	plant(map, floor_at, camp.position.x, POST, 109)
	# The red scarf and bell remain visible from both sides. Put the coals
	# on the track beside them, not on the raised mound behind the skis.
	const Hearth := preload("res://scripts/effects/EmberKiln.gd")
	var x := camp.position.x - 39
	var lit := GameManager.respawn_scene == map.scene_file_path \
			and is_equal_approx(GameManager.respawn_position.x, camp.global_position.x)
	var coals := Hearth.plant(map, Vector2(x, floor_at.call(x)), Hearth.BRAZIER, 59, lit)
	coals.name = "BellBrazier"
	if not lit:
		camp.connect("activated", Callable(coals, "fire").unbind(1), CONNECT_ONE_SHOT)
	plant(map, floor_at, map.get_node("SavePointBellShelter").position.x - 14, SHELTER, 202)
	plant(map, floor_at, -38, PINE, 212)
	plant(map, floor_at, 712, LEDGE, 196, true)
	plant(map, floor_at, 2875, LEDGE, 178)
	plant(map, floor_at, 3552, PINE, 164, true)
	plant(map, floor_at, 5553, LEDGE, 177, true)
	plant(map, floor_at, 7815, PINE, 223)


# The post is planted by its stone foot, not the center of its flying scarf.
# The two legs of the shelter and the wider drifts need support on both sides.
static func plant(parent: Node2D, floor_at: Callable, x: float, crop: Rect2,
		width: float, flip := false) -> void:
	var art := Polygon2D.new()
	art.name = "PracticePost" if crop == POST else ("BellHut" if crop == SHELTER else "SnowBank")
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The pine and the bank interlock on the source sheet. Keep the
	# overhanging branch on the pine, never as an island above the snow.
	var left := crop.position
	var right := crop.end
	var uv := PackedVector2Array([left, Vector2(right.x, left.y), right, Vector2(left.x, right.y)])
	if crop == LEDGE:
		uv[0] = Vector2(662, left.y)
		uv.append(Vector2(left.x, 992))
	elif crop == PINE:
		uv[2].x = 550
		uv.insert(2, Vector2(550, 995))
		uv.insert(2, Vector2(right.x, 922))
	art.polygon = uv
	art.uv = uv
	art.scale = Vector2.ONE * width / crop.size.x
	if flip:
		art.scale.x *= -1
	art.offset = Vector2(16 if crop == POST else 0, -crop.size.y * 0.48) - crop.get_center()
	var span := width * (0.16 if crop == POST else 0.41)
	var y: float = floor_at.call(x)
	for fraction in [-1.0, -0.5, 0.5, 1.0]:
		y = maxf(y, floor_at.call(x + fraction * span))
	art.position = Vector2(x, y + 4)
	art.z_index = -5
	art.self_modulate = Color("#f7f2ee") if crop in [POST, SHELTER] else Color("#c5d1e0")
	parent.add_child(art)
	if crop == SHELTER:
		Lantern.spill(art, Vector2(220, -208), Vector2(158, 170), Lantern.AMBER, 0.32)
