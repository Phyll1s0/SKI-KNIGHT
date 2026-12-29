extends CanvasLayer

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Art := preload("res://scripts/ui/MedalInk.gd")
const DURATION := 2.6
const MENU := "res://scenes/ui/MainMenu.tscn"

var _pending: Array[String] = []
var _banner: Control
var _caption: Label
var _title: Label
var _seal: TextureRect
var _elapsed := 0.0
var _settle := 0.0


func _ready() -> void:
	layer = 85
	process_mode = PROCESS_MODE_ALWAYS
	hide()
	set_process(false)


func push(id: String) -> void:
	_pending.append(id)
	set_process(true)


func _build() -> void:
	_banner = Control.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_banner.size = Vector2(260, 96)
	_banner.draw.connect(_draw_banner)
	_seal = Book.image(_banner, null, Rect2(10, 14, 68, 68))
	_seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_caption = Book.label(_banner, "成就解锁", Rect2(88, 8, 150, 36), 22, Book.INK.GOLD)
	_title = Book.label(_banner, "", Rect2(88, 44, 152, 44), 28, Book.INK.IVORY)


func _draw_banner() -> void:
	_banner.draw_colored_polygon(PackedVector2Array([Vector2(12, 6), Vector2(258, 6),
		Vector2(246, 48), Vector2(258, 90), Vector2(12, 90), Vector2(0, 48)]), Color("#071517ed"))
	for y in [7, 89]:
		Book.rule(_banner, Vector2(62, y), Vector2(246, y), Book.STITCH)


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene else ""
	if path == MENU:
		_pending.clear()
		_elapsed = 0.0
		_settle = 0.0
		hide()
		set_process(false)
		return
	# Don't start a banner in the gap between a keeper's last line and the door fade.
	if get_tree().has_group("story_echo") or get_tree().has_group("local_dialogue") \
			or get_tree().has_group("journal_imprint") or NotificationManager.trail_covered():
		_settle = 0.5
		hide()
		return
	if not path.begins_with("res://scenes/maps/") or get_tree().paused or get_tree().has_group("pocket_chart") \
			or SceneManager.is_world_input_blocked() or NotificationManager.is_busy() \
			or GameManager.player_hp <= 0 or GameManager.developer_mode_enabled:
		hide()
		return
	if _settle > 0.0:
		_settle -= delta
		return
	if _elapsed == 0.0:
		if _banner == null:
			_build()
		var i := Achievements.index_of(_pending[0])
		_seal.texture = Art.icon(i)
		_title.text = Achievements.MEDALS[i][1]
	show()
	_elapsed += delta
	var fade := smoothstep(0.0, 0.24, _elapsed) * (1.0 - smoothstep(DURATION - 0.36, DURATION, _elapsed))
	_banner.modulate.a = fade
	_banner.position = Vector2(get_viewport().get_visible_rect().size.x - 281.0 + 28.0 * (1.0 - fade), 24)
	if _elapsed >= DURATION:
		_pending.pop_front()
		_elapsed = 0.0
		hide()
		set_process(not _pending.is_empty())
