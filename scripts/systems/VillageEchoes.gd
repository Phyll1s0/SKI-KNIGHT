extends Node

# One extra turn, after the original greeting or its local reply. The
# villagers are rebuilt on entry. Never persist a conversation or a find.
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Npc := preload("res://scripts/systems/EndingNpc.gd")
const Album := preload("res://scripts/ui/AfterlightAlbum.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const INTRO := "ending_village_intro_seen"
# The first available line wins, separately for each villager.
const PRIORITY := {
	"PostFriend": ["lune_post", "post_ice", "post", "ice"],
	"ChildNpc": ["ice_wind", "wind_forge", "wind"],
	"ForgeFriend": ["forge_lune", "forge", "lune"],
}
const LINES := {
	"post": "回邮戳借我一下。这一面我盖，背面留给你。",
	"post_print": "瞧，信封背面这枚是你盖的。换我来，准得歪。",
	"ice": "红绳结我还会打。你把手伸过来，闭上眼也行。",
	"ice_print": "吊篮里雾大。我扯一下红绳，你就扯回来两下。",
	"wind": "小风带系低一点好不好？我坐在橇上也想看风！",
	"wind_print": "照片里，白胡子都吹歪啦，小风带怎么没动呀？",
	"forge": "杯底拓片先别折。我拿它比一比，给你打个杯托。",
	"forge_print": "看这排杯子。你那只最矮，柄上那圈铜丝还是我缠的。",
	"lune": "背带扣的两个眼都磨亮了。另一个是谁用的？",
	"lune_print": "镜头底下那双手我认得。她调背带扣，总用左手。",
	"post_ice": "给回邮戳系个红绳结，套在手腕上。摔进雪堆也丢不了！",
	"ice_wind": "我拉了一下红绳结，小风带就冲我点了一下头！",
	"wind_forge": "小风带上的手印，跟杯底拓片上的一样大。都比我小！",
	"forge_lune": "拓片上那只手，正好握住背带扣。如今两根指头就够了。",
	"lune_post": "背带扣上也有回邮戳。光写一个家字，这封我可寄得准。",
}


static func _item(i: int) -> String:
	return String(Art.FLAGS[i]).trim_prefix("afterlight_")


# Use the rack's own snapshot. The object bit unlocks a voice, and the
# photo bit changes its single-item line. Neighbours wrap as on the hill.
static func _available() -> Dictionary:
	var leaves := Album.snapshot()
	var lines := {}
	for i in leaves.size():
		if (leaves[i] & 2) == 0:
			continue
		var item := _item(i)
		lines[item] = item + ("_print" if leaves[i] & 1 else "")
		var neighbour := (i + 1) % leaves.size()
		if leaves[neighbour] & 2:
			var pair := item + "_" + _item(neighbour)
			lines[pair] = pair
	return lines


static func replies() -> Dictionary:
	# Snapshot before the deferred first-arrival callback can mark the intro
	# as seen. The summit invitation, night and photo keep the whole scene.
	if not GameManager.has_story_flag(Fate.HOME) or not GameManager.has_story_flag(INTRO):
		return {}
	for flag in [Fate.RIFT, Fate.CLEAR, Fate.NIGHT, Fate.PRINT]:
		if GameManager.has_story_flag(flag):
			return {}
	var lines := _available()
	var voices := {}
	for actor: String in PRIORITY:
		for key: String in PRIORITY[actor]:
			if lines.has(key):
				voices[actor] = lines[key]
				break
	return voices


func _ready() -> void:
	# The scene child owns this visit, even when it chose silence. A second
	# attachment after the deferred welcome must not turn it into a revisit.
	var village := get_parent()
	var original := village.get_node_or_null("VillageEchoes")
	if original and original != self:
		return
	var voices := replies()
	if voices.is_empty():
		return
	# PostFriend and ForgeFriend are created in the parent village's _ready.
	# Both the scene child and a late-mounted test instance use the same path.
	if not village.is_node_ready():
		await village.ready
	for actor: String in voices:
		var npc := village.get_node_or_null(actor) as Npc
		if not npc:
			continue
		var extra: String = "\n" + LINES[voices[actor]]
		if not npc.dialogue_text.is_empty() and not npc.dialogue_text.ends_with(extra):
			npc.dialogue_text += extra
		if not npc.response_dialogue.is_empty() and not npc.response_dialogue.ends_with(extra):
			npc.response_dialogue += extra
