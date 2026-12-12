extends Node
# SceneManager — Autoload
# 处理地图间切换，黑屏淡入淡出过渡

signal scene_transition_started
signal scene_transition_finished

const FADE_DURATION := 0.35   # 每段淡化时长（秒）
const SAVE_RESPAWN_POINT := "__SAVE_RESPAWN__"
const COURT_RETRY := "__COURT_RETRY__"
const STORY_QUOTE_DURATION := 5.0
const STORY_QUOTE_FADE_DURATION := 0.45
const STORY_QUOTE_FONT_SIZE := 34
const STORY_QUOTE_GLYPH_SPACING := 2
const UI_FONT_PATH := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
const UI_DEFAULT_FONT_SIZE := 16
const STORY_CHIME_MOTES_TEXTURE := preload("res://assets/generated/effects/story_chime_motes_effect.png")

var _target_scene: String = ""
var _spawn_point_name: String = "DefaultSpawn"
var _is_transitioning: bool = false
var _is_showing_story_quote: bool = false
var _ui_font: Font = null
var _ui_theme: Theme = null

# 运行时创建的遮罩节点（避免依赖外部 .tscn）
var _overlay: ColorRect = null
var _canvas: CanvasLayer = null
var _story_label: Label = null
var _story_motes: Sprite2D = null
var _chapter := preload("res://scripts/ui/ChapterTitle.gd").new()
var _introducing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_global_ui_theme()
	if not get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.connect(_on_tree_node_added)
	call_deferred("_refresh_tree_ui_theme")
	_canvas = CanvasLayer.new()
	_canvas.name = "OverlayCanvas"
	_canvas.layer = 220
	_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_canvas)

	_overlay = ColorRect.new()
	_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay.anchor_right  = 1.0
	_overlay.anchor_bottom = 1.0
	_overlay.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas.add_child(_overlay)
	_chapter.name = "ChapterTitle"
	_canvas.add_child(_chapter)

	_story_motes = Sprite2D.new()
	_story_motes.name = "StoryChimeMotes"
	_story_motes.texture = STORY_CHIME_MOTES_TEXTURE
	_story_motes.centered = true
	_story_motes.visible = false
	_story_motes.modulate.a = 0.0
	_story_motes.process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas.add_child(_story_motes)

	_story_label = Label.new()
	_story_label.visible = false
	_story_label.anchor_left = 0.5
	_story_label.anchor_top = 0.5
	_story_label.anchor_right = 0.5
	_story_label.anchor_bottom = 0.5
	_story_label.offset_left = -460.0
	_story_label.offset_top = -72.0
	_story_label.offset_right = 460.0
	_story_label.offset_bottom = 72.0
	_story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story_label.autowrap_mode = 3
	_story_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_label.process_mode = Node.PROCESS_MODE_ALWAYS
	_story_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	_story_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	_story_label.add_theme_constant_override("shadow_offset_x", 2)
	_story_label.add_theme_constant_override("shadow_offset_y", 2)
	_canvas.add_child(_story_label)

func go_to(scene_path: String, spawn_point: String = "DefaultSpawn", chapter_entry := false) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_target_scene    = scene_path
	_spawn_point_name = spawn_point
	var previous := get_tree().current_scene
	_introducing = chapter_entry and preload("res://scripts/systems/RescueRouteData.gd").ROUTES.has(scene_path.get_file().get_basename()) and (previous == null or previous.scene_file_path != scene_path)
	scene_transition_started.emit()
	await _fade(0.0, 1.0)                         # 淡出 → 黑屏
	var pause_for_title := _introducing and not get_tree().paused
	if pause_for_title:
		get_tree().paused = true
	get_tree().change_scene_to_file(_target_scene)
	await get_tree().process_frame               # 等新场景的 _ready 执行完
	await get_tree().process_frame
	_refresh_tree_ui_theme()
	var map := get_tree().current_scene
	if _introducing and map != null and map.has_method("_refresh_room_membership"):
		map._refresh_room_membership()
		await _chapter.play(map.encounter_chapter, map.area_title)
	await _fade(1.0, 0.0)                         # 淡入 → 正常
	if pause_for_title:
		get_tree().paused = false
	_introducing = false
	_is_transitioning = false
	scene_transition_finished.emit()

# 在场景切换进行中时，可重定向目标（供死亡复活使用）
func redirect_to(scene_path: String, spawn_point: String) -> void:
	_introducing = false
	_target_scene    = scene_path
	_spawn_point_name = spawn_point

func get_spawn_point_name() -> String:
	return _spawn_point_name

func is_chapter_intro() -> bool:
	return _introducing

func _input(event: InputEvent) -> void:
	if not _introducing: return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") or event.is_action_pressed("ui_cancel"):
		_chapter.skip()
	get_viewport().set_input_as_handled()

func is_world_input_blocked() -> bool:
	return _is_transitioning or _is_showing_story_quote

func is_transitioning() -> bool:
	return _is_transitioning

func get_ui_font() -> Font:
	if _ui_font == null:
		_ui_font = load(UI_FONT_PATH) as Font
	return _ui_font

func show_story_quote(text: String, total_duration: float = STORY_QUOTE_DURATION) -> void:
	if _is_transitioning or _is_showing_story_quote:
		return
	var quote_text: String = text.strip_edges()
	if quote_text.is_empty():
		return
	SoundManager.play_narrative_chime()
	_is_showing_story_quote = true
	var did_pause_tree: bool = not get_tree().paused
	if did_pause_tree:
		get_tree().paused = true
	_story_label.text = quote_text
	_story_label.modulate.a = 0.0
	_story_label.visible = true
	_story_motes.position = get_viewport().get_visible_rect().size * 0.5
	_story_motes.scale = Vector2.ONE * 0.72
	_story_motes.rotation = -0.04
	_story_motes.modulate.a = 0.0
	_story_motes.visible = true
	_apply_story_quote_style()
	await _fade(_overlay.color.a, 1.0)
	var motes_tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	motes_tween.tween_property(_story_motes, "modulate:a", 0.52, STORY_QUOTE_FADE_DURATION)
	motes_tween.tween_property(_story_motes, "scale", Vector2.ONE * 0.84, total_duration)
	motes_tween.tween_property(_story_motes, "rotation", 0.04, total_duration)
	await _fade_story_label(0.0, 1.0, STORY_QUOTE_FADE_DURATION)
	var hold_duration: float = max(total_duration - (STORY_QUOTE_FADE_DURATION * 2.0), 0.0)
	if hold_duration > 0.0:
		await get_tree().create_timer(hold_duration, true).timeout
	await _fade_story_label(1.0, 0.0, STORY_QUOTE_FADE_DURATION)
	var motes_fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motes_fade.tween_property(_story_motes, "modulate:a", 0.0, STORY_QUOTE_FADE_DURATION)
	await motes_fade.finished
	_story_motes.visible = false
	_story_label.visible = false
	await _fade(1.0, 0.0)
	if did_pause_tree:
		get_tree().paused = false
	_is_showing_story_quote = false

# ── 内部 ────────────────────────────────────────────────────────────────

func _fade(from_alpha: float, to_alpha: float) -> void:
	_overlay.color.a = from_alpha
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_overlay, "color:a", to_alpha, FADE_DURATION)
	await tween.finished

func _fade_story_label(from_alpha: float, to_alpha: float, duration: float) -> void:
	_story_label.modulate.a = from_alpha
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_story_label, "modulate:a", to_alpha, duration)
	await tween.finished

func _apply_story_quote_style() -> void:
	_story_label.add_theme_font_size_override("font_size", STORY_QUOTE_FONT_SIZE)
	var base_font: Font = get_ui_font()
	if base_font == null:
		return
	var spaced_font := FontVariation.new()
	spaced_font.base_font = base_font
	spaced_font.spacing_glyph = STORY_QUOTE_GLYPH_SPACING
	_story_label.add_theme_font_override("font", spaced_font)

func _ensure_global_ui_theme() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	if _ui_theme == null:
		var base_font: Font = get_ui_font()
		if base_font == null:
			return
		_ui_theme = Theme.new()
		_ui_theme.default_font = base_font
		_ui_theme.default_font_size = UI_DEFAULT_FONT_SIZE
	tree.root.theme = _ui_theme

func _refresh_tree_ui_theme() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null or _ui_theme == null:
		return
	_apply_ui_theme_to_branch(tree.root)

func _apply_ui_theme_to_branch(node: Node) -> void:
	if node is Control and (node as Control).theme == null:
		(node as Control).theme = _ui_theme
	for child in node.get_children():
		_apply_ui_theme_to_branch(child)

func _on_tree_node_added(node: Node) -> void:
	if _ui_theme == null:
		return
	_apply_ui_theme_to_branch(node)
