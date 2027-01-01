extends StaticBody2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const GLASS := preload("res://assets/generated/terrain/glacier_cracked_surface.png")
const Chimes := preload("res://scripts/effects/WaterChimes.gd")
const HEARTH := 14636.0
const QUENCH := 0.76
const REACH := 196.0

var banks: Array
var channel := PackedVector2Array()
var rider: CharacterBody2D
var _faces: Array[CollisionShape2D]
var _ice: Patch
var _glow: PointLight2D
var _water: PackedVector2Array
var _fire := 0.0
var _chimes: Chimes
var _cold := 0.0
var _load := 0.0
var _solid := Vector2i.ZERO


static func lay(room: Dictionary) -> void:
	if room.chapter != 4:
		return
	match room.id:
		"vesper_dam":
			room.pool_banks = [
				Land.shelf_at(room, Span.FOUNDRY, [3200,882, 3350,856, 3480,852, 3570,850]),
				Land.shelf_at(room, Span.FOUNDRY, [4180,800, 4370,807, 4550,784])]
		"bell_water":
			room.pool_banks = [
				Land.shelf_at(room, Span.FOUNDRY, [13510,901, 13730,898, 13870,916, 13990,930]),
				Land.shelf_at(room, Span.FOUNDRY, [14960,948, 15095,955, 15285,999])]
		_:
			return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(room.pool_banks[0][-1])
	views.append(room.pool_banks[1][0])
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("pool_banks"):
		return
	var pool := new()
	pool.name = "AfterimagePool"
	pool.rider = wing.rider
	pool.process_physics_priority = wing.rider.process_physics_priority + 1
	pool.banks = wing.route.pool_banks
	pool._water = wing.ground
	pool.z_index = -1
	wing.add_child(pool)
	pool._cast(wing)


func _cast(wing) -> void:
	var west: Vector2 = banks[0][-1]
	var east: Vector2 = banks[1][0]
	var knots := PackedVector2Array([west, Vector2(3800,832), Vector2(4050,797), east])
	if wing.route.id == "bell_water":
		_fire = HEARTH
		knots = PackedVector2Array([west, Vector2(14200,925), Vector2(_fire,970), east])
		var bowl := Goods.at(self, Goods.FIRE, Land.foot(_water, _fire) + Vector2.DOWN * 5, 62, -2)
		wing.lamps.append(bowl)
		_chimes = Chimes.new()
		_chimes.z_index = -2
		_chimes.position = Vector2(HEARTH, 970)
		add_child(_chimes)
		var tones := preload("res://scripts/patrol/SpillChain.gd").TONES
		_chimes.hang(bowl, [GameManager.has_story_flag(tones[0]), GameManager.has_story_flag(tones[1])])
		Lamp.spill(self, bowl.position + Vector2.UP * 40, Vector2(225,155), Lamp.AMBER, 0.62)
	var bed := PackedVector2Array([west])
	Land.append_grade(bed, knots)
	var count := ceili((east.x - west.x) / 54.0)
	for i in count + 1:
		channel.append(Land.foot(bed, lerpf(west.x, east.x, float(i) / count)))
	# Overlap the one-way faces by a ski tip: two exactly abutting ends
	# can lift the trailing runner off a downhill joint for several ticks.
	for i in count:
		var along := channel[i + 1] - channel[i]
		var face := CollisionShape2D.new()
		var slab := RectangleShape2D.new()
		slab.size = Vector2(along.length() + 6, 12)
		face.shape = slab
		face.rotation = along.angle()
		face.position = channel[i] + along * 0.5 + Vector2.DOWN.rotated(face.rotation) * 6
		face.one_way_collision = true
		face.one_way_collision_margin = 4
		face.disabled = true
		add_child(face)
		_faces.append(face)
	_ice = Patch.place(self, rider, channel, (west.x + east.x) * 0.5, east.x - west.x, Patch.ICE, true)
	_ice.engaged = false
	_ice.hide() # The reflected and frozen faces share the skin below.
	for lip: Vector2 in [west, east]:
		var pump := Sprite2D.new()
		pump.texture = Span.WORKSHOP
		pump.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pump.region_enabled = true
		pump.region_rect = Rect2(799, 356, 668, 297)
		pump.z_index = -3
		var side := 1 if lip == west else -1
		var depth := 90.0
		for step in [60, 120, 185]:
			depth = maxf(depth, Land.foot(_water, lip.x - side * step).y - lip.y + 12)
		pump.position = lip + Vector2.DOWN * (depth * 0.5 - 5)
		pump.offset = Vector2(-321, 0)
		pump.scale = Vector2(0.30 * side, depth / 280.0)
		pump.modulate = Color("#9eb7d0")
		add_child(pump)
		wing.lamps.append(pump)
		Lamp.spill(self, lip + Vector2.DOWN * 15, Vector2(137,118), Lamp.BLUE, 0.45)
	_glow = Lamp.spill(self, west, Vector2(310,170), Lamp.BLUE, 0.53, -5, -1)
	_glow.hide()
	wing.lamps.append(_glow)
	material = ShaderMaterial.new()
	material.shader = preload("res://scripts/patrol/AfterimagePool.gdshader")
	material.set_shader_parameter("hearth", _fire)
	queue_redraw()


# The faces overlap to keep the skis grounded. Trace their shared knots
# so the overlap cannot appear as a second ledge in the survey.
func survey_crossing(paper, id: String) -> void:
	for i in _faces.size():
		paper.add_ice_span(id, _faces[i], to_global(channel[i]), to_global(channel[i + 1]))


func _physics_process(dt: float) -> void:
	if not is_instance_valid(rider):
		return
	var foot := to_local(rider.global_position) + Vector2.DOWN * 24
	var left := channel[0].x
	var right := channel[-1].x
	var near := foot.x > left - 155 and foot.x < right + 155
	if not near and _cold == 0:
		if _chimes:
			_chimes.quench(false, dt)
		return
	# Only a loaded copper lip can start the backflow. A jump through the
	# reflection, or the wet road directly underneath, never creates a floor.
	var on_bank := foot.x <= left or foot.x >= right
	var bed: PackedVector2Array = banks[0 if foot.x <= left else 1] if on_bank else channel
	var borne: bool = near and rider.is_on_floor() and not rider._is_dead and not rider.is_traversing_depth() \
			and (on_bank or _ice.touches(rider.global_position + Vector2.DOWN * 24)) \
			and absf(Land.foot(bed, foot.x).y - foot.y) < 7.0
	# The two bells let the skier hold an existing crust with the
	# brake. Reaching up from the water must never create new ice.
	var holding := false
	if _chimes:
		holding = _chimes.paired and borne and absf(foot.x - _fire) <= 103 \
				and rider._brake_held and rider.can_take_trail_action()
		# The fresh crust bites the edges. A parallel skier needs room
		# to stop in the hot span without having learned carving yet.
		if holding and absf(Input.get_axis("move_left", "move_right")) < 0.25:
			rider.velocity.x = move_toward(rider.velocity.x, 0.0, 4120.0 * dt)
		_chimes.quench(holding, dt)
		material.set_shader_parameter("hearth", 0.0 if holding else _fire)
	if borne:
		if foot.x == _load and _cold == QUENCH and absf(_load - _fire) > 103:
			return
		_load = foot.x
	# No cold water wells up through the hot rib between the clock's two pools.
	# Carry the crust across on momentum; braking here melts it under the skis.
	if borne and (holding or absf(_load - _fire) > 103):
		_cold = QUENCH
	elif _cold > 0:
		_cold = maxf(0, _cold - dt * (1.0 if borne else 2.0))
	else:
		return
	var step := (right - left) / _faces.size()
	var a := maxi(0, floori((_load - REACH - left) / step))
	var b := mini(_faces.size(), ceili((_load + REACH - left) / step))
	var span := Vector2i(a, b) if _cold > 0 else Vector2i.ZERO
	if span != _solid:
		for i in _faces.size():
			_faces[i].disabled = i < span.x or i >= span.y
		_solid = span
		_ice.engaged = _cold > 0
		_ice.position = Land.foot(channel, left + (a + b) * step * 0.5)
		_ice.half_width = (b - a) * step * 0.5
		_glow.visible = _ice.engaged
	_glow.position = Land.foot(channel, clampf(_load, left, right))
	_glow.color = Lamp.AMBER.lerp(Lamp.BLUE, smoothstep(0.0, 0.55, _cold / QUENCH))
	material.set_shader_parameter("flow", Vector4(channel[a].x, channel[b].x, _load, _cold / QUENCH))


func _draw() -> void:
	# UV stores the two surveyed heights, so every crest in the water is
	# the upside-down, foreshortened imprint of an actual collision face.
	var prev := Vector2.ZERO
	var low := Vector2.ZERO
	var uv := Vector2.ZERO
	for p in channel:
		var mark := Vector2(p.y, Land.foot(_water, p.x).y)
		var high := p + Vector2.UP * 6
		var base := Vector2(p.x, mark.y + (mark.y - p.y) * 0.5 + 10)
		if p.x > channel[0].x:
			draw_colored_polygon(PackedVector2Array([prev, high, base, low]), Color.WHITE,
					PackedVector2Array([uv, mark, mark, uv]), GLASS)
		prev = high
		low = base
		uv = mark
