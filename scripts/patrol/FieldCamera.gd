extends Node2D

# The pedal has no collision and never borrows the interact action.
# The vernier can trip it optically on a jump. Retakes need a gesture,
# so coasting back to the gate won't replace a good shot.
const Blade := preload("res://scripts/player/RiderVfx.gd")
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Clock := preload("res://scripts/patrol/VesperLift.gd")
const Lake := preload("res://scripts/patrol/LakeSignal.gd")
const Fox := preload("res://scripts/patrol/FoxGrove.gd")
const Dog := preload("res://scripts/patrol/RescueLead.gd")
const Tripod := preload("res://scripts/effects/DryingLine.gd")
const PRESSES := {"dawn_scope":18070, "shadow_cup":16364, "brass_ridge":5280}
const LINE := "axle_ledge"
const BATH := 14428.0
const DEVELOPED := "ridgeline_prints"

var _table := Tripod.new()
var _actor: CharacterBody2D
var _room: Dictionary
var _album: Album
var _last := Vector2.INF
var _armed := true
var _cooldown := 0.0
var _rest := 0.0
var _last_note := ""
var _shown := {}
var _slice := -1
var _hold := 0.0
var _left := false
var _waiting := false


static func lay(room: Dictionary) -> void:
	if room.id != LINE and room.id not in PRESSES:
		return
	var x: float = BATH if room.id == LINE else PRESSES[room.id]
	room.photography = Land.foot(room.ground, x)
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(room.photography + Vector2.UP * (374 if room.id == LINE else 244))
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("photography"):
		return
	var studio := new()
	studio.name = "FieldCamera"
	studio._actor = wing.rider
	studio._room = wing.route
	studio._album = StoryLogManager.ridge_album
	studio.position = wing.route.photography
	studio.process_physics_priority = wing.rider.process_physics_priority + 2
	studio.z_index = -2
	wing.add_child(studio)
	studio.add_child(studio._table)
	if wing.route.id == LINE:
		studio._table.hang(wing, studio._album.pictures, PRESSES, GameManager.has_story_flag(DEVELOPED))
	else:
		studio._table.plant(wing.route, studio._album.pictures.get(wing.route.id, {}))


func _company() -> bool:
	match _room.id:
		"dawn_scope":
			for key in Fox.GROVES:
				if GameManager.has_story_flag(Fox.harvest(key)):
					return true
		"shadow_cup":
			return Clock.complete() or Lake.complete("moor_line") or Lake.complete("colour_pass") \
					or Lake.complete("undertone") or Lake.complete("shadow_cup")
		"brass_ridge":
			return GameManager.has_story_flag(Dog.FREE)
	return false


func _physics_process(dt: float) -> void:
	var foot := to_local(_actor.global_position) + Vector2.DOWN * 24
	var live: bool = _actor.can_take_trail_action() and foot.distance_to(_last) < 126
	_last = foot
	if absf(foot.x) > 1370:
		_armed = true
		_slice = -1
		_waiting = false
		_rest = 0.0
		_cooldown = 0.0
		return
	if _room.id == LINE:
		if live:
			_develop(foot)
		_table.sway(dt, foot)
	else:
		_trip(foot, live, dt)
	_look(dt, foot, live)


# A quiet look at the bench identifies one missing view. Use the name
# already on this map, and never queue directions behind a conversation.
func _look(dt: float, foot: Vector2, live: bool) -> void:
	if not live or not TrailOptions.values.input_hints or not _actor.is_on_floor() \
			or absf(_actor.velocity.x) > 42 or absf(foot.x) > 371 \
			or get_tree().has_group("story_echo"):
		_rest = 0.0
		return
	var spot: Vector2 = _room.photography
	if absf(Land.foot(_room.ground, spot.x + foot.x).y - spot.y - foot.y) > 18:
		_rest = 0.0
		return
	var note := _caption(foot.x)
	if note != _last_note:
		_rest = 0.0
		_last_note = note
	if note.is_empty() or _shown.has(note):
		return
	_rest += dt
	if _rest < 0.84:
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(note)
		_shown[note] = true


func _caption(x: float) -> String:
	if _room.id != LINE:
		if not _album.pictures.has(_room.id):
			return "滑过红踏板，留下雪影。"
		if GameManager.has_story_flag("moon_vernier") or GameManager.has_story_flag("lunar_drive"):
			return "踏板上起跳或挥剑，换一张。"
		return "在红踏板上挥剑，换一张。"
	var missing := _table.missing_view(x)
	var routes: Dictionary = get_parent().book.routes
	if not missing.is_empty():
		return "去%s的红踏板上留影。" % routes[missing].name
	if Album.lit():
		return "%s，雪橇亮了。" % routes.wane_dock.name
	return "去%s，跟着光影滑。" % routes.crossbeam.name


# A short exposure straddles the pedal. A skier arriving just as the
# blade comes down still gets their own cut, not the recovery drawing.
# Keep only an actual forward-facing cel from this continuous approach.
func _swing_frame(foot: Vector2, live: bool, lamp: bool, dt: float) -> void:
	_hold = maxf(0.0, _hold - dt)
	var facing: bool = _actor.sprite.flip_h
	if not live or not _actor.is_on_floor() or foot.y < -39 or foot.y > 17 \
			or absf(foot.x) > (210 if lamp else 164):
		_slice = -1
		_waiting = false
		return
	var leaving := absf(foot.x) > 43 and foot.x * _actor.velocity.x >= 0
	if _hold <= 0 or _left != facing or (leaving and not _waiting):
		_slice = -1
		_waiting = false
	if _actor._is_attacking and _actor.attack_area.monitoring:
		var frame: int = _actor.sprite.frame
		if Blade.blade_tip(frame).x > Blade.blade_tip(_slice).x:
			_slice = frame
		# On the uphill plate a cut slows the last few strides. Allow
		# time to reach the pedal, never a second separate approach.
		var speed := maxf(100, absf(_actor.velocity.x))
		_hold = clampf((absf(foot.x) - 20) / speed, 0.14, 0.37)
		_left = facing


# Wait only through the wind-up. Never turn a near miss into a print.
func _exposed(trip: bool, foot: Vector2) -> bool:
	if not trip and not _waiting:
		return false
	if _actor.is_on_floor() and _actor._is_attacking and absf(foot.x) < 124 \
			and Blade.blade_tip(_slice).x < 91:
		if not _waiting:
			_left = _actor.sprite.flip_h
			_hold = 0.14
			_waiting = true
		return false
	_waiting = false
	return true


func _trip(foot: Vector2, live: bool, dt: float) -> void:
	var pressing := absf(foot.x) < 43 and foot.y < 15 and foot.y > -17 and _actor.is_on_floor()
	var remote := GameManager.has_story_flag("moon_vernier") or GameManager.has_story_flag("lunar_drive")
	var hovering := absf(foot.x) < 98 and foot.y < -22 and foot.y > -313 and not _actor.is_on_floor()
	_cooldown = maxf(0, _cooldown - dt)
	if absf(foot.x) > 180:
		_armed = true
	var lamp := Gifts.active(Gifts.LAMP)
	_swing_frame(foot, live, lamp, dt)
	# Braking to look at a print must not replace the shot with an idle
	# stance. A new cut over the pedal or a deliberate leap can retake it.
	var seen := _album.pictures.has(_room.id)
	var cutting: bool = _actor._is_attacking and _actor.attack_area.monitoring
	var reach := 114.0 if lamp else 61.0
	var pose := cutting and absf(foot.x) < reach and foot.y < 16 and foot.y > -85
	var first := _armed and not seen and (pressing or (remote and hovering))
	var retake := seen and (pose or (remote and hovering and _actor.velocity.y < -85 and Input.is_action_pressed("jump")))
	if live and _cooldown <= 0 and _exposed(first or retake, foot):
		_armed = false
		_cooldown = 0.59
		_album.expose(_room.id, _actor, _company(), _slice)
		_slice = -1
		_table.release_shutter(_room, _album.pictures[_room.id], foot)
		SoundManager.play_clasp()
		SaveSystem.save_ridge_album()
	_table.track(dt, foot, pressing, remote, lamp)


func _develop(foot: Vector2) -> void:
	if _album.pictures.size() < Album.STOPS.size() or GameManager.has_story_flag(DEVELOPED):
		return
	if absf(foot.x) > 117 or absf(foot.y) > 23 or not _actor.is_on_floor():
		return
	GameManager.set_story_flag(DEVELOPED)
	_table.warm()
	GameManager.heal(18)
	SoundManager.play_home_bell(true)
	SaveSystem.save()
