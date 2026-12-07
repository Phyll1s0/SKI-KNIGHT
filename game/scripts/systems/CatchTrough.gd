extends "res://scripts/systems/SnowCrossing.gd"

# Snow collects in a woven sling. The rope and the collision use the same lip.
func _draw() -> void:
	var bottom := PackedVector2Array()
	var end := profile[-1].x
	for x in range(0,int(end)+1,6):
		var t := float(x)/end
		bottom.append(Vector2(x,surface_y(x)+3+sin(t*PI)*22))
	var face := PackedVector2Array(profile)
	for i in range(bottom.size()-1,-1,-1):
		face.append(bottom[i])
	draw_colored_polygon(face,Color("#958269"))
	for x in range(10,int(end)-17,15):
		var d := sin(x/end*PI)*21
		draw_line(Vector2(x,surface_y(x)+2),Vector2(x+11,surface_y(x+11)+d),Color("#d2bc96"),2,true)
		draw_line(Vector2(x+11,surface_y(x+11)+2),Vector2(x,surface_y(x)+d),Color("#615b52"),1.5,true)
	draw_polyline(bottom,Color("#594e42"),3,true)
	preload("res://scripts/systems/Firn.gd").crest(self,profile,12.0)
