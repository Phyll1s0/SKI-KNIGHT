extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Firn := preload("res://scripts/systems/Firn.gd")
const Slate := preload("res://scripts/systems/WindwardSlate.gd")
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
const PLATE := preload("res://assets/generated/terrain/snow_lips.webp")
const BEAK := Rect2(24, 818, 719, 145)
const ROOT := Vector2(185, 847)
const SEAM := [ROOT, Vector2(169, 858), Vector2(158, 874), Vector2(127, 887),
		Vector2(103, 908), Vector2(75, 921), Vector2(44, 946)]
const BEND_TIME := 0.60
const BEND_ANGLE := 0.16
const RESET_TIME := 1.6

enum Phase { REST, BENDING, DOWN }

var phase := Phase.REST
var _rider: CharacterBody2D
var _wing: Node2D
var _arm := StaticBody2D.new()
var _edge := CollisionShape2D.new()
var _seam := Line2D.new()
var _way: float
var _span: float
var _age := 0.0
var _riding_down := false
var _sheltered := false


static func build(wing: Node2D) -> void:
	if not wing.route.has("cornice"):
		return
	var bank: PackedVector2Array = wing.route.cornice.shoulder
	var reach: float = wing.route.cornice.reach
	var lip := new()
	lip.name = "Cornice"
	lip._wing = wing
	lip._rider = wing.rider
	lip._way = signf(reach)
	lip._span = absf(reach)
	lip.position = bank[-1 if reach > 0 else 0]
	wing.add_child(lip)
	if wing.route.id == "blue_rise":
		# Keep the plume on the solid side. The old flag-pair jump and
		# the powder in the lee have their own, independent contacts.
		wing._takeoff(bank, lip.position.x - 116, 1.0)
		var flag := Pennant.new()
		flag.position = Land.foot(wing.ground, 11535)
		flag.z_index = -1
		wing.add_child(flag)
		flag.guide(1.0, 0.0, 2.0)


func _ready() -> void:
	# Read the sole after move_and_slide, including at the instant of release.
	process_physics_priority = 1
	_rider.landed.connect(_landed)
	var blade := RectangleShape2D.new()
	blade.size = Vector2(_span, 12)
	_edge.shape = blade
	_edge.position = Vector2(_way * _span * 0.5, 6)
	_edge.one_way_collision = true
	_edge.one_way_collision_margin = 3.5
	_arm.add_child(_edge)
	_arm.draw.connect(_draw_cap)
	add_child(_arm)
	z_index = -2
	_paint()


func _draw_cap() -> void:
	# The painted crust dips in the middle. Fill behind it up to the
	# actual ski edge, stopping just shy of the curled tip.
	var tip := _way * (_span - 6)
	var line := PackedVector2Array([Vector2(minf(tip, 0), 0), Vector2(maxf(tip, 0), 0)])
	Firn.crest(_arm, line, 24, Color.WHITE, true)


func _paint() -> void:
	# Split the plate along its painted fracture, leaving the heel embedded
	# in the bank. The whole outboard piece follows the one-way surface.
	var scale_px := _span / (BEAK.end.x - ROOT.x - 6)
	for piece in [self, _arm]:
		var x := BEAK.position.x if piece == self else BEAK.end.x
		var cut := PackedVector2Array([Vector2(ROOT.x, BEAK.position.y)])
		cut.append_array(PackedVector2Array(SEAM))
		cut.append_array(PackedVector2Array([Vector2(SEAM[-1].x, BEAK.end.y),
				Vector2(x, BEAK.end.y), Vector2(x, BEAK.position.y)]))
		var snow := Polygon2D.new()
		snow.texture = PLATE
		snow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		snow.uv = cut
		snow.polygon = cut
		snow.offset = -ROOT
		snow.scale = Vector2(_way, 1) * scale_px
		piece.add_child(snow)
	for point in SEAM:
		_seam.add_point((point - ROOT) * Vector2(_way, 1) * scale_px)
	_seam.width = 2.0
	_seam.antialiased = true
	_seam.default_color = Color("#182840")
	_seam.z_index = 1
	_seam.modulate.a = 0
	add_child(_seam)
	var stone := Slate.bed(_wing, _wing.ground, position.x + _way * 32, Slate.NEEDLE,
			112, _way < 0)
	stone.self_modulate = Color("#8291ac")
	Slate.bed(_wing, _wing.ground, position.x + _way * (_span - 26), Slate.STRATA,
			148, _way > 0)


func _seam_contrast(gap: Vector2) -> float:
	if gap.y > 0 or gap.length_squared() > 360.0 * 360.0:
		return 0.0
	var slot := EquipmentManager.Slot.GOGGLES
	if not EquipmentManager.has_equipment(slot):
		return 0.0
	var radius := 160.0 + 100.0 * EquipmentManager.refit_rank(slot)
	if gap.length() > radius or not get_viewport_rect().has_point(get_global_transform_with_canvas().origin):
		return 0.0
	var ray := PhysicsRayQueryParameters2D.create(_rider.global_position, global_position + Vector2.UP * 3,
			1, [_rider.get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return 0.0
	return smoothstep(0.0, 42.0, radius - gap.length())


func _bearing() -> bool:
	if _edge.disabled or not _rider.is_on_floor():
		return false
	var foot := _arm.to_local(_rider.global_position + Vector2.DOWN * 24)
	return foot.x * _way > 0 and foot.x * _way <= _span and absf(foot.y) < 2.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_rider):
		return
	var gap := to_local(_rider.global_position)
	var active: bool = not _rider._is_dead and not _rider.is_traversing_depth()
	_seam.modulate.a = _seam_contrast(gap) if active else 0.0
	if phase != Phase.REST:
		_age += delta
	match phase:
		Phase.REST:
			if active and _bearing() and absf(_rider.get_position_delta().x) > 0.01:
				_load_lip()
		Phase.BENDING:
			var flex := minf(1.0, _age / BEND_TIME)
			if flex >= 1.0:
				_riding_down = active and not _sheltered and _bearing()
				_edge.disabled = true
				phase = Phase.DOWN
				_age = 0
				SoundManager.play_landing_snow(0.78)
			_arm.rotation = _way * BEND_ANGLE * flex * lerpf(0.4, 1.0, flex)
		Phase.DOWN:
			if not active or _rider.is_on_floor() or _rider.velocity.y < 0:
				_riding_down = false
			var drop := minf(1.0, _age / 0.31)
			_arm.rotation = _way * (BEND_ANGLE + 0.18 * drop)
			_arm.position.y = 58.0 * drop * drop
			_arm.modulate.a = 1.0 - smoothstep(0.12, 1.0, drop)
			# Never restore inside a boot passing up from the low road.
			if _age >= RESET_TIME and (absf(gap.y) > 36 or gap.x * _way < -15 or gap.x * _way > _span + 15):
				_arm.transform = Transform2D.IDENTITY
				_arm.modulate.a = 1.0
				_edge.disabled = false
				_riding_down = false
				phase = Phase.REST


func _load_lip() -> void:
	phase = Phase.BENDING
	_age = 0.0
	_record("")


func _landed(_descent: float) -> void:
	if _rider._is_dead or _rider.is_traversing_depth():
		return
	if phase == Phase.REST and _bearing():
		_load_lip()
	elif _riding_down:
		_riding_down = false
		var foot := _wing.to_local(_rider.global_position) + Vector2.DOWN * 24
		var along := (foot.x - position.x) * _way
		if along >= 0 and along <= _span and absf(Land.foot(_wing.ground, foot.x).y - foot.y) < 3:
			_sheltered = true
			_record("shelter")


func _record(event: String) -> void:
	if StoryLogManager.has_method("record_terrain"):
		StoryLogManager.call("record_terrain", "cornice", _wing.route.name, event)
