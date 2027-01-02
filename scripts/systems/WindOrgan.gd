extends "res://scripts/systems/InteractionTarget.gd"

const Wind := preload("res://scripts/patrol/WindInstrument.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
var line: Node2D
var _pipes: Wind
var _rider: CharacterBody2D
var _breath := 0.0


static func fit(run: Node2D, pipes: Wind, kite: Node2D):
	var call := new()
	call.name = "WindOrgan"
	call.line = kite
	call._pipes = pipes
	call._rider = run.rider
	call.collision_layer = 0
	call.collision_mask = 0
	call.z_index = -1
	var prompt := Label.new()
	prompt.name = "PromptLabel"
	prompt.text = "吹响风管唤纸龙"
	call.add_child(prompt)
	run.add_child(call)
	call.global_position = pipes.global_position
	call.reset()
	return call


func can_focus() -> bool:
	if line.ready_to_fly() or not _rider.is_on_floor() or not _rider.can_take_trail_action(): return false
	var at := to_local(_rider.global_position) + Vector2.DOWN * 24
	return absf(at.x) < 157 and absf(at.y) < 51


func use_focused() -> void:
	if not can_focus(): return
	# This is the lower route's invitation, not a claim on the sun ring.
	line.called = true
	_pipes.light(1.0)
	SoundManager.play_pipe(3)
	InteractionFocus.observe(self, "下一座桥上，纸龙已经系好")
	_breath = 1.0
	set_process(true)
	queue_redraw()


func reset() -> void:
	line.called = false
	_pipes.light(0.64 if line.ready_to_fly() else 0.0)
	_pipes.press(0.0)
	_breath = 0.0
	set_process(false)
	queue_redraw()


func _process(dt: float) -> void:
	_breath = maxf(0.0, _breath - 0.92 * dt)
	_pipes.press(sin(_breath * PI))
	queue_redraw()
	if _breath == 0: set_process(false)


func _draw() -> void:
	if _breath <= 0: return
	for i in 5:
		var t := (1.0 - _breath) - i * 0.06
		if t <= 0: continue
		var at := Vector2(-45 + i * 24 + 302 * t * t, -132 - t * 159 - sin(i * 1.2) * 32)
		Wash.glow(self, at, Vector2(31, 32), Color(1.0,0.77,0.29,0.9 * _breath))
		draw_circle(at, 3.5 * _breath, Color("#fff1bf"), true, -1, true)
