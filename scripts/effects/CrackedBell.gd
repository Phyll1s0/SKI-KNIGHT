extends Node2D

# The lip of the painted bell and the glowing seam share a fixed contact.
# Everything above the basket winds onto the hoist. The wicker rim itself
# stays level, including while the trolley turns at a terminal.
const High := preload("res://scripts/effects/HighRidges.gd")
const Iron := preload("res://scripts/effects/Foundry.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const DAVIT := preload("res://assets/generated/foregrounds/mine_davit.png")
const PAGE := preload("res://assets/generated/foregrounds/evening_skip.png")
const SHELL := preload("res://assets/generated/foregrounds/chime_basalt.png")
const STRIKE := Vector2(893, 343)
const WARM := Color("#ffab50")
const HOT := Color("#fff1a4")
const COOL := Color("#93e7ff")
const INK := Color("#292034")
const GILT := Color("#ca8443")
const Pump := preload("res://scripts/effects/RamBellows.gd")
const PLATE := 1.036
var _stamp: Node2D
var _basket: Node2D
var _stone: Sprite2D
var _brick: Sprite2D
var _hull: Sprite2D
var _drum: Sprite2D
var _weight: Sprite2D
var _ends := PackedVector2Array()
var _eyes := PackedVector2Array()
var _fire := ShaderMaterial.new()
var _top: Vector2
var _lip: Vector2
var _lamp: Vector2
var _grates: Array[Sprite2D] = []
var _now := 0.0
var _polished := false
var _stage := 0
var _east := true
var _moving := false
var _seen := 0.0
var _pulses := PackedFloat32Array([0, 0, 0, 0])


func _image(board: Node2D, source: Texture2D, cell: Rect2, origin: Vector2, ratio: float) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = source
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = cell
	art.centered = false
	art.offset = cell.position - origin
	art.scale = Vector2.ONE * ratio
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.add_child(art)
	return art


func hang(lip: Vector2, head: Node2D, basket, snow: PackedVector2Array, lantern: Vector2, flue: float) -> void:
	z_index = -6
	_lip = lip
	_lamp = lantern + Vector2.DOWN * 38
	# Two lengths of the same vent used in the casting hall. Follow
	# the crest between them, so neither end floats over the slope.
	for dx in [-140, 90]:
		var a := Land.foot(snow, flue + dx - 115)
		var b := Land.foot(snow, flue + dx + 115)
		var grate := _image(self, Pump.BRONZE, Pump.SILL, Vector2(627, 1068), a.distance_to(b) / 1135)
		grate.position = a.lerp(b, 0.5) + Vector2.UP * 3
		grate.rotation = (b - a).angle()
		grate.z_index = 5
		_grates.append(grate)
	_stamp = head
	_basket = basket
	_ends = PackedVector2Array([basket.travel[0], basket.travel[-1]])
	_stone = _image(self, SHELL, High.BROKEN, STRIKE, PLATE)
	_stone.position = _lip
	_stone.z_index = -1
	_fire.shader = preload("res://scripts/effects/ForgeSeam.gdshader")
	_stone.material = _fire
	# The stud under the split is the same casting as the press core.
	var mark := Polygon2D.new()
	var face := PackedVector2Array()
	var ink := PackedVector2Array()
	for i in 32:
		var radial := Vector2.RIGHT.rotated(i * TAU / 32)
		face.append(radial * 16)
		ink.append(Vector2(625, 930) + radial * 133)
	mark.polygon = face
	mark.uv = ink
	mark.texture = PAGE
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.position = lip
	add_child(mark)
	_top = head.position + Vector2.UP * 150
	_brick = _image(head, PAGE, Rect2(8,704,1244,452), Vector2(621,724), 0.147)
	_hull = _image(basket, PAGE, Rect2(8,172,1238,348), Vector2(626,250), 0.208)
	_weight = Iron.piece(self, Iron.DRUM, _top, 62)
	_drum = Iron.piece(self, Iron.DRUM, _over(basket.position.x), 58)
	var arch := Node2D.new()
	arch.z_index = -1
	add_child(arch)
	for i in 2:
		_davit(arch, _ends[i], snow, 1 if i == 0 else -1)
	arch.draw.connect(_track.bind(arch))


func _over(x: float) -> Vector2:
	var t := (x - _ends[0].x) / (_ends[1].x - _ends[0].x)
	return Vector2(x, 408 + 46 * sin(PI * t))


func _davit(arch: Node2D, end: Vector2, snow: PackedVector2Array, way: int) -> void:
	# Fit the pedestal on the sloping bank and take the cable off the
	# sheave, keeping the call hit on the actual bronze bell at its foot.
	var gear := Vector2(636, 147)
	var toe := Vector2(144, 1854)
	var pin := _over(end.x)
	var drop := 105.0
	var ratio := 0.3
	for i in 4:
		var boot := end.x + way * (toe.x - gear.x) * ratio
		ratio = (Land.foot(snow, boot).y - pin.y) / (toe.y - gear.y + drop)
	var post := _image(arch, DAVIT, Rect2(Vector2.ZERO, DAVIT.get_size()), gear, ratio)
	post.scale.x *= way
	post.position = pin + Vector2.DOWN * (drop * ratio)
	post.modulate = Color("#c3c9e4")
	_eyes.append(post.position + (Vector2(260, 1693) - gear) * post.scale)


func call_bell(east: bool) -> Vector2:
	return _eyes[0 if east else 1]


func _track(arch: Node2D) -> void:
	var cable := PackedVector2Array()
	for i in 41:
		cable.append(_over(lerpf(_ends[0].x, _ends[1].x, i / 40.0)))
	arch.draw_polyline(cable, INK, 12, true)
	arch.draw_polyline(cable, GILT, 4, true)
	# A copper stay holds the arm on the broken bell's old crown.
	var ring := _lip + Vector2(211, -301) * PLATE
	Iron.chain(arch, ring, _top, 10)
	Iron.chain(arch, _top + Vector2.RIGHT * 12, _top + Vector2(212, -711), 10)


func flash(note: int) -> void:
	_pulses[note] = 1.0


func pose(dt: float, stage: int, foot: Vector2, speed: float,
		east: bool, moving: bool, polished: bool) -> void:
	_stage = stage
	_east = east
	_moving = moving
	_polished = polished
	_now += dt
	_seen = foot.x
	for i in _pulses.size():
		_pulses[i] = maxf(0, _pulses[i] - dt * 0.95)
	_fire.set_shader_parameter("heat", (0.2 + 0.09 * sin(_now * 4.2)) if stage == 0 else 0.84)
	_fire.set_shader_parameter("wave", maxf(_pulses[0], _pulses[1]))
	_stone.modulate = Color("#91a0b9").lerp(Color("#ffdcac"), (0.35 if stage > 0 else 0.0) + 0.5 * _pulses[0])
	_brick.modulate = Color.WHITE if stage >= 1 else Color("#586586")
	_hull.modulate = Color.WHITE if stage >= 3 else Color("#7d8596")
	for grate in _grates:
		grate.modulate = Color.WHITE if stage >= 3 and east and not moving else Color("#646a80")
	_weight.rotation = (_stamp.position.y - _top.y) / 27.0
	_drum.rotation += dt * speed / 25.0
	_drum.position = _over(_basket.position.x) + Vector2.DOWN * 16
	queue_redraw()


func _draw() -> void:
	if _seen < _stamp.position.x + 1550:
		_eye(_lip, WARM, _pulses[0])
		for direction in [-1, 1]:
			Iron.chain(self, _top + Vector2.RIGHT * 20 * direction, _stamp.position + Vector2(59 * direction, 3), 6)
		if _stage == 1 or _pulses[1] > 0:
			_rise(_stamp.position, _pulses[1])
	if _stage == 2 or _pulses[2] > 0:
		_eye(_lamp, COOL, _pulses[2])
	for side in [-1, 1]:
		Iron.chain(self, _drum.position + Vector2(12 * side, 5), _basket.position + Vector2(118 * side, -6), 6.7)
	if _stage >= 3 and _east and not _moving:
		_vent()
	if _stage == 3 or _pulses[3] > 0:
		_rise(_basket.position, _pulses[3])
	elif _stage >= 4 and not _moving:
		_eye(call_bell(_east), WARM if _polished else COOL, 0.0)


func _vent() -> void:
	for grate in _grates:
		var foot := grate.position
		Glow.glow(self, foot, Vector2(268, 92), Color("#ff953389"))
		for i in 17:
			var t := fposmod(_now * (1.11 + 0.22 * sin(i * 3.4)) + i * 0.245 + foot.x, 1.0)
			var at := foot + Vector2(169 * t * t + (i - 8) * 12.0, -t * (168 + 25 * cos(i)))
			var glow := Color(WARM if i % 2 else HOT, (1.0 - t) * 0.89)
			Glow.glow(self, at, Vector2(17, 27), Color(glow, glow.a * 0.66))
			draw_line(at, at + Vector2(t * 12, -6), glow, 1.8, true)


func _rise(rim: Vector2, punch: float) -> void:
	for i in 10:
		var t := fposmod(i * 0.281 + _now * 0.91, 1)
		var p := rim + Vector2(sin(i * 7.1) * 95, 68 - 122 * t)
		Glow.glow(self, p, Vector2(15, 24), Color(WARM, 0.51 * sin(PI * t)))
		draw_line(p, p + Vector2.UP * 6, Color(HOT, sin(t * PI)), 2.1, true)
	if punch > 0:
		draw_arc(rim, 62 + (1.0 - punch) * 180, 0, TAU, 40, Color(HOT, punch), 2.3, true)


func _eye(at: Vector2, color: Color, wave: float) -> void:
	var spark := 0.56 + sin(_now * 4.0) * 0.17
	Glow.glow(self, at, Vector2(93, 98), Color(color, spark))
	if wave > 0:
		draw_arc(at, 38 + (1.0 - wave) * 211, 0, TAU, 64, Color(color, wave), 3, true)
