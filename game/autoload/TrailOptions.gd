extends Node

# macOS can still report the old mode for several draws after set_mode.
# Serialize requests; a second click changes the desired state, not the
# transition already in flight. A green-button change needs no new request.
const WINDOW_GRACE_MS := 3500
signal fullscreen_changed(active: bool)

const FILE := "user://trail_settings.cfg"
const MIX := {"music":"Score", "effects":"Trail", "combat":"Combat"}
const DEFAULTS := {"snow":true, "titles":true, "fullscreen":false, "music":100.0,
	"effects":100.0, "combat":50.0, "deadzone":0.15, "steady_brake":false, "long_edge":false, "input_hints":false}
var values := DEFAULTS.duplicate()
var _write_delay := Timer.new()
var _requested_mode := -1
var _wait_until := 0

func _ready() -> void:
	_write_delay.one_shot = true
	_write_delay.process_mode = Node.PROCESS_MODE_ALWAYS
	_write_delay.timeout.connect(_write)
	add_child(_write_delay)
	for bus in MIX.values():
		if AudioServer.get_bus_index(bus) < 0:
			# Grow in place. Web sample playback inserts add_bus(-1) before
			# Master and would attenuate the whole mix with the last fader.
			AudioServer.bus_count += 1
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	_shape_mix()
	var settings := ConfigFile.new()
	if settings.load(FILE) == OK:
		values = _preferences(settings)
	for key in values: _apply(key)
	_track_window()

func _shape_mix() -> void:
	const CEILING := -2.0
	# Round off cymbals and sustained upper strings, leave bass and melody intact.
	const CURVE := [0.0, 0.0, 0.0, 0.0, 0.0, -0.5, -1.8, -3.5, -3.0, -2.0]
	if OS.has_feature("web"):
		# Web samples bypass Godot's rack. Only the engine's local JS scope
		# exposes its sample buses; pass numeric mix settings, never player input.
		var installed = JavaScriptBridge.eval(
			"typeof GodotAudio !== 'undefined' && window.installTrailMix?.(GodotAudio,%d,%s,%f)" % [
				AudioServer.get_bus_index("Score"), JSON.stringify(CURVE), CEILING], false)
		# The Web bridge can return JS booleans as 0/1, or nil without the shell.
		if not installed:
			push_warning("Web sample rack unavailable; using source trims.")
		return
	var eq := AudioEffectEQ10.new()
	for band in CURVE.size():
		eq.set_band_gain_db(band, CURVE[band])
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Score"), eq)
	var peak := AudioEffectHardLimiter.new()
	peak.ceiling_db = CEILING
	AudioServer.add_bus_effect(0, peak)

func _preferences(settings: ConfigFile) -> Dictionary:
	var saved := DEFAULTS.duplicate()
	for key in DEFAULTS:
		var value: Variant = settings.get_value("options",key,DEFAULTS[key])
		if key in MIX and (value is float or value is int) and is_finite(float(value)):
			saved[key] = clampf(float(value),0.0,100.0)
		elif key not in MIX and typeof(value) == typeof(DEFAULTS[key]):
			saved[key] = value
	# Previously all sound effects shared one slider. Preserve a quiet or muted save.
	if not settings.has_section_key("options","combat"):
		saved.combat = saved.effects * DEFAULTS.combat / 100.0
	return saved

func change(key: String, value: Variant) -> void:
	values[key] = value
	_apply(key)
	if key in MIX or key == "deadzone":
		_write_delay.start(0.25)
	else:
		_write()

func flush() -> void:
	if not _write_delay.is_stopped():
		_write()

func _exit_tree() -> void:
	flush()

func _write() -> void:
	_write_delay.stop()
	var settings := ConfigFile.new()
	for option in values: settings.set_value("options",option,values[option])
	if settings.save(FILE)!=OK: push_warning("Could not save trail preferences")

func _apply(key: String) -> void:
	match key:
		"music","effects","combat":
			var bus := AudioServer.get_bus_index(MIX[key])
			var level := clampf(values[key],0,100)
			AudioServer.set_bus_mute(bus,level==0)
			AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(0.001,level/100.0)))
		"deadzone":
			for action in ["move_left","move_right","ui_left","ui_right","ui_up","ui_down"]:
				InputMap.action_set_deadzone(action,clampf(values.deadzone,0.05,0.5))
		"fullscreen":
			fullscreen_changed.emit(values.fullscreen)
			_apply_window()


func _track_window() -> void:
	if not _has_window():
		return
	var watch := Timer.new()
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	watch.ignore_time_scale = true
	watch.wait_time = 0.25
	watch.timeout.connect(refresh_window)
	add_child(watch)
	watch.start()


func _has_window() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() not in ["headless", "web"]


func _window_mode() -> int:
	return DisplayServer.window_get_mode()


func _send_window_mode(active: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if active else DisplayServer.WINDOW_MODE_WINDOWED)


func _fullscreen(mode: int) -> bool:
	return mode in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


func _apply_window() -> void:
	if not _has_window() or _requested_mode != -1 or _fullscreen(_window_mode()) == values.fullscreen:
		return
	_requested_mode = int(values.fullscreen)
	_wait_until = Time.get_ticks_msec() + WINDOW_GRACE_MS
	_send_window_mode(values.fullscreen)


func refresh_window() -> void:
	if not _has_window():
		return
	var mode := _window_mode()
	if mode == DisplayServer.WINDOW_MODE_MINIMIZED:
		return
	var actual := _fullscreen(mode)
	if _requested_mode != -1:
		if int(actual) == _requested_mode:
			_requested_mode = -1
			if actual != values.fullscreen:
				_apply_window()
			return
		if Time.get_ticks_msec() < _wait_until:
			return
		_requested_mode = -1
	if values.fullscreen != actual:
		values.fullscreen = actual
		fullscreen_changed.emit(actual)
		_write()
