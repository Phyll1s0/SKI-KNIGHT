extends "res://scripts/systems/InteractionTarget.gd"

const Counter := preload("res://scripts/ui/SurveyCounter.gd")
const Friends := preload("res://scripts/systems/PassFriends.gd")

var counter: Counter


func _ready() -> void:
	prompt_label.text = "看山景图"
	const Lamp := preload("res://scripts/systems/PassLantern.gd")
	const Snow := preload("res://scripts/systems/SnowContact.gd")
	Snow.drift(self, Transform2D(0.212, global_position), 139)
	Lamp.spill(self, $Easel.transform * Vector2(-478, -990), Vector2(101, 88), Lamp.AMBER, 0.38, -5, -1)
	# After the descent the courier is upstairs ringing the gallery bell.
	if not GameManager.has_story_flag("descent_homecoming_complete"):
		var courier := Friends.new()
		courier.stand(false, true)
		# Stand on the uphill side, outside the shopper's stopping line.
		courier.position = Vector2(-122, -32)
		add_child(courier)


func can_focus() -> bool:
	var rider := SceneManager.current_rider()
	# The jump lesson starts at x = -85, just downhill of the easel.
	return rider != null and within_reach(rider, 106.0)


func has_open_panel() -> bool:
	return counter != null and counter.visible


func use_focused() -> void:
	if has_open_panel():
		counter.hide()
		get_viewport().gui_release_focus()
		get_tree().paused = false
		return
	if get_tree().paused:
		return
	if not counter:
		var canvas := CanvasLayer.new()
		canvas.layer = 20
		add_child(canvas)
		counter = Counter.new()
		canvas.add_child(counter)
		counter.prepare(use_focused)
	get_tree().paused = true
	counter.open()
