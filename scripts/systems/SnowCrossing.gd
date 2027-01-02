extends StaticBody2D

# Surveyed top edge in local coordinates, west to east. Undersides are passable.
@export var profile := PackedVector2Array()
@export var rope_rail := false
@export var externally_skinned := false
const SNOW_POST := Rect2(1214, 515, 56, 355)
const Structures := preload("res://scripts/systems/AlpineStructures.gd")

func _ready() -> void:
	install_deck(self, profile, 13)

static func install_deck(deck: StaticBody2D, edge: PackedVector2Array, depth := 14.0,
		min_margin := 1.0) -> void:
	for i in range(1, edge.size()):
		var a := edge[i - 1]
		var b := edge[i]
		assert(b.x > a.x)
		var face := CollisionPolygon2D.new()
		face.one_way_collision = true
		# The one-way test measures vertical penetration, not normal depth.
		# At ski speed an uphill step can climb several pixels in one tick.
		var rise := absf((b.y-a.y)/(b.x-a.x))
		face.one_way_collision_margin = clampf(1.0 + rise * 17.0, min_margin, 8.0)
		face.polygon = PackedVector2Array([a,b,b+Vector2.DOWN*depth,a+Vector2.DOWN*depth])
		deck.add_child(face)

static func ice_faces(host: StaticBody2D, channel: PackedVector2Array) -> Array[CollisionShape2D]:
	var faces: Array[CollisionShape2D] = []
	# Overlap the one-way faces by a ski tip: two exactly abutting ends
	# can lift the trailing runner off a downhill joint for several ticks.
	for i in range(channel.size() - 1):
		var along := channel[i + 1] - channel[i]
		var face := CollisionShape2D.new()
		var slab := RectangleShape2D.new()
		slab.size = Vector2(along.length() + 6, 12)
		face.shape = slab
		face.rotation = along.angle()
		face.position = channel[i] + along * 0.5 + Vector2.DOWN.rotated(face.rotation) * 6
		face.one_way_collision = true
		face.one_way_collision_margin = 4
		face.disabled = true
		host.add_child(face)
		faces.append(face)
	return faces


func surface_y(x: float) -> float:
	for i in range(1, profile.size()):
		if x <= profile[i].x:
			var a := profile[i - 1]
			var b := profile[i]
			return lerpf(a.y, b.y, clampf((x - a.x) / (b.x - a.x), 0, 1))
	return profile[-1].y

func _draw() -> void:
	if externally_skinned or profile.size() < 2:
		return
	var end := profile[-1].x
	for i in range(1, profile.size()):
		var a := profile[i - 1]
		var b := profile[i]
		# Carry the snow edge over every change of grade, including short bends.
		var count := maxi(1, roundi((b.x - a.x) / 144.0))
		var region := Structures.PLANK
		var uv := PackedVector2Array([region.position, Vector2(region.end.x, region.position.y),
				region.end, Vector2(region.position.x, region.end.y)])
		for j in uv.size():
			uv[j] /= Structures.SHEET.get_size()
		for j in count:
			var left := a.lerp(b, float(j) / count) - Vector2.DOWN * 1.5
			var right := a.lerp(b, float(j + 1) / count) - Vector2.DOWN * 1.5
			draw_colored_polygon(PackedVector2Array([left, right, right + Vector2.DOWN * 17,
					left + Vector2.DOWN * 17]), Color.WHITE, uv, Structures.SHEET)
	preload("res://scripts/systems/Firn.gd").crest(self,profile,7.0)
	if rope_rail:
		_draw_guard_rope(end)

func _draw_guard_rope(end: float) -> void:
	var last := Vector2.ZERO
	var spans := ceili(end / 112.0)
	for i in range(spans + 1):
		var x := lerpf(5.0, end - 5.0, float(i) / spans)
		var post := Vector2(x, surface_y(x) - 39.0)
		if i > 0:
			var cord := PackedVector2Array()
			for point in 9:
				var t := point / 8.0
				cord.append(last.lerp(post, t) + Vector2.DOWN * (22 * t * (1 - t) + 7))
			draw_polyline(cord, Color("#423d40"), 3.0, true)
			draw_polyline(Transform2D(0, Vector2.UP) * cord, Color("#bcafa0"), 1.1, true)
		draw_texture_rect_region(Structures.SHEET, Rect2(post - Vector2(4,0), Vector2(8,41)), SNOW_POST)
		last = post
