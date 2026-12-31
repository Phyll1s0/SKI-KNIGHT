extends Node2D

# The wake marks the jump, not a trampoline: a rider can brake, cross below
# or turn around without being ejected into the next room.
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Silk := preload("res://scripts/systems/CoursePennant.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Landing := preload("res://scripts/patrol/WindLanding.gd")
enum { SPRING, VENT, SAIL, MILL }
var rider: CharacterBody2D
var way := 1.0
var kind: int
var lip_only := false
var _clock := 0.0
var _spray: CPUParticles2D
var _plume: Sprite2D
var _flag: Silk
var _wheel: Sprite2D
var _caught := false
var _bank: PackedVector2Array


static func fit(parent: Node2D, player: CharacterBody2D, bed: PackedVector2Array, x: float,
		event: int, direction := 1.0, lay_ice := true) -> Node2D:
	var wake := new()
	wake.rider = player
	wake.position = Land.foot(bed, x)
	if event == MILL:
		wake.position.y = maxf(Land.foot(bed, x - 29.0).y, Land.foot(bed, x + 29.0).y)
	wake.kind = event
	wake.way = direction
	wake._bank = bed
	wake.z_index = -1
	parent.add_child(wake)
	if event == SPRING and lay_ice:
		Patch.place(parent, player, bed, x - 198.0 * direction, 630.0, Patch.ICE)
	return wake


func _draw() -> void:
	if kind != SPRING or _bank.is_empty():
		return
	var cut := preload("res://scripts/patrol/SnowCut.gd")
	# The curl is downwind and the grass lies against its long back. Anchor
	# both ends to the actual shelf so a short step never grows a false ramp.
	var span := minf(264.0 if lip_only else 234.0, _bank[-1].x - _bank[0].x)
	var center := clampf(position.x - way * span * 0.34,
			_bank[0].x + span * 0.5, _bank[-1].x - span * 0.5) - position.x
	var variant := int(position.x / 67.0) & 1
	if lip_only:
		cut.bank(self, _bank, center, cut.WIND[variant], span, way, cut.MARGINS)
	else:
		cut.bank(self, _bank, center, cut.BACKS[variant], span, way)
		cut.crest(self, _bank, center - span * 0.21 * way, 4 + variant, span * 0.54, way)


func _ready() -> void:
	if kind == SPRING:
		process_physics_priority = rider.process_physics_priority + 1
	_clock = fposmod(position.x / 315.0, 3.2)
	_spray = CPUParticles2D.new()
	_spray.emitting = false
	_spray.amount = 24 if kind != SAIL else 36
	_spray.lifetime = 0.64 if kind != VENT else 0.82
	_spray.direction = Vector2(way, -0.22) if kind == SAIL else Vector2(0, -1)
	_spray.spread = 7.0 if kind == SAIL else 15.0
	_spray.gravity = Vector2(0, 72)
	_spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_spray.emission_rect_extents = Vector2(65, 55) if kind == SAIL else Vector2(42, 4)
	_spray.position.y = -78 if kind == SAIL else -9
	_spray.initial_velocity_min = 245.0 if kind != SPRING else 48.0
	_spray.initial_velocity_max = 390.0 if kind != SPRING else 115.0
	_spray.scale_amount_min = 1.5
	_spray.scale_amount_max = 3.8 if kind != VENT else 6.0
	_spray.color_ramp = Gradient.new()
	_spray.color_ramp.colors = PackedColorArray([Color("#cff9ffee"), Color("#eefaff99"), Color("#91deff00")])
	add_child(_spray)
	if kind == MILL:
		var tower := Goods.at(self, Goods.SAIL, Vector2(0, 5), 86)
		tower.modulate = Color("#b1c6dc")
		_wheel = tower.get_node("Rotor")
		_spray.direction = Vector2(way, -0.15)
		_spray.spread = 9
		_spray.position = Vector2(way * 26, -72)
		_spray.emission_rect_extents = Vector2(6, 26)
	elif kind == SAIL:
		_flag = Silk.new()
		_flag.scale = Vector2(way * 2.3, 1.7)
		add_child(_flag)
	elif kind == VENT:
		var lip := Goods.at(self, Goods.SLUICE, Vector2(0, 12), 54)
		lip.flip_h = way > 0
		lip.modulate = Color("#9bdbe1")
		_plume = Sprite2D.new()
		_plume.texture = preload("res://assets/generated/effects/brake_spray_effect.png")
		_plume.flip_h = way < 0
		_plume.position = Vector2(18 * way, -8)
		_plume.offset = Vector2(-99 * way, -78)
		_plume.visible = false
		add_child(_plume)


# A tethered fan is still visible, but its spray and push start together.
# The signal belongs to this hillside and disconnects on a room change.
func drive_from(flag: String) -> void:
	GameManager.story_flag_changed.connect(_set_drive.bind(flag))
	_set_drive(flag, GameManager.has_story_flag(flag), flag)


func _set_drive(flag: String, active: bool, circuit: String) -> void:
	if flag != circuit:
		return
	set_physics_process(active)
	_wheel.get_parent().modulate = Color.WHITE if active else Color("#8490a2")
	if not active:
		_spray.emitting = false


func mark_takeoff() -> void:
	lip_only = true
	# Blown snow follows the lift, never the rider's predicted arc.
	_spray.direction = Vector2(way * 0.68, -1)
	_spray.spread = 19
	_spray.initial_velocity_min = 94.0
	_spray.initial_velocity_max = 189.0
	_spray.amount = 42
	_spray.position = Vector2(-24 * way, -4)
	_spray.emission_rect_extents = Vector2(49, 4)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(rider):
		return
	var gap := rider.global_position - global_position
	if absf(gap.x) > 950 or absf(gap.y) > 680:
		_spray.emitting = false
		if _plume:
			_plume.hide()
		_caught = false
		return
	_clock = fposmod(_clock + delta, 3.2)
	const FLOW := 1.72
	var active := kind != VENT or _clock < FLOW
	_spray.emitting = active and (kind != SPRING or TrailOptions.values.snow)
	if _plume:
		# Residual snow can drift on after the lift stops. Fade the water
		# itself on the same clock that gives the skier an impulse.
		var head := smoothstep(0.0, 0.18, _clock) * smoothstep(0.0, 0.33, FLOW - _clock)
		_plume.visible = active
		_plume.rotation = (1.12 + sin(_clock * 18.0) * 0.06) * way
		_plume.scale = Vector2.ONE * (0.13 + head * (0.31 + 0.035 * sin(_clock * 25.0)))
		_plume.modulate = Color(0.59, 0.92, 1.0, 0.86 * head)
	var disabled: bool = rider._is_dead or rider.is_traversing_depth() or rider._hurt_control_timer > 0
	if kind == MILL:
		var turning := not disabled and gap.y > -190 and gap.y < 36 and tailwind(rider, gap, way, delta, true)
		_wheel.rotation += way * (3.1 if turning else 0.95) * delta
		return
	if disabled:
		return
	if kind == SAIL:
		var billow := tailwind(rider, gap, way, delta, true)
		_flag.guide(1.0 if billow else 0.0, 0.4, 2.0)
		return
	if absf(gap.x) > 155 or rider.is_on_floor():
		_caught = false
	if _caught or not active or rider.is_on_floor() or Input.is_action_pressed("brake"):
		return
	if absf(gap.x) > 116 or gap.y < -152 or gap.y > 28:
		return
	if kind == SPRING:
		if not _launched_here():
			return
		rider._wind_foot = Vector2.INF
		rider.velocity.y = minf(rider.velocity.y, rider._wind_launch.y * 1.09)
		rider.trail_imprint.take_wind(rider)
		rider.velocity.x = way * minf(rider.trail_speed(), absf(rider.velocity.x) + 65)
		if EquipmentManager.reading_range() > 0:
			var gleam := Landing.new()
			gleam.rider = rider
			add_child(gleam)
	elif Input.is_action_pressed("jump"):
		rider.velocity.y = minf(rider.velocity.y, rider.jump_force * 1.14)
	else:
		return
	_caught = true


func _launched_here() -> bool:
	var foot: Vector2 = rider._wind_foot
	if not foot.is_finite() or rider._double_jump_used or rider._stagger_timer > 0:
		return false
	if rider._wind_launch.x * way < 155 or rider.velocity.x * way < 155 or rider.velocity.y > -105:
		return false
	# Test the bearing surface at takeoff, not the skier's height in flight.
	var at := to_local(foot) + position
	if at.x < _bank[0].x or at.x > _bank[-1].x or absf(at.y - Land.foot(_bank, at.x).y) > 2.0:
		return false
	# A low road may gain a one-way roof after a bridge is lowered.
	var roof := PhysicsRayQueryParameters2D.create(foot + Vector2.UP * 3, foot + Vector2.UP * 320,
			1, [rider.get_rid()])
	roof.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(roof).is_empty()


static func tailwind(player: CharacterBody2D, gap: Vector2, direction: float, delta: float, on_snow := false) -> bool:
	var along := gap.x * direction
	var caught := along < 405 and along > -116 and gap.y < 64 and player.velocity.x * direction > 65
	if caught and (on_snow or not player.is_on_floor()) and not Input.is_action_pressed("brake") \
			and Input.get_axis("move_left", "move_right") * direction > 0:
		var speed := minf(player.trail_speed(), 540.0) if on_snow else 460.0
		player.velocity.x = move_toward(player.velocity.x, direction * maxf(speed, absf(player.velocity.x)), 610.0 * delta)
		return true
	return false
