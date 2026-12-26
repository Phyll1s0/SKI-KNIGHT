extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Flag := preload("res://scripts/patrol/WindInstrument.gd")
const Yard := preload("res://scripts/patrol/SpurLandmark.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const FIRST := "low_flag_stream"
const RIDGE := "old_summit_saddle"
const PERIOD := 4.2
var _rider: CharacterBody2D
var _mast: Flag
var _refuge: Flag
var _lip: PackedVector2Array
var _bank: PackedVector2Array
var _stream: CPUParticles2D
var _side := 1
var _phase := 0.0
var _strength := 0.0
var _loose := 0.0
var _crossed := false
var _following := false
var _edge := false
var _caught := false
var _last_edge := Vector2.INF
var _steady := false
var _key: String


static func lay(room: Dictionary) -> void:
	match room.id:
		"flag_base":
			room.sections[1].jump_mark = 4100.0
			_rail(room, [4160,844, 4440,772, 4790,703, 5180,681, 5460,680, 5640,655])
			_rail(room, [6130,574, 6270,525, 6450,510, 6750,546, 6970,609, 7220,654, 7620,738, 7910,753])
			# A missed gust lands below the takeoff, with a jump back to the mast.
			_rail(room, [5620,799, 5840,768, 6100,745, 6330,783])
		"red_angle":
			# The second flag, on the existing overlook, blows back over the approach.
			_rail(room, [2680,667, 2880,559, 3220,483, 3500,478, 3740,501, 3970,524])
			# Ease the existing arch onto the recovery shelf. A late jump in
			# still air used to fall past the shelf into the steep approach.
			var arch: PackedVector2Array = room.sections[1].bridge
			for deck in room.decks:
				if deck.surface == arch:
					arch[0].y = 675
					deck.surface = arch
					room.sections[1].bridge = arch
					break
			_rail(room, [3480,783, 3720,721, 3990,683, arch[0].x, arch[0].y])
		"blue_rise":
			_rail(room, [860,714, 1130,665, 1550,659, 1840,704, 2290,766, 2660,885])
			room.sections[2].tailwind = RIDGE


static func _rail(room: Dictionary, coords: Array) -> void:
	if not room.has("flag_banks"):
		room.flag_banks = []
		room.vistas = room.get("vistas", PackedVector2Array())
	var rail := Land.shelf_at(room, Span.MOON, coords)
	room.flag_banks.append(rail)
	for i in range(2, coords.size() - 2, 4):
		room.vistas.append(Vector2(coords[i], coords[i+1]))


static func weave(book) -> void:
	var west: Dictionary = book.routes.red_angle
	var east: Dictionary = book.routes.blue_rise
	book.instrument_pass(west, Land.foot(west.flag_banks[0], 3300),
			east, Land.foot(east.flag_banks[0], 1270), RIDGE, Yard.MAST)


static func dress(wing) -> void:
	if not wing.route.has("flag_banks"):
		return
	if wing.route.id == "blue_rise":
		var shelter: Flag = Flag.fit(wing, wing.route.flag_banks[0], 1810, Flag.LEE)
		shelter.light(1.0 if GameManager.has_story_flag(RIDGE) else 0.25)
		return
	var run := new()
	run.name = "WindWall"
	run.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(run)
	run._mount(wing)


func _mount(wing) -> void:
	_rider = wing.rider
	var room: Dictionary = wing.route
	var low: bool = room.id == "flag_base"
	_side = 1 if low else -1
	_key = FIRST if low else RIDGE
	_lip = room.flag_banks[0] if low else room.sections[1].bridge
	_bank = room.flag_banks[1] if low else room.flag_banks[0]
	_mast = Flag.fit(self, _lip, 5445 if low else 4730, Flag.BANNER, _side)
	_refuge = Flag.fit(self, _bank, 6610 if low else 3700, Flag.LEE, _side)
	_refuge.light(1.0 if GameManager.has_story_flag(_key) else 0.42)
	_steady = not low and GameManager.has_story_flag(FIRST)
	_stream = CPUParticles2D.new()
	_stream.amount = 22
	_stream.lifetime = 1.15
	_stream.preprocess = 1.15
	_stream.direction = Vector2(_side, -0.67)
	_stream.spread = 9
	_stream.gravity = Vector2(0, 284)
	_stream.initial_velocity_min = 542
	_stream.initial_velocity_max = 685
	_stream.scale_amount_min = 1.5
	_stream.scale_amount_max = 3.5
	_stream.position = _mast.position + Vector2.UP * 113
	_stream.color_ramp = Gradient.new()
	_stream.color_ramp.colors = PackedColorArray([Color("#fff7bb00"), Color("#fffbeac4"), Color("#e0fbff00")])
	add_child(_stream)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth():
		_last_edge = Vector2.INF
		_crossed = false
		_following = false
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	_phase = fmod(_phase + dt, PERIOD)
	_loose = maxf(_loose - dt, 0.0)
	var cut := Brass.cut_reaches(_rider, _mast.global_position + Vector2.UP * 74, Vector2(42, 45))
	if cut and not _edge and not _steady:
		_loose = 2.8
		SoundManager.play_pipe(3)
	_edge = cut
	_strength = 1.0 if _loose > 0 or _steady else smoothstep(-0.6, 0.27, cos(_phase * TAU / PERIOD))
	_mast.light(0.26 + _strength * 0.74)
	_mast.press(_strength)
	_stream.modulate.a = _strength
	if _rider.is_on_floor():
		_last_edge = foot
		# The curved ski can touch a lip before the rider's centre passes it.
		if _crossed and foot.x >= _bank[0].x - 14 and foot.x <= _bank[-1].x + 14 \
				and absf(Land.foot(_bank, foot.x).y - foot.y) < 14:
			_land()
		_following = false
		_crossed = false
		_caught = false
	else:
		_glide(dt, foot)


func _glide(dt: float, foot: Vector2) -> void:
	if _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		_following = false
		_crossed = false
		return
	var along := (foot.x - _mast.position.x) * _side
	var lean := Input.get_axis("move_left", "move_right") * _side
	# One physics step between snow segments can lose floor contact
	# even though the player's buffered jump still launches from this lip.
	var at := Vector2.INF
	if _rider._wind_foot.is_finite():
		at = to_local(_rider._wind_foot)
	elif foot.distance_squared_to(_last_edge) <= 24 * 24 and _rider.velocity.y < -450 \
			and not _rider._double_jump_used:
		at = _last_edge
	if not _caught and at.is_finite():
		var x := (at.x - _mast.position.x) * _side
		_caught = true
		if x >= -248 and x <= 303 and at.x >= _lip[0].x and at.x <= _lip[-1].x \
				and absf(at.y - Land.foot(_lip, at.x).y) <= 5 and lean > 0.15:
			_following = _strength > 0.45
			_crossed = true
	# A gust already caught never dies halfway across. A brake or turn
	# releases it immediately; a double jump still behaves normally.
	if lean <= 0 or _rider._brake_held or not Input.is_action_pressed("jump") or _rider._double_jump_used:
		_following = false
	if not _following or along > 732 or foot.y > _mast.position.y + 12:
		return
	var roll := 1.0 - smoothstep(242.0, 572.0, along)
	_rider.velocity.y -= _rider.gravity * 0.47 * roll * dt
	if _rider.velocity.x * _side < 676.0:
		_rider.velocity.x = move_toward(_rider.velocity.x, _side * 676.0, 1410.0 * dt)


func _land() -> void:
	_refuge.light(1.0)
	_rider.warm_runners()
	if GameManager.has_story_flag(_key):
		return
	if _key == RIDGE and not GameManager.has_story_flag("rise_one"):
		return
	GameManager.set_story_flag(_key)
	SoundManager.play_home_bell(false)
	SaveSystem.save()
