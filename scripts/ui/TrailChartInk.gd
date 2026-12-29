extends RefCounted

const PROFILE := preload("res://scripts/ui/ProfileInk.gd")
const Terrain := preload("res://scripts/ui/TerrainSurvey.gd")
const TRAM_HALF_WIDTH := 17.0
const SYMBOLS := preload("res://assets/sprites/ui/trail_chart_symbols.svg")
const CELLS := {"savepoint":0,"portal":1,"supply":2,"shop":3,"repair":4,"cache":5,"shortcut":6,"equipment":7,"skill":8,"story":9,"lock":10}
const INK := Color("#b9e9df")
const FADED := Color("#adc8cf")
const PAPER := Color("#222930")
const CABLE := Color("#f0bf75")
const HERO := preload("res://assets/generated/foregrounds/atlas_ski_knight.webp")
const SITES := preload("res://assets/generated/foregrounds/atlas_encounters.webp")
const EMBLEMS := {
	"shop":Rect2(11,3,127,141), "savepoint":Rect2(165,6,96,138),
	"cave":Rect2(2,148,142,133), "boss":Rect2(148,146,134,140),
}

static func terrain(canvas: Control, survey, offset: Vector2, scale: float, clip: Rect2, scene: String,
		room: String, show_features := true, skier := Vector2.INF) -> Array[PackedVector2Array]:
	var trails := PROFILE.collect(survey,offset,scale,clip,scene)
	var small := clip.size.x < 500.0
	if show_features:
		var margin := clip.grow(scale * 112.0)
		for column: PackedVector2Array in survey.drafts:
			if not margin.has_point(offset + column[0] * scale):
				continue
			var foot: Vector2 = survey.known_launch(scene, column)
			if foot.is_finite():
				_wind(canvas, offset + foot * scale, clip, small, skier)
	# On a long return the full sheet covers several screens of snow.
	# Thin its strokes without shrinking the stamps, wind or pulley.
	PROFILE.snowline(canvas,trails,small or scale < PROFILE.FINE_SCALE)
	if show_features:
		for path: PackedVector2Array in survey.known_winches(scene, room):
			_winch(canvas, Transform2D(0, Vector2.ONE * scale, 0, offset) * path, clip, small)
	return trails


# A pulley and two strands distinguish the shaft from the snow. Never
# pin a moving deck to the window edge when it has left the view.
static func _winch(canvas: Control, path: PackedVector2Array, clip: Rect2, small: bool) -> void:
	var low := path[0]
	var high := path[1]
	var unit := 0.70 if small else 1.25
	var steep := absf(low.y - high.y) > 1.5 * absf(low.x - high.x)
	var width := (11.5 if steep else TRAM_HALF_WIDTH) * unit
	if steep:
		_shaft(canvas, low, high, clip, unit)
	else:
		_tram(canvas, path, clip, unit)
	if path.size() < 3 or not clip.grow(-width - 3.0 * unit).has_point(path[2]):
		return
	var deck := path[2]
	var side := Vector2.RIGHT * width
	canvas.draw_line(deck - side, deck + side, PAPER, 6.3 * unit, true)
	canvas.draw_line(deck - side, deck + side, CABLE, 3.4 * unit, true)
	for post in [deck - side, deck + side]:
		canvas.draw_line(post, post + Vector2.UP * 6 * unit, CABLE, 2.5 * unit, true)


static func _shaft(canvas: Control, low: Vector2, high: Vector2, clip: Rect2, unit: float) -> void:
	var span := Terrain.clip_interval(high, low, clip.grow(-4.0 * unit))
	if span.x >= span.y:
		return
	var start := high.lerp(low, span.x)
	var finish := high.lerp(low, span.y)
	if start.distance_to(finish) < 10 * unit:
		return
	var direction := (low - high).normalized()
	for sign_x: float in [-1.0, 1.0]:
		var side := direction.orthogonal() * sign_x * 2.3 * unit
		canvas.draw_line(start + side, finish + side, PAPER, 3.1 * unit, true)
		canvas.draw_line(start + side, finish + side, Color(CABLE, 0.82), 1.25 * unit, true)
	var axle := high + direction * 5.5 * unit
	if clip.grow(-5.0 * unit).has_point(axle):
		canvas.draw_circle(axle, 4.8 * unit, PAPER, true, -1, true)
		canvas.draw_circle(axle, 3.3 * unit, CABLE, false, 1.6 * unit, true)


# Suspend the deck below a thin rope. A sloping crossing must not read
# as a continuous strip of skiable snow between the two stations.
static func _tram(canvas: Control, path: PackedVector2Array, clip: Rect2, unit: float) -> void:
	# Leave space for the fixed-size portrait even at the closest stop.
	var rise := Vector2.UP * 50.0 * unit
	var a := path[0] + rise
	var b := path[1] + rise
	var inner := clip.grow(-3.0 * unit)
	var span := Terrain.clip_interval(a, b, inner)
	if span.x < span.y:
		var left := a.lerp(b, span.x)
		var right := a.lerp(b, span.y)
		canvas.draw_line(left, right, PAPER, 3.8 * unit, true)
		canvas.draw_line(left, right, CABLE, 1.3 * unit, true)
	for index in path.size():
		var stop := path[index]
		if index < 2 and path.size() == 3 and stop.distance_to(path[2]) < 8 * unit:
			continue
		var hook := stop + rise
		if not inner.has_point(hook) or not inner.has_point(stop):
			continue
		if index == 2:
			if not inner.grow(-TRAM_HALF_WIDTH * unit).has_point(stop):
				continue
			# One hanger and a roller leave the rider's outline clear.
			canvas.draw_line(stop, hook, Color(CABLE, 0.84), 2.0 * unit, true)
			canvas.draw_circle(hook, 5.0 * unit, PAPER, true, -1, true)
			canvas.draw_circle(hook, 3.5 * unit, CABLE, false, 1.8 * unit, true)
		else:
			canvas.draw_line(stop, hook, Color(CABLE, 0.75), 1.8 * unit, true)
			canvas.draw_circle(hook, 3.0 * unit, CABLE, true, -1, true)


# Keep both wisps readable while the skier is inside the column. Pin
# the displaced symbol to the actual foot, never to an unseen landing.
static func wind_center(foot: Vector2, skier: Vector2, small: bool) -> Vector2:
	var center := foot + Vector2.UP * (13.0 if small else 25.0)
	var gap := 25.0 if small else 42.0
	var distance := center - skier
	if absf(distance.x) < gap and absf(distance.y) < gap:
		center.x = skier.x + (gap if distance.x >= 0 else -gap)
	return center


static func _wind(canvas: Control, foot: Vector2, clip: Rect2, small: bool, skier: Vector2) -> void:
	var unit := 0.78 if small else 1.52
	var center := wind_center(foot, skier, small)
	if not clip.encloses(Rect2(center - Vector2(10, 12) * unit, Vector2(20, 24) * unit)):
		return
	if absf(center.x - foot.x) > 3 and clip.has_point(foot):
		var root := center + Vector2.DOWN * 10 * unit
		canvas.draw_line(foot,root,Color("#99e9f49a"),1.3,true)
		canvas.draw_circle(foot,1.8 * unit,INK,true,-1,true)
	var strokes := [
		PackedVector2Array([Vector2(-4, 9), Vector2(-1, 5), Vector2(-1, 2),
			Vector2(-4, -2), Vector2(-4, -5), Vector2(-1, -9)]),
		PackedVector2Array([Vector2(1, 8), Vector2(5, 4), Vector2(5, 1),
			Vector2(2, -3), Vector2(3, -6)])
	]
	for stroke: PackedVector2Array in strokes:
		for i in stroke.size():
			stroke[i] = center + stroke[i] * unit
		var path := PROFILE.curved(stroke, unit * 3.2)
		canvas.draw_polyline(path, Color("#0c2431ce"), 4.2 * unit, true)
		canvas.draw_polyline(path, Color("#99e9f4e8"), 1.9 * unit, true)
	canvas.draw_circle(center + Vector2(6, -9) * unit, 1.25 * unit, PROFILE.SNOW, true, -1, true)

static func glyph(canvas: Control, kind: String, p: Vector2) -> void:
	var cell: int = CELLS[kind]
	var pigment := INK
	if kind in ["savepoint","supply"]:
		pigment = Color("#91e4c2")
	elif kind in ["shop","cache","repair","shortcut","lock"]:
		pigment = Color("#f0bf75")
	canvas.draw_circle(p,8.8,PAPER,true,-1,true)
	canvas.draw_texture_rect_region(SYMBOLS,Rect2(p-Vector2(9,9),Vector2(18,18)),
		Rect2((cell%5)*24,floori(cell/5.0)*24,24,24),pigment)

static func rider(canvas: Control, p: Vector2, facing: float, magnification := 1.0) -> void:
	var gold := GameManager.has_story_flag("heroine_blonde_skin_unlocked") and GameManager.has_story_flag("heroine_blonde_skin_equipped")
	var body := magnification>1.35
	var clip := Rect2(152 if gold else 15,13,122,122) if body else Rect2(148 if gold else 10,159,129,115)
	var size := Vector2(50,50) if body else Vector2(32,28.5)*magnification
	canvas.draw_set_transform(p,0,Vector2(-1 if facing<0 else 1,1))
	canvas.draw_texture_rect_region(HERO,Rect2(-size*0.5,size),clip)
	canvas.draw_set_transform(Vector2.ZERO)

static func place(canvas: Control, kind: String, at: Vector2, height: float) -> void:
	var crop: Rect2 = EMBLEMS[kind]
	var size := crop.size * (height / maxf(crop.size.x,crop.size.y))
	canvas.draw_texture_rect_region(SITES,Rect2(at-size*0.5,size),crop)


static func frame_rect(prop: Sprite2D) -> Rect2:
	if prop.region_enabled:
		return prop.region_rect
	var frame := prop.texture.get_size() / Vector2(prop.hframes, prop.vframes)
	return Rect2(Vector2(prop.frame_coords) * frame, frame)


static func landmark(canvas: Control, mark: Dictionary, at: Vector2, height: float) -> void:
	if mark.has("grille"):
		const Art := preload("res://scripts/systems/AlpineStructures.gd")
		var grille: Sprite2D = mark.grille
		if not is_instance_valid(grille) or not grille.is_visible_in_tree():
			return
		var size := Vector2(1.4, 1.64) * height
		canvas.draw_texture_rect_region(grille.texture, Rect2(at - size * 0.5, size), Art.LOCK_ARCH)
		size = Vector2(0.82, 1.32) * height
		canvas.draw_texture_rect_region(grille.texture, Rect2(at - size * 0.5 + Vector2.DOWN * height * 0.14, size), frame_rect(grille))
		size = Vector2(0.54, 0.6) * height
		canvas.draw_texture_rect_region(grille.texture, Rect2(at - size * 0.5, size), Art.STAR)
		return
	if not is_instance_valid(mark.get("front")):
		place(canvas, mark.kind, at, height)
		return
	var front: Sprite2D = mark.front
	var crop := frame_rect(front)
	var size := crop.size * (height * 1.24 / crop.size.y)
	canvas.draw_texture_rect_region(front.texture, Rect2(at - size * 0.5, size), crop)
	var fence := front.get_node_or_null("TimberBarrier") as Sprite2D
	if fence and fence.visible and fence.texture:
		var board := Vector2(0.88, 0.58) * height
		var foot := at + Vector2.DOWN * height * 0.32
		canvas.draw_texture_rect_region(fence.texture, Rect2(foot - board * 0.5, board), frame_rect(fence))
	elif mark.has("socket"):
		var pin: AtlasTexture = mark.socket
		var fit := pin.region.size * (height * 0.72 / pin.region.size.y)
		var center := at + Vector2.DOWN * height * 0.12
		canvas.draw_texture_rect_region(pin.atlas, Rect2(center - fit * 0.5, fit), pin.region)
