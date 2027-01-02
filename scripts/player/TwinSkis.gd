extends Node2D

# Heel contacts in the registered 256x208 cels, before flip/scale.
const REAR := [Vector2(110,184),Vector2(110,186),Vector2(108,180),Vector2(109,179),
	Vector2(86,184),Vector2(112,188),Vector2(115,184),Vector2(106,184),
	Vector2(102,182),Vector2(102,181),Vector2(101,181),Vector2(100,179),
	Vector2(103,179),Vector2(96,180),Vector2(99,181),Vector2(98,181),
	Vector2(89,182),Vector2(104,176),Vector2(83,184),Vector2(112,182),
	Vector2(113,182),Vector2(114,182),Vector2(116,182),Vector2(110,182)]
const FRONT_X := [146,145,148,148,171,145,141,149,154,154,154,156,154,160,157,158,167,153,174,145,143,143,140,147]
const TWEEN_PAIRS := preload("res://scripts/player/rider_tweens.json")
const LINK_FIRST := 60
# New painted pairs are registered symmetrically around the boot midpoint.
const LINK_HEEL := [109,109,100,97,96,93,108,108,108,107,108,108,
	112,116,116,117,114,115,109,108,108,109,109,108]
const CONTACT_ROW := 189.0
var bank_angle := 0.0
var foot_y := 0.0
var set_down := false
var _feeler := PhysicsRayQueryParameters2D.create(Vector2.ZERO,Vector2.DOWN,1)
var loaded := false:
	set(value):
		if loaded != value:
			loaded = value
			queue_redraw()
var rider: Sprite2D
var fittings: Node2D
var heading := 1
var roll := 0.0
var bank := 0.0:
	set(value):
		if absf(bank-value)>0.0005:
			bank = value
			queue_redraw()
var pitch := 0.0:
	set(value):
		if absf(pitch-value)>0.0005:
			pitch = value
			refresh()

func _ready() -> void:
	rider = get_parent() as Sprite2D
	show_behind_parent = true
	fittings = Node2D.new()
	fittings.name = "BootHardware"
	fittings.z_index = 1
	add_child(fittings)
	fittings.draw.connect(_paint_boots)
	rider.frame_changed.connect(refresh)
	rider.item_rect_changed.connect(refresh)

func refresh() -> void:
	queue_redraw()
	fittings.queue_redraw()

func steer(direction: int, pressure := 0.0, delta := 0.0) -> void:
	var next := move_toward(roll, pressure, 9.0 * delta) if delta > 0 else pressure
	if direction != heading or next != roll:
		heading = direction
		roll = next
		queue_redraw()

func _mount(index: int, near: bool) -> Vector2:
	return rider.get_rect().position + heel(index, near, pitch)

# The photo and the live boots share the same registration, including
# interpolated poses. The cell origin is its top left before mirroring.
static func heel(index: int, near: bool, angle := 0.0) -> Vector2:
	if index >= LINK_FIRST:
		var rear_x: float = LINK_HEEL[index - LINK_FIRST]
		var front := Vector2(256.0 - rear_x,184)
		return front + (Vector2.ZERO if near else Vector2(rear_x-front.x,0).rotated(angle))
	if index >= REAR.size():
		var pair: Array = TWEEN_PAIRS.data[index-REAR.size()]
		return heel(pair[0],near,angle).lerp(heel(pair[1],near,angle),0.5)
	var toe := Vector2(FRONT_X[index],184)
	return toe if near else toe + (REAR[index]-toe).rotated(angle)

# Contact normals switch instantly at a seam. Sample the snow under both
# ends of a ski once per physics tick, not every time an animation frame changes.
func read_bank(skier: CharacterBody2D, bounds: Vector2, delta: float) -> void:
	var world := get_world_2d().direct_space_state
	var start := skier.global_position + Vector2.DOWN * bounds.y
	if not skier.is_on_floor():
		set_down = false
		return
	var grade := Vector2.UP.angle_to(skier.get_floor_normal())
	var center := start + Vector2.DOWN * (absf(tan(grade)) * bounds.x)
	var span := Vector2.RIGHT.rotated(grade) * 30.0
	var tail := _probe(world,center - span)
	var tip := _probe(world,center + span)
	foot_y = center.y - skier.global_position.y
	if tail.is_finite() and tip.is_finite():
		var chord := tail.angle_to_point(tip)
		# Don't interpolate between different levels of a narrow shelf.
		if absf(chord - grade) < 0.68 and absf(tail.y + tip.y - 2.0 * center.y) < 31.0:
			grade = chord
			foot_y -= clampf(center.y - (tip.y + tail.y)*0.5 - 1.0, 0.0, 7.0)
	bank_angle = move_toward(bank_angle,grade,delta*7.2) if set_down else grade
	set_down = true

func _probe(world: PhysicsDirectSpaceState2D, at: Vector2) -> Vector2:
	_feeler.from = at + Vector2.UP * 25
	_feeler.to = at + Vector2.DOWN * 25
	var hit := world.intersect_ray(_feeler)
	if hit.is_empty() or hit.normal.y > -0.60: return Vector2.INF
	return hit.position

func approach_landing(skier: CharacterBody2D, delta: float) -> void:
	var target := 0.0
	if skier.velocity.y > 90.0:
		var time := 0.095
		_feeler.from = skier.global_position + Vector2(skier.velocity.x*time, 17.0)
		_feeler.to = _feeler.from + Vector2.DOWN * (12.0 + skier.velocity.y*time)
		var hit := get_world_2d().direct_space_state.intersect_ray(_feeler)
		if not hit.is_empty() and hit.normal.y < -0.60:
			var angle := Vector2.UP.angle_to(hit.normal)
			target = pitch_on(angle)
	pitch = lerp_angle(pitch,target,1.0-exp(-18.0*delta))

func pitch_on(grade: float) -> float:
	var tangent := Vector2.RIGHT.rotated(grade - rider.rotation) / rider.scale
	return tangent.angle() * (-1 if rider.flip_h else 1)

func contact() -> Vector2:
	var point := _mount(rider.frame,true) + Vector2(0,5).rotated(pitch)
	if rider.flip_h: point.x = -point.x
	return rider.transform.basis_xform(point)

static func paint_print(canvas: Node2D, frame: int) -> void:
	var contact := Vector2(128, CONTACT_ROW)
	paint_ski(canvas, heel(frame, false) - contact, false, _tail_lift(frame))
	paint_ski(canvas, heel(frame, true) - contact, true, 0)

static func _tail_lift(index: int) -> float:
	if index >= LINK_FIRST: return 0.075 if index == 74 else 0.0
	if index >= REAR.size():
		var pair: Array = TWEEN_PAIRS.data[index-REAR.size()]
		return (_tail_lift(pair[0])+_tail_lift(pair[1]))*0.5
	return 0.085 if index in [6,16] else 0.0

func _draw() -> void:
	if not rider: return
	var f := rider.frame
	# Keep the bindings registered to the painted boots. Reflect just the
	# runners around each binding, in the local tangent of the snow.
	var shoulder := -1 if rider.flip_h else 1
	draw_set_transform(Vector2.ZERO,0,Vector2(shoulder,1))
	var span: float = [1.0,0.94,0.84,0.68,0.58,0.79][f-60] if f >= 60 and f < 66 else 1.0
	var lead := heading * shoulder
	span = minf(span, lerpf(1.0, 0.57, roll)) * lead
	paint_ski(self,_mount(f,false),false,pitch + lead * (bank + _tail_lift(f)),loaded,span)
	paint_ski(self,_mount(f,true),true,pitch - lead * bank * 0.4,loaded,span)

static func paint_ski(canvas: Node2D, boot: Vector2, near: bool, angle: float, braced := false, span := 1.0) -> void:
	var points := PackedVector2Array([Vector2(-77,-4),Vector2(-67,0),Vector2(62,0),
		Vector2(77,-3),Vector2(87,-12),Vector2(90,-11),Vector2(87,-3),
		Vector2(77,3),Vector2(62,5),Vector2(-65,5),Vector2(-75,2)])
	var ink := Color("#173248")
	var lacquer := Color("#398f9b") if near else Color("#455b78")
	# The far edge is foreshortened; its tip remains visible behind the near ski.
	var base := boot+Vector2(0,0 if near else -3)
	for i in points.size(): points[i] = base+(points[i]*Vector2(span,1)).rotated(angle)
	canvas.draw_colored_polygon(points,lacquer)
	canvas.draw_polyline(points+PackedVector2Array([points[0]]),ink,1.7,true)
	canvas.draw_polyline(points.slice(1,5),Color("#f8d89a") if near else Color("#bfdbed"),2.0,true)
	canvas.draw_line(base+Vector2(42*span,1).rotated(angle),base+Vector2(60*span,1).rotated(angle),Color("#dd7353"),2.4,true)
	if near and braced:
		canvas.draw_polyline(points.slice(4,10),Color("#fff0ba"),3.5,true)

func _paint_boots() -> void:
	if not rider: return
	fittings.draw_set_transform(Vector2.ZERO,0,Vector2(-1 if rider.flip_h else 1,1))
	for near in [false,true]:
		var boot := _mount(rider.frame,near)
		var metal := Color("#ecd190") if near else Color("#aaadac")
		fittings.draw_polyline(PackedVector2Array([boot+Vector2(-13,-6),boot+Vector2(-13,0),boot+Vector2(-6,1)]),Color("#35414f"),3,true)
		fittings.draw_line(boot+Vector2(-12,-6),boot+Vector2(-9,-9),Color("#dd6649"),3,true)
		fittings.draw_polyline(PackedVector2Array([boot+Vector2(0,-8),boot+Vector2(4,-10),boot+Vector2(8,-8)]),metal,2.2,true)
		fittings.draw_line(boot+Vector2(9,-3),boot+Vector2(15,-3),Color("#ebdfca"),2.5,true)
