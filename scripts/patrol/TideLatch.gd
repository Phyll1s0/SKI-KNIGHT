extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Carrier := preload("res://scripts/patrol/TideBalance.gd").Carrier
const Ferry := preload("res://scripts/patrol/FrozenFerryArt.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Jets := preload("res://scripts/patrol/WaterSteps.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const INLET := Gifts.INLET
const OUTLET := Gifts.OUTLET
const LOW := Vector2(14130, 918)
const CREST := Vector2(14076, 732)
const HALF := 144.0

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _latch: Vector2
var _ice := Node2D.new()
var _float: Carrier
var _stream: Polygon2D
var _gate: Sprite2D
var _wheel: Sprite2D
var _stamp: String
var _lift := 0.0
var _hold := 0.0
var _hinted := false


static func lay(room: Dictionary) -> void:
	if room.has("tide_bank"):
		return
	match room.id:
		"narrows":
			# Cut above the downhill flags. The old ferry and its mooring
			# at the other end of this room keep their independent state.
			room.tide_bank = Land.shelf_at(room, Span.ICEBOW, [
				8470,735, 8740,695, 9020,704, 9320,732, 9610,721,
				9830,688, 10200,685, 10460,690, 10630,741, 10970,834])
		"high_tide":
			# Miss the outbound jump and meet an ice lip above the water.
			Land.shelf_at(room, Span.ICE, [13510,852, 13660,829, 13953,842])
			Land.shelf_at(room, Span.ICE, [14286,853, 14465,846, 14680,866])
			room.tide_bank = Land.shelf_at(room, Span.ICEBOW, [
				11630,747, 11910,667, 12120,628, 12690,624, 13080,597,
				13410,590, 13640,603, 13830,640, 14078,652])
		_:
			return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(Land.foot(room.tide_bank, 10070 if room.id == "narrows" else 12430) + Vector2.UP * 90)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("tide_bank"):
		return
	var rig := new()
	rig._rider = wing.rider
	rig._bed = wing.route.tide_bank
	rig._stamp = INLET if wing.route.id == "narrows" else OUTLET
	rig.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(rig)
	rig._install(wing)


func _install(wing) -> void:
	var dock := _stamp == INLET
	var x := 10070 if dock else 12430
	_latch = Land.foot(_bed, x) + Vector2.UP * 32
	# Lay a run-up for a helmet charge. It also works as a safe landing
	# from a short jump off the rising floe.
	Patch.place(self, _rider, _bed, 9300 if dock else 13200, 1250, Patch.TRACK)
	_gate = Goods.at(self, Goods.SLUICE, _latch + Vector2.DOWN * 32, 114, -4)
	_wheel = Goods.at(self, Goods.GEAR, _latch + Vector2.UP * 40, 44, -3)
	_wheel.offset = Vector2.ZERO
	add_child(_ice)
	_ice.position = _latch
	_ice.z_index = -1
	for side in [-1, 1]:
		var block := Ferry.piece(_ice, Ferry.FLOE, Vector2(side * 14, 4), 33, 0, Vector2.ONE * 0.5)
		block.rotation = side * 1.07
	_ice.visible = not GameManager.has_story_flag(_stamp)
	_gate.modulate = Color("#9dbdd5") if _ice.visible else Color.WHITE
	if dock:
		# The far release brings a westbound current back under the first quay.
		Jets.mount(wing, wing.route.fold.runs[1], 6600, -1, OUTLET)
		return
	Jets.mount(wing, wing.route.sections[1].bridge.slice(3), 6930, 1, INLET)
	_stream = Polygon2D.new()
	_stream.z_index = -4
	_stream.texture = Jets.Drive.ATLAS
	var sheet := _stream.texture.get_size()
	_stream.uv = PackedVector2Array([Vector2.ZERO, Vector2(sheet.x, 0), sheet, Vector2(0, sheet.y)])
	var cascade := ShaderMaterial.new()
	cascade.shader = preload("res://scripts/effects/TideColumn.gdshader")
	_stream.material = cascade
	_stream.hide()
	add_child(_stream)
	_float = Carrier.new()
	_float.position = LOW
	_float.travel = PackedVector2Array([LOW, CREST])
	_float.z_index = -2
	Crossing.install_deck(_float, PackedVector2Array([Vector2.LEFT * HALF, Vector2.RIGHT * HALF]))
	wing.add_child(_float)
	Ferry.piece(_float, Ferry.FLOE, Vector2.ZERO, 125, 0, Vector2(0.5, 0.15))
	Goods.at(_float, Goods.BUOY, Vector2(98, -1), 60, -1)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var riding: bool = not _rider._is_dead and not _rider.is_traversing_depth() \
			and not _rider.aboard_balloon and not SceneManager.is_world_input_blocked()
	if _float:
		_lift_ice(dt, foot, riding)
	if absf(foot.x - _latch.x) > 860:
		return
	if not _ice.visible:
		_wheel.rotation += dt * 1.8
		return
	if not riding or _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		return
	var gap := _latch.x - foot.x
	var charge: bool = EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET) \
			and _rider.is_on_floor() and not _rider._brake_held \
			and absf(foot.y - Land.foot(_bed, foot.x).y) < 10 \
			and absf(gap) <= _rider.helmet_collision_forward_range \
			and _rider.velocity.x * signf(gap) >= _rider.collision_speed_threshold
	if charge or Blade.cut_reaches(_rider, to_global(_latch)):
		_release_gate()
	elif not _hinted and absf(gap) < 230 and absf(foot.y - _latch.y) < 60 and absf(_rider.velocity.x) < 110:
		_hinted = true
		_tell("戴雪盔加速撞开冰闩，或贴近挥剑。")


func _release_gate() -> void:
	_ice.hide()
	_gate.modulate = Color.WHITE
	Ferry.splinters(self, _latch, 129)
	SoundManager.play_ice_crack()
	GameManager.set_story_flag(_stamp)
	_tell("满潮口的浮冰松动了。站上去，等水涨。" if _stamp == INLET else "水送回了冻浦码头。回去时试试船上的水道。")
	SaveSystem.save()


func _lift_ice(dt: float, foot: Vector2, riding: bool) -> void:
	if _lift <= 0 and absf(foot.x - LOW.x) > 1450:
		return
	var gap := foot - _float.position
	var aboard := riding and _rider.is_on_floor() and absf(gap.x) <= HALF + 7 and absf(gap.y) < 12
	if not GameManager.has_story_flag(INLET):
		if aboard and not _hinted and _rider._brake_held:
			_hinted = true
			_tell("浮冰冻住了。去冻浦码头，看看双旗之间的冰闩。")
		return
	# The tide waits under the skis. The brief hold at the lip lets a
	# jumping rider turn back, then an empty floe drains for the next try.
	if aboard:
		_hold = 1.12
	else:
		_hold = move_toward(_hold, 0, dt)
	var before := _lift
	_lift = move_toward(_lift, 1 if _hold > 0 else 0, dt * 0.69)
	if _lift == before:
		return
	_float.position = LOW.lerp(CREST, smoothstep(0, 1, _lift))
	_stream.visible = _lift > 0.0
	_stream.modulate.a = _lift
	_stream.polygon = PackedVector2Array([
		_float.position + Vector2(-105, 38), _float.position + Vector2(105, 38),
		LOW + Vector2(132, 98), LOW + Vector2(-132, 98)])


func _tell(message: String) -> void:
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(message, "两岸水闸")
