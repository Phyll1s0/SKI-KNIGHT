extends Node2D

# Five stations and a travelling print. Only the moving parts change
# on a return visit. The journal, hand and controls belong to Afterlight.
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const SHEET := preload("res://assets/generated/foregrounds/negative_smithy.png")
enum Bay { DESK, WINCH, FAN, DIE, SCOPE }
const INK := Rect2(100, 1, 310, 507)
const BED := Rect2(533, 1, 470, 507)
const CUP := Rect2(1148, 49, 270, 456)
const STAND := Rect2(55, 515, 400, 508)
const TUBE := Rect2(499, 638, 508, 211)
const TRAY := Rect2(1032, 667, 495, 216)
const HINGE := Vector2(0, -68)
const RED := Color("#e56838")
const GILT := Color("#ffd797")
const PEARL := Color("#c4f7ff")
var _bay: int
var _tool: bool
var _main: Sprite2D
var _arm: Sprite2D
var _mail: Hardware
var _brush: Node2D
var _target := Vector2.ZERO
var _travel := 0.0
var _pulse := 0.0
var _setting := false
var _step: Tween
var _initialized := false


func mount(bay: int, tool: bool, job: Dictionary, at: Vector2) -> Sprite2D:
	_bay = bay
	_tool = tool
	show_behind_parent = true
	if not tool:
		_frame(TRAY, Vector2(1279, 873), Vector2(0, 2), 0.184)
		_mail = Hardware.new()
		_mail.part = Hardware.Part.MAIL
		_mail.position = Vector2(0, -27)
		add_child(_mail)
		_mail.scale *= 0.66
		_main = Art.mount(self, Art.FLAGS[bay], Vector2(0, -28), 50)
		return _main
	match bay:
		Bay.DESK:
			_main = _frame(INK, Vector2(255, 498), Vector2(0, 4), 0.185)
			_brush = Node2D.new()
			add_child(_brush)
			_brush.draw.connect(_ink)
		Bay.DIE:
			_arm = _frame(CUP, Vector2(1282, 492), Vector2.ZERO, 0.154)
			_main = _frame(BED, Vector2(768, 493), Vector2(0, 4), 0.206)
		Bay.SCOPE:
			_main = _frame(STAND, Vector2(253, 561), HINGE, 0.158)
			_arm = _frame(TUBE, Vector2(730, 788), HINGE, 0.22)
			_target = at + Vector2.UP * 54 - HINGE
		_:
			_main = Goods.at(self, job.tool, Vector2.DOWN * Goods.bury(job.tool), job.size)
	return _main


func _frame(area: Rect2, pivot: Vector2, at: Vector2, zoom: float) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = SHEET
	part.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.region_enabled = true
	part.region_filter_clip_enabled = true
	part.region_rect = area
	part.centered = false
	part.offset = area.position - pivot
	part.position = at
	part.scale = Vector2.ONE * zoom
	add_child(part)
	return part


func refresh(worked: bool, collected: bool) -> void:
	if not _tool:
		_mail.visible = collected
		_main.visible = not collected
		_main.modulate = Color.WHITE if worked else Color("#dfd9cc")
		queue_redraw()
		return
	if _initialized and worked == _setting:
		return
	_setting = worked
	_main.modulate = Color.WHITE if worked else Color("#aac1d0")
	if _arm:
		_arm.modulate = _main.modulate
	if _bay == Bay.FAN and worked:
		Goods.turn(_main)
	if _step:
		_step.kill()
	if _initialized and worked:
		_step = create_tween().set_trans(Tween.TRANS_SINE)
		_step.tween_interval(0.075)
		if _bay == Bay.DIE:
			_step.tween_method(_move, 0.0, 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_step.tween_callback(SoundManager.play_clasp)
		else:
			_step.tween_method(_move, 0.0, 1.0, 0.43)
		_step.tween_method(_flash, 0.9, 0.0, 0.49)
	else:
		_move(float(worked))
	_initialized = true


func _move(fraction: float) -> void:
	_travel = fraction
	_pulse = sin(fraction * PI * 0.65)
	match _bay:
		Bay.DESK:
			var swirl := PI * fraction
			_brush.position = Vector2(-11 * cos(swirl * 3), -50 + 2.5 * sin(swirl * 3))
			_brush.rotation = -0.99 * cos(swirl)
			_brush.queue_redraw()
		Bay.DIE:
			_arm.position.y = lerpf(-47, -17, fraction)
		Bay.SCOPE:
			_arm.rotation = lerpf(0.32, _target.angle(), fraction)
	if fraction == 1.0 and (not _step or not _step.is_running()):
		_pulse = 0.0
	queue_redraw()


func _flash(amount: float) -> void:
	_pulse = amount
	if _brush:
		_brush.queue_redraw()
	queue_redraw()


func _draw() -> void:
	Glow.glow(self, Vector2.UP, Vector2(132, 15), Color("#231939ae"))
	if not _tool:
		if not _mail.visible:
			Glow.glow(self, Vector2(0, -47), Vector2(114, 93), Color(GILT, 0.21))
		return
	match _bay:
		Bay.DESK:
			Glow.glow(self, Vector2(0, -51), Vector2(76, 36), Color(RED, 0.16 + _travel * 0.43 + _pulse * 0.27))
		Bay.DIE:
			Glow.glow(self, Vector2(0, -18), Vector2(105, 42), Color(RED, _travel * 0.5 + _pulse * 0.4))
		Bay.SCOPE:
			_reflection()
		Bay.WINCH:
			_cable()


func _ink() -> void:
	_brush.draw_line(Vector2.ZERO, Vector2.UP * 41, Color("#291b22"), 5.0, true)
	_brush.draw_line(Vector2.UP * 7, Vector2.UP * 40, Color("#d69a4b"), 2.6, true)
	_brush.draw_line(Vector2.UP * 5, Vector2.UP * 13, GILT, 4.0, true)
	_brush.draw_colored_polygon(PackedVector2Array([Vector2(-3, -7), Vector2(3, -7),
			Vector2(4, -1), Vector2(-2, 2), Vector2(-4, -1)]), RED)
	Glow.glow(_brush, Vector2.ZERO, Vector2.ONE * 55, Color(RED, _pulse * 0.7))


func _reflection() -> void:
	if _travel <= 0.5:
		return
	var tip := HINGE + Vector2(49, -9).rotated(_arm.rotation)
	var beam := (2 * _travel - 1) * (0.19 + _pulse * 0.5)
	Glow.glow(self, tip, Vector2.ONE * 93, Color(PEARL, beam))
	# The glimmer ends on the actual pin across the room.
	var end := HINGE + _target
	draw_polygon(PackedVector2Array([tip + Vector2.UP * 8, end, tip + Vector2.DOWN * 8]),
			PackedColorArray([Color(PEARL, beam * 0.68), Color(PEARL, beam * 0.23), Color(PEARL, beam * 0.58)]))
	Glow.glow(self, end, Vector2.ONE * 110, Color(PEARL, beam))


func _cable() -> void:
	var ring := Vector2(-27, -7)
	var reach := lerpf(105, 12, _travel)
	var rope := Vector2(-0.095 - 0.121 * sin(PI * _travel), 1).normalized()
	var end := ring + rope * (reach + 7.0)
	var edge := rope.orthogonal()
	var dark := Color("#422232")
	draw_line(ring, end, dark, 4.2, true)
	draw_line(ring, end, Color("#bd793e"), 2.6, true)
	for i in range(0, int(reach), 5):
		var turn := end - rope * (i + 7)
		draw_line(turn - edge * 1.2, turn + edge * 1.2 - rope * 1.8, GILT, 1.3, true)
	draw_arc(end, 7, 0, TAU, 20, dark, 4.5, true)
	draw_arc(end, 7, 0, TAU, 20, Color("#c27d37"), 2.8, true)
	draw_arc(end, 7, PI * 0.57, PI * 1.48, 12, GILT, 2.3, true)
	draw_line(end - rope * 7, end - rope * 13, dark, 7.0, true)
	draw_line(end - rope * 7, end - rope * 13, RED, 4.6, true)
	Glow.glow(self, end, Vector2.ONE * 70, Color(PEARL, _pulse * 0.65))
