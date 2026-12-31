extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Slate := preload("res://scripts/systems/WindwardSlate.gd")


static func lay(room: Dictionary) -> void:
	if room.chapter != 2 or room.has("glass_run"):
		return
	var beds: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	match room.id:
		"spring_sill":
			# The west bank is lower. A fast ski runs off the tongue onto it;
			# a checked turn drops through the notch to the original dam.
			beds.append(Land.shelf_at(room, Span.FRINGE, [
				8570,857, 9550,820, 9960,694, 10470,854,
				11060,705, 11530,881, 12070,798, 12570,865]))
			beds.append(Land.shelf_at(room, Span.ICE, [
				12740,804, 12940,797, 13340,825]))
			# Jump again from the narrow tongue to stay above the patrol.
			# Coasting either lip still returns to the original low road.
			beds.append(Land.shelf_at(room, Span.ICEBOW, [
				13680,706, 13840,689, 14140,698, 14420,730, 14715,702,
				15080,615, 15370,606, 15700,662, 15940,751, 16210,817]))
			views.append(Land.foot(beds[2], 15145))
			for x in [9560, 9970, 10980, 11800]:
				views.append(Land.foot(beds[0], x))
		"hollow_aqueduct":
			# Set the channel first so the arch bears on the wet bed, not
			# the road another storey below. Both mouths are open.
			beds.append(Land.shelf_at(room, Span.FRINGE, [
				11550,912, 11900,878, 12080,907, 12290,981,
				12530,993, 12720,971, 12980,891, 13280,854, 13570,862]))
			# A full westward leap can clear the old lip. Curl the ice
			# back over the basin, leaving the short hop in the water.
			beds.append(Land.shelf_at(room, Span.ICE, [
				12200,812, 12330,815, 12480,837, 12585,856, 12760,847, 12910,850]))
			views.append(Land.foot(beds[1], 12630))
		_:
			return
	room.glass_run = beds
	room.vistas = views


static func dress(wing) -> void:
	if wing.route.chapter != 2 or not wing.route.has("glass_run"):
		return
	var beds: Array[PackedVector2Array] = wing.route.glass_run
	match wing.route.id:
		"spring_sill":
			Slate.bed(wing, wing.ground, 10170, Slate.ICE, 575, true)
			Slate.bed(wing, wing.ground, 10830, Slate.ICE, 550)
			Patch.place(wing, wing.rider, beds[0], 10630, 3870, Patch.ICE, true)
			# Keep both painted lips on the middle tongue. The notch on
			# the left is a real drop to the old dam, even from below.
			var start := beds[1][0].x
			var end := beds[1][-1].x - 15.0
			Patch.place(wing, wing.rider, beds[1], (start + end) * 0.5, end - start, Patch.ICE, true)
			Patch.place(wing, wing.rider, beds[2], 14945, 2420, Patch.ICE, true)
		"hollow_aqueduct":
			Patch.place(wing, wing.rider, beds[0], 11965, 540, Patch.ICE, true)
			Patch.place(wing, wing.rider, beds[0], 12475, 480, Patch.SLUSH, true)
			Patch.place(wing, wing.rider, beds[0], 13045, 660, Patch.ICE, true)
			Patch.place(wing, wing.rider, beds[1], 12555, 690, Patch.ICE, true)
			drips(wing, beds[1], beds[0], 12470, 12705)


static func drips(wing, roof: PackedVector2Array, pool: PackedVector2Array, left: float, right: float) -> void:
	var melt := Polygon2D.new()
	melt.z_index = -4
	melt.polygon = PackedVector2Array([Land.foot(roof, left), Land.foot(roof, right),
			Land.foot(pool, right), Land.foot(pool, left)])
	# An untextured Polygon2D need not supply UVs. Encode the two banks in RG.
	melt.vertex_colors = PackedColorArray([Color.BLACK, Color.RED, Color.YELLOW, Color.GREEN])
	var drops := ShaderMaterial.new()
	drops.shader = preload("res://scripts/patrol/GlassRun.gdshader")
	melt.material = drops
	wing.add_child(melt)
