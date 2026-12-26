extends RefCounted

# Only the skier's observations go in the slot. The words and paintings
# belong to the current edition, not to the language of the first visit.
const LEAVES := {
	"powder": {
		"title": "深粉雪",
		"line": "雪挤在板尖前，卷了起来。",
		"first": {"landed": "掉下来的时候，雪一直没过膝盖。"},
		"after": {"soft_stop": "我也会挑一块软的地方落了。"},
	},
	"track": {
		"title": "橇辙",
		"line": "我的板尖，正好落在两道旧辙里。",
		"after": {"wax_climb": "今天上了坡，蜡还留在板底。"},
	},
	"ice": {
		"title": "蓝冰",
		"line": "那条蓝线里，照得见我的围巾。",
		"first": {"missed_stop": "我早停了腿。冰还带着我走。"},
		"after": {
			"parallel_stop": "两条长弧，终于在冰上收住了。",
			"carve_stop": "今天，弧线只有一掌长。",
			"carve_turn": "转回去的时候，我又遇见了自己的倒影。",
		},
	},
	"thin_ice": {
		"title": "薄冰",
		"line": "水下有一串气泡，跟着我的板尖跑。",
		"first": {"bridge": "脚下一声轻响，白纹爬到了我的板尖。"},
		"after": {"crossed": "我滑到了对面。靴子还是干的。"},
	},
	"wind": {
		"title": "风蚀脊",
		"line": "草穗全朝一边睡。我的围巾也是。",
		"after": {"double_lift": "风托了我一下。第二下是我自己的。"},
	},
	"scree": {
		"title": "碎岩带",
		"line": "我以为是晚霞。凑近了，才看清雪缝里的红石头。",
		"after": {"single_cut": "我的剑还没收，木板已经平了。"},
	},
	"slush": {
		"title": "融水湿雪",
		"line": "板底下沙沙地响。再一听，竟是水声。",
		"after": {"dry_exit": "回头一看，水珠还挂在身后。"},
	},
	"cornice": {
		"title": "悬雪檐",
		"line": "山脊伸出去一截。我低头一看，底下是空的。",
		"after": {"shelter": "原来风这么大的地方，也有一块雪纹丝不动。"},
	},
}

var pages := {}
var bookmark := ""


func record(kind: String, site: String, event := "") -> bool:
	if not LEAVES.has(kind):
		return false
	var leaf: Dictionary = LEAVES[kind]
	var turn := event == "slope_turn"
	if turn:
		# An ordinary turn may annotate a snow page, never discover one.
		if kind not in ["track", "powder"] or not pages.has(kind):
			return false
		for page in pages.values():
			if event in page.events:
				return false
	var first: Dictionary = leaf.get("first", {})
	var after: bool = turn or leaf.after.has(event)
	if not event.is_empty() and not after and not first.has(event):
		return false
	var found := not pages.has(kind)
	if found:
		site = site.strip_edges()
		if site.is_empty():
			return false
		pages[kind] = {
			"kind": kind, "site": site, "first": event if first.has(event) else "", "events": [],
		}
	if after and event not in pages[kind].events:
		pages[kind].events.append(event)
		return true
	return found


func opening(kind: String) -> String:
	var leaf: Dictionary = LEAVES[kind]
	return tr(leaf.get("first", {}).get(pages[kind].first, leaf.line))


func postscripts(kind: String) -> Array[String]:
	var lines: Array[String] = []
	var events: Array = pages[kind].events
	for event in events:
		# Once both stops and the turn are in the book, keep a stop and a turn.
		if event == "parallel_stop" and "carve_stop" in events and "carve_turn" in events:
			continue
		if event == "slope_turn":
			lines.append(tr("回头一看，两道板痕在坡上绕了个弯。"))
		else:
			lines.append(tr(LEAVES[kind].after[event]))
	return lines


func serialize() -> Dictionary:
	# JSON sorts dictionary keys; the pages themselves stay in encounter order.
	return {"pages": pages.values().duplicate(true), "bookmark": bookmark}


func write_bookmark(saved: Variant) -> bool:
	# A partial save can only move the ribbon among already saved leaves.
	if not saved is Dictionary or not saved.get("pages") is Array:
		return false
	if bookmark.is_empty() or saved.get("bookmark") == bookmark:
		return false
	for page in saved.pages:
		if page is Dictionary and page.get("kind") == bookmark:
			saved.bookmark = bookmark
			return true
	return false


func restore(saved: Variant) -> void:
	pages.clear()
	bookmark = ""
	if not saved is Dictionary or not saved.get("pages") is Array:
		return
	for page in saved.pages:
		if not page is Dictionary or not page.get("kind") is String or not page.get("site") is String:
			continue
		var kind: String = page.kind
		if not LEAVES.has(kind) or pages.has(kind):
			continue
		var first: Variant = page.get("first")
		if not first is String or not LEAVES[kind].get("first", {}).has(first):
			first = ""
		if not record(kind, page.site, first):
			continue
		if page.get("events") is Array:
			for event in page.events:
				if event is String:
					record(kind, page.site, event)
	if saved.get("bookmark") is String and pages.has(saved.bookmark):
		bookmark = saved.bookmark
