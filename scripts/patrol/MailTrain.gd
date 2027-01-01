extends Node2D

# The local post train stays inside a room. Catch the mail on two or
# three separate roofs in either order. The paid train home only reads
# the resulting punched tickets; it never moves a counter into the save.
const Wagon := preload("res://scripts/effects/PostalWagon.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")

# Rear axle at each end, wagons from the tail toward the engine.
# Long Wick and Red Card board from the middle of a broken trestle.
const LINES := {
	"siding": [Vector2(6005, 911), Vector2(8425, 917), [Wagon.BAGGAGE, Wagon.POST]],
	"red_platform": [Vector2(4510, 914), Vector2(1500, 912), [Wagon.POST, Wagon.BAGGAGE]],
	"long_wick": [Vector2(5955, 725), Vector2(7490, 718), [Wagon.BAGGAGE, Wagon.POST, Wagon.BAGGAGE]],
	# Leave the hollow clear for the paper lanterns. Board from the
	# bench beyond the last light, before the two bells.
	"racer_gate": [Vector2(5090, 931), Vector2(7420, 895), [Wagon.BAGGAGE, Wagon.POST, Wagon.POST]],
	"red_card": [Vector2(1880, 778), Vector2(3530, 759), [Wagon.POST, Wagon.BAGGAGE]],
	"last_cart": [Vector2(9210, 663), Vector2(11950, 870), [Wagon.ORE, Wagon.POST, Wagon.ORE]],
	"ring_seat": [Vector2(15050, 676), Vector2(11615, 688), [Wagon.GLASS, Wagon.POST, Wagon.GLASS]],
}
const STAMP := "rail_punch_"
const RIDE := 350.0
const TICKET := Color("#ffdb7e")

var _rider: CharacterBody2D
var _key: String
var _way: int
var _grade: Vector2
var _start: Vector2
var _length: float
var _cars: Array[AnimatableBody2D] = []
var _bags: Array[Sprite2D] = []
var _taken: Array[bool] = []
var _complete := false
var _riding := false
var _return := false
var _distance := 0.0
var _pace := 0.0
var _wait := 0.0
var _clock := 0.0
var _away := 0.0
var _tether := 0.0
var _spark := 0.0
var _hinted := false
var _insured := false
var _last := -1
var _leap := preload("res://scripts/patrol/CarriageJump.gd").new()


static func rebate() -> int:
	var amount := 0
	for line in LINES:
		if GameManager.has_story_flag(STAMP + line):
			amount += 2
	return amount


static func lay(room: Dictionary) -> void:
	if not LINES.has(room.id) or room.has("post_train"):
		return
	var plan: Array = LINES[room.id]
	room.post_train = true
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for i in 7:
		views.append(plan[0].lerp(plan[1], i / 6.0) + Vector2.UP * 232)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("post_train"):
		return
	var train := new()
	train._key = wing.route.id
	train.name = "MailTrain"
	train._rider = wing.rider
	train._complete = GameManager.has_story_flag(STAMP + train._key)
	train._insured = GameManager.has_story_flag("rail_letter")
	train.z_index = -3
	train.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(train)
	train._fit(wing, LINES[train._key])


func _fit(wing, plan: Array) -> void:
	_start = plan[0]
	_length = _start.distance_to(plan[1])
	_grade = _start.direction_to(plan[1])
	_way = int(signf(_grade.x))
	var cargo: Array = plan[2]
	_trestle(wing, cargo.size())
	for i in cargo.size() + 1:
		var kind: int = cargo[i] if i < cargo.size() else Wagon.ENGINE
		var coach := AnimatableBody2D.new()
		coach.name = "MailCar" + str(i)
		coach.rotation = (_grade * _way).angle()
		coach.position = _roof(i, 0)
		var plank := CollisionShape2D.new()
		var top := RectangleShape2D.new()
		top.size = Vector2(Wagon.HALF[kind] * 2, 14)
		plank.position.y = 7
		plank.shape = top
		plank.one_way_collision = true
		plank.one_way_collision_margin = 3
		coach.add_child(plank)
		_cars.append(coach)
		add_child(coach)
		var body := Wagon.new()
		coach.add_child(body)
		body.mount(kind, _way)
		if i == cargo.size():
			break
		var bag := Goods.at(coach, Goods.LETTERS, Vector2.UP * 24, 43, 1)
		bag.visible = not _complete
		_bags.append(bag)
		_taken.append(_complete)


func _roof(index: int, distance: float) -> Vector2:
	var cargo: Array = LINES[_key][2]
	var type: int = cargo[index] if index < cargo.size() else Wagon.ENGINE
	return _start + _grade * (Wagon.COUPLING * index + distance) \
			+ Vector2.UP.rotated((_grade * _way).angle()) * Wagon.CLEARANCE[type]


func _trestle(wing, count: int) -> void:
	var length := _length + count * Wagon.COUPLING + 347
	var far := _start + _grade * (length - 163)
	var near := _start - _grade * 163
	var rails := Node2D.new()
	rails.z_index = -3
	add_child(rails)
	var n := ceili(length / 352)
	for i in n + 1:
		var tie := near.lerp(far, i / float(n))
		var snow := Land.foot(wing.ground, tie.x)
		if snow.y - tie.y > 29:
			var h := snow.y - tie.y + 4
			Art.place(rails, "Pier" + str(i), Art.TRESTLE, snow, Vector2(minf(h * 1.2, 128), h), Color("#7890ae"))
	var width := roundi(length / 186)
	for i in width:
		var girder := Art.place(rails, "Tie" + str(i), Art.PLANK,
				near.lerp(far, (i + 0.5) / width) + Vector2.DOWN * 13,
				Vector2(length / width + 2, 13), Color("#958478"))
		girder.rotation = (_grade * _way).angle()
	var wire := Line2D.new()
	wire.points = PackedVector2Array([near, far])
	wire.default_color = Color("#bb894e")
	wire.width = 3
	rails.add_child(wire)


func survey_crossing(paper, id: String) -> void:
	for car in _cars:
		var roof: CollisionShape2D = car.get_child(0)
		paper.add_rocker(id, roof, roof.shape.get_rect().size.x * 0.5)


func _seat() -> int:
	var boot := _rider.global_position + Vector2.DOWN * 24
	if _last >= 0:
		var car := _cars[_last]
		_leap.check_seam(_rider, car, car.get_child(0).shape.size.x)
	if not _rider.is_on_floor():
		return -1
	for i in _cars.size():
		var point := _cars[i].to_local(boot)
		if absf(point.y) < 8 and absf(point.x) < _cars[i].get_child(0).shape.size.x * 0.5 + 9:
			return i
	return -1


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var gap := absf(_cars[1].global_position.x - _rider.global_position.x)
	if gap > 1930 and not _riding:
		return
	_clock += dt
	_spark = maxf(0, _spark - dt)
	var live: bool = _rider.can_take_trail_action()
	var seat := _seat() if live else -1
	if seat >= 0:
		if not _riding:
			_riding = true
			_wait = 0.58
			SoundManager.play_home_bell(false)
		_away = 0.0
		if seat < _bags.size() and not _taken[seat]:
			_accept(seat)
	elif _riding:
		_away += dt
	_guard(not live or gap > 1270, seat, dt)
	if _riding:
		_advance(dt, seat)
	var wind := _grade.x * _pace * (-1 if _return else 1)
	_leap.follow(_rider, wind, live and _tether > 0, _last >= 0, seat >= 0)
	_last = seat
	for j in _bags.size():
		_bags[j].position.y = -23 + 6 * sin(3 * _clock + j)
		_bags[j].rotation = 0.13 * cos(_clock * 4 + j)
	queue_redraw()


func _guard(clear: bool, seat: int, dt: float) -> void:
	if seat >= 0:
		_tether = 2.4
	elif clear or _rider.is_on_floor():
		_tether = 0
	elif _tether > 0:
		_tether = maxf(0, _tether - dt)
		_rider.ease_descent(535)


func _advance(dt: float, seat: int) -> void:
	if not _return and _away > (3.9 if _insured else 2.1):
		_return = true
		_wait = 0.32
		_pace = 0.0
	if _wait > 0:
		_wait -= dt
		return
	# A braced helmet can hold the inter-car brake. The train remains
	# ridable on the return stroke and can never leave the route.
	var brake: bool = seat >= 0 and _rider._brake_held and Gifts.active(Gifts.WHEEL)
	var remaining := _distance if _return else _length - _distance
	var speed := 0.0 if brake else minf(RIDE, sqrt(2 * 490 * maxf(0, remaining)))
	_pace = move_toward(_pace, speed, 490.0 * dt)
	var old := _distance
	_distance = clampf(_distance + dt * _pace * (-1 if _return else 1), 0, _length)
	if _return and _distance <= 0:
		_return = false
		_riding = false
		_away = 0
		_pace = 0
		_clear_tickets()
	if old == _distance:
		return
	for i in _cars.size():
		var car := _cars[i]
		car.position = _roof(i, _distance)
		car.get_child(1).turn(_distance * _way, _pace / RIDE)


func _clear_tickets() -> void:
	if _complete:
		return
	for i in _bags.size():
		_taken[i] = false
		_bags[i].show()


func _accept(index: int) -> void:
	_taken[index] = true
	_bags[index].hide()
	_spark = 0.54
	SoundManager.play_clasp()
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if _taken.has(false):
		if not _hinted and hud and TrailOptions.values.input_hints:
			_hinted = true
			hud.show_echo("跳上相邻的车顶，收齐邮袋。")
		return
	_complete = true
	GameManager.set_story_flag(STAMP + _key)
	SoundManager.play_home_bell(true)
	if hud:
		hud.show_echo("返程列车免票。" if rebate() >= 6 else "返程车费少了两枚金币。", "山邮车票")
	SaveSystem.save()


func _draw() -> void:
	for j in _bags.size():
		var post := _cars[j].position
		if not _taken[j]:
			Wash.glow(self, post + Vector2.UP * 41, Vector2(118, 91), Color(TICKET, 0.55 + 0.16 * sin(_clock * 4 + j)))
		elif _spark > 0:
			for k in 15:
				var rate := _spark / 0.54
				var p := post + Vector2.from_angle(-PI * (k + 0.5) / 15) * 79 * (1 - rate)
				draw_circle(p, 2.1, Color(TICKET, rate))
	for i in range(1, _cars.size()):
		var last := _cars[i - 1].position
		var next := _cars[i].position
		draw_line(last + Vector2.DOWN * 76, next + Vector2.DOWN * 76, Color("#654034"), 7, true)
