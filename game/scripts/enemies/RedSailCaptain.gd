extends "res://scripts/enemies/PassElite.gd"

const SOLES := [Vector2(214,462),Vector2(207,452),Vector2(232,446),
	Vector2(207,457),Vector2(244,432),Vector2(211,429),
	Vector2(220,475),Vector2(236,477),Vector2(210,382),
	Vector2(224,466),Vector2(220,442),Vector2(209,457),
	Vector2(176,481),Vector2(202,461),Vector2(211,447),
	Vector2(191,425),Vector2(237,423),Vector2(192,416)]
const SAIL := Color("#ff8660")
var distance := 0.0

func _sound() -> SoundManager.Action:
	return SoundManager.Action.RUSH

func _prepare() -> void:
	var home: Vector2 = get_meta("combat_spawn_position")
	var runout := minf(448-(origin.x-home.x)*face,(trail.size()-1)*9-36)
	distance = minf(runout,absf(aim.x-origin.x)+(118 if enraged else 62))
	if distance < 58: _enter(Beat.RECOVER)

func _strike(dt: float) -> void:
	var t := clampf(age/active,0,1)
	var stride := distance * smoothstep(0,1,t) - (global_position.x-origin.x)*face
	velocity.x = face * clampf(stride/dt,0,1210)
	if is_on_wall() or not RULES.has_footing_ahead(self,face):
		_enter(Beat.RECOVER)
		return
	if t < 0.89:
		_danger(global_position+Vector2(face*23,8),Vector2(43,35),"红帆长 · 逐风")

func _pose(dt: float) -> void:
	var frame := motion.frame_at([0,12,3,13,2,2,14],age,warning)
	if state == Beat.COMMIT: frame = motion.frame_at([15,4,4,4,4,4,16,16,5],age,active)
	_stand(frame,SOLES,0.394,dt,0.08)
	if state == Beat.PATROL and absf(velocity.x) > 2:
		var hop := clampf((motion.stride-0.24)/0.35,0.0,1.0)
		sprite.position.y -= 15.0 * pow(sin(PI*hop),2)

func _draw() -> void:
	if _is_dead: return
	if state == Beat.TELL:
		var t := smoothstep(0,warning,age)
		_warning_at(_on_line(trail,distance),36,SAIL,t)
		for i in 3:
			var x := distance * (0.17 + 0.2*i+t*0.21)
			draw_set_transform(to_local(_on_line(trail,x)),0,Vector2(-face,1))
			_effect(Tell.SPRAY,Rect2(-28,-18,56,21),Color(SAIL,t*0.74))
	elif state == Beat.COMMIT:
		var d := absf(global_position.x-origin.x)
		_spray(trail,d-32,60,Color(1,0.88,0.77,0.8))
