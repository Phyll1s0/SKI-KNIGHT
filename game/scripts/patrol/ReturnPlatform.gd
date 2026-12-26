extends Node2D

const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const IRON := Color("#273041")
const BRASS := Color("#d09856")
const SNOW := Color("#e5f5ff")
var _left: int
var _right: int


func install(wing: Node2D, foot: Vector2, terminal: bool) -> void:
	name = "ReturnPlatform"
	_left = -240 if terminal else -440
	_right = 300 if terminal else 192
	var ground: PackedVector2Array = wing.ground
	var west := Land.foot(ground, foot.x - 240)
	var east := Land.foot(ground, foot.x + 96)
	rotation = (east - west).angle()
	position = foot + Vector2.UP * 10
	# The sleepers sink into the snow. Neither the platform nor its signal
	# adds a body, a shelf or a second set of terrain contacts.
	z_index = -4
	wing.add_child(self)
	var hut: Sprite2D = wing._station(self, wing.HOUSE, Vector2(127, 4), 130, 0)
	hut.name = "TicketOffice"
	hut.self_modulate = Color("#cedaeb")
	var bell: Sprite2D = wing._station(self, wing.BELL, Vector2(22, -107), 39, 0)
	bell.name = "DepartureBell"
	Lamp.spill(self, Vector2(79, -62), Vector2(160, 136), Lamp.AMBER, 0.5)


func _draw() -> void:
	var start := Vector2(_left, 0)
	var end := Vector2(_right, 0)
	draw_line(start + Vector2.DOWN * 24, end + Vector2.DOWN * 24, IRON, 39)
	for x in range(_left + 6, _right, 19):
		var tie := Vector2(x, 6)
		draw_line(tie, tie + Vector2(3, 26), Color("#714a3c"), 14)
		draw_line(tie, tie + Vector2(3, 26), Color("#b78961"), 2)
		draw_circle(tie, 1.6, BRASS)
	draw_line(start + Vector2.DOWN * 2, end + Vector2.DOWN * 2, IRON, 6)
	draw_line(start, end, SNOW, 1.6)
	# The same snow-capped bell bracket marks both ends of the service.
	draw_line(Vector2(55, 15), Vector2(55, -157), IRON, 10)
	draw_line(Vector2(52, 12), Vector2(52, -157), BRASS, 2)
	draw_line(Vector2(53, -119), Vector2(26, -146), IRON, 5, true)
	draw_line(Vector2(6, -148), Vector2(67, -148), IRON, 8)
	draw_line(Vector2(5, -152), Vector2(68, -152), SNOW, 4, true)
	for y in [-157, -135, -11]:
		draw_line(Vector2(48, y), Vector2(62, y), BRASS, 4)
