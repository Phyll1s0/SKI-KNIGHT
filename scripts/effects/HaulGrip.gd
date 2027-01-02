extends Node2D

# End of the medicine rope. Keep the fastening on its bracket (or the
# painted bow on the load) even while the hand winds the cord upwards.
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const KNOT := Art.FLAGS[1]
const SHEET := preload("res://assets/generated/foregrounds/medicine_rope.png")
const SINGLE := Rect2(176, 102, 287, 407)
const PAIR := Rect2(763, 92, 340, 436)
const BLOCK := Rect2(97, 733, 435, 423)
const STRAND := Rect2(912, 730, 56, 423)
var _head: Vector2
var _tip := Vector2.ZERO
var _loop: Sprite2D
var _speed := Vector2.ZERO
var _time := 0.0
var _lit := 0.0
var _taut := false


static func _piece(host: Node2D, cut: Rect2, pin: Vector2, scale_by: float) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = SHEET
	part.region_enabled = true
	part.region_rect = cut
	part.region_filter_clip_enabled = true
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.centered = false
	part.offset = cut.position - pin
	part.scale = Vector2.ONE * scale_by
	host.add_child(part)
	return part


static func pulley(host: Node2D, pin: Vector2) -> Sprite2D:
	var block := _piece(host, BLOCK, Vector2(318, 1004), 0.114)
	block.position = pin
	return block


func fasten(pin: Vector2, hand: Vector2, twin: bool, on_sled: bool) -> void:
	position = hand
	_head = pin - hand
	_time = sin(hand.x) * TAU
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not on_sled:
		var block := pulley(self, _head + Vector2.DOWN * 23)
		_head = block.position + Vector2.LEFT * 14
	if twin:
		_loop = _piece(self, PAIR, Vector2(903, 356), 0.115)
	else:
		_loop = _piece(self, SINGLE, Vector2(319, 361), 0.111)


func at_pulley(foot: Vector2) -> bool:
	return foot.y <= position.y + _head.y + 94


func reset() -> void:
	_lit = 0.0
	_tip = Vector2.ZERO
	_speed = Vector2.ZERO
	_taut = false
	_loop.position = Vector2.ZERO
	_loop.rotation = 0
	queue_redraw()


func reach(dt: float, lean: float, glove: Vector2) -> void:
	if not visible:
		return
	_time = fposmod(_time + dt, 8.0)
	_taut = glove.is_finite()
	_lit = move_toward(_lit, float(_taut or is_finite(lean)), dt * 9.0)
	if _taut:
		_tip = glove - position
		_tip += _tip.direction_to(_head) * 11.5
		_speed = Vector2.ZERO
	else:
		var goal := Vector2(sin(_time * PI) * 9.0, sin(_time * TAU) * 1.8)
		if is_finite(lean):
			goal.x += lean * 0.47
		_speed += (goal - _tip) * 134.0 * dt
		_speed *= exp(-11.0 * dt)
		_tip += _speed * dt
	_loop.position = _tip
	_loop.rotation = (_tip - _head).angle() - PI * 0.5
	queue_redraw()


# Pay out the braid by repeating the weave. The strand and eye never
# stretch when the skier sweeps past or the block takes in slack.
static func braid(host: Node2D, head: Vector2, tip: Vector2, knot := 0.0) -> void:
	var length := tip.distance_to(head) - knot
	if length > 0:
		host.draw_set_transform(head, (tip - head).angle() - PI * 0.5)
		const PERIOD := 46.5
		for i in ceili(length / PERIOD):
			var height := minf(PERIOD, length - i * PERIOD)
			var crop := STRAND
			crop.size.y *= height / PERIOD
			host.draw_texture_rect_region(SHEET, Rect2(-3, i * PERIOD, 6, height + 0.55), crop)
		host.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	braid(self, _head, _tip, 20.0)
	Light.glow(self, _tip, Vector2.ONE * (63 + _lit * 15), Color("#ffae65", 0.18 + 0.26 * _lit))
