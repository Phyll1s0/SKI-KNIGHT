extends Node2D

const ART := preload("res://scripts/systems/AlpineStructures.gd")
const POST := preload("res://scripts/systems/TrailHardware.gd")
var updraft := false
var phase := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var post := POST.new()
	post.part = POST.Part.POST
	add_child(post)
	phase = position.x

func _process(delta: float) -> void:
	phase = fmod(phase+delta*4,TAU)
	if get_global_transform_with_canvas().origin.distance_to(get_viewport_rect().size/2) < 1000:
		queue_redraw()

func _draw() -> void:
	var angle := (-1.12 if updraft else -0.19) + sin(phase)*0.07
	var eye := Vector2(13,-78)
	var ring := eye + Vector2(23,0).rotated(angle)
	var normal := Vector2.DOWN.rotated(angle)
	for side in [-1,1]:
		draw_line(eye,ring+normal*12*side,Color("#514239"),1.8,true)
	# Sample only the striped cloth, not the ropes or the sky around it.
	var last := PackedVector2Array()
	for i in 9:
		var t := float(i)/8
		var centre := ring+Vector2(t*68, sin(phase*2-t*5)*t*5).rotated(angle)
		var half := normal*lerpf(12,6,t)
		var edge := PackedVector2Array([centre-half,centre+half])
		if i>0:
			var u := 1158.0 + (i-1)*31.0
			var uv := PackedVector2Array([Vector2(u,116),Vector2(u+31,116),Vector2(u+31,196),Vector2(u,196)])
			for j in 4: uv[j] /= ART.WORKS.get_size()
			draw_colored_polygon(PackedVector2Array([last[0],edge[0],edge[1],last[1]]),Color(1.35,1.12,1.08),uv,ART.WORKS)
		last = edge
	draw_line(ring-normal*12,ring+normal*12,Color("#daa760"),2.2,true)
