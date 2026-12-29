extends "res://scripts/systems/SnowCrossing.gd"

enum Stone { TIMBER, SCHIST, ICE, WIND }
const PLATES := preload("res://assets/generated/terrain/pass_sections.webp")
const LIP := [Color("#9fb2c2"), Color("#a6b8c4"), Color("#83c8dd"), Color("#a3b9d2")]

@export var stone := Stone.SCHIST
@export var thickness := 37.0
@export var valley_floor := PackedVector2Array()
# Optional world-space illustration frame shared by several branches of the same cliff.
@export var rock_frame := Rect2()

static func height_at(edge: PackedVector2Array, x: float) -> float:
	for i in range(1, edge.size()):
		if x <= edge[i].x:
			var t := clampf(inverse_lerp(edge[i-1].x, edge[i].x, x), 0, 1)
			return lerpf(edge[i-1].y, edge[i].y, t)
	return edge[-1].y

# The plate is mapped in world space and clipped to the ridge and valley floor.
# Taper the sides of the wall to leave daylight in both mouths.
static func draw_wall(canvas: Node2D, roof: PackedVector2Array, bed: PackedVector2Array, tile: Stone, tint: Color, frame := Rect2()) -> void:
	var lip := roof[0].x
	var span := roof[-1].x - lip
	var top := roof[0].y
	var deep := bed[0].y
	for p in roof: top = minf(top, p.y)
	for p in bed: deep = maxf(deep, p.y)
	var uv := PackedVector2Array()
	var inset := Vector2(2, 2) / PLATES.get_size()
	var origin := Vector2(tile % 2, floori(tile / 2.0)) * 0.5 + inset
	var extent := Vector2(0.5, 0.5) - 2*inset
	var local_frame := Rect2(lip,top,span,maxf(1,deep-top))
	if frame.has_area():
		local_frame = Rect2(frame.position-canvas.global_position, frame.size)
	# Keep the gradient local to each piece of slope. Triangulating the
	# silhouette alone stretched one dark diagonal across long underpasses.
	const ROWS := 6
	var points := PackedVector2Array()
	var light := PackedColorArray()
	var indices := PackedInt32Array()
	var steps := ceili(span / 16.0)
	for i in range(steps + 1):
		var x := lip + span * i / steps
		var y := height_at(roof, x)
		var side := minf(x - lip, lip + span - x)
		var taper := smoothstep(0.0, span * 0.19, side)
		var depth := clampf(height_at(bed, x) + 6.0 - y, 4.0, 230.0)
		for j in ROWS:
			var t := float(j) / (ROWS - 1)
			var below := depth * t
			var point := Vector2(x, y + lerpf(3.0, depth, taper) * t)
			var alpha := 1.0 - smoothstep(45.0, 230.0, below)
			if tile == Stone.TIMBER:
				alpha *= smoothstep(0.0, 190.0, side)
			var xy := ((point - local_frame.position) / local_frame.size).clamp(Vector2.ZERO, Vector2.ONE)
			points.append(point)
			uv.append(origin + xy * extent)
			light.append(Color(tint, alpha))
			if i > 0 and j > 0:
				var k := i * ROWS + j
				indices.append_array([k - ROWS - 1, k - 1, k, k - ROWS - 1, k, k - ROWS])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, light,
			uv, PackedInt32Array(), PackedFloat32Array(), PLATES.get_rid())

# Recessed rock has no white lip: it connects the spurs without promising a landing.
static func draw_scree(canvas: Node2D, skyline: PackedVector2Array, floor_y: float, tint: Color) -> void:
	var face := skyline.duplicate()
	var frame := Rect2(skyline[0],Vector2.ZERO)
	for p in skyline: frame = frame.expand(p)
	face.append(Vector2(skyline[-1].x,floor_y))
	face.append(Vector2(skyline[0].x,floor_y))
	frame = frame.expand(face[-1])
	var uv := PackedVector2Array()
	for p in face:
		uv.append(Vector2(0.58,0.55) + (p-frame.position)/frame.size * Vector2(0.40,0.43))
	var haze := PackedColorArray()
	for p in face:
		var inset := minf(p.x - frame.position.x, frame.end.x - p.x)
		haze.append(Color(tint, 0.55 * smoothstep(0, 380, inset)))
	canvas.draw_polygon(face, haze, uv, PLATES)

func _draw() -> void:
	if externally_skinned or profile.size() < 2: return
	if not valley_floor.is_empty():
		draw_wall(self, profile, valley_floor, stone, Color("#aebdc9"), rock_frame)
	var end := profile[-1].x
	var bottom := PackedVector2Array()
	for i in range(ceili(end/13.0)+1):
		var x := minf(i*13, end)
		var y := surface_y(x)
		var widen := smoothstep(0, 0.16, minf(x/end, 1-x/end))
		var wave := sin(x*0.033 + position.x)*0.14 + sin(x*0.079)*0.06
		bottom.append(Vector2(x,y+4+thickness*widen*(0.82+wave)))
	# Only exposed rock caps need a second face; never squeeze a whole mural into a lip.
	if valley_floor.is_empty():
		var frame := Rect2(global_position - Vector2(65,145),Vector2(maxf(520,end+80),290))
		draw_wall(self, profile, bottom, stone, Color("#bad0d9"),frame)
	var depth := minf(92,thickness*1.6) if not valley_floor.is_empty() else thickness*0.92
	preload("res://scripts/systems/Firn.gd").crest(self,profile,depth,Color.WHITE,true)
