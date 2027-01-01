extends Node2D

const Print := preload("res://scripts/effects/SkiPrint.gd")
const Art := preload("res://scripts/effects/DoorLight.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const BOX := Print.BOX
const LAB := Rect2(45, 614, 573, 632)
const PAD := Rect2(652, 767, 566, 383)
const IVORY := Color("#ffeba9")
const BLUE := Color("#87ebff")

var _camera: Sprite2D
var _pad: Sprite2D
var _photos: Array[Print] = []
var _knots := PackedVector2Array()
var _string := PackedVector2Array()
var _cable := PackedVector2Array()
var _flare: Vector2
var _out: Vector2
var _sole: Vector2
var _clock := 0.0
var _pulse := 0.0
var _flash := 0.0
var _near := 0.0
var _raised := 0.0
var _light := 0.0
var _lit := false
var _lab := false


func _pole(ground: PackedVector2Array, origin: Vector2, x: float, top: float) -> void:
	var base := Land.foot(ground, origin.x + x) - origin + Vector2.DOWN * 3
	var pole := Art.piece(self, Art.MAST, base, (base.y - top + 28) * 1.035)
	pole.z_index = -2
	pole.scale.x *= 0.59
	pole.modulate = Color("#b5b2bb")


func _line(west: Vector2, east: Vector2, sag: float) -> void:
	for i in 25:
		var t := i / 24.0
		_string.append(west.lerp(east, t) + Vector2.DOWN * sin(t * PI) * sag)


func plant(room: Dictionary, saved: Dictionary) -> void:
	var at: Vector2 = room.photography
	var base := Land.foot(room.ground, at.x - 261) - at
	_camera = Tray.sprite(self, BOX, 161, base + Vector2.DOWN * 3, Print.SET)
	_out = base + Vector2(-15, -112)
	_flare = base + Vector2(37, -136)
	var left := Land.foot(room.ground, at.x - 26)
	var right := Land.foot(room.ground, at.x + 26)
	_pad = Tray.sprite(self, PAD, 38, (left + right) * 0.5 - at + Vector2.DOWN * 3, Print.SET)
	_pad.rotation = (right - left).angle()
	for i in 20:
		var t := i / 19.0
		var p := Land.foot(room.ground, at.x + lerpf(base.x, 0.0, t)) - at
		_cable.append(p + Vector2.UP * (7 + 18 * pow(1 - t, 6) + 4 * sin(PI * 3 * t)))
	var high := minf(-213, Land.foot(room.ground, at.x - 514).y - at.y - 211)
	_pole(room.ground, at, -548, high)
	_line(Vector2(-548, high), base + Vector2(-45, -119), 9)
	_knots.append(_string[9])
	var photo := Print.new()
	photo.position = _knots[0]
	photo.scale = Vector2.ONE * 0.64
	_photos.append(photo)
	add_child(photo)
	photo.visible = not saved.is_empty()
	if photo.visible:
		photo.develop(room, saved, at.x)


func release_shutter(room: Dictionary, pose: Dictionary, foot: Vector2) -> void:
	_photos[0].develop(room, pose, room.photography.x)
	_photos[0].show()
	_flash = 1.0
	_sole = foot + Vector2.UP * 31


func track(dt: float, foot: Vector2, pressing: bool, remote: bool, lamp: bool) -> void:
	_clock += dt
	_flash = maxf(0.0, _flash - dt * 1.84)
	_near = 1.0 - smoothstep(75.0, 580.0, absf(foot.x))
	_raised = 1.0 if remote else 0.0
	_light = 1.0 if lamp else 0.0
	var photo := _photos[0]
	var t := smoothstep(0.07, 0.89, 1.0 - _flash)
	photo.position = _out.lerp(_knots[0], t) + Vector2.UP * 90 * sin(t * PI)
	photo.rotation = -0.12 + 0.05 * sin(_clock * 2.1) - (1.0 - t) * 0.61
	photo.scale = Vector2.ONE * lerpf(0.06, 0.64, t)
	photo.modulate.a = smoothstep(0, 0.3, t)
	_pad.scale.y = _pad.scale.x * (0.52 if pressing else 1.0 - 0.19 * _flash)
	_camera.rotation = (1.0 - t) * sin(t * 12) * -0.039
	queue_redraw()


func hang(wing, pictures: Dictionary, sites: Dictionary, ready: bool) -> void:
	_lab = true
	_lit = ready
	var at: Vector2 = wing.route.photography
	for side in [-1, 1]:
		_pole(wing.ground, at, side * 439, -347)
	_line(Vector2(-439, -347), Vector2(439, -347), 33)
	var west := Land.foot(wing.ground, at.x - 54)
	var east := Land.foot(wing.ground, at.x + 54)
	var bench := Tray.sprite(self, LAB, 152, (west + east) * 0.5 - at + Vector2.DOWN * 4, Print.SET)
	bench.rotation = (east - west).angle()
	_flare = bench.transform * Vector2(52, -81)
	for i in Album.STOPS.size():
		var id: String = Album.STOPS[i]
		var peg := _string[5 + i * 7]
		_knots.append(peg)
		var photo := Print.new()
		photo.scale = Vector2.ONE * (0.88 if pictures.has(id) else 0.53)
		photo.position = peg
		add_child(photo)
		_photos.append(photo)
		photo.develop(wing.book.routes[id], pictures.get(id, {}), sites[id])


func missing_view(x: float) -> String:
	var nearest := ""
	var distance := INF
	for photo in _photos:
		if photo.exposed():
			continue
		var gap := absf(x - photo.position.x)
		if gap < distance:
			nearest = photo._place
			distance = gap
	return nearest


func warm() -> void:
	_lit = true
	_pulse = 1.0


func sway(dt: float, foot: Vector2) -> void:
	_clock += dt
	_pulse = maxf(0.0, _pulse - dt * 0.55)
	_near = 1.0 - smoothstep(113, 592, absf(foot.x))
	for i in _photos.size():
		var ph := _photos[i]
		var gust := sin(1.78 * _clock + i * 1.6)
		ph.rotation = gust * (0.052 + 0.12 * _pulse)
		if not ph.exposed():
			var look := 1.0 - smoothstep(71.0, 224.0, absf(foot.x - ph.position.x))
			ph.scale = Vector2.ONE * lerpf(0.53, 0.71, look)
			ph.modulate = Color("#b8cce3c2").lerp(Color.WHITE, look)
		else:
			ph.modulate = Color("#b6c7e8").lerp(Color.WHITE, maxf(float(_lit), _near))
	queue_redraw()


func _draw() -> void:
	if _string.is_empty():
		return
	draw_polyline(_string, Color("#322235"), 5, true)
	draw_polyline(_string, Color("#ddb072"), 1.7, true)
	if _lab:
		_visible_prints()
	else:
		_open_lens()


func _visible_prints() -> void:
	Glow.glow(self, _flare, Vector2.ONE * 153, Color("#ff765e", 0.45 + 0.3 * _near))
	for i in _knots.size():
		var p := _knots[i]
		var board := p + Vector2.DOWN * 102
		if _photos[i].exposed():
			Glow.glow(self, board, Vector2(307, 244), Color(IVORY, 0.46 * _near))
			if _pulse > 0.0:
				var light := clampf(_pulse * 1.7 + 0.19 * i - 0.4, 0.0, 1.0)
				for j in 14:
					var t := (1.0 - light) * PI
					var hit := board + Vector2.from_angle(j * TAU / 14.0 + t) * 154 * (1.0 - light)
					draw_circle(hit, 2.8, Color(IVORY, sin(t)))
		else:
			var pane := _photos[i]
			var glint := pane.transform * Vector2(22, 100)
			Glow.glow(self, glint, Vector2.ONE * 66, Color(BLUE, _near * 0.56))


func _open_lens() -> void:
	draw_polyline(_cable, Color("#5c2730"), 5.0, true)
	draw_polyline(_cable, Color("#ed6536"), 2.0, true)
	var focus := _camera.position + Vector2(51, -91)
	var bulb := Vector2(0, -24)
	var power := _near * (0.66 + 0.15 * sin(4.5 * _clock))
	Glow.glow(self, bulb, Vector2(115, 80), Color("#ff783b", power))
	Glow.glow(self, _flare, Vector2.ONE * (64 + 98 * _light), Color(IVORY, _near))
	if _raised > 0:
		for j in 9:
			var t := fposmod(_clock * 0.46 + j * 0.111, 1.0)
			var hit := bulb + Vector2(sin(7.7 * t) * 9, -t * (136 + 58 * _light))
			draw_circle(hit, 2.0, Color(BLUE, sin(PI * t) * power))
	if _flash > 0.4:
		var a := smoothstep(0.4, 0.93, _flash)
		Glow.glow(self, _flare, Vector2.ONE * 245, Color(IVORY, a))
		var rise := (_sole - focus).orthogonal().normalized() * 62
		draw_colored_polygon(PackedVector2Array([focus, _sole - rise, _sole + rise]), Color(IVORY, a * 0.24))
