extends StaticBody2D

# Surveyed top edge in local coordinates, west to east. Undersides are passable.
@export var profile := PackedVector2Array()
@export var rope_rail := false
@export var externally_skinned := false
const WOOD := Color("#675248")
const STEEL := Color("#425966")
const Structures := preload("res://scripts/systems/AlpineStructures.gd")

func _ready() -> void:
	for i in range(1, profile.size()):
		var a := profile[i - 1]
		var b := profile[i]
		assert(b.x > a.x)
		var face := CollisionPolygon2D.new()
		face.one_way_collision = true
		face.polygon = PackedVector2Array([a, b, b + Vector2.DOWN * 13, a + Vector2.DOWN * 13])
		add_child(face)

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
		var last := Vector2(0, surface_y(0) - 37)
		var spans := ceili(end / 95.0)
		for i in range(spans + 1):
			var x := end * i / spans
			var base := Vector2(x, surface_y(x))
			var top := base - Vector2(0, 37)
			draw_line(top, base + Vector2.DOWN * 7, WOOD, 4, true)
			if i > 0:
				draw_polyline(PackedVector2Array([last, (last + top) * 0.5 + Vector2.DOWN * 6, top]), STEEL, 2, true)
			last = top
