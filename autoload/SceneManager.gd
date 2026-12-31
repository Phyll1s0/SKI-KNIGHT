extends Node
# SceneManager — Autoload
# 处理地图间切换，黑屏淡入淡出过渡

signal scene_transition_started
signal scene_transition_finished

const FADE_DURATION := 0.35   # 每段淡化时长（秒）
const SAVE_RESPAWN_POINT := "__SAVE_RESPAWN__"
const COURT_RETRY := "__COURT_RETRY__"
const INSCRIPTION_GUARD := 0.4
const STORY_QUOTE_FADE_DURATION := 0.45
const INK := preload("res://scripts/ui/SummitUI.gd")
const UI_DEFAULT_FONT_SIZE := 16
const JOURNEY := preload("res://scripts/systems/MountainJourney.gd")

var _target_scene: String = ""
var _spawn_point_name: String = "DefaultSpawn"
var _is_transitioning: bool = false
var _window_closing := false
var _fade_tween: Tween
var _is_showing_story_quote: bool = false
var _close_quote := false
var _inscription_time := 0.0
var _ui_theme: Theme = null

# 运行时创建的遮罩节点（避免依赖外部 .tscn）
var _overlay: ColorRect = null
var _canvas: CanvasLayer = null
var _conversation := preload("res://scripts/ui/TrailVoice.gd").new()
var _chapter := preload("res://scripts/ui/ChapterTitle.gd").new()
var _introducing := false
var _rider: CharacterBody2D


# Detection is local to each actor. The single skier they can detect belongs
# to the scene, and may leave the tree before the old map is freed.
func current_rider() -> CharacterBody2D:
	if not is_instance_valid(_rider) or not _rider.is_inside_tree() or not _rider.is_in_group(&"player"):
		_rider = get_tree().get_first_node_in_group(&"player") as CharacterBody2D
	return _rider if _rider != null and not _rider.is_queued_for_deletion() else null

func _ready() -> void:
	get_window().title = "SKI KNIGHT"
	if not OS.has_feature("web"):
		get_window().close_requested.connect(_on_window_closing)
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

	_conversation.name = "Conversation"
	_conversation.hide()
	_canvas.add_child(_conversation)


# Desktop shutdown leaves a few frames for sound to fade. Finish the
# pending fade now so it cannot swap maps or resume play on the way out.
func _on_window_closing() -> void:
	_window_closing = true
	_chapter.dismiss()
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.custom_step(FADE_DURATION)
	_overlay.color.a = 1.0


func go_to(scene_path: String, spawn_point: String = "DefaultSpawn", chapter_entry := false) -> void:
	if _is_transitioning or _window_closing:
		return
	_is_transitioning = true
	_target_scene    = scene_path
	_spawn_point_name = spawn_point
	var previous := get_tree().current_scene
	var zone := scene_path.get_file().get_basename()
	var act := JOURNEY.SPINE.find(zone)
	_introducing = chapter_entry and act >= 0 and (previous == null or previous.scene_file_path != scene_path)
	scene_transition_started.emit()
	await _fade(0.0, 1.0)                         # 淡出 → 黑屏
	if _window_closing:
		return
	# TrailLab owns its pause through arrival; a departing menu does not.
	var lab_move := not TrailLab.pending.is_empty()
	var pause_for_title := _introducing and not lab_move
	if not lab_move:
		get_tree().paused = pause_for_title
	if lab_move: TrailLab.prepare()
	# On single-threaded Web, even a threaded scene request can block rendering.
	# Paint the chapter first and spend its still interval loading the slope.
	if _introducing:
		await _chapter.raise_title(act + 1, GameManager.AREA_NAMES[zone])
	if _window_closing:
		return
	get_tree().change_scene_to_file(_target_scene)
	await get_tree().process_frame               # 等新场景的 _ready 执行完
	await get_tree().process_frame
	if _window_closing:
		return
	_refresh_tree_ui_theme()
	var map := get_tree().current_scene
	if lab_move: await TrailLab.arrive(map)
	if _introducing and map != null and map.has_method("_refresh_room_membership"):
		map._refresh_room_membership()
	if _chapter.visible:
		await _chapter.finish_title()
	if _window_closing:
		return
	await _fade(1.0, 0.0)                         # 淡入 → 正常
	if _window_closing:
		return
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
	if not (_is_showing_story_quote or _is_transitioning):
		return
	if not KeybindManager.fresh_press(event):
		get_viewport().set_input_as_handled()
		return
	if _is_showing_story_quote:
		if _inscription_time >= INSCRIPTION_GUARD and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
				or event.is_action_pressed("interact") or event.is_action_pressed("jump") \
				or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)):
			_close_quote = true
		get_viewport().set_input_as_handled()
		return
	if _introducing and (event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") or event.is_action_pressed("ui_cancel")):
		_chapter.skip()
	get_viewport().set_input_as_handled()

func is_world_input_blocked() -> bool:
	# A pause or map opened during the death tween stalls the retry.
	# Returning to the title from there would save a zero-health rider.
	return _is_transitioning or _is_showing_story_quote or GameManager.death_retry_pending

func is_transitioning() -> bool:
	return _is_transitioning

func get_ui_font() -> Font:
	return INK.PRINT_FACE

func show_inscription(text: String, title := "") -> void:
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
	_conversation.write(title, quote_text)
	_conversation.illuminate(0.0, 0.0)
	_conversation.show()
	_close_quote = false
	_inscription_time = 0.0
	while not _close_quote and not _is_transitioning:
		var ink := smoothstep(0.0, STORY_QUOTE_FADE_DURATION, _inscription_time)
		_conversation.illuminate(ink, ink)
		await get_tree().process_frame
		_inscription_time += get_process_delta_time()
	_conversation.hide()
	if did_pause_tree:
		get_tree().paused = false
	_is_showing_story_quote = false

# ── 内部 ────────────────────────────────────────────────────────────────

func _fade(from_alpha: float, to_alpha: float) -> void:
	_overlay.color.a = from_alpha
	_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_overlay, "color:a", to_alpha, FADE_DURATION)
	await _fade_tween.finished
	_fade_tween = null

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
