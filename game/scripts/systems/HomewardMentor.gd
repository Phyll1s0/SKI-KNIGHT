extends Node2D

const Scarf := preload("res://scripts/player/NorthScarf.gd")
const Skis := preload("res://scripts/player/TwinSkis.gd")
const RUN := preload("res://assets/generated/animation/mentor_homebound.webp")
const PASS := preload("res://assets/generated/animation/mentor_handover.webp")
enum Pose { STILL, GOGGLES, PUSH, GLIDE, CARVE, TUCK, LEAP, STOP, KNEEL, BRACE, PENCIL, SMILE }
# Actual boot centres, not cell centres: the hem and ponytail travel well beyond the bindings.
const CUTS := [
	Rect2(0,0,443,444), Rect2(443,0,442,444), Rect2(885,0,445,444), Rect2(1330,0,444,444),
	Rect2(0,444,443,443), Rect2(443,444,442,443), Rect2(885,444,445,443), Rect2(1330,444,444,443),
	Rect2(0,0,627,587), Rect2(627,0,627,587), Rect2(0,587,627,667), Rect2(627,587,627,667),
]
const HEELS := [Vector2(237,436),Vector2(674,436),Vector2(1110,436),Vector2(1557,436),
		Vector2(216,874),Vector2(644,873),Vector2(1108,790),Vector2(1613,874),
		Vector2(300,551),Vector2(901,549),Vector2(323,1233),Vector2(955,1234)]
const STANCE := [59,63,61,68,56,38,20,101]

var pose := Pose.STILL
var facing := 1.0
var _tick := 0.0
var _tilt := 0.0
var _wear_skis := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	_tick = fmod(_tick + delta, TAU*10)
	queue_redraw()


func _draw() -> void:
	var cut: Rect2 = CUTS[pose]
	var image: Texture2D = PASS if pose >= Pose.KNEEL else RUN
	var scale_factor := 0.206 if pose < Pose.KNEEL else (0.14 if pose >= Pose.PENCIL else 0.165)
	var mirror := Vector2(facing,1)
	var breath := sin(_tick*3.1) * 0.009
	var foot := Vector2.ZERO
	if _wear_skis:
		foot.y = -2.1
		var leg := Vector2.RIGHT * float(STANCE[pose]) * scale_factor
		for near in [false,true]:
			var mount: Vector2 = foot + mirror * (leg if near else -leg)
			draw_set_transform(mount,0.0,mirror*0.42)
			Skis.paint_ski(self, Vector2.ZERO, near, -0.11 if pose == Pose.LEAP and not near else 0.0)
	var lean := _tilt + breath
	if pose == Pose.PENCIL:
		lean += 0.124
	if pose == Pose.BRACE:
		lean = maxf(0.0, breath) * 1.7
		draw_set_transform(Vector2(1,-62),-0.02,Vector2.ONE*0.37)
		Scarf.paint_hem(self,Vector2.ZERO,_tick*10,0.93,0.82)
	draw_set_transform(foot,lean*facing,mirror*scale_factor)
	draw_texture_rect_region(image,Rect2(cut.position - HEELS[pose],cut.size),cut)


func unmask(point: Vector2, to_left: bool) -> void:
	position = point
	facing = -1.0 if to_left else 1.0
	pose = Pose.PUSH
	modulate.a = 0.0
	var rise := create_tween().set_trans(Tween.TRANS_SINE)
	rise.tween_property(self,"modulate:a",1.0,0.68).set_delay(0.56)
	rise.tween_property(self,"pose",Pose.STILL,0)
	rise.tween_property(self,"pose",Pose.GOGGLES,0).set_delay(0.38)
	rise.tween_property(self,"pose",Pose.SMILE,0).set_delay(0.69)
	rise.tween_property(self,"modulate:a",0.0,0.53).set_delay(0.24)
	rise.tween_callback(queue_free)


func brace(post: Vector2, again: bool) -> void:
	position = post
	facing = -1.0
	pose = Pose.KNEEL
	modulate = Color(0.76,0.85,1.0,0.0)
	var press := create_tween()
	press.tween_property(self,"modulate:a",1.0,0.45 if again else 1.4)
	press.tween_property(self,"pose",Pose.BRACE,0)


func offer(rider: CharacterBody2D, line: Callable) -> void:
	var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	step.tween_property(self,"modulate",Color.WHITE,1.0)
	step.parallel().tween_property(self,"pose",Pose.KNEEL,0).set_delay(0.35)
	step.tween_callback(_push_off.bind(rider,line))


func _push_off(rider: CharacterBody2D, line: Callable) -> void:
	if not is_instance_valid(rider):
		queue_free()
		return
	# Let an airborne finisher land, then choose the stop once at push-off.
	# Never drag planted skis after a rider who decides to leave.
	const Hall := preload("res://scripts/systems/KeeperChamber.gd")
	var start := position.x
	var side := -1.0 if rider.position.x < start - 8.0 else 1.0
	var finish := clampf(rider.position.x-side*64.0,Hall.BOUNDS.position.x+80,Hall.BOUNDS.end.x-80)
	var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	step.tween_method(_approach.bind(rider,start,finish-start,side),0.0,1.0,1.94)
	step.tween_callback(func():
		_wear_skis = false
		pose = Pose.PENCIL
	)
	step.tween_callback(line).set_delay(0.26)
	step.tween_property(self,"pose",Pose.SMILE,0).set_delay(1.30)
	step.tween_property(self,"modulate:a",0.0,1.1)
	step.tween_callback(queue_free)


func _approach(t: float, rider: CharacterBody2D, start: float, distance: float, side: float) -> void:
	if not is_instance_valid(rider) or absf(rider.position.y-position.y) > 650:
		hide()
		return
	facing = side
	_wear_skis = absf(distance) > 80
	pose = Pose.PUSH if t < 0.13 else (Pose.STOP if t > 0.86 else Pose.CARVE)
	if not _wear_skis: pose = Pose.STILL
	position.x = start + distance*t
