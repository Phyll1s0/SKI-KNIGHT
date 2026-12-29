extends RefCounted

const Ice := preload("res://scripts/enemies/WhiteNightWeather.gd")

# Only the flakes cross the room. The body moves once at the invisible midpoint.
static func opacity(air: float) -> float:
	return smoothstep(0.08,0.47,absf(air-0.5))


static func paint(body: Node2D, origin: Vector2, landing: Vector2, air: float) -> void:
	if air <= 0 or air >= 1: return
	for i in 13:
		var u := clampf(air * 1.48 - 0.04*i, 0.0, 1.0)
		if u <= 0 or u >= 1: continue
		var curl := sin(u*PI)
		var p := body.to_local(origin.lerp(landing,smoothstep(0,1,u)))
		p.y -= 42.0 + 37.0 * cos(i*14.0) + (110 + sin(u*TAU+i)*40) * curl
		var size := 0.72 + 0.26*cos(i*12.0)
		body.draw_set_transform(p,TAU*u+i,Vector2.ONE*size)
		body.draw_texture_rect_region(Ice.FORMS,Rect2(-5,-11,10,22),Ice.SPIRE,Color(0.94,1.1,1.2,curl))
	body.draw_set_transform(Vector2.ZERO)
