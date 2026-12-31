extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Jets := preload("res://scripts/patrol/WaterSteps.gd")
const WEST := Gifts.WEST
const EAST := Gifts.EAST

var _rider: CharacterBody2D
var _water: Patch
var _flag: String
var _bank: PackedVector2Array
var _ring: Sprite2D
var _hinted := false


static func lay(room: Dictionary) -> void:
	if room.has("raceway"):
		return
	var rails: Array[PackedVector2Array] = []
	match room.id:
		"signal_hill":
			# A short safe landing on the way home, away from the sentry.
			rails.append(Land.shelf_at(room, Span.ICE, [
				1270,813, 1460,763, 1740,693, 1950,661, 2150,658, 2320,660]))
		"clock_cut":
			# Leave the centre of the bridge by either bank. The two
			# outlying pools feed different halves of the main sluice.
			rails.append(Land.shelf_at(room, Span.ICEBOW, [
				7050,946, 7420,849, 7730,794, 7890,788, 8090,788]))
			rails.append(Land.shelf_at(room, Span.FRINGE, [
				18360,788, 18620,787, 18890,782, 19130,801, 19610,885]))
		"head_gate":
			# Return west after opening the inlet. Miss the seam and land
			# on the old flag course, clear of the sentry and both doors.
			rails.append(Land.shelf_at(room, Span.ICEBOW, [
				7870,805, 8450,703, 8820,635, 9180,640, 9480,702, 9650,703]))
			rails.append(Land.shelf_at(room, Span.ICE, [
				9820,724, 10070,724, 10400,748, 10800,821, 11200,839]))
		_:
			return
	room.raceway = rails
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for bed in rails:
		views.append(bed[bed.size() / 2] + Vector2.UP * 76)
	room.vistas = views


static func dress(wing) -> void:
	if wing.route.id == "signal_hill":
		var practice := Patch.place(wing, wing.rider, wing.ground, 2565, 500, Patch.SLUSH)
		_moor(wing, practice, -1, "", wing.route.raceway[0])
		return
	if not wing.route.has("raceway"):
		return
	var rails: Array = wing.route.raceway
	if wing.route.id == "head_gate":
		Jets.mount(wing, rails[1], 10950, -1, EAST)
		Jets.mount(wing, rails[0], 9490, -1, WEST)
		return
	for pair in [[8274, -1, WEST, 0], [18175, 1, EAST, 1]]:
		var at := Land.foot(wing.ground, pair[0])
		for water: Patch in wing.rider.snow_patches:
			if water.kind == Patch.SLUSH and water.touches(wing.to_global(at)):
				_moor(wing, water, pair[1], pair[2], rails[pair[3]])
				break


static func _moor(wing, pool: Patch, way: int, key: String, bed: PackedVector2Array) -> void:
	var link := new()
	link._rider = wing.rider
	link._water = pool
	link._flag = key
	link._bank = bed
	link.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(link)
	var x := pool.position.x - way * pool.half_width * 0.56
	link._ring = Goods.at(link, Goods.BUOY, Land.foot(wing.ground, x), 71, -1)
	link._ring.flip_h = way < 0
	if not key.is_empty():
		var wheel := bed[-1].x - 223 if way < 0 else bed[0].x + 223
		Jets.mount(wing, bed, wheel, way, key)
	GameManager.story_flag_changed.connect(link._refresh)
	link._refresh()


func _refresh(_key := "", _value := false) -> void:
	if _flag.is_empty():
		_water.engaged = GameManager.has_story_flag(Gifts.FLOAT_RING.service)
		_water.visible = _water.engaged
	_ring.visible = _water.engaged
	_water.moored_ring = Gifts.earned(Gifts.FLOAT_RING)
	_ring.modulate = Color.WHITE if _water.moored_ring else Color("#8198a7")


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.aboard_balloon \
			or _rider.is_traversing_depth() or SceneManager.is_world_input_blocked() \
			or _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if not _hinted and _water.moored_ring and absf(foot.x - _ring.position.x) < 600 \
			and absf(foot.y - _ring.position.y) < 145 and not GameManager.has_story_flag(_flag):
		_hinted = true
		_hint("滑过融水时起跳。偏心桥的水轮也靠这一跳。" if _flag.is_empty() else "从融水上起跳，落到水轮的冰台。", "浮圈 · 踏水")
	# The rider keeps the takeoff through its first landing tick only.
	# Interrupts and passage resets discard it even on the same slope.
	if _flag.is_empty() or GameManager.has_story_flag(_flag) or not _rider.is_on_floor() \
			or _rider._parcel_moves.water_takeoff != _water.get_instance_id():
		return
	if foot.x < _bank[0].x or foot.x > _bank[-1].x or absf(foot.y - Land.foot(_bank, foot.x).y) > 8:
		return
	GameManager.set_story_flag(_flag)
	SoundManager.play_pipe(1 if _flag == WEST else 3)
	var other := EAST if _flag == WEST else WEST
	if GameManager.has_story_flag(other):
		_hint("两只轮都转了。上游沉闸的高处有一道回水。", "偏心桥")
	else:
		_hint("另一只水轮在桥东。" if other == EAST else "另一只水轮在桥西。", "偏心桥")
	SaveSystem.save()


func _hint(line: String, title: String) -> void:
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(line, title)
