extends RefCounted

const SECTION := preload("res://assets/generated/terrain/firn_section.webp")

# Sample by world x so the powder and ice veins continue across segment joins.
# The upper edge is never displaced. Thin bridges expose less of the rock face.
static func crest(c: Node2D, edge: PackedVector2Array, depth: float, tint := Color.WHITE, taper := false) -> void:
	var last := edge[-1].x
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		var count := maxi(1,ceili(absf(b.x-a.x)/30))
		for j in count:
			var strip := PackedVector2Array()
			var uv := PackedVector2Array()
			for k in [j,j+1]:
				var pt := a.lerp(b,float(k)/count)
				var x := pt.x+c.global_position.x
				var thick := depth*(0.93+0.075*sin(x*0.044)+0.045*cos(x*0.145))
				if taper: thick *= 0.13+0.87*smoothstep(0, minf((last-edge[0].x)*0.35,106),minf(pt.x-edge[0].x,last-pt.x))
				var u := 0.02 + 0.96*absf(fposmod(x/385.0,2)-1.0)
				for v in [0,1]:
					strip.append(pt+Vector2.DOWN*v*thick)
					uv.append(Vector2(u,0.012+v*clampf(thick/157,0.12,0.94)))
			var light := Color(tint,0.0)
			c.draw_polygon(PackedVector2Array([strip[0],strip[2],strip[3],strip[1]]),
				PackedColorArray([tint,tint,light,light]),PackedVector2Array([uv[0],uv[2],uv[3],uv[1]]),SECTION)
	c.draw_polyline(edge,Color("#eff9ff"),1.8,true)
