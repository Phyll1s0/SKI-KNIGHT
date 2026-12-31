extends Node2D

# Three home lights descend from the release at the pass to the broken arch.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const POSTS := [1880, 2920, 3760]

var _rider: CharacterBody2D
var _lights: Array[Sprite2D] = []
var _kite: Sprite2D
var _high: PackedVector2Array
var _lit := 0
var _last := -INF
var _took_crest := false


static func lay(room: Dictionary) -> void:
	if room.id != "kite_run":
		return
	# The lee of the crest drops over 400 px. Catch a short jump on the
	# first roof. A kite can clear its shoulder and settle on the ridge.
	room.lean_to = Land.shelf_at(room, Span.TIMBER, [
		2170,491, 2360,543, 2580,619, 2780,663, 2950,704, 3210,755, 3450,787,
	])
	room.kite_ridge = Land.shelf_at(room, Span.LATTICE, [
		2600,511, 2750,540, 2880,568, 3120,598, 3370,656, 3550,694, 3780,726, 4080,781,
	])
	room.vistas = PackedVector2Array([Land.foot(room.kite_ridge, POSTS[1]),
		Land.foot(room.kite_ridge, POSTS[2])])


static func dress(wing) -> void:
	if wing.route.id != "kite_run":
		return
	var line := new()
	line.name = "KiteHome"
	line._rider = wing.rider
	line._high = wing.route.kite_ridge
	wing.add_child(line)
	for x in POSTS:
		var bed: PackedVector2Array = wing.ground if x == POSTS[0] else line._high
		var at := Land.foot(bed, x)
		var lamp := Timber.plant(line, Timber.LANTERN, at + Vector2.DOWN * 6, 126, -3)
		lamp.modulate = Color("#707a91")
		Lamp.spill(lamp, Vector2(32, -268), Vector2(247, 190), Lamp.AMBER, 0)
		line._lights.append(lamp)
	line._kite = Goods.at(line, Goods.FLIER, Vector2.ZERO, 87, -2)
	line._guide(0.0)


func _guide(x: float) -> void:
	var a := _lights[0].position
	var b := _lights[1].position
	var c := _lights[2].position
	var t := smoothstep(a.x - 460, c.x, x)
	var p := a.lerp(b, 2.0 * t) if t < 0.5 else b.lerp(c, 2.0 * t - 1.0)
	_kite.position = p + Vector2(136, -153 - 33 * sin(3.0 * PI * t))
	_kite.rotation = 0.14 + 0.24 * sin(TAU * t)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() or _rider.aboard_balloon:
		return
	var boots := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(boots.x - _last) > 120.0:
		_took_crest = false
	_last = boots.x
	if _lit < POSTS.size():
		_guide(boots.x)
		while _lit < POSTS.size() and boots.x >= POSTS[_lit] - 380:
			var post := _lights[_lit]
			post.modulate = Color(1.48, 1.18, 0.78)
			post.get_node("ReflectedLight").energy = 0.84
			if boots.x < POSTS[_lit]:
				SoundManager.play_pipe(_lit + 1)
			_lit += 1
		if _lit == POSTS.size():
			var flight := _kite.create_tween().set_trans(Tween.TRANS_SINE)
			flight.tween_property(_kite, "position", _kite.position + Vector2(680, -360), 1.7)
			flight.parallel().tween_property(_kite, "modulate:a", 0.0, 0.7).set_delay(0.9)
	if boots.x < _high[0].x or boots.x > _high[-1].x:
		_took_crest = false
		return
	if not _rider.is_on_floor():
		return
	if absf(Land.foot(_high, boots.x).y - boots.y) > 8:
		_took_crest = false
		return
	if boots.x <= POSTS[1] + 225:
		_took_crest = true
	elif _took_crest and boots.x >= POSTS[2]:
		_took_crest = false
		_rider.warm_runners()
		SoundManager.play_home_bell(false)
