extends StaticBody2D

const SCHIST := preload("res://assets/generated/terrain/back_mountain_schist.webp")
const DAWN := preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")

var backdrop: Sprite2D
var current: Node2D
var elapsed := 0.0

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	backdrop = Sprite2D.new()
	backdrop.texture = DAWN
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.modulate = Color("#cacfe3")
	backdrop.z_index = -20
	add_child(backdrop)
	var wind := get_node("../SummitUpdraftA") as Area2D
	for child in wind.get_children():
		if child is Polygon2D or child is Line2D:
			child.hide()
	current = Node2D.new()
	current.position = wind.position
	current.draw.connect(_draw_current)
	add_child(current)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if not cam:
		return
	var center := cam.get_screen_center_position()
	backdrop.visible = center.y > -200
	if not backdrop.visible: return
	var span := get_viewport_rect().size / cam.zoom
	var size := Vector2(maxf(span.x+840,1900),maxf(span.y+185,798))
	backdrop.scale = size / DAWN.get_size()
	backdrop.position = center+Vector2((2700-center.x)*0.075,74+(620-center.y)*0.06)
	if absf(center.x-current.position.x)<span.x*0.5+100:
		elapsed += dt
		current.queue_redraw()

func _draw_current() -> void:
	for i in 16:
		var t := fmod(elapsed*0.69+i*0.173,1.0)
		var x := sin(i*4.36)*41+13*sin(i+TAU*t)
		var p := Vector2(x,152-295*t)
		current.draw_line(p,p+Vector2(4*cos(i+TAU*t),-16),Color(0.88,0.96,1.0,0.76*sin(PI*t)),2,true)

func _draw() -> void:
	# Both the snow lip and the strata follow the actual collision outline.
	var shell: PackedVector2Array = $Profile.polygon
	var surface := shell.slice(0,shell.size()-2)
	var uv := PackedVector2Array()
	for p in shell: uv.append(p/Vector2(870,625))
	draw_colored_polygon(shell,Color("#95b4d4"),uv,SCHIST)
	draw_colored_polygon(shell,Color("#253b578a"))
	var drift := PackedVector2Array()
	var frost := PackedVector2Array()
	for i in range(1,surface.size()):
		var a := surface[i-1]
		var b := surface[i]
		var count := ceili((b.x-a.x)/15)
		for j in count:
			var p := a.lerp(b,float(j)/count)
			var snow := 25+sin(p.x*0.023)*6+cos(p.x*0.061)*2
			drift.append(p+Vector2.DOWN*snow)
			frost.append(p+Vector2.DOWN*(snow+10+4*sin(p.x*0.075)))
	drift.append(surface[-1]+Vector2.DOWN*22)
	frost.append(surface[-1]+Vector2.DOWN*35)
	frost.reverse()
	drift.reverse()
	draw_colored_polygon(surface+frost,Color("#6887a8"))
	draw_colored_polygon(surface+drift,Color("#c4d6e6"))
	draw_polyline(drift,Color("#97b4cd"),3,true)
	draw_polyline(surface,Color("#f3fbff"),5,true)
