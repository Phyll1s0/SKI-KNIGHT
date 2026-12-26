extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Flag := preload("res://scripts/systems/CoursePennant.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const COTTON := Rect2(1053, 146, 85, 33)
const DYES := [Color("#f95148"), Color("#a72352"), Color("#ffbe68"), Color("#359aaf")]
const FOLDS := 16

var threaded := false
var _boats: Array
var _beds: Array
var _flags: Array[Polygon2D] = []
var _pins := PackedVector2Array()
var _reels: Array[Sprite2D] = []
var _tufts := PackedVector2Array()
var _time := 0.0
var _load := -1
var _tension := 0.0
var _wind := 0.0
var _ripple := 0.0
var _draft := 0
var _foot := Vector2.ZERO
var _flight := 0
var _snap := 0.0


func loom(beds: Array, boats: Array, ready: bool) -> void:
	_boats = boats
	_beds = beds
	threaded = ready
	for i in 2:
		var side := 1 if i == 0 else -1
		var pin := _pin(beds[i], 14275 - side * 986, 226)
		_flag(pin, side, 193, 54, true)
		Goods.at(self, Goods.SPOOL, Land.foot(beds[i], pin.x - side * 65) + Vector2.DOWN * 5, 58)
		_pin(beds[2], 14275 - side * 183, 234)
		_reels.append(Brass.piece(self, Brass.WHEEL, pin, 42))
	Goods.at(self, Goods.QUILT, Land.foot(beds[2], 14240) + Vector2.DOWN * 4, 44)
	Goods.at(self, Goods.LAMP, Land.foot(beds[2], 14325) + Vector2.DOWN * 5, 57)
	for i in boats.size():
		var boat: Node2D = boats[i]
		var hull := Goods.at(boat, Goods.SHUTTLE, Vector2(0, 44), 46, -1)
		hull.scale.x = (boat.half + 17) * 2 / hull.region_rect.size.x
		boat.draw.connect(_runner.bind(boat, i))
	flutter(0, Vector2(14275, 630))


func card(beds: Array, teeth: Array) -> void:
	_beds = beds
	threaded = beds.size() == 4
	for i in 2:
		var side := 1 if i == 0 else -1
		var x: float = teeth[i]
		var pin := _pin(beds[i], x - side * 65, 204)
		_flag(pin, side, 165, 43, threaded)
		_tufts.append(Land.foot(beds[i], x) + Vector2.UP * 39)
		Goods.at(self, Goods.REEL, Land.foot(beds[i], x - side * 71) + Vector2.DOWN * 5, 72)
	Art.plant(self, beds[0], 7550, Art.LOOM)
	Goods.at(self, Goods.LOOM, Land.foot(beds[1], 9250) + Vector2.DOWN * 6, 123)
	Goods.at(self, Goods.QUILT, Land.foot(beds[2], 8395) + Vector2.DOWN * 4, 51)
	flutter(0, Vector2(8400, 750))


func _pin(bed: PackedVector2Array, x: float, height: float) -> Vector2:
	var post := Polygon2D.new()
	post.texture = Flag.ATLAS
	post.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	post.position = Land.foot(bed, x)
	post.z_index = -1
	Land.fit_stonework(post, post.position, bed, Flag.POST, height)
	add_child(post)
	var eye := post.position + Vector2(2, 6 - height * 0.8)
	_pins.append(eye)
	return eye


func _flag(eye: Vector2, side: int, length: float, breadth: float, red: bool) -> void:
	var flag := Polygon2D.new()
	flag.texture = Flag.ATLAS
	flag.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flag.position = eye
	flag.scale = Vector2(side * length, breadth)
	var cut := Flag.RED if red else Flag.BLUE
	var faces: Array[PackedInt32Array] = []
	var uv := PackedVector2Array()
	for i in FOLDS + 1:
		var a := cut.position + Vector2.RIGHT * cut.size.x * i / FOLDS
		uv.append(a)
		uv.append(a + Vector2.DOWN * cut.size.y)
		if i > 0:
			var k := i * 2
			faces.append(PackedInt32Array([k - 2, k, k + 1, k - 1]))
	flag.polygons = faces
	flag.uv = uv
	add_child(flag)
	_flags.append(flag)


func tension(aboard: int, pace: float, pull: float, flight: int) -> void:
	_load = aboard
	_flight = flight
	_wind = pace / 420.0
	_tension = pull
	for i in _reels.size():
		_reels[i].rotation = (1 if i == 0 else -1) * pull * TAU * 2


func tie() -> void:
	threaded = true
	_snap = 1.0
	create_tween().tween_property(self, "_snap", 0.0, 0.86)


func comb(side: int, breath: float, sailing: bool, foot: Vector2) -> void:
	_draft = side
	_wind = side * (1.0 if sailing else breath)
	_ripple = foot.x if sailing else ((7940 if side > 0 else 8860) + side * (0.94 - breath) * 375)


func flutter(clock: float, foot: Vector2) -> void:
	_time = clock
	_foot = foot
	for i in _flags.size():
		var flag := _flags[i]
		var fill := 0.58 + 0.13 * sin(clock - i) + absf(_wind) * 0.36
		var edge := PackedVector2Array()
		for j in FOLDS + 1:
			var t := float(j) / FOLDS
			var wave := sin(2 * clock - t * 6.2 + i * 2) * 0.22 + cos(3 * clock - 9 * t) * 0.08
			var p := Vector2(t * (0.65 + fill * 0.35), t * (wave + (1.0 - fill) * t * 1.6))
			edge.append(p + Vector2.UP * 0.5)
			edge.append(p + Vector2.DOWN * 0.5)
		flag.polygon = edge
	for boat in _boats:
		boat.queue_redraw()
	queue_redraw()


func _runner(boat: Node2D, i: int) -> void:
	var half: float = boat.half
	var color := Color("#ffcf78") if _load == i else Color("#ebf7ff")
	boat.draw_line(Vector2(-half, 1), Vector2(half, 1), Color("#462530"), 6, true)
	boat.draw_line(Vector2(-half, 0), Vector2(half, 0), color, 3, true)
	var yarn := DYES[0] if i == 2 or threaded else DYES[3]
	boat.draw_texture_rect_region(Goods.WIND, Rect2(-36, 15, 72, 15), COTTON, yarn)
	for side: int in [-1, 1]:
		for j in 3:
			var at := Vector2(side * (half - 25 + 4 * j), 3)
			boat.draw_line(at, at + Vector2(-side * 4, 23), color, 1.7, true)


func _draw() -> void:
	if _boats.is_empty():
		_draw_card()
		return
	for i in 2:
		var side := 1 if i == 0 else -1
		var pin := _pins[2 * i]
		var post := _pins[2 * i + 1]
		var track: PackedVector2Array = _boats[i].track
		var heel := track[0] + Vector2(-side * 159, 34)
		var toe := track[1] + Vector2(side * 136, 8)
		_strand(heel, toe, 0)
		_strand(pin, post, 46 - 36 * _tension, 14)
		_strand(pin, _boats[i].position + Vector2(-side * 82, 19), 16 * (1.0 - _tension))
		_strand(post, _boats[2].position + Vector2(side * 88, 21), 7)
	_strand(_pins[1], _pins[3], 13, 6)
	_strand(_pins[0], _pins[2], 33 - _tension * 23)
	if _flight != 0:
		var spool: Vector2 = _boats[0 if _flight > 0 else 1].position + Vector2.DOWN * 21
		var heel := _foot + Vector2(-16 * _flight, -3)
		_strand(spool, heel, 30)
		draw_line(spool, heel, Color("#c31940"), 2.2, true)
	# The canopy is laced at both ends. Its hem breathes independently
	# of the passing boat, leaving the skier visible in the open centre.
	_cloth(Vector2(14069, 530), Vector2(14481, 530), 20, 14, threaded)


func _draw_card() -> void:
	if _pins.size() != 2:
		return
	_strand(_pins[0], _pins[1], 7 if threaded else 65, 17)
	for i in 2:
		var side := 1 if i == 0 else -1
		var pull := absf(_wind) if side == _draft else 0.0
		var knot := _tufts[i] + Vector2(33 * _wind, -76 * pull)
		_strand(_pins[i], knot, 7)
		_hank(knot + Vector2.UP * 19, 46, 25, DYES[0], _wind * 36)
		draw_circle(knot + Vector2.UP * 14, 7, Color("#582a21"))
		draw_arc(knot + Vector2.UP * 14, 6, 0, TAU, 16, Color("#ffdc82"), 3, true)
		if not threaded:
			var lip := _pins[i] + Vector2.DOWN * 26
			_cloth(lip, lip + Vector2(side * 246, 88), 22, 58, false)
	if threaded:
		var run: PackedVector2Array = _beds[3]
		for i in range(1, run.size()):
			_cloth(run[i - 1] + Vector2.DOWN * 5, run[i] + Vector2.DOWN * 5, 17, 1, true)
		for i in 12:
			var foot := Land.foot(run, 8075 + i * 60)
			_hank(foot + Vector2.DOWN * 17, 28 + (i % 3) * 7, 12, DYES[i % 3], 8)


func _strand(a: Vector2, b: Vector2, sag: float, count := 0) -> void:
	var cord := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		cord.append(a.lerp(b, t) + Vector2.DOWN * (4 * t * (1 - t) * sag))
	draw_polyline(cord, Color("#41252d"), 3.6, true)
	draw_polyline(Transform2D(0, Vector2.UP * 0.6) * cord, Color("#ebb064"), 1.4, true)
	for i in count:
		var t := (i + 0.5) / count
		var pin := a.lerp(b, t) + Vector2.DOWN * (4 * t * (1 - t) * sag)
		var breath := sin(_time * 1.8 - pin.x * 0.018)
		var reach := 43 + 19 * cos(i * 1.62) + 5 * breath
		var snap := 0.0
		if _boats.is_empty():
			snap = _wind * (1.0 - smoothstep(35, 240, absf(_ripple - pin.x)))
		else:
			snap = _wind * (1.0 - smoothstep(36, 370, absf(_foot.x - pin.x)))
		var dye: Color = DYES[(i + 1) % 4] if i % 3 else DYES[0]
		if not _boats.is_empty():
			if i == 8:
				reach += 24
				dye = DYES[2]
			var front := 1120 * (1.0 - _snap)
			var flick := 1.0 - smoothstep(0, 166, absf(absf(pin.x - 14275) - front))
			snap += signf(pin.x - 14275) * flick * _snap
			dye = dye.lerp(Color("#ffe199"), flick * _snap)
		_hank(pin, reach * (1 - absf(snap) * 0.45), 10 + (i % 4) * 3, dye,
				13 * breath + 46 * snap + sin(_time) * 12)


func _hank(pin: Vector2, length: float, width: float, tint: Color, flow: float) -> void:
	var wave := _time * 2 - pin.x * 0.023
	for j in 5:
		var part := (j - 2) * width * 0.24
		var yarn := PackedVector2Array()
		for k in 7:
			var t := k / 6.0
			var dx := part * (0.27 + t * 0.8) + t * (flow + 5 * sin(wave - t * 4 + j * 0.1))
			yarn.append(pin + Vector2(dx, t * (length - absf(part) * 0.45 + 3 * sin(j * 4.5))))
		draw_polyline(yarn, tint.darkened(0.52), width * 0.36, true)
		draw_polyline(yarn, tint.lightened(0.14 * (j % 2)), width * 0.21, true)
	draw_line(pin - Vector2(4, 1), pin + Vector2(5, 1), Color("#f6cd7d"), 3, true)


func _cloth(a: Vector2, b: Vector2, height: float, sag: float, red: bool) -> void:
	var patch := Rect2(715, 252 if red else 819, 118, 150)
	var top := PackedVector2Array()
	var hem := PackedVector2Array()
	var uv := PackedVector2Array()
	var steps := maxi(2, ceili(absf(a.x - b.x) / 17))
	for i in steps + 1:
		var t := float(i) / steps
		var belly := 4 * t * (1 - t)
		var wave := sin(_time * 1.7 - t * 6.5)
		var p := a.lerp(b, t) + Vector2.DOWN * (belly * sag * (1.0 + 0.25 * wave))
		top.append(p)
		hem.append(p + Vector2.DOWN * (height + 4 * belly * wave))
		uv.append((patch.position + Vector2.RIGHT * patch.size.x * t) / Flag.ATLAS.get_size())
	draw_polyline(hem, Color("#5c2d2c"), 5, true)
	draw_polyline(hem, Color("#ffd183"), 3, true)
	for i in range(steps, -1, -1):
		top.append(hem[i])
		uv.append(uv[i] + Vector2.DOWN * patch.size.y / Flag.ATLAS.get_height())
	draw_colored_polygon(top, Color.WHITE, uv, Flag.ATLAS)
