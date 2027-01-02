extends Area2D
# WindColumn — 垂直风柱/上升气流，用于高地和顶峰的路线变化

@export var lift_speed: float = -520.0
@export var horizontal_force: float = 0.0
@export var max_horizontal_speed: float = 560.0
@export var jump_entry := false
@export var gather := false
@export var landing_drift := 0.0
@export var column_size := Vector2(120, 280)

var spill := 0.0
var clear_deck := false
var under_tow: Callable
var _throat := Vector2.INF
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
	if gather or (not jump_entry and not is_zero_approx(landing_drift)):
		var sock := preload("res://scripts/systems/SoundingSock.gd").new()
		sock.name = "WindSilk"
		sock.updraft = true
		sock.position = to_local(world_foot) + Vector2.DOWN * 4
		sock.z_index = -1
		add_child(sock)
		return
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

# In a narrow, two-sided chimney the solid banks can catch a shoulder
# just beneath the lip. Centre the rising current between the two real
# edges, then spill onto the chosen side once the skis clear both.
func between(west: Vector2, east: Vector2) -> void:
	_throat = Vector2((west.x + east.x) * 0.5, minf(west.y, east.y))
	# Keep listening for the brake over the mouth, after the skis have
	# cleared the updraft. The extra reach never supplies more lift.
	var lip := CollisionShape2D.new()
	lip.name = "BrakeOverWell"
	var sensor := RectangleShape2D.new()
	sensor.size = Vector2(column_size.x, 96)
	lip.shape = sensor
	lip.position.y = -column_size.y * 0.5 - sensor.size.y * 0.5
	add_child(lip)
	$ColumnVisual.position.y -= 79
	$ColumnVisual.size.y += 79


func _carry(body: CharacterBody2D, dt: float) -> void:
	if body.is_on_floor() or not body.can_take_trail_action():
		_bodies[body] = false
		return
	var side := Input.get_axis("move_left", "move_right")
	var gap := _throat - (body.global_position + Vector2.DOWN * 24)
	# Sliding off an upper bank is a crossing. Let the wind catch the
	# skis at the lip before their first descending frame. A skier
	# already below that lip can still drop through or launch below.
	var gliding := absf(side) < 0.18 and absf(body.velocity.x) > 110.0
	var forward := signf(body.velocity.x) if gliding else side
	var across := gap.y >= -15.0 and gap.y <= 8.0 and body.velocity.x * forward > 20.0
	if Input.is_action_pressed("brake"):
		# The draft cushions a deliberate descent too. Bleed off the
		# last upward thrust before the skier flies out of the column.
		_bodies[body] = false
		body.velocity.y = maxf(body.velocity.y, -42.0)
		body.velocity.x = move_toward(clampf(body.velocity.x, -128, 128),
				clampf(gap.x * 4.5, -128, 128), 2400 * dt)
		body.ease_descent(275, true)
		return
	if to_local(body.global_position + Vector2.DOWN * 24).y < -column_size.y * 0.5:
		_bodies[body] = false
		return
	if not _bodies[body] and body.velocity.y >= 0 and not across:
		body.ease_descent(295)
		return
	_bodies[body] = true
	body.velocity.y = minf(body.velocity.y, lift_speed)
	if gap.y < 4:
		var aim := clampf((gap.x + side * 24) * 8.2, -276, 276)
		body.velocity.x = move_toward(clampf(body.velocity.x, -258, 258), aim, 3270 * dt)
	else:
		var bank := -1 if forward < -0.18 else 1
		body.velocity.x = move_toward(body.velocity.x, 223.0 * bank, 2720 * dt)


func _physics_process(delta: float) -> void:
	for body in _bodies.keys():
		if not is_instance_valid(body):
			_bodies.erase(body)
			continue
		if _throat.is_finite():
			_carry(body, delta)
			continue
		var lift := lift_speed
		if jump_entry:
			# A walkable vent can have an underpass. Start the survey
			# and the cloth at the deck, but wait for both skis above it.
			if clear_deck and to_local(body.global_position + Vector2.DOWN * 24).y > column_size.y * 0.5:
				_bodies[body] = false
				continue
			# Reeling into a shaft is not a fresh jump into the wind.
			if under_tow.is_valid() and under_tow.call(body):
				_bodies[body] = false
				continue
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
			if gather:
				# Gather a running jump at the foot of a broad shaft. Leaning
				# shifts the rider across the current. At the top, release
				# the skis early enough to steer onto either bank.
				var left := to_local(body.global_position).y + column_size.y * 0.5
				if left > 46.0:
					var lean := Input.get_axis("move_left", "move_right")
					var goal := global_position.x + column_size.x * 0.22 * lean
					var drift := clampf((goal - body.global_position.x) * 6.0, -215.0, 215.0)
					body.velocity.x = move_toward(clampf(body.velocity.x, -165.0, 165.0), drift, 4100.0 * delta)
			elif is_zero_approx(landing_drift) and is_zero_approx(Input.get_axis("move_left","move_right")):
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
