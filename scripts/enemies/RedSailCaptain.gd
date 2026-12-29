extends "res://scripts/enemies/PassElite.gd"

const BEND := preload("res://assets/generated/animation/red_sail_captain_bend.webp")
const MARCH := preload("res://assets/generated/animation/red_sail_captain_march.webp")
const DASH := preload("res://assets/generated/animation/red_sail_captain_dash.webp")
const SOLES := [Vector2(232,462),Vector2(207,452),Vector2(232,446),
	Vector2(225,457),Vector2(223,432),Vector2(211,429),
	Vector2(220,475),Vector2(236,477),Vector2(210,382),
	Vector2(224,466),Vector2(220,442),Vector2(209,457),
	Vector2(176,481),Vector2(202,461),Vector2(211,447),
	Vector2(215,425),Vector2(228,423),Vector2(192,416),
	Vector2(223,423),Vector2(199,429),Vector2(199,428),
	Vector2(211,437),Vector2(206,433),Vector2(214,433),
	Vector2(235,480),Vector2(211,478),Vector2(212,478),
	Vector2(220,455),Vector2(195,454),Vector2(204,455),
	Vector2(243,472),Vector2(240,474),Vector2(237,473),
	Vector2(241,476),Vector2(242,477),Vector2(246,477),
	Vector2(227,430),Vector2(206,426),Vector2(202,423),
	Vector2(224,400),Vector2(224,399),Vector2(210,404)]
const SAIL := Color("#ff8660")
var distance := 0.0
var _turning := false

func _ready() -> void:
	super._ready()
	pose_pages.append(BEND)
	pose_pages.append(MARCH)
	pose_pages.append(DASH)

func _stride_frame() -> int:
	if absf(velocity.x) < gait * 0.78:
		return _stride([30,31,32,33,34,35])
	return super._stride_frame()

func _sound() -> SoundManager.Action:
	return SoundManager.Action.RUSH

func _prepare() -> void:
	if _turning:
		# Tack along the old ski track, never retarget a rider mid-jump.
		chain = 1
		distance = minf(distance, (trail.size() - 1) * 9.0 - 36.0)
		if distance < 84.0:
			_enter(Beat.RECOVER)
		return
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
		var cut := "红帆长 · 回帆" if chain == 1 else "红帆长 · 逐风"
		_danger(global_position + Vector2(face * 23, 8), Vector2(43, 35), cut)
	if t >= 1.0 and enraged and chain == 0 and is_on_floor():
		distance = (global_position.x - origin.x) * face
		if distance >= 84.0:
			_turning = true
			_enter(Beat.TELL)
			_turning = false

func _face_rider() -> void:
	if _turning:
		face = -face
	else:
		super._face_rider()

func _pose(dt: float) -> void:
	var frame := _swing([24,24,25,26,27,28,29,2,2],[19,17,20,20,21,22,23,0])
	if state == Beat.TELL and chain == 1:
		frame = motion.frame_at([19,17,20,21,25,26,27,28,29,2], age, warning)
	if state == Beat.COMMIT: frame = motion.frame_at([36,37,38,39,40,41,16,18,18],age,active)
	_stand(frame,SOLES,0.394,dt,0.08)
	if state == Beat.PATROL and absf(velocity.x) >= gait * 0.78:
		var hop := clampf((motion.stride-0.24)/0.35,0.0,1.0)
		sprite.position.y -= 15.0 * pow(sin(PI*hop),2)

func _draw() -> void:
	if _is_dead: return
	if state == Beat.TELL:
		var t := smoothstep(0,warning,age)
		if chain == 1:
			_spray(trail, (1.0 - t) * minf(distance, 112.0), 47, Color(SAIL, 0.82))
		draw_set_transform(to_local(foot),0,Vector2(-face,1))
		_effect(Tell.SPRAY,Rect2(-7,-18,47,21),Color(SAIL,t*0.74))
	elif state == Beat.COMMIT:
		var d := absf(global_position.x-origin.x)
		_spray(trail,d-32,60,Color(1,0.88,0.77,0.8))
