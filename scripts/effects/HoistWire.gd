extends Node2D

# The pit drum drives its own skip. At the summit the two cranks ring
# one circuit. The high wire disappears under the lip of the upper court.
const Parts := preload("res://scripts/effects/StationParts.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Cable := preload("res://scripts/systems/CableCar.gd")
const Snow := preload("res://scripts/systems/SnowContact.gd")
const SETTLED := 2.4
var _flag: String
var _pins := PackedVector2Array()
var _wheels: Array[Sprite2D] = []
var _bell: Sprite2D
var _live := false
var _age := SETTLED


func connect_pit(host: Node2D, lever: Node2D, lift: Cable) -> void:
	_install(host, "DrumLine", lift.activation_flag)
	_pins.append(to_local(lever.global_position) + Vector2(-11, -27))
	_pins.append(to_local(lift.hoist_head()))
	_wheel(_pins[1], 24)
	_refresh()


func connect_summit(host: Node2D, lever: Node2D, lift: Cable = null) -> void:
	_install(host, "LowerLine" if lift else "CrestLine", Cable.SUMMIT)
	var foot := to_local(lever.global_position) + Vector2.DOWN * 18
	_pins.append(foot + Vector2(-11, -45))
	var pole := foot + (Vector2(69, 20) if lift else Vector2(62, 0))
	var h := 153.0 if lift else 129.0
	var yoke := _mast(pole, h)
	var pivot := yoke + Vector2.LEFT * h * 0.177
	_pins.append(pivot)
	_wheel(pivot, 18)
	_bell = Parts.piece(self, Parts.BELL, 32, yoke + Vector2(h * 0.173, 7))
	_bell.offset.y = 196.0
	_bell.position.y -= 2.5
	if lift:
		# Cross above the bell. Seat the far end of the second plinth on
		# the downhill edge, letting the snow cover its uphill half.
		_pins.append(yoke + Vector2(h * 0.17, -h * 0.09))
		var bank: PackedVector2Array = host.get_node("HomewardRun/Profile").polygon
		const Land := preload("res://scripts/patrol/Relief.gd")
		var middle := Land.foot(bank, 4010)
		var lower := Land.foot(bank, 4076)
		var next := _mast(Vector2(middle.x, lower.y), 220, (lower - middle).angle())
		_pins.append(next + Vector2(-38, -21))
		_pins.append(next + Vector2(38, -21))
		_pins.append(to_local(lift.hoist_head()))
		_wheel(_pins[-1], 20)
	else:
		_pins.append(pole)
	_refresh()


func _install(host: Node2D, label: String, key: String) -> void:
	name = label
	z_index = -3
	host.add_child(self)
	_flag = key
	_live = GameManager.has_story_flag(key)
	GameManager.story_flag_changed.connect(_switch)
	set_physics_process(false)


func _mast(foot: Vector2, height: float, tilt := 0.0) -> Vector2:
	var post := Parts.piece(self, Parts.MAST, height, foot + Vector2.DOWN * 5)
	post.offset.y = -250
	post.modulate = Color("#c4d0df")
	if is_zero_approx(tilt):
		Snow.drift(post, Transform2D(0.0, to_global(foot)), height * 0.54)
	return post.position + Vector2.UP * height * 0.85


func _wheel(at: Vector2, size: float) -> void:
	_wheels.append(Parts.piece(self, Parts.WHEEL, size, at))


func _switch(key: String, value: bool) -> void:
	if key != _flag or _live == value:
		return
	_live = value
	_age = 0.0 if value else SETTLED
	set_physics_process(value)
	_refresh()


func _physics_process(dt: float) -> void:
	_age = minf(_age + dt, SETTLED)
	_refresh()
	if _age >= SETTLED:
		set_physics_process(false)


func _refresh() -> void:
	var pull := smoothstep(0.11, 0.49, _age) if _live else 0.0
	var tint := Color("#758296").lerp(Color("#ffe8ac"), pull)
	for wheel in _wheels:
		wheel.rotation = pull * 2.48
		wheel.self_modulate = tint
	if _bell:
		_bell.self_modulate = tint
		var phase := maxf(0.0, _age - 0.29)
		_bell.rotation = sin(phase * 15) * 0.55 * exp(-2.12 * phase) * (1.0 - smoothstep(1.5, 1.95, phase))
	queue_redraw()


func _draw() -> void:
	var pull := smoothstep(0.11, 0.49, _age) if _live else 0.0
	var line := PackedVector2Array()
	for i in _pins.size() - 1:
		var a := _pins[i]
		var b := _pins[i + 1]
		var gap := a.distance_to(b)
		var bow := Vector2.DOWN if absf(b.x-a.x) > absf(b.y-a.y) else Vector2.LEFT
		var sag := minf(16, gap * 0.08) * lerpf(1.0, 0.18, pull)
		for step in 16:
			var t := step / 16.0
			line.append(a.lerp(b, t) + bow * sag * 4.0 * t * (1.0 - t))
	line.append(_pins[-1])
	draw_polyline(line, Color("#293144"), 3.1, true)
	draw_polyline(line, Color("#807573").lerp(Color("#d19b64"), pull), 1.2, true)
	if _live and _age > 0.16 and _age < 1.24:
		var u := (_age - 0.16) / 1.08
		var pos := u * (line.size() - 1)
		var spark := line[int(pos)].lerp(line[ceili(pos)], fmod(pos, 1.0))
		Glow.glow(self, spark, Vector2.ONE * 29, Color("#ffb24f", sin(PI * u) * 0.8))
		draw_circle(spark, 3.4, Color("#fff2b0", sin(PI * u)), true, -1, true)
	if _bell and _live:
		Glow.glow(self, _bell.position + Vector2.DOWN * 16, Vector2(49, 57), Color("#ffc14b", pull * 0.30))
