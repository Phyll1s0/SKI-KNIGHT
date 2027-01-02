extends Node2D

# The frame is a view through the same pass. The negative is a pose
# in the game's sprite sheets, never a desktop screenshot.
const Page := preload("res://assets/generated/foregrounds/solstice_camera.png")
const Hills := preload("res://scripts/patrol/SnowPrints.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Mentor := preload("res://scripts/systems/HomewardMentor.gd")
const Print := preload("res://scripts/effects/SkiPrint.gd")
const Skis := Print.Skis
const Plate := Rect2(4, 2, 1244, 727)
const WINDOW := Rect2(-417, -502, 835, 346)
const GOLD := Color("#ffda8a")
const FROST := Color("#a9f8ff")
const LENS := Vector2(0,-100)
var _sky: Texture2D
var _stock: Texture2D
var _last: Dictionary
var _lit := [false, false]
var _glint := 0.0
var _focus := 0.0
var _exposing := false
var _age := 0.0


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sky = Hills.panorama({"id":"moon_eye", "sky":"alpenglow.webp"})


func develop(print: Dictionary, flash := false) -> void:
	_last = print
	_stock = null if print.is_empty() else load(Print.Rider.DAWN if print.dawn else Print.Rider.FROST)
	_glint = 1.0 if flash else 0.0
	queue_redraw()


func tick(dt: float, near: bool, shutter: float, lights: Array) -> void:
	_lit = lights
	_exposing = shutter > 0
	_focus = shutter if _exposing else move_toward(_focus, 0.7 if near else 0.15, dt * 3.1)
	_age = fposmod(_age + dt * 3.8, TAU)
	_glint = maxf(0, _glint - dt * 2.9)
	queue_redraw()


func _draw() -> void:
	# Look back across the same ridge as the moon chamber. Pull the
	# plate wider after the strap is let out to admit the second skier.
	var double: bool = _last.get("friend", false)
	var blank := _last.is_empty()
	var size := _sky.get_size()
	var area := Vector2(size.y * WINDOW.size.aspect(), size.y)
	area *= 0.98 if double or blank else 0.80
	var start := (size - area) * Vector2(0.94, 0.18)
	draw_set_transform(Vector2.ZERO, 0, Vector2(-1, 1))
	draw_texture_rect_region(_sky, WINDOW, Rect2(start, area), Color("#98aee0") if blank else Color("#ffefdb"))
	draw_set_transform(Vector2.ZERO)
	var trail := PackedVector2Array([Vector2(-417,-210), Vector2(-237,-226), Vector2(-42,-228),
			Vector2(199,-217), Vector2(418,-222), Vector2(418,-156), Vector2(-417,-156)])
	draw_polygon(trail, PackedColorArray([Color("#ffdccc"),Color.WHITE,Color.WHITE,Color("#fff2e6"),
			Color("#c5dcff"),Color("#638dd8"),Color("#8fa9e8")]))
	if blank:
		draw_rect(WINDOW, Color("#26396185"))
		for i in 2:
			var p := Vector2(-172 + i * 346, -324)
			Glow.glow(self, p, Vector2(167, 199), Color(FROST, 0.32 if _lit[i] else 0.09))
	else:
		var way := -1.0 if _last.left else 1.0
		var side := way if _last.cut else -way
		if double:
			_track(-144 * side)
			_shadow(-side)
		var boot := Vector2(142 * side if double else 0.0, -274 if _last.air else -223)
		_track(boot.x)
		_skier(boot, way)
		draw_rect(WINDOW, Color("#ffd18419"))
	draw_texture_rect_region(Page, Rect2(Vector2(-631,-710), Plate.size), Plate)
	var light := 0.41 + 0.17 * sin(_age)
	for i in 2:
		var shine := 0.79 if _lit[i] else 0.22
		if _exposing:
			shine += smoothstep(0.1 + i * 0.42, 0.45 + i * 0.42, _focus)
		var point := Vector2(-480 if i == 0 else 480,-284)
		Glow.glow(self, point, Vector2.ONE * 138, Color(GOLD if _lit[i] else FROST, shine))
	Glow.glow(self, LENS, Vector2.ONE * (194 + _focus * 82), Color(FROST, _focus * (light + 0.36)))
	if _exposing:
		draw_arc(LENS, 69, -PI * 0.5, TAU * _focus - PI * 0.5, 54, GOLD, 5.0, true)
	if _glint > 0:
		draw_rect(WINDOW.grow(-15), Color("#fff9df", 0.85 * _glint))
		Glow.glow(self, LENS, Vector2(540,361), Color(Color.WHITE, _glint))


func _track(x: float) -> void:
	var light := 0.105 if _last.air else 0.24
	for i in 2:
		var line := Vector2(x, -221 + i * 4)
		draw_set_transform(line, -0.022, Vector2(1.0, 0.048))
		draw_circle(Vector2.ZERO, 104 - 15 * i, Color("#494589", light * (1 - i * 0.57)), true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _skier(boot: Vector2, way: float) -> void:
	var frame: int = _last.frame
	var size := _stock.get_size() / Vector2(12, 7)
	var origin := Vector2(frame % 12, floori(frame / 12.0)) * size
	var zoom := 0.91 if _last.air or _last.cut else 1.04
	draw_set_transform(boot, -0.04 * way, Vector2(way, 1) * zoom)
	Skis.paint_print(self, frame)
	draw_texture_rect_region(_stock, Rect2(Vector2(-size.x * 0.5, -Skis.CONTACT_ROW), size), Rect2(origin, size))
	if _last.cut:
		Print.glint(self, frame, 0.93)
	draw_set_transform(Vector2.ZERO)


func _shadow(side: float) -> void:
	# Only the outline in the old glass. No summit reveal or new actor.
	var pose := Mentor.Pose.LEAP if _last.air else Mentor.Pose.SMILE
	var sheet := Mentor.RUN if _last.air else Mentor.PASS
	var cut: Rect2 = Mentor.CUTS[pose]
	var offset: Vector2 = cut.position - Mentor.HEELS[pose]
	var zoom := 0.45 if _last.air else 0.34
	var boot := Vector2(144 * side, -274 if _last.air else -221)
	var mirror := Vector2(-side, 1)
	for near in [false, true]:
		var mount := Vector2(Mentor.STANCE[pose] * zoom * (1 if near else -1), -3.5)
		draw_set_transform(boot + mirror * mount, 0.0, mirror * 0.88)
		Skis.paint_ski(self, Vector2.ZERO, near, -0.11 if _last.air and not near else 0.0)
	draw_set_transform(boot, 0.0, mirror * zoom)
	draw_texture_rect_region(sheet, Rect2(offset, cut.size), cut, Color("#594e84bf"))
	draw_set_transform(Vector2.ZERO)
