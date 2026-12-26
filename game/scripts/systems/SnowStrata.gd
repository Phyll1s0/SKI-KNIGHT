extends RefCounted

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const WIND := 5
const STRATA := preload("res://assets/generated/terrain/district_strata.webp")
const VIADUCT := preload("res://assets/generated/terrain/keeper_beds.webp")
const BRACES := preload("res://assets/generated/terrain/workshop_foundations.webp")
# Thickness and irregularity of safe snow above the local bedrock.
const CRUST := {
	Patch.POWDER: Vector2(0.106, 0.038), Patch.ICE: Vector2(0.064, 0.004),
	Patch.TRACK: Vector2(0.061, 0.009), Patch.SCREE: Vector2(0.041, 0.021),
	Patch.SLUSH: Vector2(0.054, 0.016), WIND: Vector2(0.078, 0.018),
}


static func _layer(kind: int, rock: int = -1) -> Vector4:
	if rock < 0:
		rock = kind
	var crust: Vector2 = CRUST[kind]
	return Vector4(rock % 2, floori(rock / 2.0), crust.x, crust.y)


static func district(material: ShaderMaterial, kind: int, chapter := 0) -> void:
	# Timber roots only belong to the forest, even if the foundry has sled tracks.
	var rock := kind
	if kind == Patch.TRACK and chapter in [2, 4]:
		rock = Patch.ICE if chapter == 2 else Patch.SCREE
		material.set_shader_parameter("roadbed", VIADUCT if chapter == 2 else BRACES)
		# Shorter, lighter mine props stay inside the lantern beam.
		material.set_shader_parameter("footing", Vector2.ONE if chapter == 2 else Vector2(1.7, 1.525))
	material.set_shader_parameter("district", _layer(kind, rock))
	material.set_shader_parameter("strength", 0.87)


static func divide_at(material: ShaderMaterial, west: int, east: int, span: Vector2) -> void:
	material.set_shader_parameter("district", _layer(west))
	material.set_shader_parameter("next_district", _layer(east))
	material.set_shader_parameter("divide", span)


static func hillside(material: ShaderMaterial, region: String, spine: bool) -> void:
	material.set_shader_parameter("district_strata", STRATA)
	# Wide divides follow local bed coordinates, never the camera. Shelves
	# above a divide and the valley below them share a single outcrop.
	var west := Patch.ICE
	var east := -1
	var divide := Vector2.ZERO
	match region:
		"TestMap":
			west = Patch.POWDER
			east = Patch.TRACK
			divide = Vector2(4560, 5480)
		"BlizzardHighlands":
			west = WIND
			east = Patch.SCREE
			divide = Vector2(5980, 6740)
		"IceCave":
			west = Patch.ICE if spine else Patch.SLUSH
		"SnowyPeak":
			if spine:
				west = WIND
				east = Patch.ICE
				divide = Vector2(3590, 4650)
	material.set_shader_parameter("strength", 0.62)
	if spine and east >= 0:
		divide_at(material, west, east, divide)
	else:
		material.set_shader_parameter("district", _layer(west))
