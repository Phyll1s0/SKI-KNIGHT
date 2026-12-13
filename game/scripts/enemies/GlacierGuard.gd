extends "res://scripts/enemies/PassElite.gd"

const SOLES := [Vector2(260,467),Vector2(224,466),Vector2(252,466),
	Vector2(251,480),Vector2(288,480),Vector2(262,480),
	Vector2(266,469),Vector2(239,467),Vector2(272,467),
	Vector2(263,467),Vector2(249,470),Vector2(261,471),
	Vector2(266,466),Vector2(256,466),Vector2(252,467),
	Vector2(270,478),Vector2(254,478),Vector2(241,478)]
const ICE := Color("#89e7ff")

func take_damage(amount: int, source := Vector2.ZERO) -> void:
	# Crossed arms only catch light frontal blows, never a flanking ski cut.
	if state == Beat.TELL and age < warning*0.49 and (source.x-global_position.x)*face > 0 and amount < 30:
		amount = maxi(1,amount/3)
	super.take_damage(amount,source)

func _teeth() -> int:
	return 4 if enraged else 3

func _strike(_dt: float) -> void:
	for i in _teeth():
		var delay := age-i*0.135
		if delay >= 0 and delay < 0.18:
			_crest(trail,38+76*i,44,"裂冰重卫 · 冰脊")

func _pose(dt: float) -> void:
	var frame := motion.frame_at([12,2,13,13,2,14,15,3,3,16],age,warning)
	if state == Beat.COMMIT: frame = 4 if age < 0.49 else 5
	_stand(frame,SOLES,0.388,dt,-0.08 if frame == 3 else 0.0)

func _draw() -> void:
	if _is_dead or state not in [Beat.TELL,Beat.COMMIT]: return
	for i in _teeth():
		var d := 38.0+76*i
		if d > (trail.size()-1)*9: break
		var remain := (age-warning if state == Beat.TELL else age)-0.135*i
		var p := _on_line(trail,d)
		if remain < 0:
			var t := smoothstep(-0.68,0,remain)
			if t > 0: _warning_at(p,34,Color(ICE,t),t)
		elif remain < 0.32:
			var h := 81.0*(1-smoothstep(0.14,0.32,remain))
			draw_set_transform(to_local(p),0,Vector2(-face,1))
			_effect(Tell.SHARDS,Rect2(-47,-h,94,h+4),Color(ICE,1-smoothstep(0.15,0.32,remain)))
