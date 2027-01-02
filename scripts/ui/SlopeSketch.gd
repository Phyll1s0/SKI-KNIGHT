extends Control
## A section through the hill. The frame only moves on a drag, a deliberate
## zoom or a recenter. Neither the camera lead nor the pointer sets its origin.
const Trace := preload("res://scripts/ui/SnowTrace.gd")
const Ink := preload("res://scripts/ui/TrailChartInk.gd")
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Arch := preload("res://scripts/patrol/WaysideMouth.gd")
const UI := preload("res://scripts/ui/SummitUI.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Drive := preload("res://scripts/patrol/RidgeDrive.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Gate := preload("res://scripts/patrol/RimeValve.gd")
const Fox := preload("res://scripts/effects/RedFox.gd")
const SUN := Color("#ffdb94")
const SKY := Color("#b6e4ed")
const CUT := Color("#182b38")
const ITEMS := {
	"post_sled_runner": Relics.SHOE, "rime_gauge": Relics.DIAL, "abbey_vane": Relics.VANE,
	"EastCirque/HaulPin": Relics.PIN,
}
const Clerk := preload("res://scripts/patrol/FirstDelivery.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Sail := preload("res://scripts/effects/IceCutter.gd")
const Spray := preload("res://scripts/effects/SpringWater.gd")
const Grip := preload("res://scripts/effects/HaulGrip.gd")
const Silk := preload("res://scripts/effects/SilkKite.gd")
const Cat := preload("res://scripts/effects/StarLeopard.gd")
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
const Bell := preload("res://scripts/systems/CourseBell.gd")
const Postal := preload("res://scripts/systems/PostViaduct.gd")
const Wind := preload("res://scripts/patrol/WindInstrument.gd")
const PICTURES := {
	"bellows": [Wind.Plate, Wind.CROPS[Wind.BELLOWS]],
	"post_jump": [Postal.POST_GEAR, Postal.LAMP],
	"blue_paw": [Cat.COAT, Cat.FRAMES[Cat.LOOK]],
	"practice_bell": [Bell.COURSE, Bell.MOUTH],
	"gorge_ice": [preload(Gear.HARDWARE), Gear.REGIONS[Gear.Part.SPIKES]],
	"pan_lever": [preload(Gear.HARDWARE), Gear.REGIONS[Gear.Part.WINCH]],
	"beacon": [preload(Gear.HARDWARE), Gear.REGIONS[Gear.Part.BRAZIER]],
	"red_bag": [preload(Gear.KEEPSAKES), Gear.REGIONS[Gear.Part.MAIL]],
	"EastCirque/TentRope": [Grip.SHEET, Grip.SINGLE], "gate_rope": [Grip.SHEET, Grip.SINGLE],
	"LiftBrake": [preload(Gear.HARDWARE), Gear.REGIONS[Gear.Part.WINCH]],
	"bridge_mill": [Goods.WIND, Goods.DETAIL[Goods.FAN]],
	"wind_reel": [preload("res://scripts/effects/CanvasWing.gd").SHEET, Rect2(371,488,762,500)],
	"wind_spar": [preload("res://scripts/effects/CanvasWing.gd").SHEET, Rect2(6,65,1524,310)],
	"kite_line": [Silk.ART, Silk.TRUCK],
	"spring": [Spray.ART, Spray.MOUTHS], "ice_ring": [Spray.ART, Spray.HANDLE],
	"EastCirque/PatrolChest": [Art.WORKS, Art.TENT],
	"village_toy": [preload("res://assets/generated/foregrounds/juniper_sledge.png"), Rect2(40, 66, 1949, 661)],
	"village_smith": [preload("res://assets/generated/foregrounds/foothill_residents.webp"), Rect2(210, 0, 210, 320)],
	"village_easel": [preload("res://assets/generated/foregrounds/village_easel.png"), Rect2(80, 0, 1130, 1238)],
	"skiff": [Sail.PLATE, Sail.RING],
	"mailbox": [Goods.IMAGE, Goods.DETAIL[Goods.BOX]],
	"reel": [Goods.WIND, Goods.DETAIL[Goods.REEL]],
	"chime": [preload("res://scripts/systems/ChoirBrass.gd").SHEET, preload("res://scripts/systems/ChoirBrass.gd").CUT[3]],
	"letter": [Goods.WIND, Goods.DETAIL[Goods.LETTERS]],
	"buoy": [Goods.IMAGE, Goods.DETAIL[Goods.BUOY]], "press": [Gate.ATLAS, Gate.WHEEL],
	"post_delivery": [Clerk.ATLAS, Clerk.FRAMES[1]],
	"post_sled_away": [Timber.POST, Timber.ON_BLOCKS],
	"rime_inlet": [Gate.ATLAS, Gate.COLUMN], "rime_balanced": [Gate.ATLAS, Gate.JUNCTION],
	"wake_bell_moving": [preload("res://assets/generated/foregrounds/mountain_relics.webp"), Gear.REGIONS[Gear.Part.FORKS]],
	"wind_pivot_free": [Drive.ATLAS, Drive.MOVER[Drive.WIND]],
	"balloon": [Art.WORKS, Art.BALLOON], "lift": [Art.WORKS, Art.WINCH],
	"work": [Art.WORKS, Art.WINCH], "flag": [Art.SHEET, Art.PENNANT],
	"turn": [Art.SHEET, Art.CAIRN], "wind": [Art.SHEET, Art.PENNANT],
}
var boot: Vector2
var facing := 1.0
var goal: Dictionary
var act := 1
var _stops: Array[Dictionary] = []
var _runs: Array = []
var _strokes := PackedVector2Array()
var _trace := PackedVector2Array()
var _onward := PackedVector2Array()
var _cables: Array[PackedVector2Array] = []
var _haze: GradientTexture2D
var _drafts: Array[PackedVector2Array] = []
var _center := Vector2.ZERO
var _unit := Vector2.ONE
var _edge := Rect2()
var _taken: Array[Rect2] = []
var arrival := -1
var selected := -1
var hover := -1
var _links: Array[Dictionary] = []
var zoom := 1.0
var shift := Vector2.ZERO


func _ready() -> void:
	_haze = GradientTexture2D.new()
	_haze.width = 192
	_haze.height = 192
	_haze.gradient = Gradient.new()
	_haze.gradient.offsets = PackedFloat32Array([0, 0.42, 1])
	_haze.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.31), Color(1,1,1,0)])
	_haze.fill = GradientTexture2D.FILL_RADIAL
	_haze.fill_from = Vector2(0.5, 0.5)
	_haze.fill_to = Vector2(0.5, 0.99)


func prepare(survey, here: Vector2, direction: float, id: String, ridge: bool,
		step: Dictionary, chapter: int, sites: Array[Dictionary]) -> void:
	boot = here
	facing = direction
	goal = step.duplicate()
	act = chapter
	_runs.clear()
	_stops.clear()
	arrival = -1
	_links.clear()
	hover = -1
	# A ridge door leads to a different slope. In the valleys neighbouring
	# map rooms share a continuous snow line, including both sides of a bend.
	var key := id
	if ridge and not survey.runs.has(key):
		key = survey.room_at(here - Vector2.DOWN * 22)
	for room in survey.runs:
		if ridge and room != key:
			continue
		_runs.append_array(survey.floor_runs(room))
	_drafts = survey.operating_columns()
	_cables = survey.operating_cables(key if ridge else "")
	var target: Vector2 = step.get("at", boot)
	if not goal.is_empty():
		target.y = survey.nearest_floor(target, 48)
		goal.at = target
	for site in sites:
		if site.kind not in ["savepoint", "shop"] or (ridge and site.room != key):
			continue
		if site.kind == "shop":
			var shop = site.get("node")
			if is_instance_valid(shop) and "shop_role" in shop and shop.shop_role == 1:
				_add(site.pos, "shop", "工坊", "到工匠身边整备手里的雪具。", "interact")
			else:
				_add(site.pos, "shop", "商店", "到店主身边交谈，看看这里能买什么。", "interact")
		elif step.get("symbol") != "savepoint" or target.distance_to(site.pos) > 100:
			_add(site.pos, "savepoint", "营地", "贴地滑过就能存档。停在这里休息，可以整备雪具。", "interact")
	var launch: Vector2 = step.get("approach", target)
	_trace = Trace.follow(_runs, boot, launch)
	var left := boot.min(target).min(launch)
	var right := boot.max(target).max(launch)
	if step.has("flight") or step.has("arc"):
		var path: PackedVector2Array = step.get("arc", step.get("flight"))
		if step.has("arc"):
			_trace = Trace.follow(_runs, boot, path[0])
		else:
			_trace.clear()
		for point: Vector2 in path:
			left = left.min(point)
			right = right.max(point)
	# Frame both decks of a vertical turn. Draw the continuation from
	# the actual landing, never a straight snow line through rock or air.
	_onward.clear()
	if step.has("landing") and step.has("beyond"):
		var next: Dictionary = step.beyond
		var end: Vector2 = next.at
		end.y = survey.nearest_floor(end, 56)
		left = left.min(end).min(step.landing)
		right = right.max(end).max(step.landing)
		_onward = Trace.follow(_runs, step.landing, end)
		_add(end, next.symbol, next.title, next.tip, "")
	_center = left.lerp(right, 0.5)
	var span := right - left
	_unit.x = minf(0.51, (size.x - 320) / maxf(1, span.x))
	_unit.y = minf(0.48, (size.y - 164) / maxf(1, span.y))
	# Include the main grades between the two ends, without squashing a
	# shelf to make space for a different mountain high above this one.
	var top := left.y
	var base := right.y
	var reach := maxf(span.y * 0.5 + 210, 459)
	for run in _runs:
		for p: Vector2 in [run[0], run[1]]:
			if absf(p.x - _center.x) > span.x * 0.5 + 234 or absf(p.y - _center.y) > reach:
				continue
			top = minf(top, p.y)
			base = maxf(base, p.y)
	_unit.y = minf(_unit.y, (size.y - 164) / maxf(base - top, 1))
	_center.y = (base + top) * 0.5
	reset()


func match_door(world: Node) -> void:
	if goal.get("symbol") != "cave" or goal.get("key", "").is_empty():
		return
	if goal.key == "PortalToBlizzard":
		goal.picture = [Art.GATES, Art.LOCK_ARCH]
		return
	if goal.key == "PortalToIceCave":
		# A bank of ice with an opening at the bottom. Its full sprite
		# contains all the snow above and beside it at map scale.
		return
	var gate := world.get_node_or_null(NodePath(goal.key))
	if not gate: return
	if goal.has("crossing"):
		var road: Sprite2D = gate.post if not gate.survey else gate.survey.get_node("TwinPeaks")
		goal.picture = [road.texture, Ink.frame_rect(road)]
		return
	var door := gate.get_node_or_null("TrailProp") as Sprite2D
	if not door:
		door = gate.get_node_or_null("RecessedMouth") as Sprite2D
	if door and door.texture and door.is_visible_in_tree():
		goal.picture = [door.texture, Ink.frame_rect(door)]


# Show one local detour when its real sill is near the skis. A rider in
# the gallery below, or on a bridge overhead, should see their own route.
func mark_passage(path: Node2D) -> void:
	var door
	var distance := 702.0
	for key in ["TrailMouth", "Shutter"]:
		var candidate := path.get_node(key) as Node2D
		if not candidate or not candidate.is_visible_in_tree(): continue
		var gap := boot - candidate.global_position
		if absf(gap.y) < 166 and gap.length() < distance:
			door = candidate
			distance = gap.length()
	if not door or not door.mouth or not door.mouth.texture: return
	var sealed: bool = door.locked()
	var title: String = door.latch_title if sealed else path.design.sign
	var note: String = path.design.rear if sealed else path.design.entrance
	if not sealed and door.return_mark:
		note = "门闩已抬起。从这里也能进" + path.design.hall + "。"
	# If two stops share a small map tile, give the one within actual
	# reach first choice. A distant side door must not displace a camp.
	var site := {"pos":door.global_position, "kind":"side_latch" if sealed else "side_entry",
			"title":title, "tip":note, "action":"interact", "picture":[door.mouth.texture, Ink.frame_rect(door.mouth)]}
	if door.can_focus() and distance < 76.0:
		_stops.push_front(site)
	else:
		_stops.append(site)


func mark_moraine(world: Node2D) -> void:
	# A rider already on the high flume has passed the fork. Keep the
	# red tent as the destination on both sides of the optional fire.
	var works: Node2D = world.get_node("Weighhouse")
	if works.on_pan(boot):
		var lever := works.get_node("ReleaseBeam")
		if not lever.is_completed():
			_add(lever.global_position + Vector2.DOWN * 24, "pan_lever", "秤桥手闸",
					"站在秤盘中间松闸，借力向右跳上送橇道。秤桥合上后还能沿桥往回滑。", "interact")
		return
	if boot.y < 762:
		if boot.y < 620 and boot.x > 1760 and boot.x < 2640:
			_add(world.get_node("IceSpikeTrapC").global_position, "gorge_ice", "雪槽冰刺",
					"跳过冰刺，顺着送橇道回到谷底。营地的烽火只能融掉下面的冰刺。", "jump")
		return
	var fire := world.get_node("LightMeltCampBeacon") as Node2D
	if not fire.is_completed():
		if boot.x < fire.global_position.x + 202:
			_add(fire.global_position + Vector2.DOWN * 22, "beacon", fire.approach_name,
					"点燃烽火，谷底的两处冰刺会融掉，左边的升降台也能用了。", "interact")
		else:
			for trap in ["IceSpikeTrapA", "IceSpikeTrapB"]:
				var ice := world.get_node(trap) as Node2D
				if ice.global_position.x > boot.x - 45:
					_add(ice.global_position, "gorge_ice", "谷底冰刺", "跳过冰刺。回到左边的烽火盆点火，也能融冰。", "jump")
					return
	elif world.get_node("CampShoal").at_spring(boot):
		_add(world.get_node("CampShoal").spring_bank(), "char", "金鳟",
				"跟金鳟向右跳上秤盘，再拉手闸。滑过鱼群也能沿谷底去红帐篷。", "jump")
	elif boot.x < 780:
		var lift := world.get_node("CampRelayLift") as Node2D
		_add(lift.survey_track()[0] + Vector2.UP * 10, "lift", "升降台",
				"站上木台，去旧巡山廊。沿谷底向右就能到红帐篷。", "")


func mark_village(world: Node2D) -> void:
	var sled := world.get_node("ParcelSled")
	if not sled.is_physics_processing():
		var tip := "读孩子的纸条。分拨场的大邮橇才需要滑木。"
		if sled.parts.size() == sled.SPOTS.size():
			tip = "五份包裹都寄到了。解开绳结，试试小橇。"
		elif GameManager.has_story_flag(Clerk.REPLY):
			tip = "白信坡的回信折成了纸燕。看看孩子的新纸条。"
		_add(sled.global_position, "village_toy", "孩子的小橇", tip, "interact")
	_add(world.get_node("SurveyStall").global_position, "village_easel", "山景画摊",
			"画上有远处的山脊。不买画也能看路线。", "interact")
	var ready := EquipmentManager.worn_slots().any(EquipmentManager.can_refit)
	_add(world.get_node("SmithNpc").global_position, "village_smith", "铁匠",
			"带齐了零件。找铁匠看改良的花费。" if ready else "问问铁匠，改良手上的雪具还缺什么。", "interact")


# One local choice at a time. A rider looking over the roof can still
# see the way through to the next fire without selecting anything.
func mark_foothills(world: Node2D) -> void:
	var training := world.get_node("GeneratedTrainingChallenges")
	if boot.x > 910 and boot.x < 2580:
		var gate: Dictionary = world.control_flag(boot)
		_add(gate.at, "course_flag", "控速旗", gate.tip, gate.action)
		_stops[0].picture = [Pennant.ATLAS, gate.frame]
	if boot.x > 1590 and boot.x < 3030:
		var bell := training.get_node("SnowflowStrikeTarget") as Node2D
		_add(bell.global_position, "practice_bell", "坡底铜铃",
				"滑过时挥剑，能借力上坡。停下来敲铃，还能练习把雪球打回去。", "attack")
	if boot.x >= 3610 and boot.x < 5010:
		var spike := world.get_node("GorgeRime") as Node2D
		_add(spike.global_position, "gorge_ice", "谷底冰刺",
				"走谷底要跳过冰刺。在风袋旁松开方向，借风回到石梁上。", "jump")
	if boot.x >= 4950 and boot.x <= 7340 and goal.get("symbol") != "post_jump":
		_postbag(world)


func _postbag(world: Node2D) -> void:
	if GameManager.has_story_flag("viaduct_mail_delivered"): return
	if GameManager.has_story_flag("viaduct_last_mailbag"):
		var hands := world.get_node("PostHouseRest") as Node2D
		for fire in _stops:
			if fire.kind == "savepoint" and fire.pos.distance_to(hands.global_position) < 105:
				fire.title = "交邮袋"
				fire.tip = "在桥下值班房的火旁选休息，交出邮袋，取回回执。"
		if boot.y < 596:
			var ferry: PackedVector2Array = world.get_node("ParcelHoist").survey_track()
			_add(ferry[0], "lift", "运邮吊台", "到邮袋左边的吊台上站稳，随它下到桥底。", "brake")
	elif boot.y >= 613 and boot.x < 6320:
		var road: PackedVector2Array = world.get_node("MailLift").survey_track()
		_add(road[0], "lift", "升降台", "站到木台上随它升高，往右上邮桥。红邮袋在桥的另一头。", "")
	else:
		var bag := world.get_node_or_null("Mailbag") as Node2D
		if is_instance_valid(bag):
			if boot.y >= 613:
				_add(bag.global_position, "red_bag", "末班邮袋",
						"回值班房左边搭升降台。上桥往右跳过断口，在桥头取邮袋。", "")
			else:
				_add(bag.global_position, "red_bag", "末班邮袋",
						"取邮袋，搭左边的吊台下桥。在值班房门口选休息，能收到回执。", "interact")


# Show a side road near the actual lane. Do not send a player on the
# valley floor to a sign on the roof, or bury a story object under it.
func mark_signs(signs: Array) -> void:
	for sign in signs:
		var gap: Vector2 = boot - sign.global_position
		if sign.name == goal.get("key", "") or absf(gap.x) > 665 or absf(gap.y) > 157: continue
		var face: Sprite2D = sign.post if not sign.survey else sign.survey.get_node("TwinPeaks")
		var unlocked: bool = sign.is_open()
		_stops.append({"pos":sign.global_position, "kind":"crossing" if unlocked else "latched",
				"title":sign.destination_name if unlocked else sign.destination_name + " · 未通",
				"tip":sign.directions(), "action":"interact" if unlocked or not sign.survey else "",
				"picture":[face.texture, Ink.frame_rect(face)]})


func mark_paw(trail: Node2D) -> void:
	var leap: Dictionary = trail.next_print(boot)
	if not leap.is_empty():
		_add(leap.at, "blue_paw", "雪豹爪印", leap.tip, "brake_jump")


func mark_trails(side: Node2D) -> void:
	var grove := side.get_node_or_null("FoxGrove")
	if grove and not grove._claimed:
		var above: bool = grove._fed
		var contact: Node2D = grove.get_node("FoxOnBough" if above else "FoxDen")
		var destination: String = grove.GROVES[grove._key].destination
		if grove._key == "timber_cut": destination = "滑木匠铺"
		var note := "和小狐狸说话。挥剑打落红果，跟它上树，给" + destination + "种出一条高路。"
		if above:
			note = "沿亮点折回树顶，滑过果核。" + destination + "会长出一条高路。"
		_add(contact.global_position, "fox", "树顶的种子" if above else "小狐狸", note, "" if above else "interact")
	var perch := side.get_node_or_null("SaplingPass/FoxOnBough")
	if perch:
		_add(perch.global_position, "fox", "小狐狸", perch.PERCHES[perch._grown].replace("\n", ""), "interact")
	var box := side.find_child("FlightBox", true, false)
	if box and not GameManager.has_story_flag(box._stamp):
		_add(box.global_position, "mailbox", "纸燕信箱", box.ROUTES[box._hill].replace("\n", ""), "jump")
	var mail := side.get_node_or_null("Postmistress")
	if mail:
		if mail._envelope.visible and not GameManager.has_story_flag(Clerk.REPLY):
			_add(mail._envelope.global_position + Vector2(10, 41), "letter", "桥头的信",
					"向右连跳上桥，滑过信架。把信交给收信人，冰堰的金鳟就会来帮忙。", "jump")
		if goal.get("key") != "post_delivery" and not GameManager.has_story_flag(Clerk.REPLY):
			_add(mail.global_position, "post_delivery", "收信人", "有纸燕的信或桥头的信，就能在这里换到回信。", "interact")
	var duet := side.get_node_or_null("RoofDuet")
	if duet and goal.get("boarding") != duet.approach_name:
		var mark: Dictionary = duet.bearing(boot)
		if not mark.is_empty():
			_add(mark.at, mark.kind, mark.title, mark.tip, mark.action)
	for key in ["SkiffRun", "SkiffHome"]:
		var boat := side.get_node_or_null(key)
		if not boat or boat._sailing or boat._casting or absf(boat.to_global(boat._knot).x - boot.x) > 2910:
			continue
		var note := "在绳环旁系船索，或挥剑解缆。蓝灯点刹，金环前起跳。"
		if boat._courier:
			note = "系船索。蓝灯点刹，金环前起跳。两处都通过，运药斜井会换上长索。"
			if GameManager.has_story_flag(boat.TOW):
				note = "运药斜井已经换上长索。系上船索，还能再滑一趟。"
		elif not boat._ready_to_go():
			note = "右边的高台上有个浮圈。跳上矮台取回浮圈，就能乘船折返。"
		_add(boat.to_global(boat._knot), "skiff", "冰帆", note, "interact")
	var sail := side.get_node_or_null("TwinSails/SailPost")
	if sail:
		var mark: Dictionary = sail.bearing()
		if not mark.is_empty():
			_add(mark.at, mark.kind, mark.title, mark.tip, mark.action)
	var shoal := side.get_node_or_null("CharRun")
	if shoal and side.route.id == "rime_tail":
		var mark: Dictionary = shoal.crossing(boot)
		if not mark.is_empty():
			_add(mark.at, mark.kind, mark.title, mark.tip, mark.action)
	var water := side.get_node_or_null("SluiceReturn")
	if water:
		var mark: Dictionary = water.crossing(boot)
		if not mark.is_empty():
			_add(mark.at, mark.kind, mark.title, mark.tip, mark.action)


func _add(at: Vector2, kind: String, title: String, tip: String, action: String) -> void:
	_stops.push_front({"pos": at, "kind": kind, "title": title, "tip": tip, "action": action})


func offer_arrival(next: Dictionary) -> void:
	if next.is_empty() or goal.is_empty(): return
	arrival = _stops.size()
	var kind := "savepoint" if goal.get("symbol") == "savepoint" else "arrival"
	_stops.append({"pos":goal.at, "kind":kind, "action":next.get("action", ""), "title":next.title, "tip":next.tip})


func pick(at: Vector2) -> int:
	for mark in _links:
		if mark.icon.has_point(at) or mark.caption.has_point(at):
			return mark.index
	return -1


func browse(by: int) -> void:
	var list := [-1]
	for mark in _links:
		list.append(mark.index)
	choose(list[posmod(list.find(selected) + by, list.size())])


func choose(index: int) -> void:
	selected = index if index >= 0 and index < _stops.size() else -1
	queue_redraw()


func reading() -> Dictionary:
	return _stops[selected] if selected >= 0 else {}


func reset() -> void:
	selected = -1
	shift = Vector2.ZERO
	zoom = 1.0
	queue_redraw()


func pan(by: Vector2) -> void:
	# Keep a way back to the two landmarks after a long drag.
	var anchor := _project(boot) - shift
	var focus := _project(goal.get("at", boot)) - shift
	var nw := Vector2(88, 90) - anchor.max(focus)
	var se := size - Vector2(88, 48) - anchor.min(focus)
	shift = (shift + by).clamp(nw, se)
	queue_redraw()


func scale_at(factor: float, at: Vector2) -> void:
	var next := clampf(zoom * factor, 0.55, 4.0)
	var origin := size * 0.5 + Vector2.DOWN * 31
	shift = at - origin - (at - origin - shift) * (next / zoom)
	zoom = next
	pan(Vector2.ZERO)


func _project(p: Vector2) -> Vector2:
	return size * 0.5 + Vector2.DOWN * 31 + shift + (p - _center) * _unit * zoom


func _draw() -> void:
	_edge = Rect2(Vector2.ZERO, size)
	_taken.clear()
	_links.clear()
	_snow()
	_features()
	if goal.has("flight"):
		_flight(goal.flight)
	elif goal.has("arc"):
		_flight(goal.arc)
	var p := _project(boot)
	var mark := _project(goal.get("at", boot))
	var rider := Rect2(p - Vector2(30, 58), Vector2(60, 63))
	var sign := Rect2(mark - Vector2(38, 76), Vector2(76, 81))
	var close := rider.intersects(sign)
	_taken.append(rider)
	if not goal.is_empty():
		_taken.append(sign)
		if _edge.intersects(sign):
			if not close:
				_emblem(goal, mark, 66.0)
			draw_circle(mark, 6.1, CUT, true, -1, true)
			draw_circle(mark, 4.5, SUN, true, -1, true)
	if _edge.intersects(rider):
		_halo(p - Vector2(0, 24), SKY)
		Ink.rider(self, p - Vector2(0, 25), facing, 1.5)
		draw_line(p + Vector2(-13, 1), p + Vector2(13, 1), UI.IVORY, 3.0, true)
	var caption := Rect2()
	if not goal.is_empty():
		caption = _caption(goal.title, mark, SUN, 27, 80 if not close else 64)
	if goal.has("approach"):
		_board_here(_project(goal.approach))
	for i in _stops.size():
		if i != arrival: _draw_stop(i)
	# Fit the label around nearby objects, never move a high object to
	# the low road to make room for the words above the rider.
	if not close or goal.is_empty():
		_caption("你在这里", p, Color("#ddf6ff"), 23, 57)
	# Reuse the actual stop and its name, never add another pin or move
	# the view when the player wants to see where the passage lands.
	if arrival >= 0 and _edge.intersects(sign):
		_links.append({"index":arrival, "icon":sign, "caption":caption})
		if selected == arrival or hover == arrival:
			draw_arc(mark - Vector2(0, 32), 43, -PI, PI, 60, SUN, 1.9, true)


func _board_here(foot: Vector2) -> void:
	# Landing marks sit on the actual snow. Avoid a second character or a
	# pointer that could be mistaken for the player's location.
	if not _edge.grow(-7).has_point(foot):
		return
	var title: String = goal.boarding
	if title == "矮台下" or title == "风柱": title = "起跳处"
	_halo(foot, Color(SUN, 0.25))
	draw_line(foot + Vector2(-22, 1), foot + Vector2(22, 1), CUT, 8.0, true)
	draw_line(foot + Vector2(-21, 1), foot + Vector2(21, 1), SUN, 3.5, true)
	_taken.append(Rect2(foot - Vector2(26, 10), Vector2(52, 19)))
	_caption(title, foot, SUN, 22, -32)


func _draw_stop(i: int) -> void:
	var site := _stops[i]
	var foot := _project(site.pos)
	if not _edge.grow(-15).has_point(foot):
		return
	var tile := Rect2(foot - Vector2(34, 53), Vector2(68, 63))
	if _busy(tile) or not _edge.encloses(tile):
		# Sliding up to an object should not make it disappear behind the
		# rider. Draw a short leader only for a nearby point of interest.
		var delta := foot - _project(boot)
		if delta.length() > 119: return
		var anchor := foot
		var side := -1.0 if delta.x < 0 else 1.0
		var height := -1.0 if delta.y <= 0 else 1.0
		# Work outward on the same side and level. The pin remains on
		# the true snow line even when the hit area has to move.
		for offset: Vector2 in [Vector2(40, 0), Vector2(0, 28), Vector2(74, 0),
				Vector2(35, 46), Vector2(0, 78), Vector2(76, 65), Vector2(96, 12)]:
			var by := offset * Vector2(side, height)
			var candidate := Rect2(tile.position + by, tile.size)
			if _busy(candidate.grow(4)) or not _edge.encloses(candidate.grow(5)):
				continue
			tile = candidate
			foot += by
			break
		if anchor == foot: return
		draw_line(anchor, foot - Vector2(0, 12), Color(SKY, 0.84), 1.5, true)
		draw_circle(anchor, 3.0, SKY, true, -1, true)
	var p := foot - Vector2(0, 23)
	var focus := selected == i or hover == i
	if focus:
		_halo(p, SKY)
		draw_arc(p, 31, -PI, PI, 48, SKY, 1.9, true)
	if site.kind == "fox":
		draw_texture_rect_region(Fox.COAT, Rect2(foot - Vector2(21, 47), Vector2(41, 49)), Fox.FRAMES[Fox.SIT])
	elif site.kind == "char":
		draw_set_transform(p + Vector2(4, -2), -0.36, Vector2.ONE * 0.57)
		preload("res://scripts/effects/ArcticChar.gd").paint(self, 2.4, 0.0, true)
		draw_set_transform(Vector2.ZERO)
	elif site.has("picture") or PICTURES.has(site.kind):
		var stamp: Array = site.picture if site.has("picture") else PICTURES[site.kind]
		var frame: Rect2 = stamp[1]
		var extent := frame.size * (47 / maxf(frame.size.x, frame.size.y))
		draw_texture_rect_region(stamp[0], Rect2(p - extent * 0.5, extent), frame)
	else:
		Ink.place(self, site.kind, p, 41)
	_taken.append(tile)
	var caption := _caption(site.title, foot, UI.IVORY if focus else SKY, 21, 62)
	_links.append({"index": i, "icon": tile, "caption": caption})


func _busy(spot: Rect2) -> bool:
	for occupied in _taken:
		if spot.intersects(occupied):
			return true
	return false


func _on_trail(box: Rect2) -> bool:
	var pad := box.grow(8.0)
	for i in range(0, _strokes.size(), 2):
		var overlap := Ink.Terrain.clip_interval(_strokes[i], _strokes[i + 1], pad)
		if overlap.x < overlap.y: return true
	return false


func _caption(text: String, foot: Vector2, tint: Color, px: int, rise: int) -> Rect2:
	if not _edge.has_point(foot):
		return Rect2()
	var length := UI.PRINT_FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var left := clampf(foot.x - length * 0.5, 8, size.x - length - 8)
	# Prefer a pocket between levels. Retain a readable caption in a
	# crowded stack even if no clear space remains after zooming.
	var spot := Rect2()
	for offset: int in [-rise, px + 21, -rise - px - 13, 2 * px + 35]:
		var box := Rect2(left, foot.y + offset - px, length, px + 5)
		if not _edge.encloses(box) or _busy(box): continue
		if not _on_trail(box):
			spot = box
			break
		if not spot.has_area(): spot = box
	if not spot.has_area(): return Rect2()
	var start := (spot.position + Vector2(0, px - 2)).round()
	draw_string_outline(UI.PRINT_FACE, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color("#101e2af9"))
	draw_string(UI.PRINT_FACE, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	_taken.append(spot.grow(9))
	return spot.grow(6)


func _halo(p: Vector2, color: Color) -> void:
	draw_texture_rect(_haze, Rect2(p - Vector2(94, 94), Vector2(188, 188)), false, Color(color, 0.39))


func _emblem(site: Dictionary, foot: Vector2, width: float) -> void:
	var p := foot - Vector2(0, width * 0.5)
	_halo(p, SUN)
	if site.symbol in Ink.EMBLEMS and not site.has("picture"):
		Ink.place(self, site.symbol, p, width)
		return
	var sheet: Texture2D
	var frame: Rect2
	if site.key in ["rime_raised", "abbey_veered"]:
		_wheel(Drive.STATIONS.find(site.key), foot, width)
		return
	if site.has("picture"):
		sheet = site.picture[0]
		frame = site.picture[1]
	elif ITEMS.has(site.key):
		sheet = Relics.SHEET
		frame = Relics.PARTS[ITEMS[site.key]]
	elif site.symbol == "lamp":
		sheet = Arch.WAY_LAMPS
		frame = Arch.ARCHES[clampi(act - 1, 0, 2)]
	elif PICTURES.has(site.key):
		sheet = PICTURES[site.key][0]
		frame = PICTURES[site.key][1]
	elif PICTURES.has(site.symbol):
		sheet = PICTURES[site.symbol][0]
		frame = PICTURES[site.symbol][1]
	else:
		return
	var extent := frame.size * (width / maxf(frame.size.x, frame.size.y))
	if site.key == "post_sled_away":
		extent *= 1.47
		p.y = foot.y - extent.y * 0.5 - 2
	draw_texture_rect_region(sheet, Rect2(p - extent * 0.5, extent), frame)


func _wheel(i: int, foot: Vector2, width: float) -> void:
	var body: Rect2 = Drive.MASONRY[i]
	var fan: Rect2 = Drive.MOVER[i]
	var scale_ := width / body.size.y
	var corner := foot - Vector2(body.size.x * 0.5, body.size.y) * scale_
	draw_texture_rect_region(Drive.ATLAS, Rect2(corner, body.size * scale_), body)
	var axis: Vector2 = corner + (Drive.BEARING[i] - body.position) * scale_
	scale_ *= Drive.RATIO[i]
	var origin: Vector2 = axis + (fan.position - Drive.PIN[i]) * scale_
	draw_texture_rect_region(Drive.ATLAS, Rect2(origin, fan.size * scale_), fan)


func _snow() -> void:
	_strokes.clear()
	var horizon := _edge.grow(14)
	for run in _runs:
		var a := _project(run[0])
		var b := _project(run[1])
		var span := Ink.Terrain.clip_interval(a, b, horizon)
		if span.x >= span.y:
			continue
		var first := a.lerp(b, span.x)
		var last := a.lerp(b, span.y)
		if run[2] or maxf(first.y, last.y) < -2:
			continue
		_strokes.append(first)
		_strokes.append(last)
		if absf(last.x - first.x) < 0.3:
			continue
		var depth := Vector2(0, 82)
		var fade := PackedColorArray([Color("#6798aa8f"), Color("#6798aa8f"), Color("#304d6300"), Color("#304d6300")])
		draw_polygon(PackedVector2Array([first, last, last + depth, first + depth]), fade)
	if _strokes.is_empty():
		return
	var on_course := _trace.size() > 1 and absf(_trace[-1].x - _trace[0].x) * _unit.x * zoom > 39
	draw_multiline(_strokes, Color("#0e2231da"), 10, true)
	draw_multiline(_strokes, Color("#6b9aab8f") if on_course else Color("#6b9aabbf"), 7, true)
	draw_multiline(_strokes, Color("#add0e1") if on_course else Color("#e2f9ff"), 3.5, true)
	if on_course:
		_gild(_trace)
	if _onward.size() > 1:
		_gild(_onward)


func _flight(run: PackedVector2Array) -> void:
	# Spaced dots distinguish a ride from a passable stretch of snow.
	var prev := _project(run[0])
	var gap := 16.0
	for index in range(1, run.size()):
		var p := _project(run[index])
		while prev.distance_to(p) > gap:
			prev = prev.move_toward(p, gap)
			draw_circle(prev, 4.3, CUT, true, -1, true)
			draw_circle(prev, 2.8, SUN, true, -1, true)
			gap = 16.0
		gap = maxf(0.1, gap - prev.distance_to(p))
		prev = p


func _gild(run: PackedVector2Array) -> void:
	var path := PackedVector2Array()
	for at in run:
		path.append(_project(at))
	draw_polyline(path, Color("#31221cde"), 10.0, true)
	draw_polyline(path, Color("#ee9c48b0"), 7.0, true)
	draw_polyline(path, SUN, 4.0, true)


func _features() -> void:
	for rope in _cables:
		var path := PackedVector2Array([_project(rope[0]), _project(rope[1]), _project(rope[2])])
		Ink._winch(self, path, _edge, false)
	for wind in _drafts:
		var first := _project(wind[0])
		var end := _project(wind[-1])
		if not _edge.grow(8).has_point(first) or first.distance_to(end) < 38:
			continue
		for line in range(-1, 2):
			var path := PackedVector2Array()
			for j in 19:
				var t := j / 18.0
				var curl := sin(t * TAU + line * 0.6) * 4.0
				path.append(first.lerp(end, t) + Vector2(9 * line + curl, 0))
			draw_polyline(path, Color("#99d3e698"), 1.8, true)
