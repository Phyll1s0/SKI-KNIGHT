extends Node

const FILE := "user://trail_settings.cfg"
const DEFAULTS := {"snow":true, "titles":true, "fullscreen":false, "music":100.0,
	"effects":100.0, "deadzone":0.15, "steady_brake":false, "long_edge":false}
var values := DEFAULTS.duplicate()

func _ready() -> void:
	for bus in ["Score","Trail"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	var settings := ConfigFile.new()
	if settings.load(FILE) == OK:
		for key in DEFAULTS:
			var value: Variant = settings.get_value("options",key,DEFAULTS[key])
			if typeof(value)==typeof(DEFAULTS[key]): values[key]=value
	for key in values: _apply(key)

func change(key: String, value: Variant) -> void:
	values[key] = value
	_apply(key)
	var settings := ConfigFile.new()
	for option in values: settings.set_value("options",option,values[option])
	if settings.save(FILE)!=OK: push_warning("Could not save trail preferences")

func _apply(key: String) -> void:
	match key:
		"music","effects":
			var bus := AudioServer.get_bus_index("Score" if key=="music" else "Trail")
			var level := clampf(values[key],0,100)
			AudioServer.set_bus_mute(bus,level==0)
			AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(0.001,level/100.0)))
		"deadzone":
			for action in ["move_left","move_right"]:
				InputMap.action_set_deadzone(action,clampf(values.deadzone,0.05,0.5))
		"fullscreen":
			if DisplayServer.get_name() not in ["headless","web"] and not OS.has_feature("web"):
				var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
				if DisplayServer.window_get_mode()!=mode: DisplayServer.window_set_mode(mode)
