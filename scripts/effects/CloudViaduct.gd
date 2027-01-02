extends Node2D

# The east cirque flight looks down on a lower spur of the mail line.
# This train has no platforms, targets, stamps or influence on the basket.
const Stock := preload("res://scripts/effects/PostalWagon.gd")
const Flock := preload("res://scripts/effects/PostFlock.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const BRIDGE := preload("res://assets/generated/foregrounds/cloud_viaduct.png")
const CARS := [Stock.ENGINE, Stock.POST, Stock.BAGGAGE, Stock.POST, Stock.BAGGAGE]
const SIZE := 0.295
const TUNNEL := 505.0

var _bridge := Sprite2D.new()
var _train := Node2D.new()
var _birds: Flock
var _clock := 0.0
var _dawn := 0.0


func _ready() -> void:
	name = "CloudViaduct"
	z_index = -13
	hide()
	_bridge.texture = BRIDGE
	_bridge.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bridge.offset = Vector2(0, -11)
	_bridge.scale = Vector2.ONE * 0.62
	var air := ShaderMaterial.new()
	air.shader = preload("res://scripts/effects/ColdAir.gdshader")
	air.set_shader_parameter("cell", Vector4(0, 0, 1, 1))
	air.set_shader_parameter("mist", Color("5874a3", 0.39))
	_bridge.material = air
	add_child(_bridge)
	_train.scale = Vector2.ONE * SIZE
	_train.modulate = Color("cad5f2")
	add_child(_train)
	_train.draw.connect(_couple)
	for i in CARS.size():
		var stock := Stock.new()
		stock.position = Vector2(i * Stock.COUPLING, -Stock.CLEARANCE[CARS[i]])
		_train.add_child(stock)
		stock.mount(CARS[i], -1)
		if CARS[i] == Stock.ENGINE:
			# The proxy hills shift with the camera. Keep the plume in that
			# frame too, so it never paints a trail underneath the bridge.
			stock._driving._steam.local_coords = true
	_birds = Flock.perch(self, 6)
	_birds.z_index = 1


func _couple() -> void:
	_train.draw_line(Vector2(21, -23), Vector2(Stock.COUPLING * (CARS.size() - 1), -23), Color("#524139"), 8, true)


static func has_wing() -> bool:
	return GameManager.has_story_flag("post_ice_reply") or GameManager.has_story_flag("viaduct_mail_delivered") \
			or GameManager.has_story_flag("rail_letter")


func follow(camera: Camera2D, basket: Vector2, t: float, returning: bool, dt: float) -> void:
	var fade := smoothstep(0.05, 0.23, t) * (1.0 - smoothstep(0.75, 0.95, t))
	visible = fade > 0.001
	if not visible:
		return
	var eye := camera.get_screen_center_position()
	var way := -1.0 if returning else 1.0
	var across := 1.0 - t if returning else t
	var span := smoothstep(0.08, 0.89, across)
	var rail := Vector2((8440.0 - eye.x) * 0.29, 151.0 - (eye.y + 565.0) * 0.132)
	global_position = eye + rail
	modulate.a = fade
	_clock += dt
	_dawn = smoothstep(0.24, 0.67, across)
	_bridge.material.set_shader_parameter("firelight", _dawn)
	# Keep the whole consist between the two painted tunnel mouths.
	var tail := Stock.COUPLING * (CARS.size() - 1) * SIZE
	_train.position.x = lerpf(TUNNEL - tail, -TUNNEL, span)
	for wagon in _train.get_children():
		wagon.turn(_train.position.x / SIZE, sin(span * PI))
	_birds.visible = has_wing()
	if _birds.visible:
		var fly := smoothstep(0.24, 0.79, t)
		var roof := _train.position + Vector2(69, -37)
		var target := to_local(basket) + Vector2(way * (118 + 380 * fly), -42)
		var bird := roof.lerp(target, fly) + Vector2.UP * 128 * sin(PI * fly)
		_birds.scale = Vector2(way, 1) * lerpf(0.26, 0.94, fly)
		_birds.modulate.a = smoothstep(0.19, 0.34, t)
		_birds.wheel(dt, bird, smoothstep(0.22, 0.48, t), -0.48 + fly * 0.61)
	queue_redraw()


func _draw() -> void:
	Glow.glow(self, Vector2(18, -136), Vector2(668, 313), Color(1, 0.62, 0.45, 0.12 + 0.24 * _dawn))
	for i in 7:
		var wind := fposmod(_clock * (10.0 + 4 * i) + 421.0 * i, 1510.0) - 755.0
		Glow.glow(self, Vector2(wind, 107 + 18 * sin(i * 11.0)), Vector2(314, 67 + i * 9),
				Color(0.82, 0.87, 0.98, 0.22))
