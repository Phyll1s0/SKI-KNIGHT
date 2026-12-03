extends "res://scripts/systems/InteractionTarget.gd"

enum Mark { VANE, ICE, MOON }
const ENTRIES := preload("res://assets/generated/terrain/well_mouths.webp")
const LIGHT := [Color("#ffc570"), Color("#67f5ef"), Color("#ffcd91")]
const SLATE := [Color("#566866"), Color("#315277"), Color("#655365")]

var mark: Mark
var rider: CharacterBody2D
var peer: Area2D
var phase := 0.0
var near := false
var sill := Vector2.ZERO

func width() -> float:
	return 173.0 if mark==Mark.ICE else 219.0

func _ready() -> void:
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	collision_layer = 0
	collision_mask = 0

func can_focus() -> bool:
	if not is_instance_valid(rider) or rider.is_traversing_depth() or not rider.is_on_floor():
		return false
	var d := rider.global_position - global_position
	return absf(d.x) <= 72 and absf(d.y + 24) < 40

func use_focused() -> void:
	if can_focus() and is_instance_valid(peer):
		rider.enter_depth_passage(global_position, peer.global_position + Vector2.UP * 36)

func _process(delta: float) -> void:
	if not is_instance_valid(rider) or rider.global_position.distance_squared_to(global_position) > 1200000:
		return
	phase += delta
	near = InteractionFocus.focused == self
	queue_redraw()

# The same silhouette appears on the lintel, on each turn and at the far mouth.
static func emblem(c: Node2D, at: Vector2, style: Mark, size: float, t: float) -> void:
	var light: Color = LIGHT[style]
	c.draw_set_transform(at, 0, Vector2.ONE * size)
	c.draw_circle(Vector2.ZERO, 19, Color("#1b2839"))
	c.draw_circle(Vector2.ZERO, 18, light.darkened(0.24), false, 1.7, true)
	match style:
		Mark.VANE:
			for i in 6:
				c.draw_set_transform(at, t * 0.6 + i * TAU / 6, Vector2.ONE * size)
				c.draw_colored_polygon(PackedVector2Array([Vector2(1,-3),Vector2(1,-15),Vector2(8,-11)]),light)
			c.draw_circle(Vector2.ZERO, 2.2, light)
		Mark.ICE:
			for i in [-1,0,1]:
				c.draw_set_transform(at, i * 0.51, Vector2.ONE * size)
				c.draw_colored_polygon(PackedVector2Array([Vector2(0,11),Vector2(-4,-4),Vector2(0,-15 if i==0 else -11),Vector2(4,-5)]),light)
		Mark.MOON:
			c.draw_circle(Vector2(-2,0), 12, light)
			c.draw_circle(Vector2(3,-3), 10.5, Color("#1b2839"))
			c.draw_circle(Vector2(6,-3), 2.2, light)
	c.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var light: Color = LIGHT[mark]
	var size := Vector2(width(),146 if mark==Mark.ICE else 184)
	var cell := ENTRIES.get_width()/3.0
	var source := Rect2(cell*mark+3,0,cell-6,ENTRIES.get_height()*0.946)
	var left := -size.x*0.5
	var uv := PackedVector2Array()
	var crag := PackedVector2Array()
	# Keep the lintel level; follow the snow independently at either foot.
	var heights := [0.0,0.0,sill.y,0.0,sill.x]
	for v in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2(0.5,1),Vector2.DOWN]:
		uv.append((source.position+source.size*v)/ENTRIES.get_size())
		crag.append(Vector2(left,5-size.y)+size*v+Vector2.DOWN*heights[crag.size()])
	draw_colored_polygon(crag,Color.WHITE,uv,ENTRIES)
	for side in [-1,1]:
		var a := Vector2(side*32,0)
		var b := Vector2(side*10,-28)
		for i in 3:
			var t := fmod(phase*0.57 + i/3.0,1.0)
			draw_circle(a.lerp(b,t), 2.4-t, Color(light,sin(PI*t)))
	if near:
		emblem(self,Vector2(0,-64+sin(phase*3)*2),mark,0.88,phase)
