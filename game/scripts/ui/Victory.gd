extends Control
# 通关胜利界面

const _ENDING_CG_PATH := "res://assets/generated/cg/final_boss_remnant_cg.png"

var _cg_time: float = 0.0
var _ending_cg_texture: Texture2D = null

func _ready() -> void:
	# 注意：不在 _ready 里暂停，只在界面显示时才暂停
	GameManager.game_completed.connect(_on_game_completed)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_ending_cg_texture = _load_png_texture(_ENDING_CG_PATH)
	_apply_final_copy()

func _process(delta: float) -> void:
	_cg_time += delta
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var s := size
	if s.x <= 0.0 or s.y <= 0.0:
		return
	var reveal: float = clampf(_cg_time / 2.2, 0.0, 1.0)
	if _ending_cg_texture != null:
		_draw_texture_cover(_ending_cg_texture, Rect2(Vector2.ZERO, s), Color(1.0, 1.0, 1.0, 0.72 + 0.18 * reveal))
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.0, 0.025, 0.06, 0.18))
		return
	for i in range(12):
		var band_top := s.y * float(i) / 12.0
		var band_height := s.y / 12.0 + 2.0
		var sky_t := float(i) / 11.0
		var color := Color(0.015, 0.04 + sky_t * 0.08, 0.10 + sky_t * 0.18, 0.88)
		draw_rect(Rect2(0.0, band_top, s.x, band_height), color)
	var sun_center := Vector2(s.x * 0.72, s.y * (0.30 - 0.04 * reveal))
	draw_circle(sun_center, 82.0 + 20.0 * reveal, Color(1.0, 0.82, 0.42, 0.22 + 0.22 * reveal))
	draw_circle(sun_center, 34.0 + 10.0 * reveal, Color(1.0, 0.92, 0.62, 0.62))
	_draw_mountain_layer(s, 0.70, Color(0.035, 0.075, 0.14, 0.96), 1.0)
	_draw_mountain_layer(s, 0.78, Color(0.09, 0.17, 0.27, 0.92), 0.78)
	var road := PackedVector2Array([
		Vector2(s.x * 0.50, s.y * 0.66),
		Vector2(s.x * 0.56, s.y * 0.80),
		Vector2(s.x * 0.64, s.y),
	])
	draw_polyline(road, Color(1.0, 0.92, 0.58, 0.44 + 0.28 * reveal), 6.0, true)
	var crown_y := s.y * 0.68
	var crown := PackedVector2Array([
		Vector2(s.x * 0.44, crown_y),
		Vector2(s.x * 0.47, crown_y - 22.0),
		Vector2(s.x * 0.50, crown_y + 2.0),
		Vector2(s.x * 0.53, crown_y - 24.0),
		Vector2(s.x * 0.56, crown_y),
	])
	draw_polyline(crown, Color(1.0, 0.82, 0.32, 0.78), 5.0, true)

func _on_game_completed() -> void:
	await get_tree().create_timer(0.45, true).timeout
	visible = true
	_cg_time = 0.0
	set_process(true)
	queue_redraw()
	get_tree().paused = true
	$VBox/EpilogueBtn.grab_focus()

func _on_main_menu_pressed() -> void:
	# Both destinations release the pause after the summit has left the tree.
	SceneManager.go_to("res://scenes/ui/MainMenu.tscn")

func _on_epilogue_pressed() -> void:
	SceneManager.go_to("res://scenes/maps/EndingVillage.tscn")

func _apply_final_copy() -> void:
	var title := get_node_or_null("VBox/Title") as Label
	if title != null:
		title.text = "第一束晨光"
	var sub := get_node_or_null("VBox/Sub") as Label
	if sub != null:
		sub.text = "天色刚亮，送药的雪橇稳稳越过了第一道山口。"
	var ending := get_node_or_null("VBox/EndingText") as Label
	if ending != null:
		ending.text = "你把岚爪交还的牵绳系上第二辆药橇。\n村口正有人给下一班装药，炉边留好了两副温热的碗筷。"
	var epilogue_btn := get_node_or_null("VBox/EpilogueBtn") as Button
	if epilogue_btn != null:
		epilogue_btn.text = "回到山脚村庄"
	var menu_btn := get_node_or_null("VBox/MenuBtn") as Button
	if menu_btn != null:
		menu_btn.text = "返回主菜单"

func _draw_mountain_layer(s: Vector2, base_ratio: float, color: Color, height_mult: float) -> void:
	var base_y := s.y * base_ratio
	var points := PackedVector2Array([
		Vector2(-80.0, s.y),
		Vector2(-80.0, base_y),
		Vector2(s.x * 0.10, base_y - 70.0 * height_mult),
		Vector2(s.x * 0.22, base_y - 42.0 * height_mult),
		Vector2(s.x * 0.38, base_y - 150.0 * height_mult),
		Vector2(s.x * 0.52, base_y - 68.0 * height_mult),
		Vector2(s.x * 0.66, base_y - 122.0 * height_mult),
		Vector2(s.x * 0.82, base_y - 48.0 * height_mult),
		Vector2(s.x + 80.0, base_y - 92.0 * height_mult),
		Vector2(s.x + 80.0, s.y),
	])
	draw_colored_polygon(points, color)

func _draw_texture_cover(texture: Texture2D, target_rect: Rect2, tint: Color) -> void:
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var target_aspect := target_rect.size.x / target_rect.size.y
	var texture_aspect := texture_size.x / texture_size.y
	var source_rect := Rect2(Vector2.ZERO, texture_size)
	if texture_aspect > target_aspect:
		var source_width := texture_size.y * target_aspect
		source_rect.position.x = (texture_size.x - source_width) * 0.5
		source_rect.size.x = source_width
	else:
		var source_height := texture_size.x / target_aspect
		source_rect.position.y = (texture_size.y - source_height) * 0.5
		source_rect.size.y = source_height
	draw_texture_rect_region(texture, target_rect, source_rect, tint)

func _load_png_texture(path: String) -> Texture2D:
	return load(path) as Texture2D
