extends Node2D

# Bundles from the returned prescription. Keep them separate from the
# postman's three satchels so either delivery can reach the same red sled first.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const STOPS := {
	"fir_line": {"hill":"苍松口", "bag":8900, "rails":[
		[8120,793, 8520,763, 8810,728, 9050,727, 9500,800, 9850,835]]},
	"forage": {"hill":"曲木围场", "bag":22750, "rails":[
		[19228,902, 19710,860, 20150,858, 20690,810, 20940,772, 21095,769],
		[21220,758, 21500,743, 21850,720, 22075,660, 22205,650],
		[22330,637, 22720,612, 23050,627, 23580,736, 24100,815]]},
	"frost_hand": {"hill":"凝霜弯", "bag":15330, "rails":[
		[13370,745, 14050,726, 14790,692, 15115,659, 15395,628],
		[14000,510, 14270,514, 14820,533, 15040,553, 15260,549],
		[14090,398, 14500,384, 14950,396, 15400,398, 15820,450, 16300,607, 16900,769, 17450,842]]},
}

var _rider: CharacterBody2D
var _key: String
var _bag: Sprite2D
var _top: PackedVector2Array
var _glints := PackedVector2Array()
var _clock := 0.0


static func lay(room: Dictionary) -> void:
	if not STOPS.has(room.id) or room.has("dispensary"):
		return
	var rails: Array[PackedVector2Array] = []
	for coords in STOPS[room.id].rails:
		rails.append(Land.shelf_at(room, Span.TIMBER, coords))
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(rails[0][0])
	views.append(Land.foot(rails[-1], STOPS[room.id].bag) + Vector2.UP * 68)
	if room.id == "frost_hand":
		views.append(rails[1][-1])
		views.append(rails[2][0])
	room.vistas = views
	room.dispensary = rails


static func dress(wing) -> void:
	if not wing.route.has("dispensary"):
		return
	var work := new()
	work._key = wing.route.id
	work._rider = wing.rider
	wing.add_child(work)
	work._fit(wing.route.dispensary)


static func next_stop() -> String:
	for key in STOPS:
		if not GameManager.has_story_flag("remedy_" + key):
			return STOPS[key].hill
	return ""


static func errand() -> String:
	if GameManager.has_story_flag(EquipmentManager.PINE_WAX):
		return ""
	for key in STOPS:
		if GameManager.has_story_flag("remedy_" + key):
			var stop := next_stop()
			return "送往白信坡的红橇" if stop.is_empty() else "下一份在" + stop
	return ""


static func waiting() -> bool:
	return not GameManager.has_story_flag(EquipmentManager.PINE_WAX) and next_stop().is_empty()


static func cargo(sled: Node2D, pitch: float) -> void:
	var load_at := Vector2(-60, -38).rotated(pitch)
	Timber.plant(sled, Timber.MEDICINE, load_at, 54, -1).rotation = pitch


static func deliver(sled: Node2D, pitch: float) -> void:
	if not waiting():
		return
	GameManager.set_story_flag(EquipmentManager.PINE_WAX)
	cargo(sled, pitch)
	SoundManager.play_clasp()
	var hud: Node = sled.get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo("药包送到了。跳进松雪，落地能多滑一段。", "双板 · 轻落")


func _fit(rails: Array[PackedVector2Array]) -> void:
	_top = rails[-1]
	# Let the lens pick up loose amber flakes from the approach. Repeat
	# the same glint where the route changes level, never on an empty rack.
	_glints.append(Land.foot(rails[0], rails[0][0].x + 76))
	for i in range(1, rails.size()):
		var lower := rails[i - 1]
		var lip := lower[0].x + 135 if _key == "frost_hand" and i == 2 else lower[-1].x - 135
		_glints.append(Land.foot(lower, lip))
	for i in rails.size():
		var bed := rails[i]
		# Lanterns mark the two turns under the pharmacy. On the paddock
		# the laid track on each bank gives a run-up across the next cut.
		if _key == "forage":
			var x := bed[-1].x - 290 if i < 2 else bed[0].x + 320
			Patch.place(self, _rider, bed, x, 500, Patch.TRACK)
		if i > 0 and _key == "frost_hand":
			var at := bed[-1] if i == 1 else bed[0]
			Timber.plant(self, Timber.LANTERN, at, 80)
	var seat := Land.foot(_top, STOPS[_key].bag)
	Timber.plant(self, Timber.RACK, seat + Vector2(30, 2), 94, -3)
	if GameManager.has_story_flag("remedy_" + _key):
		set_physics_process(false)
		return
	_bag = Timber.plant(self, Timber.MEDICINE, seat, 66, -1)
	Goods.at(_bag, Goods.LETTERS, Vector2(-17, -7) / _bag.scale, 23 / _bag.scale.y, 1)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() \
			or _rider.aboard_balloon or SceneManager.is_world_input_blocked():
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if foot.x < _glints[0].x - 1300 or foot.x > _bag.position.x + 1300:
		return
	_clock += dt
	queue_redraw()
	if not _rider.is_on_floor() or absf(foot.x - _bag.position.x) > 56 \
			or absf(foot.y - Land.foot(_top, foot.x).y) > 8:
		return
	set_physics_process(false)
	GameManager.set_story_flag("remedy_" + _key)
	SoundManager.play_pipe(STOPS.keys().find(_key))
	var tween := create_tween()
	tween.tween_property(_bag, "position:y", _bag.position.y - 48, 0.22).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_bag, "modulate:a", 0.0, 0.22)
	tween.tween_callback(_bag.queue_free)
	var next := next_stop()
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo("把三份药送到白信坡的红橇。" if next.is_empty() else "下一份药在%s的木架上。" % next, "风下的药包")
	SaveSystem.save()


func _draw() -> void:
	if not is_physics_processing() or not is_instance_valid(_bag):
		return
	if EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES):
		for tip in _glints:
			for i in 6:
				var phase := fmod(_clock * 0.49 + i / 6.0, 1.0)
				var at := tip + Vector2(sin(i * 3.7 + phase) * 42, -5 - 84 * phase)
				var size := 3.1 * sin(phase * PI)
				draw_circle(at, size * 3.5, Color(1, 0.56, 0.11, 0.17))
				draw_circle(at, size, Color("#ffe1a1"))
		var center := _bag.position + Vector2.UP * 37
		var glow := 0.5 + 0.5 * sin(_clock * 3.0)
		draw_circle(center, 48 + glow * 7, Color(1, 0.75, 0.24, 0.08 + glow * 0.09))
		for i in 4:
			var t := fmod(_clock * 0.6 + i * 0.25, 1.0)
			var spark := center + Vector2(cos(5 * i + t) * 31, 8 - 68 * t)
			draw_circle(spark, 2.6 * sin(t * PI), Color("#ffebad"))
