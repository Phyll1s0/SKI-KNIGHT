extends RefCounted

const SURVEY := preload("res://scripts/systems/MapVisualHelper.gd")
const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const TREELINE := preload("res://assets/generated/foregrounds/alpine_treeline.webp")
const FACES := [preload("res://assets/generated/terrain/morning_snowbank.webp"),
	preload("res://assets/generated/terrain/exposure_firn.webp"),
	preload("res://assets/generated/terrain/exposure_storm.webp"),
	preload("res://assets/generated/terrain/exposure_alpenglow.webp")]
const REGIONS := ["TestMap", "GlacierMaze", "BlizzardHighlands", "SnowyPeak", "IceCave"]
const BEDS := [
	["GroundLeft", "Mountain/PackedDrift", "PassRunout", "EntryValleyTerrain/CedarValleyMass",
	 "EntryValleyTerrain/BellShelterMass", "EntryValleyTerrain/GorgeRunout", "EntryValleyTerrain/PostRoadSnowBed"],
	["GlacierMoraine", "EastCirque/BasinSnow"],
	["FloorEntry", "SlopeEntryR", "WindSaddle", "SlopeTrenchEntry", "StormTrench", "SlopeTrenchExit", "FloorExit", "SlopeFinalR", "SlopeFinalL", "FloorFinal", "SurveyLake/FloorLake", "SurveyLake/ShelfWest", "SurveyLake/ShelfEast"],
	["SummitSpine", "HomewardRun"],
	["FloorMidA", "SlopeEntryR", "SlopeMid1L", "FloorMidB", "FloorMidC", "FloorMidD",
	 "ChainMemoryFloor", "FloorDeepA", "FloorDeepB", "SlopeDeep1R", "SlopeDeep2L", "SlopeDeepSteepR"]]
# Undercut routes share the floor shader, but must never enter the valley
# union used for seating props beneath the traversable overhangs.
const CIRQUE_SHELVES := ["SealedIceArchiveShelf", "EastCirque/LockSpur", "EastCirque/BlueArete", "EastCirque/LaunchSpur",
	"EastCirque/LateralMoraine", "EastCirque/MoraineLip", "EastCirque/CorePocket", "EastCirque/FallenSerac", "SecretRoom", "BossRoomCeiling"]
# x, grove illustration, height in world units. Leave junctions, landmarks and arenas open.
const GROVES := [
	[[-211,0,246],[565,0,142],[2935,1,174],[3072,0,237],[3541,0,193],[3916,1,119],[5480,3,132],[7325,0,196]],
	[[330,1,142],[1060,1,100],[2420,3,115]],
	[[310,2,149],[1590,2,104],[2510,2,72],[3320,2,128]],
	[], # Summit outcrops and wind pines sit on surveyed banks in SnowyPeak.
	[]] # The mine has its own slate and crystal formations, not the outdoor treeline.

static func install(map: Node2D) -> void:
	var zone := REGIONS.find(map.scene_file_path.get_file().get_basename())
	if zone < 0: return
	var vista := preload("res://scripts/systems/MountainVista.gd").new()
	vista.configure(zone, map.camera_limit_right)
	map.add_child(vista)
	# Camera boundary colliders aren't rock faces. Leave their physics intact.
	for name in ["WallLeft", "WallRight", "LakeBoundaryWall", "WallLeftExt", "WallRightExt"]:
		var boundary := map.get_node_or_null(NodePath(name))
		if boundary != null:
			for skin in boundary.get_children():
				if skin is Polygon2D or String(skin.name).ends_with("SurfaceSnow"): skin.hide()
	var shells: Array[PackedVector2Array] = []
	var shelves: Array[PackedVector2Array] = []
	var beds: Array = BEDS[zone].duplicate()
	if zone == 1: beds.append_array(CIRQUE_SHELVES)
	for path: String in beds:
		var body := map.get_node_or_null(NodePath(path)) as StaticBody2D
		if body == null or body.collision_layer == 0 or not body.is_visible_in_tree(): continue
		for child in body.get_children():
			var polygon := PackedVector2Array()
			if child is CollisionPolygon2D and not child.disabled:
				polygon = child.polygon
			elif child is CollisionShape2D and not child.disabled and child.shape != null:
				polygon = SURVEY._shape_to_polygon(child.shape)
			if polygon.size() < 3: continue
			for i in polygon.size(): polygon[i] = map.to_local(child.to_global(polygon[i]))
			var ice_shelf := zone == 4 and path in ["FloorMidB", "FloorMidC", "ChainMemoryFloor"]
			if ice_shelf:
				var crest := preload("res://scripts/systems/TrailUnderpass.gd").slab_edge(map, path)
				if path == "FloorMidC":
					# The escape ramp and the shelf share one lip. Taper only at open ends.
					var ramp := map.get_node("CoreBridge") as Ridge
					crest.append_array(ramp.transform * ramp.profile.slice(1))
					ramp.externally_skinned = true
				polygon = cornice(crest, 145.0 if path == "FloorMidC" else 52.0)
			elif zone == 4 and path == "FloorMidA":
				# Follow the actual slopes above. Below, taper the bed into the open
				# inspection shaft instead of ending on the collider's square corner.
				var descent: CollisionShape2D = map.get_node("SlopeMid1L/Col")
				var lip := map.to_local(descent.to_global(descent.shape.get_rect().end))
				var west := polygon[0].x
				for point in polygon: west = minf(west, point.x)
				polygon = PackedVector2Array([Vector2(west, lip.y), lip, lip + Vector2(-17, 19),
					lip + Vector2(-52, 26), lip + Vector2(-63, 47), lip + Vector2(-112, 59),
					lip + Vector2(-132, 87), lip + Vector2(-206, 99), lip + Vector2(-292, 157),
					Vector2(west, 1020)])
			# These exposed beds have no lower route. Carry their silhouettes below
			# the camera, retaining the real underside everywhere a rider can pass.
			# Concave runout inserts already overlap the floor: a convex hull
			# would flatten their bends and draw snow above the collision.
			if child is CollisionShape2D and zone == 2:
				var limits := Rect2(polygon[0], Vector2.ZERO)
				for point in polygon:
					limits = limits.expand(point)
				polygon.append(Vector2(limits.position.x, 1520))
				polygon.append(Vector2(limits.end.x, 1520))
				polygon = Geometry2D.convex_hull(polygon)
				polygon.resize(polygon.size() - 1)
			if ice_shelf or path in CIRQUE_SHELVES or path.begins_with("SurveyLake/Shelf"):
				shelves.append(polygon)
			else:
				_join(shells, polygon)
			for skin in body.get_children():
				if skin is Polygon2D or String(skin.name).ends_with("SurfaceSnow"):
					skin.hide()
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var margins := PackedColorArray()
	# Do not union a one-way ice roof with the slope beneath it. Their
	# different snow depths would form a vertical seam at the meeting point.
	if zone == 4:
		shells.append_array(shelves)
		shelves.clear()
	if zone == 3:
		# The upper runs actually meet the valley. Paint their solid overhangs
		# first so the lower bank buries the tips, just like the lift footings.
		for ledge: Ridge in [map.get_node("ShelfA"), map.get_node("ShelfB")]:
			var lip := cornice(ledge.transform * ledge.profile, 62.0, ledge.thickness + 20.0)
			_cut_section(lip, zone, verts, uvs, margins, false, true)
			ledge.externally_skinned = true
			ledge.queue_redraw()
	for outline in shells:
		var face := outline
		if zone == 3:
			face = past_frame(outline, map._MAP_WIDTH)
		elif zone == 0:
			var yard := map.get_node("GroundLeft/Shape") as CollisionPolygon2D
			face = past_frame(outline, map.camera_limit_right, yard.polygon[0].x)
		_cut_section(face, zone, verts, uvs, margins)
	for shelf in shelves: _cut_section(shelf, zone, verts, uvs, margins, true)
	# A gallery is solid only along its lip. Share the valley's snow and world
	# strata, but never feed its recessed face into pathfinding or prop seating.
	var gallery_root := map.get_node_or_null("EntryValleyTerrain") if zone == 0 else map
	if gallery_root != null and zone != 1:
		for ledge in gallery_root.get_children():
			if not ledge is Ridge or ledge.valley_floor.is_empty() or ledge.externally_skinned:
				continue
			var section: PackedVector2Array = ledge.profile.duplicate()
			# A bank may continue beyond the lip or stop short at a drop.
			# Only skin the actual span; never close a gap to the next ledge.
			var left := section[0].x
			var right := section[-1].x
			var xs: Array[float] = [left, right]
			if zone in [0, 2]:
				# Taper the underside of a cornice, never the rideable edge.
				for inset in [8, 20, 43, 64]:
					if right - left > 2 * inset:
						xs.append(left + inset)
						xs.append(right - inset)
			for p in ledge.valley_floor:
				if p.x > left and p.x < right and not xs.has(p.x):
					xs.append(p.x)
			xs.sort()
			xs.reverse()
			for x in xs:
				var top: float = ledge.surface_y(x)
				var bed := maxf(top + 5.0, Ridge.height_at(ledge.valley_floor, x))
				if zone in [0, 2]:
					var inset := minf(x - left, right - x)
					var depth := lerpf(9, ledge.thickness + (30 if zone==0 else 93), smoothstep(0, 64, inset))
					bed = minf(bed, top + depth)
				section.append(Vector2(x, bed))
			var local: Transform2D = map.global_transform.affine_inverse() * ledge.global_transform
			_cut_section(local * section, zone, verts, uvs, margins, false, true)
			ledge.externally_skinned = true
			ledge.queue_redraw()
	var rock := _surface(zone, verts, uvs, margins, -2, true)
	map.add_child(rock)
	var floor_at := _bed_below.bind(shells)
	if zone == 0:
		preload("res://scripts/systems/BellClearing.gd").install(map, floor_at.bind(-INF))
	for shaft in map.get_tree().get_nodes_in_group("wind_column"):
		if not map.is_ancestor_of(shaft) or not shaft.jump_entry:
			continue
		var center := map.to_local(shaft.global_position)
		var launch: float = center.x - shaft.column_size.x * 0.72
		var surface := _bed_below(launch, center.y - 120, shells)
		if not is_inf(surface):
			shaft.mark_launch(map.to_global(Vector2(launch, surface)))
	preload("res://scripts/systems/TrailEdges.gd").install(map, zone, floor_at)
	for prop: Sprite2D in map.find_children("Foreground*", "Sprite2D", true, false):
		if not String(prop.get_parent().name).ends_with("ForegroundSet"): continue
		var foot := map.to_local(prop.global_position)
		var y := _bed_below(foot.x, foot.y - 140, shells)
		if is_inf(y) or y > foot.y + 300:
			prop.hide()
			continue
		if zone >= 2:
			if zone == 4:
				# The lantern half of this plate hangs from a ceiling. Only the
				# basal crystals belong at these open, floor-mounted stations.
				prop.region_enabled = true
				prop.region_filter_clip_enabled = true
				prop.region_rect = Rect2(64, 311, 256, 137)
			var rect := prop.get_rect()
			var toe := rect.size.x * prop.scale.x * 0.20
			for x: float in [foot.x - toe, foot.x + toe]:
				var side := _bed_below(x, y - 40, shells)
				if absf(side - y) < 34.0: y = maxf(y, side)
			prop.global_position = map.to_global(Vector2(foot.x, y + 4.0 - rect.end.y * prop.scale.y))
			prop.z_index = rock.z_index - 1
			prop.self_modulate = [Color("#d4deed"),Color("#eee0d7"),Color("#98c5da")][zone-2]
			continue
		prop.global_position = map.to_global(Vector2(foot.x, y - prop.texture.get_height() * prop.scale.y * 0.42))
	for spec: Array in GROVES[zone]:
		var x := float(spec[0])
		var y := _bed_below(x, -INF, shells)
		if is_inf(y): continue
		var tree := Sprite2D.new()
		tree.texture = TREELINE
		tree.hframes = 3
		tree.vframes = 2
		tree.frame = spec[1]
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tree.offset.y = -205
		tree.position = Vector2(x, y + float(spec[2]) * 0.095)
		tree.scale = Vector2.ONE * float(spec[2]) / 410.0
		tree.z_index = -7
		tree.self_modulate = Color("#cbd3d8")
		map.add_child(tree)

# An edge at the camera limit isn't a cliff. Extend the painting only;
# collisions, the survey and the chart keep the real ends of the track.
static func past_frame(outline: PackedVector2Array, right: float, left := 0.0) -> PackedVector2Array:
	var face := PackedVector2Array()
	for i in outline.size():
		var p := outline[i]
		# Insert a skirt along the outboard wall. Moving the original corner
		# would also move the slope underneath the last door or marker.
		if is_equal_approx(p.x, outline[i-1].x) and (is_equal_approx(p.x, left) or is_equal_approx(p.x, right)):
			var extension := Vector2.LEFT * 192.0 if is_equal_approx(p.x, left) else Vector2.RIGHT * 192.0
			face.append(outline[i-1] + extension)
			face.append(p + extension)
		face.append(p)
	return face

# A cutaway uses the same strata as the slope outside. It must not contribute
# a second valley floor to the surface survey or move any actors.
static func side_route(region: String, bed: PackedVector2Array, shelves: Array[PackedVector2Array], layer := -3) -> MeshInstance2D:
	var zone := REGIONS.find(region)
	assert(zone >= 0)
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var margins := PackedColorArray()
	if not bed.is_empty(): _cut_section(bed, zone, verts, uvs, margins)
	for shelf in shelves: _cut_section(shelf, zone, verts, uvs, margins, true)
	return _surface(zone, verts, uvs, margins, layer)

# Exposed snow curls under the lip. Only the underside varies, never the
# collision line or the open gap between two halves of a jump.
static func cornice(top: PackedVector2Array, taper := 100.0, depth := 38.0) -> PackedVector2Array:
	var shell := top.duplicate()
	for i in range(top.size()-1,0,-1):
		var steps := ceili((top[i].x-top[i-1].x)/18.0)
		for k in steps:
			var p := top[i].lerp(top[i-1],float(k)/steps)
			var width := smoothstep(0,taper,minf(p.x-top[0].x,top[-1].x-p.x))
			shell.append(p+Vector2.DOWN*(5+width*(depth+8*sin(p.x*0.025)+2.5*sin(p.x*0.068))))
	shell.append(top[0]+Vector2.DOWN*5)
	return shell

# A low shoulder needs a visible strip of daylight over the lower ski line.
# Only the return edge of the polygon is paint; keep both collision profiles.
static func trim_overhang(shell: PackedVector2Array, rail: PackedVector2Array, valley: PackedVector2Array) -> void:
	for i in range(rail.size(), shell.size()):
		var x := shell[i].x
		var top := Ridge.height_at(rail, x)
		var space := maxf(0.0, Ridge.height_at(valley, x) - top)
		if space >= 210.0:
			continue
		var depth := shell[i].y - top
		var thickness := lerpf(minf(5.0, depth), depth, smoothstep(0.0, 210.0, space))
		# Keep packed snow over the transparent ends of low arches. Taper
		# out before the lip so a real gap still reads as a jump.
		var inset := minf(x - rail[0].x, rail[-1].x - x)
		var toe := 5.0 + 13.0 * smoothstep(0.0, 58.0, inset)
		thickness = maxf(thickness, toe * (1.0 - smoothstep(104.0, 210.0, space)))
		shell[i].y = top + minf(space * 0.46, thickness)


# A return can run just below a high cornice, far above the valley.
# Retain the shape of the rock and soften the cut past both ends of
# the lower landing. Only the underside moves, never the ski surfaces.
static func trim_crossing(shell: PackedVector2Array, rail: PackedVector2Array, bed: PackedVector2Array) -> void:
	const FADE := 130.0
	const HEADROOM := 94.0
	for i in range(rail.size(), shell.size()):
		var x := shell[i].x
		var beyond := absf(x - clampf(x, bed[0].x, bed[-1].x))
		if beyond >= FADE:
			continue
		var top := Ridge.height_at(rail, x)
		var gap := Ridge.height_at(bed, x) - top
		if gap <= 0.0:
			continue
		var depth := shell[i].y - top
		# On the tightest turns keep a thin snow lip. Scale the exposed
		# rock by its original relief so the underside still has a grain.
		var limit := maxf(gap * 0.16, gap - HEADROOM)
		var cut := minf(depth, limit * lerpf(0.8, 1.0, smoothstep(30.0, 88.0, depth)))
		shell[i].y = top + lerpf(cut, depth, smoothstep(0.0, FADE, beyond))


static func _surface(zone: int, verts: PackedVector2Array, uvs: PackedVector2Array, margins: PackedColorArray, layer: int, spine := false) -> MeshInstance2D:
	var rock := MeshInstance2D.new()
	rock.name = "ExposedMountainside"
	rock.z_index = layer
	rock.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rock.texture = FACES[1 if zone == 4 else zone]
	var snow := ShaderMaterial.new()
	snow.shader = preload("res://scripts/effects/SnowLip.gdshader")
	snow.set_shader_parameter("firn",preload("res://assets/generated/terrain/firn_section.webp"))
	snow.set_shader_parameter("blend", [0.24,0.93,0.76,0.48,0.89][zone])
	snow.set_shader_parameter("anchored_strata", true)
	preload("res://scripts/systems/SnowStrata.gd").hillside(snow, REGIONS[zone], spine)
	snow.set_shader_parameter("rock_tint",[Color.WHITE,Color("#d7f5ff"),Color("#d3dbea"),Color("#ffe2d1"),Color("#8bc2db")][zone])
	rock.material = snow
	if not verts.is_empty():
		var buffers := []
		buffers.resize(Mesh.ARRAY_MAX)
		buffers[Mesh.ARRAY_VERTEX] = verts
		buffers[Mesh.ARRAY_TEX_UV] = uvs
		buffers[Mesh.ARRAY_COLOR] = margins
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
		rock.mesh = mesh
	return rock

static func _bed_below(x: float, top: float, shells: Array[PackedVector2Array]) -> float:
	var floor_y := INF
	for shell in shells:
		var edges := _crossings(shell, x)
		for i in range(0, edges.size(), 2):
			var y := _height(edges[i], x)
			if y >= top: floor_y = minf(y, floor_y)
	return floor_y

# Union only permanent beds. Bridges, secret rooms and the undersides of shelves
# must keep daylight; an intersecting snow stripe must never survive inside a solid.
static func _join(shells: Array[PackedVector2Array], polygon: PackedVector2Array) -> void:
	var i := 0
	while i < shells.size():
		var merged := Geometry2D.merge_polygons(shells[i], polygon)
		if merged.size() == 1:
			polygon = merged[0]
			shells.remove_at(i)
			i = 0
		else:
			i += 1
	shells.append(polygon)

static func _height(edge: PackedVector2Array, x: float) -> float:
	return remap(x, edge[0].x, edge[1].x, edge[0].y, edge[1].y)

static func _crossings(poly: PackedVector2Array, x: float) -> Array[PackedVector2Array]:
	var edges: Array[PackedVector2Array] = []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if x >= minf(a.x,b.x) and x < maxf(a.x,b.x):
			edges.append(PackedVector2Array([a,b]))
	edges.sort_custom(func(a, b): return _height(a,x) < _height(b,x))
	return edges

static func _cut_section(poly: PackedVector2Array, zone: int, verts: PackedVector2Array, uv: PackedVector2Array, margins: PackedColorArray, shelf := false, gallery := false) -> void:
	var overhang := gallery and zone == 3
	# The foothill plate has more powder above the first seam of slate.
	var snow_line := 0.225 if zone == 0 else 0.105
	var bed_depth := 0.74 if zone == 0 else 0.86
	var ends: Array[Vector3] = []
	# Only weather a bare cliff face. An internal joint must remain opaque.
	for i in poly.size():
		var wall := poly[i]-poly[i-1]
		if absf(wall.x)<0.1 and absf(wall.y)>(18 if shelf else 115):
			ends.append(Vector3(poly[i].x, minf(poly[i].y,poly[i-1].y), maxf(poly[i].y,poly[i-1].y)))
	var xs: Array[float] = []
	for p in poly:
		if not xs.has(p.x): xs.append(p.x)
	xs.sort()
	for i in range(1,xs.size()):
		var edges := _crossings(poly,(xs[i-1]+xs[i])*0.5)
		var steps := ceili((xs[i]-xs[i-1])/75.0)
		for k in range(0,edges.size()-1,2):
			for j in steps:
				var pair: Array[PackedVector2Array] = []
				var coords: Array[PackedVector2Array] = []
				var sides := PackedColorArray()
				for t in [float(j)/steps, float(j+1)/steps]:
					var x := lerpf(xs[i-1],xs[i],t)
					var y := _height(edges[k],x)
					var bed := maxf(0,_height(edges[k+1],x)-y)
					var powder := snow_depth(zone, x, y)
					if zone == 4: powder = minf(powder, maxf(8.0, bed*0.30))
					if shelf: powder = clampf(bed*0.45,9,30)
					var column := PackedVector2Array()
					var tex := PackedVector2Array()
					var bands: Array[float] = [0.0, minf(powder,bed), minf(powder+60,bed), minf(powder+185,bed), bed]
					if overhang:
						powder = minf(powder, bed * 0.51)
						bands = [0.0, powder, bed * 0.77, bed - 1.5, bed]
					for d: float in bands:
						var margin := 1.0
						for cliff in ends:
							var dy := y+d-clampf(y+d,cliff.y,cliff.z)
							margin = minf(margin, Vector2(x-cliff.x,dy).length()/48.0)
						var depth := 1.0
						var light := 1.0
						if overhang:
							light -= 0.49 * smoothstep(powder * 0.52, bed, d)
							depth = minf(1.0, (bed - d) / 1.5)
						elif gallery:
							depth -= smoothstep(minf(38,bed*0.3), minf(265,bed), d)
						elif shelf and bed > 8.0:
							# The recess belongs to the rock, not to the moving skier.
							light -= 0.18 * smoothstep(powder * 0.6, bed, d)
						sides.append(Color(margin, depth, light))
						column.append(Vector2(x,y+d))
						var v := snow_line * minf(1.0,d/powder) + bed_depth*(1.0-exp(-maxf(0.0,d-powder)/245.0))
						tex.append(Vector2(x/895.0+0.19,0.008+v))
					pair.append(column)
					coords.append(tex)
				for band in 4:
					for index: int in [0,4,1,1,4,5]:
						var side := index >> 2
						var row := band+(index & 1)
						verts.append(pair[side][row])
						uv.append(coords[side][row])
						margins.append(sides[side*5+row])

static func snow_depth(zone: int, x: float, y: float) -> float:
	# World coordinates keep both sides of a joint on the same snowpack horizon.
	var base: float = [63.0, 75.0, 54.0, 58.0, 46.0][zone]
	var shelter := smoothstep(620.0,920.0,y)
	return base + 16.0*shelter + 9.0*cos(x/162.0) + 5.0*sin(x/83.0)
