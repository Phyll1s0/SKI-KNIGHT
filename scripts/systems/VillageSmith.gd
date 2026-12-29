extends "res://scripts/systems/EndingNpc.gd"

const Bench := preload("res://scripts/ui/ArtisanBench.gd")
var bench: Bench

func _ready() -> void:
	super._ready()
	_refresh_verb()

func _refresh_verb() -> void:
	prompt_action_text = "改良" if EquipmentManager.worn_slots().any(EquipmentManager.can_refit) else "交谈"
	prompt_label.text = prompt_action_text

func can_focus() -> bool:
	if not super.can_focus():
		return false
	_refresh_verb()
	return true

func has_open_panel() -> bool:
	return bench != null and bench.visible

func use_focused() -> void:
	if has_open_panel():
		bench.back()
		return
	if get_tree().paused:
		return
	if not bench:
		var canvas := CanvasLayer.new()
		canvas.layer = 20
		add_child(canvas)
		var face := AtlasTexture.new()
		face.atlas = $Portrait.texture
		var size := face.atlas.get_size() / Vector2($Portrait.hframes, 1)
		face.region = Rect2(Vector2.RIGHT * size.x * portrait, size)
		face.filter_clip = true
		bench = Bench.new()
		bench.host_name = display_name
		bench.portrait = face
		canvas.add_child(bench)
		bench.closed.connect(_close)
	# The conversation still belongs to the village, including its reunion variant.
	bench.greeting = get_resolved_dialogue()
	get_tree().paused = true
	bench.open()

func _close() -> void:
	bench.hide()
	_refresh_verb()
	get_viewport().gui_release_focus()
	get_tree().paused = false
