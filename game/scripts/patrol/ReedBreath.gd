extends Node2D

# The two stops are optional: the bell phrase and the lift still work
# independently. The bellows only help a jump launched on their own board.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Art := preload("res://scripts/patrol/WindInstrument.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const LOW := "flue_lower_reed"
const HIGH := "flue_upper_reed"
const CHOIR := "flue_chorus"
const START := {"bass_court":6730, "prayer_reed":10060, "diapason":11190}
var rider: CharacterBody2D
var bed: PackedVector2Array
var pump: Art
var flues: Array[Art] = []
var notes: Array[int] = []
var phrase := ""
var _lit := false
var _spent := false
var _compression := 0.0
var _marks: Array[PackedVector2Array] = []
var _heard := 0
var _power := 0.0
var _facing := 1
var _pressure := false
var _rest := 0.0


static func lay(room: Dictionary) -> void:
	if not START.has(room.id):
		return
	match room.id:
		"bass_court":
			# This shelf descends onto the old stop-box arch, before its door.
			_span(room, [6880,681, 7110,602, 7370,578, 7570,594, 7810,643])
		"prayer_reed":
			room.sections[2].tailwind = LOW
			# The low pipe answers behind the rider. Turn back above
			# the meander, then ski east across the two small treble lips.
			_span(room, [9130,511, 9400,418, 9640,395, 9870,432])
			_span(room, [10200,443, 10480,467, 10910,492, 11300,502, 11650,572, 12000,708])
		"diapason":
			_span(room, [11430,643, 11630,570, 12060,539, 12360,562])
			_span(room, [12540,584, 12840,582, 13090,590, 13390,621])


static func _span(room: Dictionary, coords: Array) -> void:
	var rail := Land.shelf_at(room, Span.FOUNDRY, coords)
	if not room.has("reeds"):
		room.reeds = []
		room.vistas = PackedVector2Array()
	room.reeds.append(rail)
	room.vistas.append(Vector2(coords[2], coords[3]))
	room.vistas.append(Vector2(coords[-4], coords[-3]))


static func dress(wing) -> void:
	if not wing.route.has("reeds"):
		return
	var choir := new()
	choir.name = "ReedBreath"
	wing.add_child(choir)
	choir._mount(wing)

func _mount(wing) -> void:
	var room: Dictionary = wing.route
	rider = wing.rider
	var rails: Array = room.reeds
	bed = room.ground
	match room.id:
		"bass_court":
			phrase = LOW
			_power = 941.0
			_pressure = true
			_valve(wing, rails[0], 7350, 0, Art.HORN)
		"prayer_reed":
			phrase = HIGH
			bed = room.sections[3].bridge
			_power = 729.0
			_facing = -1
			_pressure = true
			_valve(wing, rails[0], 9560, 1, Art.HORN)
			_valve(wing, rails[1], 10840, 3, Art.PIPES)
			Patch.place(self, rider, rails[1], 11485, 688, Patch.TRACK, true)
		"diapason":
			phrase = CHOIR
			_pressure = GameManager.has_story_flag(LOW) and GameManager.has_story_flag(HIGH)
			_power = 964.0
			_valve(wing, rails[0], 11820, 2, Art.HORN)
			_valve(wing, rails[1], 12950, 4, Art.PIPES)
	pump = Art.fit(self, bed, START[room.id], Art.BELLOWS)
	if _pressure:
		wing.lamps.append(pump)
		for side in [-1, 1]:
			_jet(side)
	_lit = GameManager.has_story_flag(phrase)
	for valve in flues:
		valve.light(1.0 if _lit else 0.31)
	pump.light(0.76 if _pressure else 0.06)


func _jet(side: int) -> void:
	var spray := CPUParticles2D.new()
	spray.amount = 13
	spray.lifetime = 0.62
	spray.preprocess = 0.62
	spray.direction = Vector2(_facing * 0.41, -1)
	spray.spread = 6.0
	spray.gravity = Vector2(0, 71)
	spray.initial_velocity_min = 160.0
	spray.initial_velocity_max = 260.0
	spray.scale_amount_min = 1.5
	spray.scale_amount_max = 3.0
	spray.color_ramp = Gradient.new()
	spray.color_ramp.colors = PackedColorArray([Color("#edfdffdd"),Color("#bcf3ff75"),Color("#98e6ff00")])
	spray.position = Vector2(side * 69.0, -31.0)
	pump.add_child(spray)


func _valve(wing, deck: PackedVector2Array, x: float, step: int, kind: int) -> void:
	var valve: Art = Art.fit(self, deck, x, kind)
	_marks.append(deck)
	notes.append(step)
	flues.append(valve)
	wing.lamps.append(valve)


func _launch() -> void:
	if _spent or not _pressure or rider._double_jump_used or rider._stagger_timer > 0:
		return
	if rider.velocity.y >= -115.0 or not rider._wind_foot.is_finite():
		return
	var at := to_local(rider._wind_foot)
	if absf(at.x - pump.position.x) > 100.0 or absf(Land.foot(bed, at.x).y - at.y) > 4.0:
		return
	_spent = true
	if rider._wind_launch.x * _facing < -20.0 or not Input.is_action_pressed("jump"):
		return
	var direction := Input.get_axis("move_left", "move_right")
	if direction * _facing <= 0.0:
		return
	rider.velocity.y = -_power
	rider.velocity.x = _facing * clampf(absf(rider.velocity.x), 305.0, 474.0)
	_glint(pump, 0.76)
	SoundManager.play_pipe(0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(rider) or rider.is_traversing_depth() or rider._is_dead:
		return
	var foot := to_local(rider.global_position) + Vector2.DOWN * 24
	var near := absf(foot.x - pump.position.x) < 98 and absf(foot.y - Land.foot(bed, foot.x).y) < 12
	_rest = maxf(0.0, _rest - delta)
	if rider.is_on_floor():
		_spent = false
	else:
		_launch()
	var press := move_toward(_compression, 1.0 if near and rider.is_on_floor() else 0.0, 9.0 * delta)
	if press != _compression:
		_compression = press
		pump.press(press)
	if not rider.is_on_floor() or _rest > 0 or not _pressure:
		return
	for i in flues.size():
		if (_heard & (1 << i)) != 0 or absf(foot.x - flues[i].position.x) > 92:
			continue
		if absf(Land.foot(_marks[i], foot.x).y - foot.y) > 14.0:
			continue
		_heard |= 1 << i
		_rest = 0.34
		SoundManager.play_pipe(notes[i])
		_glint(flues[i], 1.0)
		get_parent().world.heat = 8.5
		if _heard == (1 << flues.size()) - 1:
			rider.warm_runners()
			if not _lit:
				_lit = true
				GameManager.set_story_flag(phrase)
				SaveSystem.save()


func _glint(fitting: Art, final: float) -> void:
	var halo := Lamp.spill(fitting, Vector2.UP * 71, Vector2(242,205), Lamp.BLUE, 0.42, -5, -3)
	var flash := fitting.create_tween()
	flash.tween_method(fitting.light, 1.8, final, 0.84)
	flash.parallel().tween_property(halo, "energy", 0.0, 0.84)
	flash.tween_callback(halo.queue_free)
