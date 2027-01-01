extends Node2D

# The heat is carried by the two visible moths. Each unbroken plume can
# scatter one, with no clock to punish a stop. A high traverse, a hop
# across the plume or resin pressed into the drift all keep them aloft.
const House := preload("res://scripts/effects/EmberKiln.gd")
const Moth := preload("res://scripts/effects/FireMoth.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Press := preload("res://scripts/patrol/ResinRun.gd")
const HEARTHS := {
	"sap_kiln": [4685, 9940, House.OVEN, 6738, 8171],
	"amber_west": [10707, 14521, House.COPPER, 12275, 12951],
	"west_heat": [1630, 6780, House.COPPER, 2502, 6306],
}
const SPREAD := 72.0

var _rider: CharacterBody2D
var _ground: PackedVector2Array
var _fire: House
var _stove: House
var _banks: Array[Patch] = []
var _wings: Array[Moth] = []
var _trail := PackedVector2Array()
var _clock := 0.0
var _load := 0
var _carry := 0
var _passed := 0
var _burst := 0.0
var _scatter := 0.0
var _loose := Moth.new()
var _escape := Vector2.ZERO
var _lit := false
var _home := false
var _flying := false
var _last := Vector2.INF
var _way := 1


static func dress(wing) -> void:
	if not HEARTHS.has(wing.route.id):
		return
	var sparks := new()
	sparks._rider = wing.rider
	sparks._ground = wing.ground
	sparks._home = wing.route.chapter == 1
	sparks.name = "CoalFlight"
	sparks.z_index = -1
	sparks.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(sparks)
	sparks._light(wing, HEARTHS[wing.route.id])


func _seal() -> String:
	return "kindled_" + get_parent().route.id


func _light(wing, plan: Array) -> void:
	_lit = GameManager.has_story_flag(_seal())
	_fire = House.plant(wing, Land.foot(_ground, plan[0]), House.BRAZIER, 106, true)
	_stove = House.plant(wing, Land.foot(_ground, plan[1]), plan[2], 263 if _home else 219, _lit)
	if not _home:
		wing.lamps.append(_fire)
		wing.lamps.append(_stove)
	for i in range(3, plan.size()):
		for bank: Patch in _rider.snow_patches:
			var p: Vector2 = wing.to_local(bank.global_position)
			if absf(p.x - plan[i]) < 1 and absf(p.y - Land.foot(_ground, p.x).y) < 5:
				_banks.append(bank)
				break
	_load = 2
	if (_home and GameManager.has_story_flag(Press.WAX)) or (not _home and
			(GameManager.has_story_flag("kindled_sap_kiln") or GameManager.has_story_flag("kindled_amber_west"))):
		_load += 1
	for i in 9:
		var bug := Moth.new()
		bug.hide()
		_wings.append(bug)
		add_child(bug)
	_loose.hide()
	add_child(_loose)
	if _lit:
		_thaw()


func _thaw() -> void:
	for bank in _banks:
		if bank.kind == Patch.POWDER or bank.kind == Patch.SLUSH:
			bank.kind = Patch.TRACK
			bank.queue_redraw()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var p := to_local(_rider.global_position) + Vector2.DOWN * 24
	var near := absf(p.x - _fire.position.x) < 1200
	var end := absf(p.x - _stove.position.x) < 1200
	_fire.visible = near
	_stove.visible = end
	visible = p.x >= _fire.position.x - 1260 and p.x <= _stove.position.x + 1260
	if not visible or _rider._is_dead or _rider.is_traversing_depth() or _rider.aboard_balloon or GameManager.player_hp <= 0:
		_leave()
		return
	if SceneManager.is_world_input_blocked():
		return
	if _last.is_finite() and p.distance_to(_last) > 148:
		_leave()
	_last = p
	_clock += dt
	_burst = maxf(0, _burst - dt)
	_scatter = maxf(0, _scatter - dt)
	var free: bool = _rider._hurt_control_timer <= 0 and _rider._stagger_timer <= 0
	var low := _rider.is_on_floor() and absf(p.y - Land.foot(_ground, p.x).y) < 9
	if not _lit:
		if free and low and absf(_fire.position.x - p.x) < 91 and not _flying:
			_take(p)
		if _flying:
			_follow(p)
			if p.x < _fire.position.x - 236:
				_leave()
			elif free and low and _passed == _banks.size() and _banks.size() == 2 and absf(_stove.position.x - p.x) < 126:
				_arrive()
	if not _home and (_flying or (_lit and end)):
		get_parent().world.heat = maxf(3.0, get_parent().world.heat)
	_animate(p)
	queue_redraw()


func _take(p: Vector2) -> void:
	_passed = 0
	_flying = true
	_carry = _load
	_trail.append(p)
	SoundManager.play_page()


func _follow(p: Vector2) -> void:
	if absf(_rider.velocity.x) > 70:
		_way = 1 if _rider.velocity.x > 0 else -1
	if p.distance_to(_trail[-1]) > 10:
		_trail.append(p)
		if _trail.size() > 16:
			_trail.remove_at(0)
	if _passed == _banks.size():
		return
	var bank := _banks[_passed]
	var x := to_local(bank.global_position).x
	if p.x < x:
		return
	_passed += 1
	if bank.kind != Patch.TRACK and p.y > Land.foot(_ground, p.x).y - 48:
		_carry -= 1
		_scatter = 0.96
		_escape = _wings[_carry].position
		SoundManager.play_ice_crack()
		if _carry == 0:
			_leave()


func _leave() -> void:
	_flying = false
	_last = Vector2.INF
	_passed = 0
	_carry = 0
	_trail.clear()


func _arrive() -> void:
	_stove.fire()
	_lit = true
	_burst = 3.0
	_thaw()
	_leave()
	_rider.warm_runners()
	SoundManager.play_home_bell(false)
	GameManager.set_story_flag(_seal())
	SaveSystem.save()


func _animate(p: Vector2) -> void:
	_loose.visible = _scatter > 0
	if _scatter > 0:
		var age := 0.96 - _scatter
		var point := _escape + Vector2(245 * age, -294 * age + 24 * sin(age * 7.0))
		_loose.modulate = Color(0.80, 0.86, 1.0, smoothstep(0, 0.48, _scatter))
		_loose.fly(point, _clock * 25.0, 70 - age * 21, -age + 0.6, 1.0)
	var seat := _stove.light() if _lit else _fire.light()
	var number := _carry if _flying else (_load if not _lit else 2)
	for i in _wings.size():
		var moth := _wings[i]
		var t := _clock * 3.5 + i * 2.45
		var time := 3.0 - _burst - i * 0.089
		var free := _burst > 0 and time > 0 and time < 2.2
		moth.visible = (free or i < number) and (_flying or absf(p.x - seat.x) < 1000)
		if not moth.visible:
			continue
		var point := seat + Vector2(74 * cos(t * 0.67), -55 - 24 * sin(t * 1.18))
		var width := 84 - (i % 4) * 9
		if free:
			var side := 1 if i % 3 else -1
			point = seat + Vector2(side * (63 + i * 28) * time, -151 * time + 33 * sin(t))
		elif _flying:
			var tail := _trail[maxi(0, _trail.size() - (4 + 5 * i))]
			point = tail + Vector2(-_way * 32 + 24 * cos(t), -88 - 28 * sin(t))
		moth.modulate.a = 1.0 - smoothstep(1.4, 2.18, time) if free else 1.0
		moth.fly(point, _clock * 21.0 + i * 1.3, width, 0.35 * sin(t) + _way * 0.25, 0.83)


func _draw() -> void:
	if not _lit and is_instance_valid(_rider):
		var x := to_local(_rider.global_position).x
		for bank in _banks:
			var at := to_local(bank.global_position)
			if absf(at.x - x) > 940 or bank.kind == Patch.TRACK:
				continue
			Wash.glow(self, at + Vector2.UP * 21, Vector2(135, 81), Color(0.2, 0.73, 1.0, 0.54))
			for j in 29:
				var s := fposmod(_clock * 1.34 + j * 0.32, 1.0)
				var start := Land.foot(_ground, at.x + sin(j * 2.36) * SPREAD)
				var a := start + Vector2(14 * sin(s * 3.2 + j), -s * (61 + j % 4 * 12))
				draw_line(a, a + Vector2(-4, -10), Color(0.83, 0.96, 1.0, 1.0 - s), 3.9, true)
	if _trail.size() < 2:
		return
	for i in range(1, _trail.size()):
		var t := float(i) / _trail.size()
		var a := _trail[i] + Vector2(0, -35 - 28 * (1.0 - t) + 15 * sin(i + _clock * 3.4))
		draw_circle(a, 1.8 + t * 1.5, Color(1, 0.73, 0.14, t))
