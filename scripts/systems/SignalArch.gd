extends RefCounted

# The two rows share a snow line, eight pixels above the edge of each print.
const PRINTS := preload("res://assets/generated/foregrounds/pass_archways.webp")
const BELL := 5
const BOTTOM := 484.0
const DARK := Color("#0b1824")


# The same open timberwork frames both sides of the village road.
static func village_gate(mouth: Area2D) -> void:
	const Bridge := preload("res://scripts/systems/TrailUnderpass.gd")
	mouth.get_node("TrailProp").hide()
	var gate := Sprite2D.new()
	gate.name = "VillageGate"
	gate.texture = Bridge.CROSSINGS
	gate.region_enabled = true
	gate.region_filter_clip_enabled = true
	gate.region_rect = Bridge.TILES[Bridge.TRESTLE]
	gate.offset.y = -gate.region_rect.size.y * 0.5
	gate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	gate.scale = Vector2.ONE * 0.214
	gate.z_index = -4
	mouth.add_child(gate)


static func bell(parent: Node2D, height: float, z: int) -> Sprite2D:
	var frame := place(parent, BELL, height, z)
	var swing := ShaderMaterial.new()
	swing.shader = preload("res://scripts/effects/BellSwing.gdshader")
	frame.material = swing
	return frame


static func place(parent: Node2D, index: int, height: float, z: int) -> Sprite2D:
	var portal := Sprite2D.new()
	portal.name = "WaysideBell" if index == BELL else "PassArch"
	portal.texture = PRINTS
	portal.region_enabled = true
	portal.region_filter_clip_enabled = true
	portal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portal.region_rect = Rect2(512 * (index % 3), 508 if index >= 3 else 0, 512, 492)
	portal.scale = Vector2.ONE * height / BOTTOM
	portal.offset.y = 246.0 - BOTTOM
	portal.z_as_relative = false
	portal.z_index = z
	portal.modulate = Color("#dfe8f1")
	# Only the summit is an open notch. Behind the other arches the tunnel
	# vanishes into shadow even with a bright sky or snow bank behind it.
	if index < 4:
		var inside := Polygon2D.new()
		inside.polygon = PackedVector2Array(
			[
				Vector2(-139, 0),
				Vector2(-140, -155),
				Vector2(-94, -231),
				Vector2(0, -265),
				Vector2(96, -228),
				Vector2(144, -155),
				Vector2(144, 0)
			]
		)
		inside.color = DARK
		inside.show_behind_parent = true
		portal.add_child(inside)
	parent.add_child(portal)
	return portal
