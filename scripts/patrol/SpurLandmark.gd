extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const Motion := preload("res://scripts/effects/SpurLandmark.gdshader")
const YARDS := [
	preload("res://assets/generated/foregrounds/spur_gantries.webp"),
	preload("res://assets/generated/foregrounds/spur_yards.webp"),
	preload("res://assets/generated/foregrounds/spur_towers.webp"),
	preload("res://assets/generated/foregrounds/spur_instruments.webp"),
]
enum { POST, WHEEL, MAST, BELL, DIAL, SAP, BEACON, BOAT, CLOCK, LOOM, KITE, MILL,
	PIPES, ORE, CAIRN, SCOPE, QUARTZ, CAR, SCALE, DRUM, MIRROR, SPRING, GLASSHOUSE, VOTIVE }
# The same stone footing fits the pier but leaves the suspended parts plumb.
const HEIGHTS := [198, 223, 205, 209, 217, 205, 230, 201, 216, 179, 192, 207,
	236, 229, 164, 209, 148, 207, 202, 119, 123, 144, 214, 171]
const BASE := [484, 482, 494, 482, 489, 484, 498, 498, 498, 480, 484, 481,
	484, 485, 484, 483, 487, 486, 480, 485, 486, 482, 483, 486]


static func region(tile: int) -> Rect2:
	var start := Vector2(tile % 3, 1 if tile % 6 >= 3 else 0) * 512.0
	return Rect2(start + Vector2(3, 2), Vector2(506, BASE[tile] - 2))


# Both the mounted landmark and the chart need the same side of a gap.
static func footing(plan: Dictionary) -> PackedVector2Array:
	for bed: PackedVector2Array in plan.runs:
		if plan.bearing >= bed[0].x and plan.bearing <= bed[-1].x:
			return bed
	return PackedVector2Array()


static func plant(host: Node2D, bed: PackedVector2Array, x: float, tile: int) -> Polygon2D:
	var work := Polygon2D.new()
	work.name = "TrailYard"
	work.texture = YARDS[floori(tile / 6.0)]
	work.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	work.z_index = -4
	work.position = Land.foot(bed, x)
	work.modulate = Color("#bad2e7") if tile != PIPES else Color("#9ac0e3")
	var cut := region(tile)
	Land.fit_stonework(work, work.position, bed, cut, HEIGHTS[tile])
	var fabric := ShaderMaterial.new()
	fabric.shader = Motion
	fabric.set_shader_parameter("kind", tile)
	fabric.set_shader_parameter("tile_origin", (cut.position / 512.0).floor())
	work.material = fabric
	host.add_child(work)
	return work
