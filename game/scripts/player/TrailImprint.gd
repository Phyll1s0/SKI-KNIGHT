extends RefCounted

# Kept per rider rather than per room. Only completed impressions reach
# StoryLogManager: loading a slot never restores half a takeoff or a brake.
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Turn := preload("res://scripts/player/SkiTurn.gd")
const NAMES := ["powder", "ice", "track", "scree", "slush"]
var _id := 0
var _kind := -1
var _origin := Vector2.INF
var _previous := Vector2.INF
var _duration := 0.0
var _observed := false
var _skidded := false
var _first_ice: Dictionary
var _low_y := -INF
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
	_first_ice = {}
	_skidded = false


func take_wind(body: CharacterBody2D) -> void:
	StoryLogManager.record_terrain("wind", GameManager.current_room_name)
	if not body._double_jump_used and _wind == INF:
		_wind = body._last_grounded_y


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
	var climbing := at.y < _previous.y
	if id != _id or travel > 72:
		if _kind == Patch.SLUSH and _observed and travel <= 72 and body.is_on_floor() \
				and absf(incoming) >= 300 and EquipmentManager.has_equipment(EquipmentManager.Slot.SUIT) \
				and EquipmentManager.refit_rank(EquipmentManager.Slot.SUIT) > 0:
			StoryLogManager.record_terrain("slush", _site, "dry_exit")
		_origin = at
		_duration = 0.0
		_skidded = false
		_first_ice = {}
		_low_y = at.y
		_climbed = false
		_observed = false
		_into_drift = false
		_id = id
		_kind = patch.kind if patch else -1
		_site = GameManager.current_room_name
	elif travel > 0.08:
		_duration += dt
		# Long ruts can dip below their entrance before climbing out.
		if _kind == Patch.TRACK and at.y > _previous.y:
			_low_y = at.y
	_previous = at
	if not patch:
		_landed = false
		return
	if _kind == Patch.ICE and Input.is_action_pressed("brake"):
		_ice_brake(body, incoming)
	var landing_here := _kind == Patch.POWDER and _landed
	_landed = false
	if not _observed and (_duration >= 0.12 or at.distance_to(_origin) >= 48 or landing_here):
		var event := "landed" if landing_here else ""
		if _skidded:
			event = "missed_stop"
		var found := StoryLogManager.record_terrain(NAMES[_kind], _site, event)
		if found and _kind == Patch.ICE and event.is_empty() and not SkillManager.can_brake_on_ice():
			_first_ice = StoryLogManager.snow_notes.pages.ice
		_observed = true
	if landing_here:
		_into_drift = true
	if _into_drift:
		if body.velocity.x == 0.0:
			if body._brake_held and (landing_here or incoming != 0.0):
				StoryLogManager.record_terrain("powder", _site, "soft_stop")
			_into_drift = false
		elif body.velocity.x * incoming <= 0 or absf(body.velocity.x) > absf(incoming):
			_into_drift = false
	if _kind == Patch.TRACK and _observed and not _climbed and climbing and at.y <= _low_y - 48 \
			and absf(incoming) > 300 and EquipmentManager.refit_rank(EquipmentManager.Slot.SNOWBOARD) > 0:
		StoryLogManager.record_terrain("track", _site, "wax_climb")
		_climbed = true


func _ice_brake(body: CharacterBody2D, incoming: float) -> void:
	if body._brake_held:
		if incoming != 0.0 and body.velocity.x == 0.0:
			var stop := "carve_stop" if SkillManager.carving_all_surface_brake() else "parallel_stop"
			StoryLogManager.record_terrain("ice", _site, stop)
	elif not _skidded and absf(incoming) >= Turn.ICE_STRIDE and body.velocity.x != 0.0:
		# A tap can precede discovery or follow it on this same piece of ice.
		_skidded = true
		if not _first_ice.is_empty():
			StoryLogManager.record_initial_skid(_first_ice)
