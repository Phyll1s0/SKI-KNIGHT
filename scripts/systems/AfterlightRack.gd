extends "res://scripts/systems/InteractionTarget.gd"

# The village is rebuilt on each return. This is a view of the existing
# journal and finds, never another set of collectibles or a save trigger.
const Land := preload("res://scripts/patrol/Relief.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Plate := preload("res://scripts/systems/GlassPlate.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Reader := preload("res://scripts/ui/AfterlightAlbum.gd")
const WOOD := preload("res://assets/generated/foregrounds/home_workshop.webp")

var rider: CharacterBody2D
var snow: PackedVector2Array
var slots := PackedInt32Array()
var album: Reader


func _init() -> void:
	var cue := Label.new()
	cue.name = "PromptLabel"
	add_child(cue)
	collision_layer = 0
	collision_mask = 0
	z_index = -2


func _ready() -> void:
	position = Land.foot(snow, -470.0)
	prompt_label.text = "翻相纸"
	slots = Reader.snapshot()
	visible = slots.count(0) < slots.size()
	if not visible:
		return
	# Cut the posts below the brackets so the line stays level even on
	# this steep slope. Each stone shoe lands on the real snow surface.
	for side in [-1, 1]:
		var src_x := 31.0 if side < 0 else 654.0
		var dx := float(side) * 94.0
		var x := (src_x - 456.0) * 0.278
		var foot := Land.foot(snow, position.x + dx).y - position.y + 5.0
		_board(Rect2(src_x, 245, 218, 123), Rect2(x, -114, 61, 89 + foot))
		_board(Rect2(src_x, 365, 218, 101), Rect2(x, foot - 28, 61, 28))
		_board(Rect2(src_x, 143, 218, 104), Rect2(x, -142, 61, 31))
	_board(Rect2(18, 30, 877, 120), Rect2(-122, -173, 244, 34))
	for i in slots.size():
		var pin := _peg(i)
		if slots[i] & 1:
			var slide := Plate.mount(self, Plate.SLIDE, pin + Vector2.DOWN * 29, 28)
			slide.name = Plate.TRAIL[i]
			slide.rotation = 0.06 if i % 2 else -0.07
		if slots[i] & 2:
			var drop := 51.0 if slots[i] == 3 else 26.0
			Art.mount(self, Art.FLAGS[i], pin + Vector2.DOWN * drop, 22.0)
	if slots.count(3) == slots.size():
		var camera := Plate.mount(self, Plate.CAMERA, Land.foot(snow, position.x + 36) - position + Vector2.DOWN * 4, 63)
		camera.name = "Camera"
		Lamp.spill(self, Vector2(0, -100), Vector2(248, 185), Lamp.AMBER, 0.66)


func _board(source: Rect2, target: Rect2) -> void:
	var wood := Sprite2D.new()
	wood.texture = WOOD
	wood.region_enabled = true
	wood.region_filter_clip_enabled = true
	wood.region_rect = source
	wood.centered = false
	wood.position = target.position
	wood.scale = target.size / source.size
	wood.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(wood)


func _peg(i: int) -> Vector2:
	var step := float(i - 2)
	return Vector2(step * 30.0, -119.0 - step * step * 1.3)


func _draw() -> void:
	if slots.is_empty():
		return
	var last := Vector2(-94, -132)
	for i in slots.size() + 1:
		var tip := _peg(i) if i < slots.size() else Vector2(94, -132)
		draw_line(last, tip, Color("#542d24"), 3.0, true)
		draw_line(last + Vector2.UP, tip + Vector2.UP, Color("#ebb97e"), 1.1, true)
		last = tip
	for i in slots.size():
		var pin := _peg(i)
		var drop := 31 if slots[i] == 3 else 7
		draw_line(pin, pin + Vector2.DOWN * drop, Color("#994932"), 2.5, true)
		draw_circle(pin, 3, Color("#ffc375"))


func can_focus() -> bool:
	if not is_visible_in_tree() or not is_instance_valid(rider) or get_tree().paused:
		return false
	var sled := get_node_or_null("../ParcelSled")
	if sled and sled.is_physics_processing():
		return false
	var gap := rider.global_position - global_position
	return rider.is_on_floor() and not rider.is_traversing_depth() and absf(rider.velocity.x) < 135.0 \
		and absf(gap.x) <= 86.0 and absf(gap.y + 24.0) < 49.0


func has_open_panel() -> bool:
	return is_instance_valid(album) and album.visible


func use_focused() -> void:
	if has_open_panel():
		album.close()
	elif can_focus():
		if not is_instance_valid(album):
			album = Reader.new()
			album.name = "AfterlightAlbum"
			add_child(album)
		album.open(slots)
