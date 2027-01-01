extends Sprite2D

# A rubbing can travel in the journal. The old marker stays in its place.
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const MARKS := {
	"handed_notes": [Rect2(22, 80, 557, 499), 79.0, "看手印", Color("#ffc174")],
	"forge_witness": [Rect2(639, 15, 603, 569), 105.0, "读井规", Color("#ffb55b")],
	"two_poles": [Rect2(56, 636, 502, 593), 114.0, "看星刻", Color("#8bdfff")],
	"star_station": [Rect2(638, 641, 600, 594), 88.0, "读交班条", Color("#ffd088")],
}

var _id: String
var _read := false
var _light: Color
var _clock := 0.0
var _pulse := 0.0
var _near := 0.0
var _art := Sprite2D.new()
var _detail := Node2D.new()


func _ready() -> void:
	var bench := get_parent()
	_id = bench.data.flag
	var piece: Array = MARKS[_id]
	var crop: Rect2 = piece[0]
	_light = piece[3]
	_read = GameManager.has_story_flag(_id)
	_art.texture = load("res://assets/generated/foregrounds/mountain_letters.png")
	_art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.region_rect = crop
	_art.region_enabled = true
	_art.region_filter_clip_enabled = true
	_art.offset.y = -crop.size.y * 0.5
	_art.scale = Vector2.ONE * piece[1] / crop.size.y
	add_child(_art)
	add_child(_detail)
	_detail.draw.connect(_ink)
	var rail: PackedVector2Array = bench.get_parent()._support(bench.position)
	var x: float = bench.position.x
	const Land := preload("res://scripts/patrol/Relief.gd")
	var spread: float = crop.size.x * _art.scale.x * 0.45
	var left := Land.foot(rail, x - spread)
	var right := Land.foot(rail, x + spread)
	rotation = (right - left).angle()
	position.y = (left.y + right.y) * 0.5 - bench.position.y + 4.0
	_art.self_modulate = Color("#a5b4c7") if _read else Color.WHITE


func mark(read: bool) -> void:
	if read and not _read:
		_pulse = 1.0
	_read = read


func _process(dt: float) -> void:
	var rider: Node2D = get_parent().rider
	if not is_instance_valid(rider):
		return
	var gap := global_position.distance_to(rider.global_position)
	if gap > 830.0:
		_pulse = 0.0
		return
	_clock += dt
	_near = 1.0 - smoothstep(92.0, 400.0, gap)
	_pulse = maxf(0.0, _pulse - dt * 0.87)
	var dim := (1.0 - _pulse) if _read else 0.0
	_art.self_modulate = Color.WHITE.lerp(Color("#a5b4c7"), dim)
	_detail.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if _read and _pulse <= 0.0:
		return
	var brightness := 0.16 + _near * (0.15 + 0.05 * sin(_clock * 3)) + _pulse * 0.32
	Glow.glow(self, Vector2(0, -38), Vector2(97, 84), Color(_light, brightness))


func _ink() -> void:
	var light := 0.4 + 0.6 * _near
	var flare := sin(PI * _pulse)
	match _id:
		"handed_notes":
			for x in [-14, 16]:
				Glow.glow(_detail, Vector2(x, -47), Vector2(20, 29), Color(_light, flare * 0.89))
		"forge_witness":
			# The empty chair in the regulations is also visible from afar.
			var brown := Color("#75452f", 0.86)
			_detail.draw_polyline(PackedVector2Array([Vector2(-22,-58),Vector2(-9,-73),Vector2(4,-58),
					Vector2(1,-44),Vector2(-19,-44),Vector2(-22,-58),Vector2(4,-58)]), brown, 2.1, true)
			_detail.draw_line(Vector2(-9,-73), Vector2(-9,-78), brown, 2.1, true)
			for i in 3:
				_detail.draw_line(Vector2(-16 + i * 7,-56), Vector2(-15 + i * 6,-45), brown, 1.8, true)
			if _pulse > 0.0:
				_detail.draw_arc(Vector2(43,-54), 10 + 37 * (1.0 - _pulse), -1.2, 0.5, 18,
						Color(_light, flare), 2.0, true)
		"two_poles":
			var at := Vector2(5, -80)
			Glow.glow(_detail, at, Vector2.ONE * (19 + 34 * flare), Color(_light, light))
			if flare > 0.0:
				for ray in [Vector2.UP, Vector2.RIGHT]:
					_detail.draw_line(at - 37 * ray * flare, at + 37 * ray * flare, Color.WHITE, 1.4, true)
		"star_station":
			for k in 3:
				var t := fposmod(_clock * 0.63 + k * 0.31, 1.0)
				var wisp := Vector2(2 + sin(t * 6 + k) * 4 + 8 * t, -54 - 36 * t)
				Glow.glow(_detail, wisp, Vector2(8 + t * 10, 19), Color(0.98, 0.95, 0.84, sin(PI * t) * 0.52))
