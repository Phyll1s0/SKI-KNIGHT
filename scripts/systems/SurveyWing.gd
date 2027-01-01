extends "res://scripts/systems/PlatePass.gd"

# The route is continuous across galleries. The rail, snow skin, piers and map
# use the same surveyed coordinates, including sloped upper landings.
const BAY_WIDTH := Span.BAY_WIDTH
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
var sky_focus := Vector2.ZERO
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
	var slide := (center-span*0.5)/(view.size-span).max(Vector2.ONE) + _focus_at(center.x)
	sky.scale = Vector2.ONE*ratio
	sky.position = center + (Vector2(0.5,0.5)-slide.clamp(Vector2.ZERO,Vector2.ONE))*(size*ratio-span-Vector2(8,8))

func _focus_at(_x: float) -> Vector2:
	return sky_focus

func _rail(id: String, points: Array, tile: int, split := BAY_WIDTH,
		min_margin := 1.0) -> PackedVector2Array:
	var edge := _shelf(id, points, min_margin)
	var length := edge[-1].x-edge[0].x
	var bays := ceili(length/split)
	var tiers := _tier_banks(edge)
	for bay in bays:
		var left := edge[0].x + length * float(bay) / bays
		var right := edge[0].x + length * float(bay+1) / bays
		var roof := PackedVector2Array([_foot(edge,left)])
		for p in edge:
			if p.x > left and p.x < right: roof.append(p)
		roof.append(_foot(edge,right))
		var landing := _arch_seat(roof) if tiers.is_empty() else _tier_seat(roof, tile, tiers)
		var reverse := not Span.COLUMNS.has(tile) and bay % 2 == 1
		Span.span(self, tile, roof, landing, -5, reverse, bay > 0, bay + 1 < bays)
	if Span.COLUMNS.has(tile):
		var base: Callable = _strut if tiers.is_empty() else _bank_below.bind(tiers)
		for bay in range(1, bays):
			Span.pier(self, tile, edge, edge[0].x + length * bay / bays, length / bays, base)
	_lowlands.append(edge)
	return edge


# A postal route can be built from its upper terminus down. Read the
# surveyed runs in full, independently of which rail was painted first.
# Only the new stacked courses need independent foundations.
func _tier_banks(edge: PackedVector2Array) -> Array[PackedVector2Array]:
	var tiers: Array[PackedVector2Array] = []
	if not "route" in self:
		return tiers
	var plan: Variant = get("route")
	if not plan is Dictionary:
		return tiers
	if plan.has("parcel"):
		tiers.append_array(plan.parcel.runs)
	elif plan.has("exposure"):
		tiers.append_array(plan.exposure.banks)
	elif plan.has("switchback"):
		for deck: Dictionary in plan.decks:
			if deck.get("switchback", false):
				tiers.append(deck.surface)
	if not tiers.has(edge):
		tiers.clear()
	return tiers


# A shelf must carry the whole painted foot. Rest a narrow overhang
# on the next complete bank rather than cutting off the column in air.
func _foundation(roof: PackedVector2Array, tiers: Array[PackedVector2Array],
		start: float, end: float) -> PackedVector2Array:
	var left := lerpf(roof[0].x, roof[-1].x, start)
	var right := lerpf(roof[0].x, roof[-1].x, end)
	var x := (left + right) * 0.5
	var top := Contour.height_at(roof, x)
	var bank := ground
	var depth := Contour.height_at(ground, x)
	for run in tiers:
		if run[0].x > left or run[-1].x < right:
			continue
		var y := Contour.height_at(run, x)
		if y > top + 16.0 and y < depth:
			bank = run
			depth = y
	return bank


# Each side follows its own snow exactly. All changes of level go
# behind the open arch. The lunar painting has two arches and a third
# load-bearing foot in the middle, including when the edges are cropped.
func _tier_seat(roof: PackedVector2Array, tile: int, tiers: Array[PackedVector2Array]) -> PackedVector2Array:
	var double_vault := tile == Span.MOON
	var toe := 0.18 if double_vault else (0.36 if tile == Span.ICE else 0.31)
	# A ledge that ends immediately behind the paint leaves no room for
	# a transition. In that case continue the whole foot down behind it.
	var apron := 0.085 if double_vault else 0.115
	var left := _foundation(roof, tiers, 0.0, toe + apron)
	var right := _foundation(roof, tiers, 1.0 - toe - apron, 1.0)
	var middle := _foundation(roof, tiers, 0.38 - apron, 0.62 + apron) if double_vault else left
	var start := roof[0].x
	var width := roof[-1].x - start
	var count := ceili(width / Span.SAMPLE)
	var bank := PackedVector2Array()
	for i in count + 1:
		var t := float(i) / count
		var x := start + width * t
		var a := Contour.height_at(left, x)
		var b := Contour.height_at(right, x)
		var y := lerpf(a, b, smoothstep(toe, 1.0 - toe, t))
		if double_vault:
			var m := Contour.height_at(middle, x)
			y = lerpf(a, m, smoothstep(toe, 0.38, t)) if t < 0.5 else lerpf(m, b, smoothstep(0.62, 1.0 - toe, t))
		# Even the transparent web between two columns needs continuous
		# backing when a short ledge ends in the middle of an opening.
		var underside := _foot(roof, x) + Vector2.DOWN * (1.0 if double_vault else 6.0)
		bank.append(Vector2(x, maxf(y, _bank_below(underside, tiers).y)))
	var rim := floori(count * toe)
	if double_vault:
		var center := ceili(count * 0.38)
		_ease_opening(bank, rim, center)
		_ease_opening(bank, count - center, count - rim)
	else:
		_ease_opening(bank, rim, count - rim)
	return bank


# A single deep column can stretch the crown into a spike. Spread it
# across the opening with the shallowest grade that preserves both
# fixed ends. Increasing y never lifts a column off the bank below.
func _ease_opening(bank: PackedVector2Array, first: int, last: int) -> void:
	if last <= first + 1:
		return
	var step := (bank[last].x - bank[first].x) / (last - first)
	var reach := maxf(step, absf(bank[last].y - bank[first].y) / (last - first))
	for i in range(first + 1, last):
		reach = maxf(reach, (bank[i].y - bank[first].y) / (i - first))
		reach = maxf(reach, (bank[i].y - bank[last].y) / (last - i))
	for i in range(first + 1, last):
		bank[i].y = maxf(bank[i].y, bank[i-1].y - reach)
	for i in range(last - 1, first, -1):
		bank[i].y = maxf(bank[i].y, bank[i+1].y - reach)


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
	return _bank_below(top, _lowlands)


func _bank_below(top: Vector2, banks: Array[PackedVector2Array]) -> Vector2:
	var base := _foot(ground,top.x)
	for edge in banks:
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
