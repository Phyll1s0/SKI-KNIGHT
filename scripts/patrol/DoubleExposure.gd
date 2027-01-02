extends Node2D

# Two photographs share a strip of powder at the bottom of the cellar.
# Hold one pose on glass while the other end continues to follow the rider.
# The pair is local to this crossing, never a find for the player's album.
const Land := preload("res://scripts/patrol/Relief.gd")
const Frame := preload("res://scripts/effects/DryPlate.gd")
const Gift := preload("res://scripts/patrol/ParcelGifts.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Snow := preload("res://scripts/patrol/SnowPatch.gd")
const WINDOWS := [6904, 7526]
const POSE := "刹车留影"
const LEAP := "借光上桥"
const REACH := 197.0
const LIT := 262.0

var _rider: CharacterBody2D
var _ground: PackedVector2Array
var _roof: PackedVector2Array
var _plates: Array[Frame] = []
var _drift: Snow
var _first := -1
var _last := Vector2.INF
var _flash := 0.0
var _brake := 0.0
var _line := PackedVector2Array()
var _travel := 0.0


func mount(hill) -> void:
	name = "DoubleExposure"
	_rider = hill.rider
	_ground = hill.ground
	_roof = hill.route.exposure.banks[0]
	z_index = -1
	process_physics_priority = _rider.process_physics_priority + 2
	hill.add_child(self)
	for x in WINDOWS:
		var plate := Frame.new()
		add_child(plate)
		_plates.append(plate)
		plate.position = Land.foot(_ground, x)
		plate.mount(Land.foot(_roof, x).y - plate.position.y)
	for bank in _rider.snow_patches:
		var p := to_local(bank.global_position)
		if bank.kind == Snow.POWDER and p.x > WINDOWS[0] and p.x < WINDOWS[1] \
				and absf(p.y - Land.foot(_ground, p.x).y) < 5:
			_drift = bank
	for step in 41:
		var x := lerpf(WINDOWS[0], WINDOWS[1], step / 40.0)
		_line.append(Land.foot(_ground, x) + Vector2.UP * 3)


func _pack(groom: bool) -> void:
	if _drift:
		var kind := Snow.TRACK if groom else Snow.POWDER
		if _drift.kind != kind:
			_drift.kind = kind
			_drift.queue_redraw()


func _clear() -> void:
	_first = -1
	_brake = 0
	_flash = 0
	_travel = 0
	_pack(false)
	for plate in _plates:
		plate.release()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var before := _last
	var live: bool = _rider.can_link_trail_action(before, foot)
	_last = foot
	var offset := foot.x - (WINDOWS[0] + WINDOWS[1]) * 0.5
	visible = absf(offset) < 1820
	if not live or absf(offset) > 845:
		if _first >= 0 or _brake > 0:
			_clear()
		if not visible:
			return
	var height := Land.foot(_ground, foot.x).y - foot.y
	var low := live and absf(height) < 28.0
	var down := low and _rider.is_on_floor()
	var index := 0 if offset < 0 else 1
	var dx := absf(foot.x - WINDOWS[index])
	var reach := LIT if Gift.active(Gift.LAMP) else REACH
	# Player has already moved by this tick. Use the whole contact, so
	# tapping on the last ski length of the light still counts.
	var touches := minf(dx, absf(before.x - WINDOWS[index])) <= reach
	var lesson = get_parent().world.lesson
	_brake = maxf(0.0, _brake - dt)
	if down and _rider._brake_started and Input.is_action_pressed("brake"):
		_brake = 0.16
	if _flash > 0:
		_flash = maxf(0, _flash - dt)
		if _flash == 0:
			_clear()
	elif _first < 0:
		if down and touches and _brake > 0:
			_first = index
			_plates[index].catch_pose(_rider.sprite)
			_pack(true)
			lesson.learned(POSE)
			SoundManager.play_clasp()
		elif down and dx <= reach:
			lesson.suggest(self, "brake", POSE)
	elif _first != index:
		if low and touches and _rider.snow_takeoff:
			_plates[index].catch_pose(_rider.sprite, true)
			lesson.learned(LEAP)
			_raise(foot)
		elif down and dx <= reach:
			lesson.suggest(self, "jump", LEAP)
	if _first >= 0:
		_travel += dt
	var stamped := Art.complete("afterlight_post")
	for i in 2:
		var open := _first < 0 or (_first != i and _flash == 0)
		_plates[i].show_pose(_rider.sprite, foot.x - WINDOWS[i], height, reach, dt,
				live and open and height < 218, _first >= 0 and open, stamped)
	queue_redraw()


func _raise(foot: Vector2) -> void:
	# Clear the stone bridge but leave both wooden turns and the stamp
	# to the player. A short tap takes the full arc, even out of a carve.
	var rise := foot.y - Land.foot(_roof, foot.x).y + 56
	# Limit the exit speed *after* the wax. The west edge of the
	# stonework falls away sharply and is easy to overshoot.
	if Art.complete("afterlight_post"):
		_rider.warm_runners()
	var pace := clampf(_rider.velocity.x, -324, 365)
	_rider.launch_from_sling(Vector2(pace, -sqrt(2.0 * _rider.gravity * rise)))
	_flash = 1.95
	SoundManager.play_home_bell(true)


func _draw() -> void:
	if _first < 0:
		return
	var tint := Color("#ffbb72")
	var fade := minf(1, _flash * 3) if _flash > 0 else 1.0
	draw_polyline(_line, Color(tint, 0.38 * fade), 3.2, true)
	for j in 9:
		var t := fposmod(_travel * 0.86 - j * 0.025, 1.0)
		var spot := t if _first == 0 else 1.0 - t
		var pos := Land.foot(_ground, lerpf(WINDOWS[0], WINDOWS[1], spot))
		pos.y -= 6.0 + sin(PI * t) * (32 + 2 * j) + 2 * sin(t * TAU * 3.0)
		Frame.Glow.glow(self, pos, Vector2.ONE * 13, Color(tint, fade * 0.48))
		draw_circle(pos, 3.5 - 0.28 * j, Color("#fff5c4", fade), true, -1, true)
