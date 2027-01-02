extends "res://scripts/systems/RescueDoor.gd"

const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")
const Prints := preload("res://scripts/systems/SignalArch.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
var arch: Sprite2D
var fixture: Polygon2D
var reflected: PointLight2D
var carriage: Node2D
var connection: Dictionary
var circuit: Node2D


func _ready() -> void:
	unlock_flag = connection.lock
	missing_part = connection.get("hint", "另一端还拴着。")
	passage_verb = "滑降" if connection.has("downhill") else "穿过"
	if connection.has("lamp") or connection.has("lantern"):
		approach_name = connection.name
		passage_verb = "去" + connection.name if connection.target != "east" else "出山"
		left_reach = 132.0
		right_reach = 132.0
	if connection.has("spur") and not connection.deep and circuit.encounter_chapter <= 3:
		passage_verb = ("回到" if connection.returning else "岔路 · ") + connection.name
	if connection.has("vent"):
		passage_verb = "折返" if connection.returning else connection.vent
	elif connection.has("skylight"):
		passage_verb = "登阶" if circuit.encounter_chapter == 3 else "滑降"
	into_wall = true
	timber_hatch = circuit.encounter_chapter in [1, 3, 4]
	return_mark = connection.returning or connection.has("downhill")
	if connection.get("homeward", false):
		passage_verb = "返回"
	depth_marks = 0 if connection.deep else (2 if connection.get("spine", false) else 1)
	if connection.has("instrument"):
		passage_verb = "乘风" if connection.instrument in [Art.MAST, Art.KITE] else "穿过"
		var wing := get_parent()
		fixture = Art.plant(wing, wing._support(position), position.x, connection.instrument)
		var tint := Lamp.BLUE if connection.instrument == Art.SPRING else Lamp.AMBER
		reflected = Lamp.spill(fixture, Vector2(0, -70), Vector2(237, 232), tint, 0.78)
	super._ready()
	if fixture:
		mouth.hide()
		$Bell.hide()
	elif connection.has("tram"):
		mouth.hide()
		$Bell.hide()
		passage_verb = "乘邮车"
		carriage = preload("res://scripts/patrol/PostTram.gd").new()
		add_child(carriage)
		_refresh()
	elif connection.has("coach"):
		mouth.hide()
		$Bell.hide()
		passage_verb = "乘橇"
		preload("res://scripts/patrol/MailCoach.gd").park(self)
		_refresh()
	elif connection.has("chute") or get_parent().route.category == preload("res://scripts/patrol/PassBook.gd").DESCENT:
		mouth.hide()
		$Bell.hide()
		var chapter: int = circuit.encounter_chapter
		arch = Prints.place(self, chapter - 1, [203, 212, 225, 214, 225][chapter - 1], -4)
		get_parent().seat_arch(arch, position)
	elif mouth is Wayside:
		$Bell.hide()
	elif connection.deep:
		# A recess in the actual hillside, not an unexplored marker on the map.
		$Bell.hide()
		mouth.modulate = Color("#9baeb9")
		mouth.scale = Vector2.ONE * 0.76
	if connection.has("part"):
		socket = preload("res://scripts/systems/TrailRelics.gd").mount(
			self, connection.part, Vector2(47, -66), 36
		)
		_refresh()


func _make_mouth() -> TrailProp:
	if connection.has("lamp") or connection.has("lantern"):
		return Wayside.new()
	if connection.has("skylight") or connection.has("facade") or connection.has("spur"):
		return Wayside.new()
	if connection.has("coach") or connection.has("chute"):
		return super._make_mouth()
	if connection.has("return_line"):
		if not connection.has("vent") and locked():
			return _unmarked()
	elif connection.has("trailhead"):
		if connection.deep and not GameManager.chart_has_room(circuit.scene_file_path, connection.target):
			return _unmarked()
	elif not connection.get("spine", false):
		return _unmarked()
	return Wayside.new()


func _unmarked() -> TrailProp:
	if circuit.encounter_chapter < 4:
		return super._make_mouth()
	var hollow := Wayside.new()
	hollow.unmarked = true
	return hollow


func _refresh() -> void:
	super._refresh()
	if fixture:
		fixture.modulate = Color("#8297ac") if locked() else Color.WHITE
		reflected.enabled = not locked()
	if is_instance_valid(carriage):
		carriage.power(not locked())
	if connection.has("vent"):
		var unseated := not visible and not locked()
		visible = not locked()
		if unseated:
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.42)
			SoundManager.play_pipe(0)
	if connection.has("chute"):
		var closed := not visible
		visible = not locked()
		if arch and closed and visible:
			var day := arch.modulate
			arch.modulate = Color("#90a5b900")
			create_tween().tween_property(arch, "modulate", day, 0.45)


func guide_rider(toward: bool) -> void:
	mouth.guide_rider(toward)
	if locked():
		prompt_label.text = "查看封门"
	elif mouth.leads_uphill or connection.target == "east":
		prompt_label.text = passage_verb
	elif connection.target == circuit.arrived_from or connection.returning:
		prompt_label.text = "返回" + connection.name
	else:
		prompt_label.text = "岔路 · " + connection.name


func calls_ahead() -> bool:
	return super.calls_ahead() and mouth is Wayside and mouth.leads_uphill


func can_focus() -> bool:
	# Steps on a service return can be closer than the height of a door.
	# Keep the full reach along a slope, never through the sill above it.
	return visible and not ((fixture or connection.has("skylight")) and locked()) \
			and super.can_focus() and Lane.share_lane(rider, self, Vector2.UP * 18)


func use_focused() -> void:
	if not can_focus():
		return
	if locked():
		if connection.has("lamp"):
			read_aloud(rider, "往" + connection.name, missing_part)
			return
		InteractionFocus.observe(self, missing_part)
		return
	circuit.depart(self)
