extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Sap := preload("res://scripts/patrol/OrchardDraftSap.gd")

const WARM := "orchard_glasshouse"
const WAXED := "orchard_spout"
const HOUSE := 15500.0
const TRAY := 15780.0
const FLUE := 16480.0
const DROP := Vector2(6790, 780)

var _rider: CharacterBody2D
var _ground: PackedVector2Array
var _rails: Array[PackedVector2Array]
var _glass: Polygon2D
var _sap: Sap
var _tracks: Array[Patch] = []
var _hot := false
var _in_house := false
var _bank := 0
var _caught := false


static func lay(room: Dictionary) -> void:
	if room.chapter != 1 or room.has("orchard"):
		return
	var rails: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	match room.id:
		"pink_pitch":
			# A low western eave for an ordinary hop, a high eastern sill for
			# the return on the flue. Both ends land short of the old doors.
			rails.append(Land.shelf(room, Span.TIMBER, PackedVector2Array([
				Vector2(14620, 786), Vector2(14930, 754), Vector2(15310, 709),
				Vector2(15690, 709), Vector2(16070, 743), Vector2(16400, 772)])))
			views.append(Land.foot(rails[0], HOUSE) + Vector2.UP * 96)
			views.append(Land.foot(rails[0], 16120))
		"spout_run":
			# Leave the last switchback step and the wind section intact.
			rails.append(Land.shelf(room, Span.TRESTLE, PackedVector2Array([
				Vector2(5880, 865), Vector2(6170, 890), Vector2(6360, 926),
				Vector2(6500, 956), Vector2(6630, 956)])))
			rails.append(Land.shelf(room, Span.TRESTLE, PackedVector2Array([
				Vector2(6950, 912), Vector2(7120, 912), Vector2(7470, 841),
				Vector2(7770, 837)])))
			views.append(DROP + Vector2.UP * 48)
		_:
			return
	room.orchard = rails
	room.vistas = views


static func dress(wing) -> void:
	if wing.route.chapter != 1 or not wing.route.has("orchard"):
		return
	var rig := new()
	rig.name = "OrchardDraft"
	rig._ground = wing.ground
	rig._rails = wing.route.orchard
	rig._rider = wing.rider
	rig.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(rig)


func _ready() -> void:
	_hot = GameManager.has_story_flag(WARM)
	_sap = Sap.new()
	_sap.z_index = -2
	add_child(_sap)
	if _rails.size() == 1:
		_glass = Art.plant(self, _rails[0], HOUSE, Art.GLASSHOUSE)
		_sap.greenhouse(Land.foot(_rails[0], TRAY), Land.foot(_ground, TRAY), Land.foot(_ground, FLUE))
	else:
		var pine := Art.plant(self, _rails[0], 6340, Art.SAP)
		_sap.spout(DROP, pine.position, _rails[1])
	for bed in _rails:
		var width := bed[-1].x - bed[0].x
		_tracks.append(Patch.place(self, _rider, bed, bed[0].x + width * 0.5, width - 24, Patch.TRACK, true))
	_refresh()


func _refresh() -> void:
	var waxed := GameManager.has_story_flag(WAXED)
	if _glass:
		_glass.modulate = Color(1.22, 1.07, 0.92) if _hot else Color("#859fbf")
	_sap.heat(_hot)
	for strip in _tracks:
		strip.engaged = _hot if _glass else waxed
		strip.visible = strip.engaged


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var near := absf(foot.x - (TRAY if _glass else DROP.x)) < 1920
	_sap.flow(dt, near)
	if not near or _rider._is_dead or _rider.is_traversing_depth() or _rider.aboard_balloon \
			or _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		_bank = 0
		_caught = false
		_in_house = false
		return
	if _glass:
		_greenhouse(foot)
	else:
		_crossing(foot)


func _on(bed: PackedVector2Array, foot: Vector2) -> bool:
	return foot.x >= bed[0].x and foot.x <= bed[-1].x and absf(foot.y - Land.foot(bed, foot.x).y) < 3.0


func _greenhouse(foot: Vector2) -> void:
	if _rider.is_on_floor():
		if not _hot and absf(foot.x - TRAY) < 54 and _on(_ground, foot) and absf(_rider.velocity.x) > 45:
			_hot = true
			_refresh()
		var inside := _hot and absf(foot.x - HOUSE) < 82 and _on(_rails[0], foot)
		if inside and not _in_house:
			if not GameManager.has_story_flag(WARM):
				GameManager.set_story_flag(WARM)
				SaveSystem.save()
			_rider.warm_runners()
			_sap.burst(foot)
		_in_house = inside
		return
	# Only lift a fresh jump pushing into the eave, never a passing ski,
	# a cut jump, or a jump off the high roof at the same longitude.
	if not _hot or _rider.velocity.y > _rider.jump_force or _rider._double_jump_used \
			or Input.is_action_pressed("brake") or not Input.is_action_pressed("jump") \
			or Input.get_axis("move_left", "move_right") >= 0 or _rider.velocity.x > 0:
		return
	var launch: Vector2 = _rider._wind_foot
	if not launch.is_finite():
		return
	launch = to_local(launch)
	if absf(launch.x - FLUE) <= 105 and _on(_ground, launch):
		_rider._wind_foot = Vector2.INF
		_rider.velocity.y = _rider.jump_force * 1.30
		_rider.velocity.x = minf(-305, _rider.velocity.x)
		_sap.burst(launch)


func _crossing(foot: Vector2) -> void:
	if _rider.is_on_floor():
		var side := 0
		if _on(_rails[0], foot):
			side = -1
		elif _on(_rails[1], foot):
			side = 1
		if _caught and _bank * side < 0:
			if not GameManager.has_story_flag(WAXED):
				GameManager.set_story_flag(WAXED)
				SaveSystem.save()
				_refresh()
			_sap.burst(foot)
		_caught = false
		_bank = side
		return
	if _bank == 0 or _caught or _rider.velocity.x * _bank >= 0 or Input.is_action_pressed("brake"):
		return
	# Cold pitch clings to the tap. After the house breathes, its longer
	# thread can be taken on the skis without touching the blade.
	var skim := _hot and absf(foot.x - DROP.x) < 32 and foot.y >= DROP.y - 44 and foot.y <= DROP.y + 95
	if skim or Blade.cut_reaches(_rider, to_global(DROP), Vector2(21, 29)):
		_caught = true
		_rider.warm_runners()
		_sap.burst(DROP)
