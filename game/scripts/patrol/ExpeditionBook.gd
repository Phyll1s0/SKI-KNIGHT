extends "res://scripts/patrol/PassBook.gd"

# An excursion has its own colour, hand-off points, and a way out. Joining
# them after all the old runs keeps the physical coordinates of older saves.
const Objects := preload("res://scripts/patrol/SideGoods.gd")
enum Passage { CHUTE, MAIL_CAR, SKYLIGHT }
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
	# Mark both ends of the first crossing, never an exit unlocked from inside.
	if not a.has("assignment") and b.has("assignment"):
		a.ports[-1].trailhead = b.assignment
		b.ports[-1].trailhead = b.assignment
	elif a.has("assignment") and not b.has("assignment"):
		a.ports[-1].return_line = a.assignment
		b.ports[-1].return_line = a.assignment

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

# A failed fitting can reveal a two-way service passage. The far sill is
# below the workbench, so the original climb and the part are still required.
func relief(here: Dictionary, lip: Vector2, there: Dictionary, foot: Vector2, latch: String,
		verb: String, return_latch := "") -> void:
	connect_landings(here, lip, there, foot, latch, latch if return_latch.is_empty() else return_latch)
	for room in [here, there]:
		room.ports[-1].vent = verb
		room.ports[-1].return_line = here.get("assignment", "")
		room.exits[-1].kind = "shortcut"
		room.exits[-1].concealed_valve = true


func recall(here: Dictionary, bench: Dictionary, there: Dictionary, part: Dictionary, verb: String) -> void:
	assert(here.stops.has(bench) and there.stops.has(part))
	assert(here.get("assignment", "") == there.get("assignment", ""))
	# Tuck the return into the previous step, in view of the hands at the bench.
	# Land.span crowns a deck above its centre anchor, like the top step.
	var lip: Vector2 = here.sections[bench.section].steps[-2] + Vector2.UP * 6.0
	bench.opens = part.flag + "_relief"
	bench.recall = {"room": there.id, "missing": part.flag}
	relief(here, lip, there, base(there, part.section, 0.108), bench.opens, verb)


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


# Finish high, leave on skis, and come back to the trunk ahead of the next
# decision. A shortcut cannot open from below until it has been skied.
func run_home(
	id: String, title_text: String, station: Vector2, key: String,
	source: String, target: String, landing: int, bends: Array
) -> void:
	var high: Dictionary = routes[source]
	var low: Dictionary = routes[target]
	var run := trail(id, title_text, station, 0, bends, DESCENT)
	run.assignment = key
	var lip := _return_lip(high, key)
	connect_landings(high, lip, run, base(run, LEFT), key)
	connect_landings(run, base(run, RIGHT), low, base(low, landing, 0.62), "", key + "_cutback")
	for mouth in [high.ports[-1], low.ports[-1]]:
		mouth.chute = true
		mouth.deep = false
	high.ports[-1].downhill = true
	run.ports[-1].downhill = true


# Only the upper exit exists. The player can still take the old two-way
# tunnels, but finishing this mechanism also opens a clean line to the fork.
func run_to_fork(
	source: Dictionary, key: String, fork: Dictionary, drop: Vector2, way := Passage.CHUTE
) -> void:
	# Keep the opening shutter in view while the skier is still at the prize.
	var launch := _return_lip(source, key, 278.0 if way == Passage.SKYLIGHT else 368.0)
	# Plates already persist as journal entries, including on old saves.
	var latch := key
	for item in source.stops:
		if item.flag == key and item.kind == "plate":
			latch = StoryLogManager.get_read_flag(key)
	var gate := _connection(source, launch, fork, drop, latch)
	match way:
		Passage.MAIL_CAR:
			gate.tram = true
			gate.hint = "袋架空着。"
		Passage.SKYLIGHT:
			gate.skylight = true
			gate.returning = true
		Passage.CHUTE:
			gate.chute = true
			gate.downhill = true
	var exit: Dictionary = source.exits[-1]
	exit.kind = "shortcut"
	exit.earned_descent = true


func _return_lip(high: Dictionary, key: String, offset := 368.0) -> Vector2:
	for item in high.stops:
		if item.flag != key:
			continue
		var here: Vector2 = item.place
		for deck in high.decks:
			var snow: PackedVector2Array = deck.surface
			if here.x < snow[0].x or here.x > snow[-1].x:
				continue
			if absf(Land.foot(snow, here.x).y - here.y) > 18:
				continue
			if snow[-1].x < here.x + 480:
				var end := here + Vector2(565, 52)
				snow.append_array(Land.span(snow[-1], end).slice(1))
				deck.surface = snow
				_runout(high, end, 1)
			return Land.foot(snow, here.x + offset)
	assert(false, "No upper landing for " + key)
	return Vector2.INF
