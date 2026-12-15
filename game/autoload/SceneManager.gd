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
const Ink := preload("res://scripts/ui/SummitUI.gd")
const UI_FONT_PATH := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
const UI_DEFAULT_FONT_SIZE := 16
const STORY_CHIME_MOTES_TEXTURE := preload("res://assets/generated/effects/story_chime_motes_effect.png")

var _target_scene: String = ""
var _spawn_point_name: String = "DefaultSpawn"
var _is_transitioning: bool = false
var _is_showing_story_quote: bool = false
var _close_quote := false
var _ui_font: Font = null
var _ui_theme: Theme = null

# 运行时创建的遮罩节点（避免依赖外部 .tscn）
var _overlay: ColorRect = null
var _canvas: CanvasLayer = null
var _conversation := TextureRect.new()
var _speaker := Label.new()
var _story_label := Label.new()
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

	_setup_conversation()


func _setup_conversation() -> void:
	# Leave the village and both speakers in view. The black travel fade belongs
	# to scene changes only, never to a conversation or a stone inscription.
	var shade := GradientTexture2D.new()
	shade.width = 1
	shade.height = 512
	shade.fill_to = Vector2.DOWN
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0, 0.23, 0.5, 0.8])
	shade.gradient.colors = PackedColorArray([Color("#04111de6"), Color("#04111dd8"),
		Color("#04111d44"), Color("#04111d00")])
	_conversation.name = "Conversation"
	_conversation.texture = shade
	_conversation.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_conversation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_conversation.hide()
	_canvas.add_child(_conversation)
	_conversation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_story_motes = Sprite2D.new()
	_story_motes.name = "StoryChimeMotes"
	_story_motes.texture = STORY_CHIME_MOTES_TEXTURE
	_story_motes.hide()
	_canvas.add_child(_story_motes)

	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_conversation.add_child(lines)
	lines.anchor_left = 0.1
	lines.anchor_right = 0.9
	lines.anchor_top = 0.075
	lines.anchor_bottom = 0.34
	for label in [_speaker, _story_label]:
		lines.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color("#02101ec0"))
		label.add_theme_constant_override("outline_size", 4)
	Ink.heading(_speaker, 32)
	_speaker.add_theme_color_override("font_color", Ink.GOLD)
	_story_label.add_theme_font_override("font", get_ui_font())
	_story_label.add_theme_font_size_override("font_size", 23)
	_story_label.add_theme_color_override("font_color", Ink.IVORY)
	_story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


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
	var lab_move := not TrailLab.pending.is_empty()
	if lab_move: TrailLab.prepare()
	get_tree().change_scene_to_file(_target_scene)
	await get_tree().process_frame               # 等新场景的 _ready 执行完
	await get_tree().process_frame
	_refresh_tree_ui_theme()
	var map := get_tree().current_scene
	if lab_move: await TrailLab.arrive(map)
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
	if _is_showing_story_quote:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
				or event.is_action_pressed("interact") or event.is_action_pressed("jump"):
			_close_quote = true
			get_viewport().set_input_as_handled()
		return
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

func show_story_quote(text: String, total_duration: float = STORY_QUOTE_DURATION, speaker := "") -> void:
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
	_speaker.visible = not speaker.is_empty()
	Ink.set_title(_speaker, speaker)
	_story_label.text = quote_text
	_conversation.modulate.a = 0.0
	_conversation.show()
	_story_motes.position = get_viewport().get_visible_rect().size * Vector2(0.5, 0.07)
	_story_motes.modulate.a = 0.0
	_story_motes.show()
	# Only a conversation or a tablet the player opened uses this overlay.
	# Keep a single playback clock so even a skip during fade-in leaves no tween behind.
	_close_quote = false
	var elapsed := 0.0
	while elapsed < total_duration and not _close_quote and not _is_transitioning:
		var envelope := minf(elapsed, total_duration-elapsed)
		var ink := smoothstep(0.0, STORY_QUOTE_FADE_DURATION, envelope)
		_conversation.modulate.a = ink
		_story_motes.modulate.a = ink * 0.32
		_story_motes.scale = Vector2.ONE * lerpf(0.45, 0.61, elapsed/total_duration)
		_story_motes.rotation = lerpf(-0.04, 0.04, elapsed/total_duration)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	_story_motes.hide()
	_conversation.hide()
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
