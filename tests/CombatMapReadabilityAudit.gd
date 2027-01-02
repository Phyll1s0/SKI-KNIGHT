extends Node

const ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const MARKER_LAYOUT := preload("res://scripts/ui/MapMarkerLayout.gd")
const MINIMAP_SCRIPT := preload("res://scripts/ui/Minimap.gd")

var _failures: Array[String] = []

func _ready() -> void:
	_test_animation_timeline()
	_test_attack_direction_and_rotation()
	_test_marker_clustering_and_spacing()
	_test_map_dimensions()
	_test_survey_boundaries()
	_test_ramp_foundation()
	_test_first_landing()
	_test_return_bank()
	_test_exploration_ink()
	_test_sighted_places()
	_test_mountain_chart()
	if _failures.is_empty():
		print("COMBAT_MAP_READABILITY_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error(failure)
	get_tree().quit(1)

func _test_animation_timeline() -> void:
	_expect(ANIMATION_TIMELINE.frame_at([3, 4], 0.0, 0.4) == 3, "windup begins from its transition frame")
	_expect(ANIMATION_TIMELINE.frame_at([3, 4], 0.3, 0.4) == 4, "windup reaches its anticipation frame")
	_expect(ANIMATION_TIMELINE.frame_at([4, 5, 6], 0.19, 0.3) == 5, "active attack advances through the middle pose")
	_expect(ANIMATION_TIMELINE.frame_at([6, 7, 3, 0], 0.99, 1.0) == 0, "recovery settles to idle instead of snapping")
	_expect(ANIMATION_TIMELINE.frame_at([0, 1], 0.55, 0.5, true) == 0, "locomotion timeline loops deterministically")

func _test_attack_direction_and_rotation() -> void:
	var attacks: Array[String] = ["cleave", "charge", "slam"]
	var first := COMBAT_RULES.choose_attack(attacks, "cleave", 0)
	var second := COMBAT_RULES.choose_attack(attacks, "cleave", 1)
	_expect(first == "charge" and second == "slam", "available boss attacks rotate instead of always choosing index zero")
	_expect(COMBAT_RULES.get_spacing_velocity(40.0, 80.0, 150.0, 100.0, 60.0) < 0.0, "enemy retreats when the player is too close")
	_expect(COMBAT_RULES.get_spacing_velocity(220.0, 80.0, 150.0, 100.0, 60.0) > 0.0, "enemy approaches from outside its preferred band")
	_expect(is_zero_approx(COMBAT_RULES.get_spacing_velocity(110.0, 80.0, 150.0, 100.0, 60.0)), "enemy holds inside its preferred range")
	_expect(COMBAT_RULES.get_recovery_velocity(0.0, 40.0, 0.8, 1.0, 90.0, 60.0, 0.1) < 0.0, "late recovery creates a harmless reposition step")

func _test_marker_clustering_and_spacing() -> void:
	var markers: Array[Dictionary] = [
		{"anchor": Vector2(50, 50), "kind": "player", "priority": 100, "locked": true},
		{"anchor": Vector2(52, 52), "kind": "enemy", "priority": 20},
		{"anchor": Vector2(54, 52), "kind": "enemy", "priority": 20},
		{"anchor": Vector2(55, 54), "kind": "enemy", "priority": 20},
		{"anchor": Vector2(50, 50), "kind": "savepoint", "priority": 72},
		{"anchor": Vector2(50, 50), "kind": "shop", "priority": 70},
	]
	var bounds := Rect2(Vector2(10, 10), Vector2(180, 120))
	var laid_out := MARKER_LAYOUT.layout(markers, bounds, 18.0, 8.0)
	_expect(laid_out.size() == 4, "three nearby enemies cluster into one marker")
	var enemy_count := 0
	for marker in laid_out:
		if String(marker.get("kind", "")) == "enemy":
			enemy_count = int(marker.get("count", 0))
		var position: Vector2 = marker.get("position", Vector2.ZERO)
		_expect(bounds.has_point(position), "laid out marker remains inside map bounds")
	_expect(enemy_count == 3, "cluster preserves the hidden enemy count")
	for first_index in range(laid_out.size()):
		for second_index in range(first_index + 1, laid_out.size()):
			var first_position: Vector2 = laid_out[first_index].get("position", Vector2.ZERO)
			var second_position: Vector2 = laid_out[second_index].get("position", Vector2.ZERO)
			_expect(first_position.distance_to(second_position) >= 17.99, "visible map markers keep their minimum spacing")

	var shelf := PackedVector2Array([Vector2(10,70),Vector2(190,70)])
	var camp: Array[Dictionary] = [markers[0],markers[4],markers[5]]
	var crowded := MARKER_LAYOUT.layout(camp,bounds,26.0,6.0,[shelf])
	_expect(crowded.size()==3 and crowded[0].position==Vector2(50,50),"the player stays fixed")
	_expect(crowded.all(func(mark):return mark.position.y<=50),"crowded sites stay above the snow")

func _test_map_dimensions() -> void:
	var chart = preload("res://scenes/ui/Minimap.tscn").instantiate()
	add_child(chart)
	_expect(not chart.panel.visible and not chart.full_map.is_open(), "a new HUD leaves the mountain unobstructed")
	_expect(chart.panel.size.is_equal_approx(Vector2(MINIMAP_SCRIPT.MAP_WIDTH,MINIMAP_SCRIPT.MAP_HEIGHT)), "plotted area matches the actual folded chart")
	_expect(chart.panel.size.x<=260 and chart.panel.size.y<=150 and MINIMAP_SCRIPT.PLOT.size.y>=110, "pocket chart keeps its vertical survey in a small footprint")
	_expect(chart.full_map._map_canvas.offset_bottom >= -24 and not chart.full_map._screen.has_node("Exits"), "the atlas leaves its lower edge for terrain, not a room inventory")
	chart._map = self
	var fixtures: Array[Node2D] = []
	for group in ["hidden_cache","story_point","supply_point","shop","savepoint","portal","room_shortcut"]:
		var node := Node2D.new()
		add_child(node)
		node.add_to_group(group)
		fixtures.append(node)
	var shortcut: Node2D = fixtures.back()
	var arena = preload("res://scenes/systems/RescueDoor.tscn").instantiate()
	arena.keeper_index = 0
	arena.into_wall = true
	add_child(arena)
	fixtures.append(arena)
	chart._collect_map_points()
	var kinds: Array = chart._points.map(func(mark):return mark.kind)
	kinds.sort()
	_expect(kinds==["boss","cave","savepoint","shop"], "four landmarks only; never supplies, letters or treasure")
	shortcut.hide()
	chart._collect_map_points()
	var caves: Array = chart._points.filter(func(mark): return mark.kind == "cave")
	_expect(caves.size() == 1 and caves[0].node.is_in_group("portal"), "the visible mouth wins over a coincident hidden shortcut")
	shortcut.show()
	shortcut.position.x = 160
	chart._collect_map_points()
	caves = chart._points.filter(func(mark): return mark.kind == "cave")
	_expect(caves.size() == 2 and caves[0].key != caves[1].key, "distinct mouths retain separate stamps")
	_expect(chart._points.all(func(mark):return not chart._point_visible(mark)), "an unseen site is not a marker")
	for node in fixtures: node.free()
	var toggle := InputEventAction.new()
	toggle.action = "toggle_minimap"
	toggle.pressed = true
	chart._unhandled_input(toggle)
	_expect(chart.panel.visible and not get_tree().paused, "first press opens the compact map without pausing")
	chart._unhandled_input(toggle)
	_expect(chart.panel.visible, "repeated press events cannot toggle or pin the chart")
	toggle.pressed = false
	chart._input(toggle)
	_expect(not chart.panel.visible, "releasing without a second press stows the chart")
	chart.free()
	_expect(float(MINIMAP_SCRIPT.MINIMAP_ICON_DRAW_SIZE.x) >= 12.0, "minimap icons are drawn at a readable size")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _test_survey_boundaries() -> void:
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	survey.measure_relief = true
	var area := Node2D.new()
	add_child(area)
	var floor_body := StaticBody2D.new()
	area.add_child(floor_body)
	var col := CollisionShape2D.new()
	var surface := RectangleShape2D.new()
	surface.size = Vector2(200, 20)
	col.shape = surface
	col.position = Vector2(100, 90)
	floor_body.add_child(col)
	survey.collect(area, [{"id":"shore","rect":Rect2(0,0,200,150)},{"id":"loft","rect":Rect2(60,40,80,50)}])
	_expect(survey.runs.get("shore",[]).size() == 2 and survey.runs.get("loft",[]).size() == 1, "one physical floor splits at both nested-room boundaries")
	_expect(survey.room_at(Vector2(70,80)) == "loft" and survey.room_at(Vector2(70,100)) == "shore", "smaller overlapping room owns its own landmarks")
	for id in survey.runs:
		for run: Array in survey.runs[id]:
			_expect(run[3].is_equal_approx(Vector2(20,20)), "both sides of a room boundary preserve the catwalk's physical thickness")
	# The graphic thickness is independent of the physical structure beneath.
	const Nib := preload("res://scripts/ui/ProfileInk.gd")
	const RIDGE := "res://joint_check"
	for id in ["shore","loft"]:
		GameManager.discover_room(RIDGE,id)
		GameManager.chart_ground(RIDGE,id,Vector2(90,80))
	var printout := Nib.collect(survey,Vector2.ZERO,1.0,Rect2(-20,0,300,150),RIDGE)
	_expect(printout.size()==1 and printout[0].size()==4,"one ink stroke through three surveyed pieces")
	# The last step to the night patrol gallery is flush with a room seam.
	survey.collect(area, [{"id":"upper","rect":Rect2(0,0,200,80)}, {"id":"lower","rect":Rect2(0,80,200,60)}])
	GameManager.discover_room(RIDGE, "upper")
	GameManager.chart_ground(RIDGE, "upper", Vector2(90,56))
	var shelf := Nib.collect(survey, Vector2.ZERO, 1.0, Rect2(-20,0,300,150), RIDGE)
	_expect(shelf.size() == 1 and Nib.underfoot(shelf[0], Vector2(90,80), 1.0)
			and survey.floor_runs("lower").is_empty(), "the upper visit records the step without a visit below")
	survey.measure_relief = false
	survey.collect(area, [])
	_expect(survey.runs[""][0].size() == 3, "atlas keeps its lightweight survey format")
	area.free()

func _test_ramp_foundation() -> void:
	const Profile := preload("res://scripts/ui/ProfileInk.gd")
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	survey.measure_relief = true
	var hill := StaticBody2D.new()
	var area := Node2D.new()
	add_child(area)
	area.add_child(hill)
	var slab := CollisionShape2D.new()
	slab.shape = RectangleShape2D.new()
	slab.shape.size = Vector2(400, 20)
	slab.position = Vector2(200, 210)
	hill.add_child(slab)
	var slope := CollisionShape2D.new()
	slope.shape = ConvexPolygonShape2D.new()
	slope.shape.points = PackedVector2Array([Vector2(100,200),Vector2(260,200),Vector2(260,120)])
	hill.add_child(slope)
	var camera := Rect2(0, 0, 420, 300)
	var rooms: Array[Dictionary] = [{"id":"bank", "rect":camera}]
	survey.collect(area, rooms)
	var from_lake := Profile.footprint(survey, "bank", Vector2(55,200), camera)
	var from_rise := Profile.footprint(survey, "bank", Vector2(190,155), camera)
	_expect(from_lake == from_rise and from_lake == PackedVector2Array([
		Vector2(0,200),Vector2(100,200),Vector2(260,120)]), "climb the wedge without drawing its buried base")
	_expect(survey.nearest_floor(Vector2(340,202)) == 200.0 and survey.runs.bank.size() == 3,
			"other end of the slab remains in the survey")
	for run in survey.runs.bank:
		if is_equal_approx(run[0].y, run[1].y):
			_expect(run[3].is_equal_approx(Vector2(20,20)), "trimmed snow keeps its depth")
	slope.one_way_collision = true
	survey.collect(area, rooms)
	var under := Profile.footprint(survey, "bank", Vector2(190,200), camera)
	_expect(under == PackedVector2Array([Vector2(0,200), Vector2(400,200)]), "a passable shelf keeps the return underneath")
	# The lamp descent ends on a rectangular lip laid on top of the slab.
	# It covers the foundation, and the descending triangle covers part of it.
	slope.one_way_collision = false
	var lip := CollisionShape2D.new()
	lip.shape = RectangleShape2D.new()
	lip.shape.size = Vector2(100, 16)
	lip.position = Vector2(310, 192)
	hill.add_child(lip)
	var downhill := CollisionPolygon2D.new()
	downhill.polygon = PackedVector2Array([Vector2(260,120), Vector2(330,184), Vector2(260,184)])
	hill.add_child(downhill)
	survey.collect(area, rooms)
	var descent := Profile.footprint(survey, "bank", Vector2(352,184), camera)
	_expect(descent == PackedVector2Array([Vector2(0,200), Vector2(100,200), Vector2(260,120),
			Vector2(330,184), Vector2(360,184)]) and survey.runs.bank.size() == 5,
			"draw the descent to the lip once, keeping the exposed tail")
	survey.collect(area, [])
	_expect(survey.nearest_floor(Vector2(190,202)) == 200.0, "drawing never moves a physical landing")
	area.free()


func _test_first_landing() -> void:
	const Profile := preload("res://scripts/ui/ProfileInk.gd")
	var survey := preload("res://scripts/ui/TerrainSurvey.gd").new()
	var camera := Rect2(50, 0, 300, 250)
	survey.runs.valley = [
		[Vector2(0, 50), Vector2(400, 50), false],
		[Vector2(0, 160), Vector2(140, 160), false],
		[Vector2(230, 120), Vector2(140, 160), false],
		[Vector2(230, 120), Vector2(330, 80), true],
		[Vector2(290, 120), Vector2(400, 120), false]
	]
	survey.runs.hidden = [[Vector2(230, 120), Vector2(400, 120), false]]
	var before := GameManager.charted_tracks.duplicate(true)
	var snow := Profile.footprint(survey, "valley", Vector2(95, 160), camera)
	_expect(snow == PackedVector2Array([Vector2(50, 160), Vector2(140, 160), Vector2(230, 120)]),
			"preview follows the landing but not a cable, roof, gap, unseen room or offscreen trail")
	_expect(Profile.footprint(survey, "valley", Vector2(95, 110), camera).is_empty(),
			"do not draw a different ledge through the skier")
	_expect(Profile.footprint(survey, "valley", Vector2(278,120), camera) == PackedVector2Array([
		Vector2(290,120),Vector2(350,120)]), "a board resting on the lip still knows its shelf")
	_expect(Profile.footprint(survey, "valley", Vector2(274,120), camera).is_empty()
			and Profile.footprint(survey, "valley", Vector2(292,110), camera).is_empty(),
			"keep empty space beyond the body and between storeys")
	_expect(before == GameManager.charted_tracks, "first glance is not a survey")


func _test_return_bank() -> void:
	const Chart := preload("res://scripts/ui/PrintChart.gd")
	var ground := PackedVector2Array([Vector2(0, 175), Vector2(610, 175)])
	var left := PackedVector2Array([Vector2(0, 110), Vector2(250, 110)])
	var right := PackedVector2Array([Vector2(350, 110), Vector2(560, 105)])
	var boot := Vector2(300, 175)
	var trail := [left, right, ground]
	_expect(Chart.landing([ground], boot, 0.32, false).is_empty(), "single track needs no second mark")
	_expect(Chart.landing(trail, Vector2(300, 110), 0.32, false).is_empty(), "open gap became solid")
	_expect(Chart.landing(trail, Vector2.INF, 0.32, false).is_empty(), "airborne marker lit the ground")
	var edge := Chart.landing(trail, boot, 0.32, false)
	_expect(edge.size() >= 4, "no ink below the gap")
	for p in edge:
		_expect(p.y == boot.y, "light jumped from the landing to the rail")
	var patch := Chart.landing(trail, Vector2(244, 110), 0.32, false)
	_expect(not patch.is_empty() and patch[-1].x == 250, "ink crossed a break in the ice")
	# Keep exactly the snow that touches the ski. The same stance may
	# straddle the end of a shelf on both the pocket and expanded sheets.
	for scale in [0.19, 0.44, 1.0]:
		var view := Transform2D(0, Vector2.ONE * scale, 0, Vector2(132, 42))
		var steps := [view * left, view * right, view * ground]
		for pos in [Vector2(262,110), Vector2(338,110)]:
			var lip := Chart.landing(steps, view * pos, scale, scale < 0.3)
			var end := view * Vector2(250 if pos.x < 300 else 350,110)
			_expect(not lip.is_empty() and lip[-1 if pos.x < 300 else 0].is_equal_approx(end),
					"overhanging boots mark only the supporting shelf")
		for pos in [Vector2(265,110), Vector2(335,110), Vector2(250,100)]:
			_expect(Chart.landing(steps, view * pos, scale, scale < 0.3).is_empty(),
					"no contact outside the body or between platforms")
		var ramp := PackedVector2Array([Vector2(0,96), Vector2(72,42)])
		var foot := view * Vector2(24,67.5)
		_expect(not Chart.landing([view * ramp, view * ground], foot, scale, scale < 0.3).is_empty(),
				"uphill corner rests on the ramp to the lift")
		# A second ramp joins the lift apron just behind the skier.
		var fork := view * PackedVector2Array([Vector2(10,110), Vector2(120,175)])
		var apron := view * ground
		var toe := view * Vector2(130,175)
		for pair in [[fork, apron], [apron, fork]]:
			var line := Chart.landing(pair, toe, scale, scale < 0.3)
			_expect(not line.is_empty() and line[0].y == toe.y and line[-1].y == toe.y,
					"show the snow under the rider, whichever fork was painted first")
	var rise := PackedVector2Array([Vector2(0,110), Vector2(100,110), Vector2(180,50)])
	var back := PackedVector2Array([Vector2(-130,175), Vector2(0,110)])
	_expect(not Chart.landing([rise, back], Vector2(140,69.5), 1.0, false).is_empty(),
			"the apron stays readable as the skier reaches the steep slope")
	var remote := PackedVector2Array([Vector2(0,80), Vector2(20,175)])
	_expect(Chart.landing([ground,remote], boot, 0.32, false).is_empty(),
			"a distant fork does not mark an otherwise unambiguous straight")
	var pocket := [PackedVector2Array([Vector2(18, 52), Vector2(82, 54)]),
			PackedVector2Array([Vector2(18, 72), Vector2(102, 72)])]
	_expect(not Chart.landing(pocket, Vector2(49, 72), 0.19, true).is_empty(), "missing lower pocket bank")


func _test_exploration_ink() -> void:
	const SCENE := "res://chart_probe"
	var mini := MINIMAP_SCRIPT.new()
	mini._scene_path = SCENE
	GameManager.discover_room(SCENE,"valley")
	GameManager.enter_room(SCENE,"valley","")
	mini._survey_position(Vector2(10,100))
	mini._survey_position(Vector2(10,160))
	_expect(not GameManager.chart_has_room(SCENE,"valley"),"spawn settling does not reveal terrain")
	mini._survey_position(Vector2(97,160))
	var survey = mini._survey
	survey.runs.valley = [[Vector2(0,160),Vector2(1500,160),false,Vector2(12,42)],
		[Vector2(0,-90),Vector2(1500,-90),false,Vector2(30,30)]]
	var visible: Array = survey.inked_runs(SCENE,"valley")
	_expect(visible.size()==1 and is_equal_approx(visible[0][1].x,384.0) and visible[0][3].y<42,
		"an explored slope stops at the survey boundary without revealing the trail above: %s"%[visible])
	mini._survey_position(Vector2(1180,160))
	_expect(survey.inked_runs(SCENE,"valley").size()==2,"a passage does not ink the untravelled gap")
	var saved: Variant = JSON.parse_string(JSON.stringify(GameManager.charted_tracks))
	GameManager.restore_chart(saved)
	_expect(GameManager.chart_shows(SCENE,"valley",Vector2(99,160)) and not GameManager.chart_shows(SCENE,"valley",Vector2(710,160)),
		"map ink persists with its unexplored gaps")
	var lens := EquipmentManager.Slot.GOGGLES
	EquipmentManager.equip(lens)
	GameManager.set_story_flag(StoryLogManager.LENS_FLAG,true)
	GameManager.chart_ground(SCENE,"valley",Vector2(97,160))
	_expect(GameManager.chart_shows(SCENE,"valley",Vector2(430,160)) and not GameManager.chart_shows(SCENE,"valley",Vector2(97,-90)),
		"the restored lens extends sight along the trail, never through its roof")
	GameManager.set_story_flag(StoryLogManager.LENS_FLAG,false)
	EquipmentManager.unequip(lens)
	GameManager.restore_chart(null)
	_expect(GameManager.chart_shows(SCENE,"valley",Vector2(710,160)) and not GameManager.chart_has_room(SCENE,"loft"),
		"legacy saves keep precisely their discovered rooms")
	GameManager.clear_room_progress()
	_expect(GameManager.charted_tracks.is_empty(),"new games start with blank charts")
	mini.free()

func _test_sighted_places() -> void:
	const Registry := preload("res://scripts/ui/ChartPlaces.gd")
	const SITE := "res://trail_marks"
	var first := Node2D.new()
	add_child(first)
	var merchant := {"key":"shop:245:362","room":"camp","pos":Vector2(245,362),"kind":"shop","node":first}
	var patrol: Array[Dictionary] = [merchant]
	var sheets: Array[Dictionary] = []
	GameManager.discover_room(SITE,"camp")
	GameManager.chart_ground(SITE,"camp",Vector2(246,338))
	_expect(not Registry.visible(SITE,merchant,sheets),"terrain alone cannot reveal a shop")
	_expect(not Registry.encounter(SITE,Vector2(234,243),patrol),"the lane overhead cannot ink a merchant")
	_expect(Registry.encounter(SITE,Vector2(208,337),patrol),"the rider crossed this stall")
	_expect(Registry.visible(SITE,merchant,sheets) and not Registry.encounter(SITE,Vector2(208,337),patrol),
		"landmark persists without charging another save")
	var fire := merchant.duplicate()
	fire.key = "savepoint:150:362"
	fire.kind = "savepoint"
	fire.pos = Vector2(150,362)
	patrol.append(fire)
	_expect(Registry.services(SITE,patrol,sheets).camp==["shop"],"one known stamp in a two-stop room")
	Registry.encounter(SITE,Vector2(150,338),patrol)
	_expect(Registry.services(SITE,patrol,sheets).camp.size()==2,"a known shop and fire can share a station")
	GameManager.clear_room_progress()
	_expect(not Registry.visible(SITE,merchant,sheets),"new slot retains no old markers")
	const LAKE := "res://scenes/maps/BlizzardHighlands.tscn"
	const ICE := "res://scenes/maps/GlacierMaze.tscn"
	var legacy := {LAKE: {"cave:4380:806": true}, SITE: {"cave:4380:806": true},
			ICE: {"cave:2020:276": true, "cave:680:869": true}}
	GameManager.restore_chart({}, legacy)
	_expect(GameManager.sighted_places[ICE] == {"cave:1404:270": true, "cave:680:869": true}
			and legacy[ICE].has("cave:2020:276"), "the old thaw exit follows its new sill, other stamps stay put")
	_expect(GameManager.sighted_places[LAKE] == {"cave:4720:857": true}
		and GameManager.sighted_places[SITE] == legacy[SITE] and legacy[LAKE].has("cave:4380:806"),
		"only the visited sail entrance follows the new saddle, without editing the source slot")
	GameManager.restore_chart({}, {
		LAKE: {"cave:4380:806": false},
		SITE: {merchant.key: "false", fire.key: 1, "boss:500:360": [], "cave:380:360": 0}
	})
	_expect(GameManager.sighted_places[LAKE].is_empty()
		and GameManager.sighted_places[SITE] == {fire.key: true}, "a false or damaged stamp is not a visit")
	GameManager.restore_chart({}, {LAKE: {}})
	_expect(GameManager.sighted_places[LAKE].is_empty(), "the moved entrance remains unknown in other slots")
	GameManager.clear_room_progress()
	first.free()

func _test_mountain_chart() -> void:
	const CHART := preload("res://scripts/ui/MountainChart.gd")
	var rooms: Array[Dictionary] = [
		{"id":"post_cutting","rect":Rect2(),"exits":[{"target_room":"rescue_mail_hall","passage_peer":Vector2.ZERO}]},
		{"id":"rescue_mail_hall","rect":Rect2(),"exits":[{"target_room":"post_cutting","passage_peer":Vector2.ZERO},
			{"target_room":"rescue_mail_back","unlock_flag":"chart_test_lock"}]},
		{"id":"rescue_mail_back","rect":Rect2(),"exits":[{"target_room":"rescue_mail_loft"}]}]
	var lines := CHART.paths(rooms)
	_expect(lines.size()==2 and lines[0].cave, "two-way tunnel joined once, hidden loft omitted")
	_expect(CHART.route(rooms,"post_cutting","rescue_mail_back").is_empty(),"no route through a closed latch")
	rooms[1].exits[1].erase("unlock_flag")
	_expect(CHART.route(rooms,"post_cutting","rescue_mail_back").size()==3,"opening the latch connects both depths")
	_expect(CHART.route(rooms,"rescue_mail_back","post_cutting").is_empty(),"no invented reverse exit")
	var view := CHART.frame(rooms,Vector2(228,122),1,"",true)
	for room in rooms:
		_expect(Rect2(0,0,228,122).has_point(view*CHART.station(room)), "pocket overview fits every known station")
