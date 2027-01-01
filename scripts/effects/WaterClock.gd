extends "res://scripts/effects/BellMetal.gd"

# Pair the axle and the six moving snow lines to the painted cups.
const BRASS := preload("res://assets/generated/foregrounds/vesper_cups.png")
const TOWER := Rect2(668, 622, 549, 625)
const DISCS := [Rect2(6, 3, 613, 584), Rect2(634, 3, 615, 584)]
const PINS := [Vector2(314, 297), Vector2(942, 297)]
const DECK := Rect2(2, 850, 623, 238)
const Tray := preload("res://scripts/effects/WorkshopTray.gd")

var _discs: Array[Sprite2D] = []
var _lamps: Array[Sprite2D] = []
var _pipes: Array[ColorRect] = []
var _trays: Array[Sprite2D] = []
var _lit := [false, false]
var _hub: Array
var _size: float
var _pulse := [0.0, 0.0]
var _flow := 0.0
var _clock := 0.0
var _seed: Sprite2D
var _target := -1
var _arrival := 0.0
var _source: Vector2


func _cast(host: Node2D, cut: Rect2, pin: Vector2, scale_xy: Vector2, layer: int) -> Sprite2D:
	var item := Sprite2D.new()
	item.texture = BRASS
	item.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.region_enabled = true
	item.region_filter_clip_enabled = true
	item.centered = false
	item.region_rect = cut
	item.offset = cut.position - pin
	item.scale = scale_xy
	item.z_index = layer
	host.add_child(item)
	return item


func mount(axis: Array, radius: float, half: float, feet: PackedVector2Array,
		bodies: Array[AnimatableBody2D], signals: Array) -> void:
	_hub = axis
	_size = radius
	_lit = signals
	for i in 2:
		var center: Vector2 = _hub[i]
		var factor := (feet[i].y + 4 - center.y) / 541.0
		var pier := _cast(self, TOWER, Vector2(941, 695), Vector2.ONE * factor, -4)
		pier.position = center
		var wheel := _cast(self, DISCS[i], PINS[i], Vector2(radius / 260, radius / 246), -2)
		wheel.position = center
		_discs.append(wheel)
		var pump := cast(PUMP, 75, Vector2((i * 2 - 1) * 43, feet[i].y), Vector2(0.5, 0.98), -1)
		_lamps.append(pump)
		var jet := fountain(pump.position + Vector2.UP * 66, Vector2(118, 215), 0.26)
		jet.z_index = -3
		_pipes.append(jet)
		for k in 3:
			var rail := bodies[3 * i + k]
			var step := _cast(rail, DECK, Vector2(313, 879), Vector2.ONE * half / 304.0, 0)
			_trays.append(step)
	if GameManager.has_story_flag("sun_seed") and not GameManager.has_story_flag("iris_set"):
		_seed = Tray.part(self, "sun_seed", 25, Vector2.ZERO)
		_seed.offset = Vector2.ZERO
		_seed.z_index = 4
		_seed.hide()
	_flow = 1.0 if false not in _lit else 0.0


# The lens belongs to the rider. It only leaves the hand when the skis
# have touched the receiving cup, and returns to the pack with the flash.
func can_reflect() -> bool:
	return _seed != null


func beaming() -> bool:
	return _seed != null and _seed.visible


func reflect(foot: Vector2, target: int, dt: float) -> void:
	if not _seed:
		return
	if target >= 0:
		_target = target
		_source = foot + Vector2(23 if target else -23, -37)
		_arrival = 0.0
		_seed.position = _source
		_seed.modulate.a = 1.0
		_seed.show()
	elif dt > 0 and _target >= 0 and _lit[_target] and _arrival < 1.0:
		_arrival = minf(1.0, _arrival + dt / 0.32)
		_seed.position = _source.lerp(_hub[_target], smoothstep(0.0, 1.0, _arrival))
		_seed.modulate.a = 1.0 - smoothstep(0.53, 1.0, _arrival)
	else:
		_seed.hide()
		_target = -1


func flash(i: int) -> void:
	_pulse[i] = 1.0


func pose(phase: float, board: int, dt: float) -> void:
	_clock += dt
	_flow = move_toward(_flow, 1.0 if false not in _lit else 0.0, dt * 1.8)
	for i in 2:
		_pulse[i] = maxf(0.0, _pulse[i] - dt * 0.86)
		var live: bool = _lit[i]
		_discs[i].rotation = phase * (1 if i == 0 else -1)
		_discs[i].modulate = Color.WHITE if live else Color("#a9bdcb")
		_lamps[i].modulate = Color.WHITE if live else Color("#7189a2")
		var jet := 0.0
		if live:
			jet = 0.35 + 0.46 * _flow + 0.13 * sin(_clock * 4.5 + i * PI)
		pour(_pipes[i], _clock, jet + _pulse[i] * 0.19)
	for k in _trays.size():
		_trays[k].modulate = Color(1.18, 1.09, 1.0) if k == board else Color.WHITE
	queue_redraw()


func _draw() -> void:
	if beaming():
		var p := _seed.position
		Glow.glow(self, p, Vector2.ONE * 76, Color("#ffcf6a", _seed.modulate.a * 0.8))
		for j in 10:
			var t := fposmod(_clock * 1.23 + j * 0.1, 1.0)
			var glint := p.lerp(_hub[_target], t) + Vector2.UP * 28.0 * sin(PI * t)
			draw_circle(glint, 2.4, Color(TINT[_target], sin(PI * t) * _seed.modulate.a))
	for i in _hub.size():
		var hub: Vector2 = _hub[i]
		var tint: Color = TINT[i]
		var lit := 0.49 if _lit[i] else 0.19
		Glow.glow(self, hub, Vector2.ONE * 128, Color(tint, lit + 0.35 * _pulse[i]))
		var crest := hub + Vector2.UP * _size
		var t: float = _pulse[i]
		if t > 0.0:
			draw_arc(hub, 28 + 153 * (1.0 - t), 0, TAU, 64, Color(tint, t * 0.77), 2, true)
		for n in 9:
			var pulse := fposmod(_clock * 0.82 + n * 0.28, 1.0)
			var drop := Vector2(cos(n * 2.7) * 78, (pulse - 0.3) * 110)
			var point := crest + drop
			draw_circle(point, 1.75, Color(tint, sin(PI * pulse) * 0.87))
		if _lit[i]:
			Glow.glow(self, _lamps[i].position + Vector2.UP * 38, Vector2.ONE * 93, Color(tint, 0.53))
