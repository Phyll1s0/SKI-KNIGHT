extends Node2D

# The fox lives UNDER the switchback. Hitting the hanging fruit from
# below, or landing on the bough that bears it, frees the same cluster.
# The fox then leaves a pip in the crown, out of reach of a passing ski.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Rowan := preload("res://scripts/effects/Rowan.gd")
const Den := preload("res://scripts/patrol/FoxDen.gd")
const Fox := preload("res://scripts/effects/RedFox.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const GROVES := {
	"timber_cut": {"destination":"上游沉闸和旧担架道", "root":3730, "hole":4200, "stem":3455, "pip":3905, "turn":3330,
			"boughs":[[3290,694, 3420,702, 3690,727, 3850,711],
				[3050,592, 3230,579, 3450,608, 3720,608], [3150,484, 3350,477, 3660,499, 3820,488, 4060,462]]},
	"sun_tree": {"destination":"暮水池", "root":10370, "hole":9810, "stem":10080, "pip":11050, "turn":10515,
			"boughs":[[9780,829, 9870,822, 10000,812, 10285,792],
				[10054,707, 10220,697, 10415,702, 10695,684], [10810,589, 10920,577, 11050,582, 11220,614]]},
	"frost_hand": {"destination":"风倒栈", "root":21470, "hole":21010, "stem":21730, "pip":21150, "turn":21790,
			"boughs":[[21240,796, 21490,818, 21730,800, 21960,834],
				[21320,685, 21590,712, 21890,709, 22070,693], [20900,532, 21200,557, 21520,597, 21770,577, 21930,600]]},
}
const AMBER := Color("#ffe477")
const RUBY := Color("#ff542d")

var _rider: CharacterBody2D
var _key: String
var _snow: PackedVector2Array
var _limbs: Array[PackedVector2Array]
var _fox := Fox.new()
var _fruit: Sprite2D
var _pip: Sprite2D
var _sprig: Vector2
var _crown: Vector2
var _den: Vector2
var _meal: Vector2
var _trail := PackedVector2Array()
var _side: int
var _clock := 0.0
var _age := -1.0
var _fed := false
var _fetch_from := 0.0
var _claimed := false
var _flash := 0.0
var _at := Vector2.INF


static func lay(room: Dictionary) -> void:
	if not GROVES.has(room.id) or room.has("rowan"):
		return
	var plan: Dictionary = GROVES[room.id]
	var branches: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for pair in plan.boughs:
		var rail := Land.shelf_at(room, Span.TIMBER, pair)
		room.decks[-1].bough = true
		branches.append(rail)
	views.append(Land.foot(branches[1], plan.turn))
	views.append(Land.foot(branches[-1], plan.pip) + Vector2.UP * 78)
	room.rowan = branches
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("rowan"):
		return
	var grove := new()
	grove.name = "FoxGrove"
	grove._key = wing.route.id
	grove._rider = wing.rider
	grove._snow = wing.ground
	grove._limbs = wing.route.rowan
	grove.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(grove)
	grove._root(GROVES[wing.route.id])
	preload("res://scripts/patrol/BoughWind.gd").attach(wing, grove._limbs)


static func harvest(key: String) -> String:
	return "rowan_pip_" + key


func _root(plan: Dictionary) -> void:
	_claimed = GameManager.has_story_flag(harvest(_key))
	_fed = _claimed or GameManager.has_story_flag("rowan_fed_" + _key)
	_den = Land.foot(_snow, plan.hole)
	_sprig = Land.foot(_limbs[0], plan.stem)
	_meal = Land.foot(_snow, plan.stem)
	_side = int(signf(_meal.x - _den.x))
	_crown = Land.foot(_limbs[-1], plan.pip)
	var tree := Land.foot(_snow, plan.root)
	Rowan.shade(self, tree, _den)
	Rowan.tree(self, tree + Vector2.DOWN * 16, tree.y - _crown.y + 148, _side)
	if _key == "sun_tree":
		var twin := Land.foot(_snow, plan.pip - 80)
		Rowan.tree(self, twin + Vector2.DOWN * 43, twin.y - _crown.y + 192, -_side)
	for i in _limbs.size():
		Rowan.limb(self, _limbs[i], _side if i % 2 == 0 else -_side)
	var den := Rowan.piece(self, Rowan.DEN, _den + Vector2.DOWN * 10, 243, -4)
	den.flip_h = _side > 0
	Lamp.spill(den, Vector2(0,-63), Vector2(335,161), Lamp.AMBER, 0.26, -5, -1)
	_fox.z_index = -1
	add_child(_fox)
	_fruit = Rowan.piece(self, Rowan.FRUIT, _meal + Vector2.UP * 38, 57, -1)
	_fruit.visible = not _fed
	_pip = Rowan.piece(self, Rowan.FRUIT, _crown, 47, -1)
	_pip.visible = _fed and not _claimed
	_trail.append(_meal)
	_trail.append(_sprig)
	_trail.append(Land.foot(_limbs[1], plan.turn))
	_trail.append(_crown)
	Den.visit(self, _den, false)
	Den.visit(self, _crown, true)
	if _fed:
		_age = 6.0


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var moved := foot.distance_squared_to(_at) > 150 * 150
	_at = foot
	visible = absf(foot.x - _sprig.x) < 2280 and absf(foot.y - _meal.y) < 1150
	if not visible:
		if _fed:
			_age = 6
		return
	_clock = fposmod(_clock + dt, 100)
	_flash = maxf(0.0, _flash - dt)
	var active: bool = not moved and _rider.can_take_trail_action()
	if _fed:
		_age = minf(6.0, _age + dt)
		_fetch()
		if not _claimed and active and _age >= 2.67 and _on(_limbs[-1], foot) and absf(foot.x - _crown.x) <= 65:
			_take()
	else:
		_watch(foot, active, dt)
	queue_redraw()


func _on(bed: PackedVector2Array, foot: Vector2) -> bool:
	return _rider.is_on_floor() and foot.x >= bed[0].x and foot.x <= bed[-1].x \
			and absf(foot.y - Land.foot(bed, foot.x).y) < 9


func _watch(foot: Vector2, active: bool, dt: float) -> void:
	var offset := absf(foot.x - _meal.x)
	var awake := offset < 920 or absf(foot.x - _den.x) < 382
	var pose := Fox.SIT if awake else Fox.SLEEP
	_fox.sit_near(_snow, _den, foot, pose, _side, _side * (71 if awake else 15),
			1.16 + 0.025 * sin(_clock * 4.7), _clock, dt)
	_fruit.rotation = 0.16 * sin(_clock * 3.14)
	if not active:
		return
	if _key == "timber_cut" and _rider.is_on_floor() and foot.x < _meal.x and offset < 628:
		get_parent().world.lesson.fork(self, "jump", "跳上矮枝，给狐狸摘红果")
	var cut := Blade.cut_reaches(_rider, _fruit.global_position + Vector2.UP * 12, Vector2(22,24))
	if cut or _on(_limbs[0], foot):
		_fed = true
		_fetch_from = _fox.position.x
		$FoxDen.refresh()
		$FoxOnBough.refresh()
		_age = 0.0
		SoundManager.play_clasp()
		GameManager.set_story_flag("rowan_fed_" + _key)
		SaveSystem.save()


func _fetch() -> void:
	var t := _age
	var at := _meal
	var pose := Fox.NOSE
	var side := _side
	var turn := 0.0
	if t < 1.04:
		var u := clampf(t / 1.04, 0.0, 1.0)
		var x := lerpf(_fetch_from, _meal.x - 25 * side, u)
		at = Land.foot(_snow, x)
		turn = (Land.foot(_snow, x + 19) - Land.foot(_snow, x - 19)).angle()
		pose = int(t * 21) % 8
	elif t < 1.41:
		at = Land.foot(_snow, _meal.x - 22 * side)
	elif t < 2.67:
		var phase := (t - 1.41) / 0.42
		var i := mini(2, int(phase))
		var a := _trail[i]
		var b := _trail[i + 1]
		var u := phase - i
		at = a.lerp(b, u) + Vector2.UP * (89 * 4 * u * (1 - u))
		var dx := b.x - a.x
		if absf(dx) > 1:
			side = int(signf(dx))
		pose = 7 if u < 0.33 else (0 if u < 0.73 else 1)
		turn = atan2(b.y - a.y + 356 * (2 * u - 1), maxf(156, absf(dx))) * side * 0.61
	else:
		side = int(signf(_sprig.x - _crown.x))
		at = Land.foot(_limbs[-1], _crown.x - 81 * side)
		pose = Fox.SLEEP if _claimed and _flash <= 0 else Fox.SIT
	_fox.pose(at, pose, side, turn, 1.16)
	if t < 1.35:
		_fruit.position.y = _meal.y - 38.0 * (1 - smoothstep(0, 0.37, t))
		_fruit.rotation = 0.31 + 1.58 * smoothstep(0.15, 0.62, t)
	elif t < 2.67:
		_fruit.position = _fox.nose(pose)
		_fruit.scale = Vector2.ONE * 0.05
		_fruit.rotation = 0
	else:
		_fruit.hide()
		_pip.visible = not _claimed
		_pip.position = _crown + Vector2.UP * (17 + 4 * sin(_clock * 4.1))


func _take() -> void:
	_claimed = true
	_pip.hide()
	_flash = 1
	_rider.reach_for_keepsake(to_global(_crown + Vector2.UP * 25))
	GameManager.set_story_flag(harvest(_key))
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		var line: String = "让狐狸把它带去" + GROVES[_key].destination + "。"
		if _key == "timber_cut": line = "滑木匠铺长出了新枝。进门后往左跳上桥。"
		hud.show_echo(line, "花楸种子")
	SoundManager.play_narrative_chime()
	SaveSystem.save()


func _draw() -> void:
	if not _fed:
		Rowan.stem(self, _sprig, _fruit, _side)
		Wash.glow(self, _meal + Vector2.UP * 52, Vector2(74, 64), Color(RUBY, 0.46))
	elif _age < 0.75:
		for i in 27:
			var t := clampf(_age * 1.36, 0, 1)
			var dx := sin(i * 13.0) * 127
			var p := _sprig + Vector2(dx, (i % 5) * 28.3 * t * t + 31)
			draw_circle(p, 1.86 + i % 4, Color(Color.WHITE, 1 - t), true, -1, true)
	if _fed and not _claimed:
		for j in range(1, _trail.size()):
			for k in 14:
				var t := fposmod(0.67 * _clock + 0.18 * k, 1)
				var at := _trail[j-1].lerp(_trail[j], t)
				at.y -= 65 * sin(PI * t)
				draw_circle(at, 1.8, Color(AMBER, sin(PI * t)), true, -1, true)
	if _pip.visible or _flash > 0:
		var p := _pip.position + Vector2.UP * 16
		Wash.glow(self, p, Vector2.ONE * (57 + _flash * 102), Color(AMBER, 0.72))
