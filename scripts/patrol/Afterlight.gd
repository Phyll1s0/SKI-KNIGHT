extends "res://scripts/systems/InteractionTarget.gd"

# Two working ends of a photograph. Either can be reached first. The pair
# travels in the existing save slot, independent of glass plates and loot.
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const JOBS := [
	{
		"tool":Goods.BOX, "size":68, "work":"调印泥", "find":"取回邮戳",
		"set":"印泥调好了。折上横梁，回邮戳在最上面的信架上。",
		"found":"戳面干得发白。往右下两层，长木台上有盒印泥。",
		"done":"给空信封盖个戳。村口那架相纸，头一张有地方回信了。",
		"film":"朝日投递台的信封背面，正好缺这一圈红。",
		"echo":"信沿上的红线，打的是吊篮上的结。",
	},
	{
		"tool":Goods.REEL, "size":69, "work":"收吊绳", "find":"解红绳结",
		"set":"吊绳离开水面了。沿冰岸折回，从水口跳到对面解结。",
		"found":"绳尾冻在水下。回到长冰台，转动绳盘。",
		"done":"大环套住手腕，小环套住小指。戴着手套也不会滑脱。",
		"film":"绞盘暗室那张底片里，孩子攥住的是小环。",
		"echo":"红绳尾上夹着一根蓝线。跟帆边的一样。",
	},
	{
		"tool":Goods.SAIL, "size":85, "work":"转风轮", "find":"拆小风带",
		"set":"背风面翻过来了。沿着弯梁折上去，找那条短风带。",
		"found":"风带卷成了一团。回到西头的轮子旁，让它吃上风。",
		"done":"长风带给大人指路，短的一截，坐在橇上的人也够得到。",
		"film":"回风轮室的旧底片上，每一辆雪橇都系着一小截。",
		"echo":"风带上印着一只手。和杯底的，连小指都贴得上。",
	},
	{
		"tool":Goods.GONG, "size":86, "work":"落铜模", "find":"拓杯底",
		"set":"铜模落在下面的托盘上。出右沿，回头下左沿，再往右走。",
		"found":"拓纸上只有个空圈。上方的铜模还悬着。",
		"done":"纸上多了个小手印，旁边刻着我的小名。",
		"film":"炉心厅那张底片里，杯沿还低过桌边。",
		"echo":"小手握紧的时候，正好包住那枚背带扣。",
	},
	{
		"tool":Goods.SCOPE, "size":79, "work":"转镜架", "find":"取背带扣",
		"set":"光点落到对岸了。下到中间一层，沿右边的尖脊折上去。",
		"found":"扣眼里没有光。左边镜架的铜环可以转。",
		"done":"背带从扣子里放长了一格。这回，拍照的人也能站进去了。",
		"film":"失焦镜室照进来的那双手，在调这条背带。",
		"echo":"扣子背面也盖着回邮戳。收件处只写了一个家字。",
	}
]
const INK := Color("#33232c")
const BRASS := Color("#d59850")
const THREAD := Color("#a72d33")
const PALE := Color("#ffedbd")
const SPARK := Color("#ffbd50")

var rider: CharacterBody2D
var act: int
var key: String
var plate: String
var tool: bool
var job: Dictionary
var prop: Sprite2D
var attached: Sprite2D
var fixed := false
var found := false
var matched := false


static func install(hill) -> void:
	if not hill.route.has("exposure"):
		return
	var plan: Dictionary = hill.route.exposure
	var index := Art.KEYS.find(hill.route.id)
	assert(index >= 0 and Art.FLAGS[index] == plan.plate.replace("plate_", "afterlight_"))
	preload("res://scripts/patrol/PrintTracks.gd").lay(hill)
	for first: bool in [true, false]:
		var shelf := new()
		shelf.act = index
		shelf.key = Art.FLAGS[index]
		shelf.job = JOBS[index]
		shelf.plate = plan.plate
		shelf.tool = first
		shelf.position = plan.anchor if first else plan.seat
		shelf.rider = hill.rider
		shelf.name = "PrintTool" if first else "PrintFind"
		hill.add_child(shelf)


func _init() -> void:
	var label := Label.new()
	label.name = "PromptLabel"
	add_child(label)
	collision_layer = 0
	collision_mask = 0
	z_index = -1


func _ready() -> void:
	if tool:
		prop = Goods.at(self, job.tool, Vector2.DOWN * Goods.bury(job.tool), job.size)
		# When the line is joined a trace of the previous exposure
		# hangs beside the working tool, even on a return downhill.
		var previous: String = Art.FLAGS[posmod(act - 1, JOBS.size())]
		attached = Art.mount(self, previous, Vector2(-44, -6), 28)
	else:
		prop = Art.mount(self, key, Vector2(0, -20), 50)
	GameManager.story_flag_changed.connect(_changed)
	_refresh()


func _changed(flag: String, _value: bool) -> void:
	if flag.begins_with("afterlight_") or flag == StoryLogManager.get_read_flag(plate):
		_refresh()


func _refresh() -> void:
	var complete := Art.complete(key)
	fixed = complete or GameManager.has_story_flag(key + "_set")
	found = complete or GameManager.has_story_flag(key + "_found")
	matched = StoryLogManager.is_read(plate)
	if tool:
		attached.visible = Art.complete(Art.FLAGS[posmod(act - 1, JOBS.size())])
		prop.modulate = Color.WHITE if fixed else Color("#aac1d0")
		if job.tool == Goods.SAIL and fixed:
			Goods.turn(prop)
		prompt_label.text = "看印记" if fixed else job.work
	else:
		prop.visible = not found
		prop.modulate = Color.WHITE if fixed else Color("#dfd9cc")
		prompt_label.text = "看夹签" if found else job.find
	queue_redraw()


func can_focus() -> bool:
	if not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	# A narrow slab overhead is within arm's reach in projection. The
	# person's boots must also be level with the fixture's real foot.
	var delta := rider.global_position - global_position
	return absf(delta.x) <= 74 and absf(delta.y + 24) < 23 and within_reach(rider, 86.0)


func focus_penalty() -> float:
	return 170.0 if (fixed if tool else found) else 0.0


func note() -> String:
	if not (fixed and found):
		return job.set if fixed else job.found
	if tool and Art.complete(Art.FLAGS[(act + 1) % JOBS.size()]):
		return job.echo
	if matched:
		return job.film
	return job.done


func use_focused() -> void:
	if not can_focus():
		return
	var handled := fixed if tool else found
	if not handled:
		rider.reach_for_keepsake(global_position, "turn" if tool else "gather")
		GameManager.set_story_flag(key + ("_set" if tool else "_found"))
		if found and fixed:
			GameManager.set_story_flag(key)
		SoundManager.play_narrative_chime()
		SaveSystem.save()
	var hud := get_tree().current_scene.get_node_or_null("HUD")
	if hud:
		var title: String = Art.TITLES[act] if fixed and found else Art.ROOMS[act]
		var line: String = job.done if fixed and found and not handled else note()
		hud.show_echo(line, title)


func _draw() -> void:
	# Twin rivets record the two actions. A developed plate adds a small
	# silver glint. None of the timber or brass is another landing.
	var y := -8.0 if tool else -15.0
	if not tool:
		draw_rect(Rect2(-32,-19,64,17), INK)
		draw_rect(Rect2(-29,-17,58,12), Color("#975134"))
		draw_line(Vector2(-30,-19),Vector2(30,-19),BRASS,3)
		for x in [-22,22]:
			draw_line(Vector2(x,-14),Vector2(x,2),INK,6)
			draw_line(Vector2(x,-11),Vector2(x,2),BRASS,3)
		if found:
			draw_rect(Rect2(-21,-38,42,19), INK)
			draw_rect(Rect2(-19,-36,38,16), PALE)
			draw_line(Vector2(-19,-35),Vector2(0,-26),BRASS,1)
			draw_line(Vector2(0,-26),Vector2(19,-35),BRASS,1)
			draw_circle(Vector2(0,-27),5,THREAD)
	var side := 34.0 if tool else 0.0
	if tool:
		draw_line(Vector2(side,0),Vector2(side,y-14),INK,6)
	for i in 2:
		var dot := Vector2(side + i * 13.0 - 6.5, y + (6 if not tool else -14))
		var on := fixed if i == 0 else found
		if on:
			draw_circle(dot,12,Color("#ffcc6326"))
		draw_circle(dot,6.0,INK)
		draw_circle(dot,4.0,SPARK if on else Color("#734447"))
		if on:
			draw_circle(dot+Vector2(-1,-1),2.0,PALE)
	if matched:
		var star := Vector2(side + 11, y - (31 if tool else 36))
		draw_circle(star,10,Color("#92edff34"))
		draw_line(star-Vector2(0,7),star+Vector2(0,7),Color("#e9faff"),2.5,true)
		draw_line(star-Vector2(5,0),star+Vector2(5,0),Color.WHITE,2.5,true)
