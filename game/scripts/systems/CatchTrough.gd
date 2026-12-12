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
	var uv := PackedVector2Array()
	for point in face:
		var depth := (point.y-surface_y(point.x))/25.0
		var sample_at := Structures.PLANK.position + Vector2(point.x/end,depth)*Structures.PLANK.size
		uv.append(sample_at/Structures.SHEET.get_size())
	draw_colored_polygon(face,Color("#aabaCA"),uv,Structures.SHEET)
	draw_polyline(bottom,Color("#423f40"),2.2,true)
	preload("res://scripts/systems/Firn.gd").crest(self,profile,18.0,Color("#d8efff"),true)
