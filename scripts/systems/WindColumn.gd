extends Area2D
# WindColumn — 垂直风柱/上升气流，用于高地和顶峰的路线变化

@export var lift_speed: float = -520.0
@export var horizontal_force: float = 0.0
@export var max_horizontal_speed: float = 560.0
@export var jump_entry := false
@export var landing_drift := 0.0
@export var column_size := Vector2(120, 280)

var spill := 0.0
var _bodies := {} # Rider -> has already caught this updraft.

func _ready() -> void:
	add_to_group("wind_column")
	if column_size != $CollisionShape2D.shape.size:
		var shaft := RectangleShape2D.new()
		shaft.size = column_size
		$CollisionShape2D.shape = shaft
		$ColumnVisual.size = column_size
		$ColumnVisual.position = -column_size * 0.5
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func mark_launch(world_foot: Vector2) -> void:
	# A hand-placed pennant takes precedence over the terrain pass.
	if has_node("WindSilk"): return
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	# The staff is off-centre on the plate. Bury its shoe in the snow.
	var silk := Art.place(self, "WindSilk", Art.PENNANT, to_local(world_foot) + Vector2(17,9),
		Vector2(86,106), Color.WHITE, -3)
	var gust := ShaderMaterial.new()
	gust.shader = preload("res://scripts/effects/WindSilk.gdshader")
	var rect: Rect2 = silk.region_rect
	gust.set_shader_parameter("silk_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	silk.material = gust

func survey_draft() -> PackedVector2Array:
	var half: float = $CollisionShape2D.shape.size.y * 0.5
	# Report the actual opening. The chimney and vane well have scaled shafts.
	return PackedVector2Array([to_global(Vector2.DOWN * half), to_global(Vector2.UP * half)])

func _physics_process(delta: float) -> void:
	for body in _bodies.keys():
		if not is_instance_valid(body):
			_bodies.erase(body)
			continue
		var lift := lift_speed
		if jump_entry:
			if Input.is_action_pressed("brake"):
				_bodies[body] = false
				body.velocity.y = maxf(body.velocity.y, -120.0)
				continue
			# Releasing jump briefly cuts ascent speed. Only apply the launch
			# threshold on entry, never to a skier already rising in the draft.
			if body.is_on_floor() or body.velocity.y >= 0.0:
				_bodies[body] = false
				continue
			# Above the lip the wind fades. It carries an existing rider,
			# but a jump from the shelf itself must stay an ordinary jump.
			if spill > 0.0 and to_local(body.global_position).y < spill - column_size.y * 0.5:
				if not _bodies[body]:
					continue
				lift *= 0.7
			if not _bodies[body] and body.velocity.y > -280.0:
				continue
			_bodies[body] = true
			if is_zero_approx(landing_drift) and is_zero_approx(Input.get_axis("move_left","move_right")):
				body.velocity.x = move_toward(body.velocity.x, 0.0, 950.0 * delta)
		# An open recovery flue must carry a stationary rider past its lip.
		if landing_drift != 0.0 and is_zero_approx(Input.get_axis("move_left", "move_right")):
			# At the bottom of the first gorge, releasing the stick gives the
			# updraft room to lift a fast skier. Holding a direction skims on.
			if not jump_entry:
				var along := landing_drift
				if body.global_position.y > global_position.y - column_size.y * 0.3:
					var target := global_position.x + landing_drift * 0.2
					var cap := absf(landing_drift)
					along = clampf(3.0 * (target - body.global_position.x), -cap, cap)
				body.velocity.x = move_toward(body.velocity.x, along, 3100.0 * delta)
			elif absf(body.velocity.x) < absf(landing_drift):
				body.velocity.x = move_toward(body.velocity.x, landing_drift, 920.0 * delta)
		body.velocity.y = minf(body.velocity.y, lift)
		if not is_zero_approx(horizontal_force):
			body.velocity.x = clampf(
				body.velocity.x + horizontal_force * delta,
				-max_horizontal_speed,
				max_horizontal_speed
			)

func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D and body.is_in_group("player") and not _bodies.has(body):
		_bodies[body] = false

func _on_body_exited(body: Node) -> void:
	if body is CharacterBody2D:
		_bodies.erase(body)
