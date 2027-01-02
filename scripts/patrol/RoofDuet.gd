extends "res://scripts/systems/InteractionTarget.gd"

# The split arch is one instrument. The same two clappers can be reached
# either with the skis on the bellows or by sword from under the masonry.
# Nothing pulls until the rider jumps for the free loop.
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Wind := preload("res://scripts/patrol/WindInstrument.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Line := preload("res://scripts/patrol/WindTrain.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Silk := preload("res://scripts/systems/CoursePennant.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const FLAGS := ["abbey_west_chime", "abbey_east_chime"]
const SPOOL := 17712
const HALO := Color("#ffbf62")
const HIGH := "向右长跳上桥，踩响风箱"
const CROSS := "向右长跳，越过断口"
const LOW := "挥剑敲响桥下的风钟"
const TAILS := [148.0, 255.0]
const STRIPS := 14
const TAKE := "按住跳跃牵起纸龙"
const RIDE := "按住刹车，收线穿环"
var _arches: Array[PackedVector2Array] = []
var _beds: Array[Vector2] = []
var _bells: Array[Sprite2D] = []
var _presses: Array[Wind] = []
var _ringing := [0.0, 0.0]
var _lit := [false, false]
var _rider: CharacterBody2D
var _reel: Sprite2D
var _line: Line
var _last := Vector2.INF
var _age := 0.0
var _glow := 0.0


static func lay(room: Dictionary) -> void:
	if room.id != "singing_roof" or room.has("roof_line"): return
	var bay: Dictionary = room.sections[5]
	var end: Vector2 = bay.upper.lerp(bay.landing, 0.70)
	room.roof_line = [SPOOL, end + Vector2.UP * 33, 112, 0.52]
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(Vector2((SPOOL + end.x) * 0.5, end.y - 265))
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("roof_line"): return
	var pair := new()
	pair.name = "RoofDuet"
	pair._rider = wing.rider
	pair.position = Land.foot(wing.ground, SPOOL)
	pair.collision_mask = 0
	pair.collision_layer = 0
	pair.z_index = -1
	pair.approach_name = "纸龙线轴"
	var label := Label.new()
	label.name = "PromptLabel"
	label.text = "看线轴"
	pair.add_child(label)
	wing.add_child(pair)


func _ready() -> void:
	process_physics_priority = _rider.process_physics_priority + 1
	var bridge: PackedVector2Array = get_parent().route.sections[4].bridge
	_arches.append(bridge.slice(0, 3))
	_arches.append(bridge.slice(3))
	for i in 2:
		# Hang in the open part of the arch, clear of the stone pier.
		var lip := Land.foot(_arches[i], _arches[i][1].x + (121 if i == 0 else -132))
		var deck: PackedVector2Array = _arches[i]
		for j in deck.size(): deck[j] -= position
		_arches[i] = deck
		_beds.append(Land.foot(get_parent().ground, lip.x) - position)
		var bell := Brass.piece(self, Brass.CHIME, _beds[i] + Vector2.UP * 83, 53, Vector2(0.5, 0.10))
		_bells.append(bell)
		# Set the eastern tread on the runout of the long jump. Its
		# wire still ends at the bell in the open bay below.
		var x := lip.x - position.x + (64 if i == 1 else 0)
		var press: Wind = Wind.fit(self, deck, x, Wind.BELLOWS)
		press.scale = Vector2.ONE * 0.66
		press.z_index = 0
		_presses.append(press)
		_lit[i] = GameManager.has_story_flag(FLAGS[i])
		_show_bell(i)
	_reel = Goods.at(self, Goods.REEL, Vector2(-28, 3), 61)
	_check_rope()


func _powered() -> bool:
	return GameManager.has_story_flag("abbey_veered")


func _check_rope() -> void:
	if _line or not _powered() or not (_lit[0] or _lit[1]): return
	if not (_lit[0] and _lit[1]) and not Line.Gifts.active(Line.Gifts.KITE): return
	_reel.hide()
	_line = Line.rig(get_parent(), get_parent().route.roof_line)
	_line.lower_ring()
	_glow = 1.0


func calls_ahead() -> bool:
	return _line == null


func can_focus() -> bool:
	return is_instance_valid(_rider) and _rider.is_on_floor() and within_reach(_rider, 128)


func note() -> String:
	if not _powered():
		return "先去双向风塔转过风轮，给桥上的风箱送风。"
	if _line:
		return "在线轴旁按住跳跃，乘纸龙到钟顶。\n空中刹车能收线升高，松开跳跃就会落下。"
	var start := "敲响两口风钟，纸龙就能带你上钟顶。"
	if Line.Gifts.active(Line.Gifts.KITE):
		start = "带着牵风，敲响一口风钟就能唤起纸龙。"
	elif _lit[0] or _lit[1]:
		start = "还差左桥一声。" if _lit[1] else "还差右桥一声。"
	return start + "\n滑过桥上的风箱，或在桥下挥剑敲钟。"


# A second route to the same flag rope. The lift stays the ordinary
# approach until the rider has armed the reel and reached its slope.
func guide(sign: Dictionary, preview: bool) -> void:
	if not _powered() or not is_instance_valid(_rider): return
	var dx := _rider.global_position.x - global_position.x
	if _line and _line._held:
		sign.erase("approach")
		sign.erase("boarding")
		sign.action = "jump"
		sign.tip = "按住跳跃飞到旗索。刹车收线穿金环，松开跳跃会落下。"
		if preview: sign.arc = _line.flight()
		return
	if dx < -3400 or dx > 117: return
	var feet := _rider.global_position + Vector2.DOWN * 24
	var local := bearing(feet)
	if local.get("kind") == "bellows":
		sign.erase("approach")
		sign.erase("boarding")
		sign.action = local.action
		sign.tip = local.tip
		if preview and local.action == "jump": sign.arc = _crossing(to_local(feet))
		return
	if not sign.has("approach"): return
	if _line:
		if dx >= -935 and _line._free <= 0 and _rider.is_on_floor():
			sign.approach = global_position
			sign.boarding = approach_name
			sign.action = "jump"
			sign.tip = "在线轴旁按住跳跃，乘纸龙上钟顶。也可以去右边搭升降台。"
			if preview: sign.arc = _line.flight()
		else:
			sign.tip = "向右搭升降台。也可以在线轴旁按住跳跃，乘纸龙上钟顶。"
	elif _lit[0] or _lit[1]:
		sign.tip = "向右搭升降台。想乘纸龙，" + ("还差左桥一声。" if _lit[1] else "还差右桥一声。")
	else:
		sign.tip = "向右搭升降台。也可以敲响桥下的风钟，乘纸龙上钟顶。"


func _crossing(foot: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	var bank := _arches[0]
	var start := Land.foot(bank, maxf(foot.x, bank[-1].x - 142))
	var end := _presses[1].position
	var rise: float = _rider.jump_force * _rider.jump_force / (2.0 * _rider.gravity)
	for i in 21:
		var t := i / 20.0
		path.append(to_global(start.lerp(end, t) + Vector2.UP * 4.0 * rise * t * (1.0 - t)))
	return path


func bearing(boot: Vector2) -> Dictionary:
	var foot := to_local(boot)
	if not _powered() or foot.x < -3390 or foot.x > 487: return {}
	if _line:
		if _line._held: return {}
		return {"at":global_position, "kind":"reel", "title":approach_name, "tip":note().replace("\n", ""), "action":"jump"}
	if GameManager.has_story_flag("wake_bell_moving"): return {}
	var i := 1 if _lit[0] or (not _lit[1] and foot.x > _beds[0].x + 119) else 0
	if _on_deck(i, foot) or (i == 1 and _on_deck(0, foot)):
		var gap := i == 1 and _on_deck(0, foot)
		var tip := "先滑过风箱，再向右长跳越过断口。"
		if Line.Gifts.active(Line.Gifts.KITE):
			tip = "带着牵风，滑过这只风箱就能唤起纸龙。"
		elif i == 1:
			tip = "向右长跳，落在风箱上。" if gap else "滑过风箱，下桥后在线轴旁长跳。"
			if not _lit[0]: tip = "滑过这只风箱，还要回左桥敲钟。"
		return {"at":_presses[i].global_position, "kind":"bellows", "title":"桥上的风箱",
				"tip":tip, "action":"jump" if gap else ""}
	return {"at":to_global(_beds[i]), "kind":"chime", "title":"桥下的风钟",
			"tip":note().replace("\n", ""), "action":"attack"}


func use_focused() -> void:
	if can_focus(): read_aloud(_rider, approach_name, note())


func _ring(i: int) -> void:
	_lit[i] = true
	_ringing[i] = 1.0
	GameManager.set_story_flag(FLAGS[i])
	SoundManager.play_home_bell(_lit[1 - i])
	_check_rope()
	SaveSystem.save()


func _show_bell(i: int) -> void:
	var pulse: float = _ringing[i]
	var bright := 1.0 if _lit[i] else 0.42
	_presses[i].light(bright)
	_presses[i].press(minf(1, pulse * 1.6))
	_bells[i].modulate = Color("#9facb5").lerp(Color.WHITE, bright)
	_bells[i].rotation = sin((1.0 - pulse) * 17.0) * 0.52 * pulse


func _silk(i: int, t: float) -> Vector2:
	var root := _bells[i].position + Vector2.DOWN.rotated(_bells[i].rotation) * 38
	var length: float = TAILS[i] if not _lit[i] else 68.0 + (TAILS[i] - 68) * _ringing[i]
	var x := root.x - length * t
	var edge := Land.foot(get_parent().ground, x + position.x).y - position.y
	var ripple := sin(t * 9.0 - _age * 7.0 + i) * 7.0
	return Vector2(x, lerpf(root.y - 13, edge - 43.0, t) + ripple * t)


func _cut(i: int) -> bool:
	if not _rider._is_attacking: return false
	var at := _bells[i].position + Vector2.DOWN * 38
	if Brass.cut_reaches(_rider, to_global(at), Vector2(23, 25)): return true
	# The visible silk is part of the clapper. Each section follows
	# the snow on its own slope, both for the blade and for drawing.
	for part in STRIPS:
		var knot := _silk(i, (part + 0.5) / STRIPS)
		if Brass.cut_reaches(_rider, to_global(knot), Vector2(11, 10)): return true
	return false


func kit_hint() -> String:
	if not _powered() or not is_instance_valid(_rider): return ""
	var x := to_local(_rider.global_position).x
	if x < -3120 or x > 2180: return ""
	return "牵风　在线轴旁按住跳跃，刹车收线穿金环" if _line else "牵风　敲响一口桥下的风钟，就能唤起纸龙"


func _on_deck(i: int, foot: Vector2) -> bool:
	var rail := _arches[i]
	return _rider.is_on_floor() and foot.x >= rail[0].x - 9 and foot.x <= rail[-1].x + 9 \
			and absf(Land.foot(rail, foot.x).y - foot.y) < 10


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider): return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	if foot.x < -3150 or foot.x > 2800: return
	_age = fposmod(_age + dt, TAU * 20.0)
	_glow = maxf(0, _glow - dt)
	_check_rope()
	for i in 2:
		if not _lit[i] and live and _powered():
			var gap := foot - _beds[i]
			if (absf(foot.x - _presses[i].position.x) < 125 and _on_deck(i, foot)) or _cut(i):
				_ring(i)
			elif absf(gap.x) < clampf(148 + absf(_rider.velocity.x) * 0.52, 253, 495) \
					and absf(foot.y + position.y - Land.foot(get_parent().ground, foot.x + position.x).y) < 48:
				get_parent().world.lesson.fork(self, "attack", LOW)
			elif i == 0 and gap.x > -778 and gap.x < -375 and _rider.is_on_floor() \
					and not _on_deck(0, foot) and _rider.velocity.x >= 0:
				get_parent().world.lesson.fork(self, "jump", HIGH)
		if _ringing[i] > 0:
			_ringing[i] = maxf(0, _ringing[i] - dt)
			_show_bell(i)
	# The first bell rings at the near edge of the bellows. Allow a
	# run-up across it before asking for the second jump.
	if live and _lit[0] and not _lit[1] and foot.x >= _beds[0].x + 14 and _on_deck(0, foot):
		get_parent().world.lesson.fork(self, "jump", CROSS)
	if live and _line:
		if _line._held and not _line._hit and _line._travel < 0.51:
			get_parent().world.lesson.fork(self, "brake", RIDE)
		elif _rider.is_on_floor() and foot.x > -204 - maxf(0, _rider.velocity.x) * 0.19 and foot.x < 110:
			get_parent().world.lesson.fork(self, "jump", TAKE)
	queue_redraw()


func _streamer(i: int) -> void:
	var region := Silk.BLUE if _lit[i] else Silk.RED
	var a := _silk(i, 0.0)
	var tex := Silk.ATLAS.get_size()
	var tint := PackedColorArray([Color.WHITE])
	for part in STRIPS:
		var b := _silk(i, (part + 1.0) / STRIPS)
		var uv := region.position + Vector2.RIGHT * region.size.x * part / STRIPS
		var u := Vector2.RIGHT * region.size.x / STRIPS
		var v := Vector2.DOWN * region.size.y
		var h := Vector2.DOWN * 12
		draw_polygon(PackedVector2Array([a - h, b - h, b + h, a + h]), tint,
				PackedVector2Array([uv / tex, (uv + u) / tex, (uv + u + v) / tex, (uv + v) / tex]), Silk.ATLAS)
		a = b


func _draw() -> void:
	for i in _bells.size():
		var head := _bells[i].position
		var deck := _presses[i].position + Vector2.DOWN * 6
		var pulse: float = _ringing[i]
		var warm := 0.3 + 0.07 * sin(_age * 3.1) if not _lit[i] else 0.58
		var at := head + Vector2.DOWN.rotated(_bells[i].rotation) * 38
		draw_line(deck, head, Color("#36282c"), 4.4, true)
		draw_line(deck, head, Color("#deae71"), 1.8, true)
		_streamer(i)
		Wash.glow(self, at, Vector2(68, 61), Color(HALO, warm + pulse * 0.23))
		Wash.glow(self, deck, Vector2(76, 22), Color(HALO, warm * 0.78))
		if pulse > 0:
			draw_arc(at, 27 + 67 * (1 - pulse), -PI, PI, 52, Color("#ffde8e", pulse * 0.83), 2.6, true)
	if _glow > 0:
		Wash.glow(self, Vector2(0, -87), Vector2(100, 170), Color(HALO, _glow * 0.52))
