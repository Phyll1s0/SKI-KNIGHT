extends "res://scripts/systems/TraverseStation.gd"

const Guide := preload("res://scripts/systems/MountainJourney.gd")
const Ledger := preload("res://scripts/ui/MailWaybill.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")

var waybill: Ledger
var route: Book


func _ready() -> void:
	super._ready()
	var zone := destination.get_file().get_basename()
	route = load("res://scripts/patrol/%sBook.gd" % Guide.BOOKS[zone]).new()
	if route.coach_stops(destination).size() > 1:
		post.hide()
		preload("res://scripts/patrol/MailCoach.gd").park(self)
		_refresh()


func _refresh() -> void:
	super._refresh()
	if has_node("MailCoach"):
		prompt_label.text = "[%s] 搭邮橇" % KeybindManager.get_prompt_text("interact")


func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked() or get_tree().paused:
		return
	var stops := route.coach_stops(destination)
	if stops.size() < 2:
		super.use_focused()
		return
	if not waybill:
		waybill = Ledger.new()
		add_child(waybill)
		waybill.embark.connect(_ride)
	waybill.open(route, destination, stops)


func _ride(chosen: String) -> void:
	for stop in route.coach_stops(destination):
		if stop.spawn == chosen:
			landing = chosen
			super.use_focused()
			return
