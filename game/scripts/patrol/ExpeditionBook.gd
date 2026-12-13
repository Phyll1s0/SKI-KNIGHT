extends "res://scripts/patrol/PassBook.gd"

# An excursion has its own colour, hand-off points, and a way out. Joining
# them after all the old runs keeps the physical coordinates of older saves.
const Objects := preload("res://scripts/patrol/SideGoods.gd")
var _plate: String
var _archive: int

func season(plate: String, backdrop: int) -> void:
	_plate = plate
	_archive = backdrop

func reach(id: String, label: String, station: Vector2, sky: int, bends: Array, secret := false) -> Dictionary:
	var route := trail(id, label, station, _archive if sky < 0 else sky, bends, HIDDEN if secret else SIDE)
	if sky < 0:
		route["print"] = _plate
	route.assignment = _plate
	return route

func link(a: Dictionary, b: Dictionary, from := RIGHT, to := LEFT, flag := "", hint := "", back := "") -> void:
	var detail := {} if hint.is_empty() else {"hint":hint}
	connect_route(a,from,b,to,flag,back,detail)

func relay(r: Dictionary, i: int, key: String, art: int, verb: String, options := {}) -> Dictionary:
	var detail := {"object":art,"verb":verb}
	detail.merge(options,true)
	var item := stop(r,i,"relay",key,"",detail)
	if item.has("story"):
		collectables[key] = r.id
	return item

func reward(r: Dictionary, i: int, art: int, verb: String, title: String, words: String, needs: Array, hint: String) -> void:
	var item := relay(r,i,_plate,art,verb,
		{"story":words, "paper":"山景", "requires":needs, "hint":hint, "finish":true})
	item.label = title

func dispatch(r: Dictionary, i: int, flag: String, goal: String, cargo: int, verb: String) -> void:
	relay(r,i,flag,cargo,verb,{"dispatch":goal})

func signal_run(r: Dictionary, i: int, flag: String, pace: float) -> void:
	var section: Dictionary = r.sections[i]
	assert(section.act in [POSTS,CARVE,GLIDE,RUSH,DRUM])
	section.signal = flag
	section.pace = pace

func join(r: Dictionary, i: int, target: Dictionary, unlock: String, needs: Array, hint: String, art: int) -> void:
	relay(r,i,unlock,art,"启程",{"requires":needs,"hint":hint})
	link(r,target,RIGHT,LEFT,unlock,hint)

func carillon(r: Dictionary, i: int, flag: String, tone: int) -> void:
	assert(r.sections[i].act == DRUM)
	signal_run(r,i,flag,0)
	r.sections[i].tone = tone

func scale_stop(r: Dictionary, i: int, flag: String, cargo: String) -> void:
	stop(r,i,"scale",flag,"",{"needs":cargo})

func leap(r: Dictionary, i: int, flag: String) -> void:
	assert(r.sections[i].act==TRAVERSE)
	r.sections[i].leap = flag
