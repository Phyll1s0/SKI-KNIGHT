extends "res://scripts/systems/PlatePass.gd"

# The route is continuous across galleries. The rail, snow skin, piers and map
# use the same surveyed coordinates, including sloped upper landings.
const PARTS := preload("res://assets/generated/foregrounds/survey_stations.webp")
const HOIST := preload("res://scenes/systems/CableCar.tscn")
const COLD := preload("res://scripts/effects/ColdGlass.gdshader")
enum { HOUSE, BAG, STAMP, BELL, FRAME, WHEEL, ORBITS, SCOPE, MOON }
const PIECES := [
	Rect2(18,0,390,398), Rect2(487,4,278,394), Rect2(851,6,385,390),
	Rect2(70,405,289,377), Rect2(403,402,441,388), Rect2(853,409,386,384),
	Rect2(43,793,348,447), Rect2(415,796,413,444), Rect2(876,799,344,448)
]

var sky: Sprite2D
var sky_margin := Vector2(1380, 252)
var _lowlands: Array[PackedVector2Array] = []

func _station(parent: Node2D, part: int, foot: Vector2, height: float, layer := -2) -> Sprite2D:
	var prop := Sprite2D.new()
	var cut: Rect2 = PIECES[part]
	prop.texture = PARTS
	prop.region_enabled = true
	prop.region_rect = cut
	prop.region_filter_clip_enabled = true
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.scale = Vector2.ONE * height / cut.size.y
	prop.position = foot
	prop.offset.y = -cut.size.y * 0.5
	prop.z_index = layer
	parent.add_child(prop)
	return prop

func _open_survey(map: Node2D, definitions: Array[Dictionary], view_id: String, bed: Array, height: int, level := 0) -> void:
	_open(map, definitions, view_id, bed, height, ORIGIN + Vector2.UP * 3400 * level)
	_lowlands.append(ground)
	sky = $Panorama
	sky.modulate = Color("#c5d3e4")
	# Only the active side of the mountain should own the camera.
	_process(0.0)

func _process(_dt: float) -> void:
	if not is_instance_valid(rider) or not view.grow(440).has_point(rider.global_position): return
	var cam := rider.get_node("Camera2D") as Camera2D
	var center := to_local(cam.get_screen_center_position())
	var size := sky.texture.get_size()
	var span := get_viewport_rect().size / cam.zoom
	var cover := (span + sky_margin) / size
	var ratio := maxf(cover.x, cover.y)
	var slide := (center-span*0.5)/(view.size-span).max(Vector2.ONE)
	sky.scale = Vector2.ONE*ratio
	sky.position = center + (Vector2(0.5,0.5)-slide.clamp(Vector2.ZERO,Vector2.ONE))*(size*ratio-span-Vector2(8,8))

func _rail(id: String, points: Array, tile: int, split := 750.0) -> PackedVector2Array:
	var edge := _shelf(id,points)
	var length := edge[-1].x-edge[0].x
	var bays := ceili(length/split)
	for bay in bays:
		var left := edge[0].x + length * float(bay) / bays
		var right := edge[0].x + length * float(bay+1) / bays
		var roof := PackedVector2Array([_foot(edge,left)])
		for p in edge:
			if p.x > left and p.x < right: roof.append(p)
		roof.append(_foot(edge,right))
		var landing := _arch_seat(roof)
		var reverse := not Span.COLUMNS.has(tile) and bay % 2 == 1
		Span.span(self, tile, roof, landing, -5, reverse, bay > 0, bay + 1 < bays)
	if Span.COLUMNS.has(tile):
		for bay in range(1, bays):
			Span.pier(self, tile, edge, edge[0].x + length * bay / bays, length / bays, _strut)
	_lowlands.append(edge)
	return edge

# A chord across a hollow leaves both buttresses hanging. Sample the
# same columns as the arch mesh, then carry the deeper foundation behind
# the end of any short shelf so one thin step cannot stretch a single quad.
func _arch_seat(roof: PackedVector2Array) -> PackedVector2Array:
	var left := roof[0].x
	var width := roof[-1].x - left
	var count := ceili(width / Span.SAMPLE)
	var bank := PackedVector2Array()
	for i in count + 1:
		bank.append(_strut(_foot(roof, left + width * i / count)))
	var reach := width / count * 0.82
	for i in range(1, bank.size()):
		bank[i].y = maxf(bank[i].y, bank[i - 1].y - reach)
	for i in range(bank.size() - 2, -1, -1):
		bank[i].y = maxf(bank[i].y, bank[i + 1].y - reach)
	return bank


func _strut(top: Vector2) -> Vector2:
	var base := _foot(ground,top.x)
	for edge in _lowlands:
		if top.x < edge[0].x or top.x > edge[-1].x: continue
		var p := _foot(edge,top.x)
		if p.y > top.y + 16.0 and p.y < base.y: base = p
	return base

func _lift(id: String, low: Vector2, high: Vector2, flag := "", postal := false, shore := false) -> Node2D:
	var carriage := HOIST.instantiate()
	carriage.name = id
	carriage.position = low + Vector2.DOWN * 10
	carriage.travel_offset = high-low
	carriage.speed = 236.0
	carriage.wait_time = 1.1
	carriage.pass_from_below = true
	carriage.await_rider = true
	carriage.two_way_call = true
	carriage.activation_flag = flag
	carriage.postal_hoist = postal
	if shore:
		carriage.shore_winch = true
		carriage.upper_station_offset = 179
		carriage.lower_headframe = false
	add_child(carriage)
	return carriage

func _lit(prop: Sprite2D, active: bool) -> void:
	if active:
		prop.material = null
	else:
		var dull := ShaderMaterial.new()
		dull.shader = COLD
		prop.material = dull

func _join(id: String, a: String, b: String, foot: Vector2, direction: String, gate := "") -> void:
	var axis: Vector2 = {"right":Vector2.RIGHT,"up":Vector2.UP,"left":Vector2.LEFT,"down":Vector2.DOWN}[direction]
	_link(id,to_global(foot-axis*16),to_global(foot+axis*16),a,b,direction,gate)

func _tunnel(next: Node2D, id: String, a: String, b: String, at: Vector2, far: Vector2,
		direction: String, gate := "") -> void:
	var mouth := _door(self,id,at,false)
	var exit := _door(next,id+"Return",far,true)
	mouth.other = exit
	exit.other = mouth
	if gate:
		if not _gated.has(gate): _gated[gate] = []
		_gated[gate].append_array([mouth,exit])
		_release(gate, GameManager.has_story_flag(gate))
	_link(id,to_global(at),next.to_global(far),a,b,direction,gate,true)

func _ridge_end(at: Vector2, right: bool, piece := 0) -> void:
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	var buttress := Art.place(self,"Buttress",Art.CRAG,at+Vector2(0,64),
		Vector2(296,472+piece*69),Color("#90aeca"),-4)
	buttress.flip_h = right
