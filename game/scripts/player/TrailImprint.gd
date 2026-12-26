extends RefCounted

# Kept per rider rather than per room. Only completed impressions reach
# StoryLogManager: loading a slot never restores half a takeoff or a brake.
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const NAMES := ["powder", "ice", "track", "scree", "slush"]
var _id := 0
var _kind := -1
var _origin := Vector2.INF
var _previous := Vector2.INF
var _duration := 0.0
var _observed := false
var _pressed := false
var _climbed := false
var _landed := false
var _into_drift := false
var _wind := INF
var _site := ""


func reset() -> void:
	_id = 0
	_kind = -1
	_previous = Vector2.INF
	_wind = INF
	_landed = false
	_into_drift = false
	_observed = false


func take_wind(body: CharacterBody2D) -> void:
	if not body._double_jump_used and _wind == INF:
		_wind = body.global_position.y
		StoryLogManager.record_terrain("wind", GameManager.current_room_name)


func turn(icy: bool) -> void:
	if icy:
		StoryLogManager.record_terrain("ice", GameManager.current_room_name, "carve_turn")
	else:
		# Ordinary snow has no page. Annotate a real, previously seen trail.
		var key := "powder" if _kind == Patch.POWDER else "track"
		if not StoryLogManager.snow_notes.pages.has(key):
			key = "track" if key == "powder" else "powder"
		StoryLogManager.record_terrain(key, _site, "slope_turn")


func landing(drop: float) -> void:
	_landed = drop > 55.0


func sample(body: CharacterBody2D, patch: Patch, dt: float, incoming: float) -> void:
	if body._hurt_control_timer > 0 or body._stagger_timer > 0 or body._lab_brake:
		reset()
		return
	var at := body.global_position
	if body.is_on_floor() and _wind != INF:
		if body._double_jump_used and at.y < _wind - 70:
			StoryLogManager.record_terrain("wind", GameManager.current_room_name, "double_lift")
		_wind = INF
	var id := patch.get_instance_id() if patch else 0
	var travel := at.distance_to(_previous)
	if id != _id or travel > 72:
		if _kind == Patch.SLUSH and _observed and travel <= 72 and body.is_on_floor() \
				and absf(incoming) >= 300 and EquipmentManager.has_equipment(EquipmentManager.Slot.SUIT) \
				and EquipmentManager.refit_rank(EquipmentManager.Slot.SUIT) > 0:
			StoryLogManager.record_terrain("slush", _site, "dry_exit")
		_origin = at
		_duration = 0.0
		_pressed = false
		_climbed = false
		_observed = false
		_into_drift = false
		_id = id
		_kind = patch.kind if patch else -1
		_site = GameManager.current_room_name
	elif travel > 0.08:
		_duration += dt
	_previous = at
	if not patch:
		_landed = false
		return
	if not Input.is_action_pressed("brake"):
		_pressed = false
	elif absf(incoming) > 72:
		_pressed = true
	if _kind == Patch.ICE and _pressed and body._brake_held and absf(body.velocity.x) < 1:
		var stop := "carve_stop" if SkillManager.carving_all_surface_brake() else "parallel_stop"
		StoryLogManager.record_terrain("ice", _site, stop)
		_pressed = false
	var landing_here := _kind == Patch.POWDER and _landed
	_landed = false
	if not _observed and (_duration >= 0.12 or at.distance_to(_origin) >= 48 or landing_here):
		var event := "landed" if landing_here else ""
		if _kind == Patch.ICE and _pressed and not SkillManager.can_brake_on_ice():
			event = "missed_stop"
		StoryLogManager.record_terrain(NAMES[_kind], _site, event)
		_observed = true
	if landing_here:
		_into_drift = true
	if _kind == Patch.POWDER and _observed and _into_drift and body._brake_held and absf(body.velocity.x) < 1:
		StoryLogManager.record_terrain("powder", _site, "soft_stop")
		_into_drift = false
	if _kind == Patch.TRACK and _observed and not _climbed and at.y < _origin.y - 48 and absf(incoming) > 300 \
			and EquipmentManager.refit_rank(EquipmentManager.Slot.SNOWBOARD) > 0:
		StoryLogManager.record_terrain("track", _site, "wax_climb")
		_climbed = true
