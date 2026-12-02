extends Node2D

# A hot contact line sits still for two ticks, then breaks in the blade's direction.
var direction := 1.0
var weight := 1.0
var age := 0.0

func _ready() -> void:
	z_index = 18

func _process(delta: float) -> void:
	age += delta
	if age >= 0.19:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var t := clampf((age-0.028)/0.16,0,1)
	draw_set_transform(Vector2.ZERO,-0.32*direction,Vector2(direction,1)*weight)
	for i in 7:
		var axis := Vector2.from_angle(-1.18 + i*0.41)
		var length := (20.0+float((i*11)%17))
		var tip := axis*length*(0.6+t*0.8)
		var root := axis*length*t
		var wing := axis.orthogonal()*(2.3-t*1.7)
		draw_colored_polygon(PackedVector2Array([root+wing,tip,root-wing]),Color(1.0,0.78+0.2*(i%2),0.54,1-t))
	if age<0.066:
		draw_colored_polygon(PackedVector2Array([Vector2(-18,1),Vector2(-2,-2),Vector2(14,-18),Vector2(3,1),Vector2(6,5),Vector2(-2,3)]),Color("#fffce5"))
