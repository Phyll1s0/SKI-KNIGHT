extends Node2D

const Glass := preload("res://scripts/patrol/GlassRun.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Spans := preload("res://scripts/systems/TrailUnderpass.gd")
const Drive := preload("res://scripts/patrol/RidgeDrive.gd")
const Valve := preload("res://scripts/patrol/RimeValve.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")

var rider: CharacterBody2D
var bed: PackedVector2Array
var way: int # Zero is the vertical wheel; the two outlets face each other.
var rotor: Sprite2D
var water: ShaderMaterial
var spray: CPUParticles2D
var feed := ""


static func lay(room: Dictionary) -> void:
	match room.id:
		"head_pool":
			# Fold a third line between the watercourse and its high bridge.
			# The dry west shoulder is one ordinary jump below the parapet.
			_bank(room, [Vector2(2690, 749), Vector2(2820, 747), Vector2(2980, 794),
					Vector2(3060, 802), Vector2(3470, 802), Vector2(3560, 812),
					Vector2(3700, 875), Vector2(3810, 916)], 3250)
			# Build the lower bank first, so the existing bridge piers
			# stop at the channel instead of passing through the ice.
			room.decks.push_front(room.decks.pop_back())
			room.vistas.append(Land.foot(room.sections[0].bridge, 3250))
		"sluice_house":
			# In the second trough the wet bed is the bridge itself. Run up
			# either shoulder or skip the pool to reach the higher raceway.
			_bank(room, [Vector2(4850, 673), Vector2(5020, 662), Vector2(5300, 604),
					Vector2(5480, 569), Vector2(5880, 565), Vector2(6130, 573),
					Vector2(6370, 618), Vector2(6660, 676)], 5700, Spans.ICEBOW)
		"reflected_dam":
			# The open wheel well separates the old lever steps from the spillway.
			_bank(room, [Vector2(10730, 811), Vector2(11140, 809), Vector2(11430, 791),
					Vector2(11660, 749), Vector2(11855, 749), Vector2(11980, 769), Vector2(12220, 842)], 11140)
		"press_gate":
			# Put the notch over the shallow shoulder, not the deep pool.
			# A slow missed hop can rejoin below without a full-height fall.
			_bank(room, [Vector2(6250, 887), Vector2(6420, 833), Vector2(6590, 806),
					Vector2(6780, 809), Vector2(6990, 818), Vector2(7250, 852)], 6670)
			_bank(room, [Vector2(7430, 840), Vector2(7550, 837), Vector2(7680, 794),
					Vector2(7820, 801), Vector2(7970, 803), Vector2(8130, 850)], 7790)


static func _bank(room: Dictionary, knots: Array, x: float, tile := Spans.ICE) -> void:
	var rail := Land.shelf(room, tile, PackedVector2Array(knots))
	if not room.has("water_steps"):
		room.water_steps = []
	room.water_steps.append(rail)
	if not room.has("vistas"):
		room.vistas = PackedVector2Array()
	room.vistas.append(Land.foot(rail, x))


static func weave(book) -> void:
	var dam: Dictionary = book.routes.reflected_dam
	var well: Dictionary = book.routes.blue_pump
	book.instrument_pass(dam, Land.foot(dam.water_steps[0], 11750), well, Land.foot(well.ground, 4375),
			"upper_weir", Art.SPRING)


static func dress(wing) -> void:
	if not wing.route.has("water_steps"):
		return
	var banks: Array = wing.route.water_steps
	match wing.route.id:
		"head_pool":
			var channel: PackedVector2Array = banks[0]
			Patch.place(wing, wing.rider, channel, 3250, 450, Patch.SLUSH, true)
			Glass.drips(wing, wing.route.sections[0].bridge, channel, 3110, 3380)
			mount(wing, channel, 2810, 1)
			mount(wing, channel, 3560, -1)
		"sluice_house":
			var middle: PackedVector2Array = wing.route.sections[1].bridge
			Patch.place(wing, wing.rider, middle, 5400, 510, Patch.SLUSH, true)
			Patch.place(wing, wing.rider, banks[0], 5750, 1510, Patch.ICE, true)
			Glass.drips(wing, banks[0], middle, 5235, 5550)
			mount(wing, banks[0], 5110, 1)
			mount(wing, banks[0], 6390, -1)
		"reflected_dam":
			mount(wing, wing.ground, 10560, 0)
			# The skier may not yet know how to edge on ice. Keep a braking
			# pocket in front of the spring, without changing the lower run.
			Patch.place(wing, wing.rider, banks[0], 11180, 500, Patch.ICE, true)
			Patch.place(wing, wing.rider, banks[0], 11710, 466, Patch.POWDER, true)
		"press_gate":
			mount(wing, banks[0], 6360, 1)
			mount(wing, banks[1], 8010, -1)


static func mount(wing, surface: PackedVector2Array, x: float, direction: int, flag := "") -> void:
	var unit := new()
	unit.rider = wing.rider
	unit.bed = surface
	unit.feed = flag
	unit.way = direction
	unit.position = Land.foot(surface, x)
	unit.z_index = -2
	unit.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(unit)


func _ready() -> void:
	var frame := Polygon2D.new()
	frame.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	water = ShaderMaterial.new()
	frame.material = water
	add_child(frame)
	rotor = Sprite2D.new()
	add_child(rotor)
	if way == 0:
		frame.texture = Drive.ATLAS
		var stone: Rect2 = Drive.MASONRY[Drive.WATER]
		Land.fit_stonework(frame, position, bed, stone, 224)
		water.shader = preload("res://scripts/effects/SluiceRun.gdshader")
		Valve._piece(rotor, Drive.MOVER[Drive.WATER], Drive.PIN[Drive.WATER], 156)
		rotor.texture = Drive.ATLAS
		rotor.position = (Drive.BEARING[Drive.WATER] - Vector2(stone.get_center().x, stone.end.y)) * (224.0 / stone.size.y)
		rotor.position.y += Land.SINK
	else:
		frame.texture = Valve.ATLAS
		Land.fit_stonework(frame, position, bed, Valve.JUNCTION, 94)
		water.shader = preload("res://scripts/effects/RimeGlass.gdshader")
		water.set_shader_parameter("twin", true)
		water.set_shader_parameter("cascade", Drive.ATLAS)
		Valve._piece(rotor, Valve.WHEEL, Vector2(310, 935), 48)
		rotor.position = Vector2(0, Land.SINK - 54)
	spray = CPUParticles2D.new()
	spray.position = Vector2(way * 48, -12)
	spray.amount = 52
	spray.lifetime = 0.73
	spray.direction = Vector2.UP if way == 0 else Vector2(way, -0.36)
	spray.spread = 12 if way == 0 else 7
	spray.gravity = Vector2(0, 320)
	spray.initial_velocity_min = 300
	spray.initial_velocity_max = 416
	spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spray.emission_rect_extents = Vector2(55, 3) if way == 0 else Vector2(4, 7)
	spray.scale_amount_min = 2
	spray.scale_amount_max = 5
	spray.color_ramp = Gradient.new()
	spray.color_ramp.colors = PackedColorArray([Color("#51dfff"), Color("#edffff"), Color("#abf3ff00")])
	add_child(spray)
	GameManager.story_flag_changed.connect(_refresh)
	_refresh()


func _refresh(_flag := "", _value := false) -> void:
	var open := GameManager.has_story_flag("upper_weir")
	if not feed.is_empty():
		open = GameManager.has_story_flag(feed)
	elif way != 0:
		open = GameManager.has_story_flag("pump_float") and GameManager.has_story_flag("check_valve") == (way > 0)
	set_physics_process(open)
	water.set_shader_parameter("pressure", 1.0 if open else 0.0)
	rotor.modulate = Color.WHITE if open else Color("#687788")
	spray.emitting = open


func _physics_process(dt: float) -> void:
	if not is_instance_valid(rider):
		return
	var near := absf(rider.global_position.x - global_position.x) < 1080
	spray.emitting = near
	if not near:
		return
	rotor.rotation += dt * (1.9 if way == 0 else way * 3.5)
	if way == 0:
		water.set_shader_parameter("phase", rotor.rotation * 3.0)
	if rider._is_dead or rider.is_traversing_depth() or rider._hurt_control_timer > 0 \
			or rider._stagger_timer > 0 or rider._brake_held or Input.is_action_pressed("brake"):
		return
	var steer := Input.get_axis("move_left", "move_right")
	if way == 0:
		# Only amplify a fresh push off this bed. Never catch a passing ski,
		# a cut jump, or a second jump coming down from the lever.
		if steer <= 0 or not Input.is_action_pressed("jump") or rider.is_on_floor() \
				or rider.velocity.x < 0 or rider.velocity.y > rider.jump_force or rider._double_jump_used:
			return
		var launch: Vector2 = rider._wind_foot
		if not launch.is_finite() or absf(launch.x - global_position.x) > 85:
			return
		var foot := to_local(launch) + position
		if absf(foot.y - Land.foot(bed, foot.x).y) > 2:
			return
		rider._wind_foot = Vector2.INF
		rider.velocity.y = rider.jump_force * 1.28
		rider.velocity.x = maxf(340, rider.velocity.x)
		rotor.rotation += PI * 0.30
		return
	if not rider.is_on_floor() or steer * way <= 0 or rider.velocity.x * way <= 0:
		return
	var sole := to_local(rider.global_position) + position + Vector2.DOWN * 24
	if sole.x < bed[0].x or sole.x > bed[-1].x or absf(sole.y - Land.foot(bed, sole.x).y) > 3:
		return
	var carry := minf(610.0, rider.trail_speed())
	if absf(rider.velocity.x) < carry:
		rider.velocity.x = move_toward(rider.velocity.x, way * carry, 1580.0 * dt)
