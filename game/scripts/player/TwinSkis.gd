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
const CONTACT_ROW := 189.0
var rider: Sprite2D
var fittings: Node2D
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

func _mount(index: int, near: bool) -> Vector2:
	if index >= REAR.size():
		var pair: Array = TWEEN_PAIRS.data[index-REAR.size()]
		return _mount(pair[0],near).lerp(_mount(pair[1],near),0.5)
	var toe := Vector2(FRONT_X[index],184)
	var mount: Vector2 = toe if near else toe + (REAR[index]-toe).rotated(pitch)
	return rider.get_rect().position + mount

func contact() -> Vector2:
	var point := _mount(rider.frame,true) + Vector2(0,5).rotated(pitch)
	if rider.flip_h: point.x = -point.x
	return rider.transform.basis_xform(point)

func _tail_lift(index: int) -> float:
	if index >= REAR.size():
		var pair: Array = TWEEN_PAIRS.data[index-REAR.size()]
		return (_tail_lift(pair[0])+_tail_lift(pair[1]))*0.5
	return 0.085 if index in [6,16] else 0.0

func _draw() -> void:
	if not rider: return
	var f := rider.frame
	draw_set_transform(Vector2.ZERO,0,Vector2(-1 if rider.flip_h else 1,1))
	_ski(_mount(f,false),false,pitch + bank + _tail_lift(f))
	_ski(_mount(f,true),true,pitch-bank*0.4)

func _ski(boot: Vector2, near: bool, angle: float) -> void:
	var points := PackedVector2Array([Vector2(-77,-4),Vector2(-67,0),Vector2(62,0),
		Vector2(77,-3),Vector2(87,-12),Vector2(90,-11),Vector2(87,-3),
		Vector2(77,3),Vector2(62,5),Vector2(-65,5),Vector2(-75,2)])
	var ink := Color("#173248")
	var lacquer := Color("#398f9b") if near else Color("#455b78")
	# The far edge is foreshortened; its tip remains visible behind the near ski.
	var base := boot+Vector2(0,0 if near else -3)
	for i in points.size(): points[i] = base+points[i].rotated(angle)
	draw_colored_polygon(points,lacquer)
	draw_polyline(points+PackedVector2Array([points[0]]),ink,1.7,true)
	draw_polyline(points.slice(1,5),Color("#f8d89a") if near else Color("#bfdbed"),2.0,true)
	draw_line(base+Vector2(42,1).rotated(angle),base+Vector2(60,1).rotated(angle),Color("#dd7353"),2.4,true)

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
