extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Cuts := preload("res://scripts/patrol/SideContours.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")
const Balance := preload("res://scripts/patrol/Weighbeam.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const TARE := "ore_stair_released"
const STEPS := [Vector2(10755, 931), Vector2(11055, 820), Vector2(11355, 710)]
const HALF := 124.0
var _trays: Array[Node2D] = []
var _pulleys: Array[Sprite2D] = []
var _latched := false


static func laid() -> bool:
	# Old files which have already unloaded the wagon cannot weigh it again.
	return GameManager.has_story_flag(TARE) or GameManager.has_story_flag("ore_shift")


static func survey(book) -> void:
	var vault: Dictionary = book.routes.blue_log
	var destination: Dictionary = book.routes.bone_scale
	for at: Vector2 in STEPS:
		var half := Vector2.RIGHT * HALF
		vault.decks.append({"surface": PackedVector2Array([at - half, at + half]), "balance": true})
	var bank := Cuts.shelf(vault, Span.FOUNDRY, PackedVector2Array([
		Vector2(11535, 641), Vector2(11850, 620), Vector2(12150, 615), Vector2(12630, 608)]))
	var head := Land.foot(bank, 11860)
	var gate: Dictionary = book._connection(vault, head, destination, Land.foot(destination.ground, 1340), TARE)
	gate.chute = true
	gate.downhill = true
	vault.exits[-1].kind = "shortcut"
	vault.exits[-1].concealed_valve = true
	# The cables are visible on approach; the chute beyond them stays secret.
	vault.vistas = PackedVector2Array([STEPS[1], STEPS[2]])
	vault.stair_ready = laid()


static func mount(wing) -> void:
	var rack := new()
	rack.name = "OreStair"
	rack.z_index = -2
	wing.add_child(rack)
	rack._rig(wing)


func _rig(wing) -> void:
	if laid() and not GameManager.has_story_flag(TARE):
		GameManager.set_story_flag(TARE)
	var station := Balance.new()
	station.name = "TarePlate"
	station.data = {"needs": "cart_chain", "flag": TARE, "requires": "ore_tally"}
	station.rider = wing.rider
	station.position = Land.foot(wing.ground, 10415)
	station.rotation = wing._pitch(10415, 185)
	wing.add_child(station)
	wing._lantern(10204, 119)
	for i in STEPS.size():
		var stop: Vector2 = STEPS[i]
		var pulley := Brass.piece(self, Brass.WHEEL, stop + Vector2.UP * 489, 69)
		_pulleys.append(pulley)
		pulley.modulate = Color("#b7c9e1")
		var tray := Node2D.new()
		tray.position = stop + Vector2.UP * 356
		add_child(tray)
		_trays.append(tray)
		var board := Gear.new()
		board.part = Gear.Part.LIFT
		board.position.y = 10
		tray.add_child(board)
		board.scale.x *= (2.0 * HALF) / Gear.SIZES[Gear.Part.LIFT].x
		var wick := Sprite2D.new()
		Lantern.fit(wick, Lantern.PENDANT, 48, Vector2(159, 0))
		wick.position = Vector2(-79 if i != 1 else 79, 16)
		tray.add_child(wick)
		wing.lamps.append(wick)
	if laid():
		for i in _trays.size():
			_trays[i].position = STEPS[i]
		_seat()
	else:
		GameManager.story_flag_changed.connect(_weighed)


func _weighed(key: String, active: bool) -> void:
	if key != TARE or not active or _latched:
		return
	GameManager.story_flag_changed.disconnect(_weighed)
	var lower := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	for i in _trays.size():
		lower.tween_property(_trays[i], "position", STEPS[i], 0.47).set_delay(i * 0.11).set_trans(
				Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		lower.tween_property(_pulleys[i], "rotation", TAU * 1.5, 0.47).set_delay(i * 0.11)
	lower.tween_method(_redraw, 0.0, 1.0, 0.72)
	lower.chain().tween_callback(_seat)


func _redraw(_t: float) -> void:
	queue_redraw()


func _seat() -> void:
	_latched = true
	for tray in _trays:
		var body := StaticBody2D.new()
		tray.add_child(body)
		Crossing.install_deck(body, PackedVector2Array([Vector2.LEFT * HALF, Vector2.RIGHT * HALF]))
	queue_redraw()
	get_parent().route.stair_ready = true
	get_parent().world.get_node("HUD/Minimap").refresh.call_deferred()


func _draw() -> void:
	for i in _trays.size():
		var eye: Vector2 = STEPS[i] + Vector2.UP * 489
		for side: float in [-1, 1]:
			var a := eye + Vector2(23.0 * side, -9)
			var b := _trays[i].position + Vector2(side * 102, 11)
			draw_line(a + Vector2.UP * 740, a, Color("#1b2231"), 4, true)
			draw_line(a, b, Color("#171d2b"), 4, true)
			draw_line(a, b, Color("#aa8b72"), 1.65, true)
