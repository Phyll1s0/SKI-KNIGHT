extends RefCounted

const WALL := preload("res://assets/generated/backgrounds/pump_hall.webp")
const FLOOR := preload("res://assets/generated/terrain/cave_blue_wall_surface.png")
const FIRN := preload("res://scripts/systems/Firn.gd")

# Keep the far bank behind both rooms and the iron arch straddling the shaft.
static func install_backdrop(map: Node2D) -> void:
	var bank := Sprite2D.new()
	bank.name = "PumpHall"
	bank.texture = WALL
	bank.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bank.centered = false
	bank.position = Vector2(365, 892)
	bank.scale = Vector2(8145, 1048) / WALL.get_size()
	bank.z_index = -8
	var light := ShaderMaterial.new()
	light.shader = preload("res://scripts/effects/PumpHall.gdshader")
	bank.material = light
	map.add_child(bank)

static func floor_face(c: Node2D, bed: PackedVector2Array) -> void:
	for i in range(1,bed.size()):
		var a := bed[i-1]
		var b := bed[i]
		# Mirror only the painted interior. Hardware repeat also repeats
		# the white border along the right and top edges of this plate.
		var left := a
		while left.x < b.x:
			var fold := (floorf(left.x / 790.0) + 1.0) * 790.0
			var right := b if b.x <= fold else Vector2(fold,remap(fold,a.x,b.x,a.y,b.y))
			var quad := PackedVector2Array([left,right,Vector2(right.x,1940),Vector2(left.x,1940)])
			var uv := PackedVector2Array()
			for pt in quad:
				var u := absf(fposmod(pt.x/790.0,2.0)-1.0)
				uv.append(Vector2(0.02 + u*0.94,remap(pt.y,1200,1940,0.06,0.98)))
			c.draw_colored_polygon(quad,Color("#819eaf"),uv,FLOOR)
			left = right
	FIRN.crest(c,bed,148,Color("#accfe4"))
