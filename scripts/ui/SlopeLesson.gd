extends "res://scripts/ui/TrailGesture.gd"

# A technique only competes for the idle line while its grip is in reach.
# Real interaction targets, including locked doors, keep first refusal.
var _source: Node2D
var _word := ""
var _tick := -1
var _learned := {}
var _landmark := false
var _show_keys := false


# At a fork the short description explains where an action leads.
# The player may turn off button tips without losing this information.
func fork(source: Node2D, action: String, word: String) -> void:
	suggest(source, action, word, true)


func suggest(source: Node2D, action: String, word: String, landmark := false) -> void:
	if (not landmark and not TrailOptions.values.input_hints) or _learned.has(word):
		return
	_source = source
	_tick = Engine.get_physics_frames()
	if _word != word or _action != action or _landmark != landmark or _show_keys != TrailOptions.values.input_hints:
		_landmark = landmark
		_show_keys = TrailOptions.values.input_hints
		_word = word
		_action = action
		_refresh()


func knows(word: String) -> bool:
	return _learned.has(word)


func learned(word: String) -> void:
	_learned[word] = true
	if _word == word:
		_offer("")


func _process(_dt: float) -> void:
	if _action.is_empty():
		return
	if _tick != Engine.get_physics_frames() or not is_instance_valid(_source) \
			or not _source.is_visible_in_tree() or (not _landmark and not TrailOptions.values.input_hints):
		_offer("")


func _refresh() -> void:
	super._refresh()
	if not _action.is_empty():
		InteractionFocus.idle_caption = _word
		if not TrailOptions.values.input_hints:
			InteractionFocus.idle_keys = ""
