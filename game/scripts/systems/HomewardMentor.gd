extends Node2D

const Scarf := preload("res://scripts/player/NorthScarf.gd")
const Skis := preload("res://scripts/player/TwinSkis.gd")
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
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
const STANCE := [59,63,61,68,56,38,20,101,0,0,61,49]

var pose := Pose.STILL
var facing := 1.0
var _tick := 0.0
var _tilt := 0.0
var _wear_skis := false
var _guest: CharacterBody2D
var _stop_x := 0.0
var _glide := 0.0
var _view: Camera2D
var _wide := Vector2.ONE
var _elapsed := 0.0
var _leaving := false
var _passing := 0.0
var _passed := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


var _offer_left := 0.0


func _process(delta: float) -> void:
	if _offer_left > 0.0:
		_offer_left -= delta
		if _within_reach() and _guest.accept_keepsake(global_position):
			_offer_left = 0.0
			pose = Pose.PENCIL
	_tick = fmod(_tick + delta, TAU*10)
	if is_instance_valid(_guest):
		_elapsed += delta
	if pose == Pose.PENCIL:
		_passing += delta
		if not _within_reach():
			pose = Pose.SMILE
		elif not _passed and _passing >= 0.58:
			_passed = true
			_guest.borrow_scarf(to_global(_collar()),-facing*0.72)
	if _view:
		_frame_offer(delta)
	queue_redraw()


func _collar() -> Vector2:
	match pose:
		Pose.KNEEL, Pose.BRACE: return Vector2(1,-62)
		Pose.CARVE: return Vector2(14*facing,-48)
		Pose.GLIDE: return Vector2(15*facing,-53)
		Pose.STOP: return Vector2(-6*facing,-62)
		Pose.PENCIL: return Vector2(12*facing,-68)
		_: return Vector2(2*facing,-65)


func _draw() -> void:
	var cut: Rect2 = CUTS[pose]
	var image: Texture2D = PASS if pose >= Pose.KNEEL else RUN
	var scale_factor := 0.206 if pose < Pose.KNEEL else (0.14 if pose >= Pose.PENCIL else 0.165)
	var mirror := Vector2(facing,1)
	var breath := sin(_tick*3.1) * 0.009
	var foot := Vector2.ZERO
	var settle := smoothstep(0.90,1.0,_glide) if pose == Pose.STOP else 0.0
	var width := 1.0-0.54*settle
	if _wear_skis:
		foot.y = -2.1
		var leg := Vector2.RIGHT * float(STANCE[pose]) * scale_factor * width
		for near in [false,true]:
			var mount: Vector2 = foot + mirror * (leg if near else -leg)
			draw_set_transform(mount,0.0,mirror*0.42)
			Skis.paint_ski(self, Vector2.ZERO, near, -0.11 if pose == Pose.LEAP and not near else 0.0)
	var lean := _tilt + breath
	if pose == Pose.BRACE or (is_instance_valid(_guest) and not _passed and not GameManager.has_story_flag(Scarf.Fate.PRINT)):
		var rush := 0.82 if pose in [Pose.BRACE,Pose.PUSH,Pose.GLIDE,Pose.CARVE] else 0.21
		draw_set_transform(_collar(),-0.02,Vector2.ONE*0.37)
		Scarf.paint_hem(self,Vector2.ZERO,_tick*10,-facing*(0.72+0.25*rush),rush)
	if settle > 0.0:
		draw_set_transform(foot,(lean+0.06*settle)*facing,mirror*scale_factor)
		_gather_skis(cut,width)
		return
	if pose == Pose.PENCIL:
		lean += 0.09+0.096*sin(clampf(_passing/0.92,0.0,1.0)*PI)
		draw_set_transform(foot,lean*facing,mirror*scale_factor)
		_pass_pencil(cut)
		return
	if pose == Pose.BRACE:
		lean = maxf(0.0, breath) * 1.7
	draw_set_transform(foot,lean*facing,mirror*scale_factor)
	draw_texture_rect_region(image,Rect2(cut.position - HEELS[pose],cut.size),cut)


# Bring the braking stance in to the width of the next pose from the hip
# down, keeping the shoulders and outstretched hand at their painted size.
func _gather_skis(cut: Rect2, width: float) -> void:
	var base := cut.position-HEELS[Pose.STOP]
	var upper := Vector2(cut.size.x,226)
	draw_texture_rect_region(RUN,Rect2(base,upper),Rect2(cut.position,upper))
	# Shear the legs inward, not the boots. The centre strip ends in the
	# transparent space between the heels, so both soles stay full width.
	var columns := [0.0,-base.x-62.0,-base.x+62.0,cut.size.x]
	var rows := [upper.y,303.0,383.0,cut.size.y]
	var step := STANCE[Pose.STOP]*(1.0-width)
	for i in 3:
		for j in 3:
			var quad := PackedVector2Array()
			var uv := PackedVector2Array()
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var point := Vector2(columns[i+corner.x],rows[j+corner.y])
				uv.append((cut.position+point)/RUN.get_size())
				var inward := smoothstep(upper.y,383.0,point.y)*step
				quad.append(base+point-Vector2.RIGHT*signf(base.x+point.x)*inward)
			draw_primitive(quad,PackedColorArray([Color.WHITE]),uv,RUN)


# Keep the coat and the boots registered. Bend just the painted sleeve at
# the shoulder, then draw the hand back without the pencil.
func _pass_pencil(cut: Rect2) -> void:
	var base := cut.position-HEELS[Pose.PENCIL]
	var atlas := PASS.get_size()
	var body := PackedVector2Array([Vector2.ZERO,Vector2(627,0),Vector2(627,132),Vector2(402,132),
			Vector2(402,218),Vector2(627,218),Vector2(627,667),Vector2(0,667)])
	var uv := PackedVector2Array()
	for i in body.size():
		uv.append((cut.position+body[i])/atlas)
		body[i] += base
	draw_polygon(body,PackedColorArray([Color.WHITE]),uv,PASS)
	var offer := smoothstep(0.0,0.38,_passing)*(1.0-smoothstep(0.78,1.39,_passing))
	var angle := lerpf(1.32,0.89,offer)
	var tip := lerpf(620,573,smoothstep(0.44,0.64,_passing))
	var arm := PackedVector2Array([Vector2(402,132),Vector2(485,132),Vector2(tip,132),
			Vector2(tip,218),Vector2(485,218),Vector2(402,218)])
	uv.clear()
	var pivot := Vector2(402,175)
	for i in arm.size():
		uv.append((cut.position+arm[i])/atlas)
		if arm[i].x > pivot.x:
			arm[i] = pivot+(arm[i]-pivot).rotated(angle)
		arm[i] += base
	draw_polygon(arm,PackedColorArray([Color.WHITE]),uv,PASS)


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
	_guest = rider
	_view = rider.get_node_or_null("Camera2D")
	if _view:
		_wide = _view.zoom
	add_to_group("story_echo")
	var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	step.tween_property(self,"modulate",Color.WHITE,1.0)
	step.parallel().tween_property(self,"pose",Pose.KNEEL,0).set_delay(0.35)
	step.tween_callback(_push_off.bind(line))


func _frame_offer(delta: float) -> void:
	# Keep the skier's own camera, room limits and live controls. A departure
	# hands zoom back to KeeperChamber; don't overwrite the next room's view.
	if not Hall.BOUNDS.has_point(_guest.global_position):
		_view = null
		return
	if _elapsed < 1.45:
		return
	if not _guest.is_on_floor() or absf(_guest.velocity.x) > 92 or _guest.is_traversing_depth():
		_leaving = true
	if _leaving:
		_view.zoom = _view.zoom.move_toward(_wide,delta*2.85)
	else:
		var framing := smoothstep(1.45,3.14,_elapsed)*(1.0-smoothstep(4.14,5.56,_elapsed))
		_view.zoom = _wide.lerp(Vector2.ONE*1.85,framing)
	if _view.zoom == _wide and (_leaving or _elapsed >= 5.56):
		_view = null


func _exit_tree() -> void:
	if is_instance_valid(_view) and is_instance_valid(_guest) and Hall.BOUNDS.has_point(_guest.global_position):
		_view.zoom = _wide


func _within_reach() -> bool:
	if not is_instance_valid(_guest) or absf(_guest.position.y-position.y) > 72:
		return false
	var reach := (_guest.position.x-position.x)*facing
	return reach >= 31 and reach < 110


func _landing(side: float) -> float:
	return clampf(_guest.position.x-side*56.0,Hall.BOUNDS.position.x+68,Hall.BOUNDS.end.x-68)


func _push_off(line: Callable) -> void:
	if not is_instance_valid(_guest):
		queue_free()
		return
	var start := position.x
	var side := -1.0 if _guest.position.x < start else 1.0
	_stop_x = _landing(side)
	var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	step.tween_method(_approach.bind(start,side),0.0,1.0,1.94)
	step.tween_callback(func():
		pose = Pose.SMILE
		_offer_left = 0.78
	)
	step.tween_callback(line).set_delay(0.26)
	step.tween_property(self,"pose",Pose.SMILE,0).set_delay(1.30)
	step.tween_property(self,"modulate:a",0.0,1.1)
	step.tween_callback(queue_free)


func _approach(t: float, start: float, side: float) -> void:
	if not is_instance_valid(_guest) or absf(_guest.position.y-position.y) > 650:
		hide()
		return
	# Follow a moving skier during the glide, but never drag planted skis.
	if t < 0.72:
		_stop_x = move_toward(_stop_x,_landing(side),(t-_glide)*920)
	var braking := t >= 0.86 and _glide < 0.86
	_glide = t
	facing = side
	_wear_skis = absf(_stop_x-start) > 72
	if not _wear_skis:
		pose = Pose.STILL
	elif t < 0.56:
		pose = Pose.PUSH if t < 0.13 else Pose.GLIDE
	else:
		pose = Pose.CARVE if t < 0.86 else Pose.STOP
	position.x = lerpf(start,_stop_x,t)
	if braking and _wear_skis and TrailOptions.values.snow:
		preload("res://scripts/player/RiderVfx.gd").snow_plume(get_parent(),global_position,0.29,false,-side,0.0,true,true)
	if t > 0.86 and absf(_guest.position.x-position.x) > 8:
		facing = signf(_guest.position.x-position.x)
