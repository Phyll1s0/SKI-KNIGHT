extends Control

# Shape each paragraph once. Page breaks use the actual glyph advances and
# fallback fonts, so a closing quote or a long signature cannot fall below the leaf.
const PAPER_INK := Color("#fff4dd")
const LEADING := 4.0
const SPACE := 13.0
const HANGING := "，。、；：！？）》」』】…"
const OPENING := "（《「『【"

var pages: Array[Array] = []
var sheet := 0
var text := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func typeset(words: String, area: Rect2, px := 22, leading := LEADING, space := SPACE) -> void:
	position = area.position
	size = area.size
	sheet = 0
	text = words
	pages.clear()
	pages.append([])
	var y := 0.0
	var gap := 0.0
	var font := SceneManager.get_ui_font()
	for part in words.split("\n"):
		if part.is_empty():
			gap = space
			continue
		var paragraph := TextParagraph.new()
		compose(part, font, px, size.x, paragraph)
		var lines := paragraph.get_line_count()
		var block := paragraph.get_size().y + (lines - 1) * leading
		if y > 0 and block <= size.y and y + gap + block > size.y:
			pages.append([])
			y = 0.0
		if y > 0:
			y += gap
		for line in lines:
			var h := ceilf(paragraph.get_line_size(line).y)
			if y + h > size.y:
				pages.append([])
				y = 0.0
			pages.back().append([paragraph, line, y, h])
			y += h + leading
		gap = 0.0
	queue_redraw()


# Some export templates lack Chinese line breaking. Keep punctuation
# attached to the word even there, without modifying the saved letter.
static func compose(part: String, font: Font, px: int, width: float, paragraph := TextParagraph.new()) -> String:
	paragraph.width = width
	paragraph.break_flags = TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY
	paragraph.add_string(part, font, px, "zh")
	var line := 1
	while line < paragraph.get_line_count():
		var start := paragraph.get_line_range(line).x
		var prior := paragraph.get_line_range(line - 1).x
		var split := start
		if line == paragraph.get_line_count() - 1 and paragraph.get_line_size(line).x < 4.5 * px:
			split = _tail_break(part, prior, start)
		if split == start and start > prior + 2 and start < part.length() and part[start - 1] != "\n":
			if HANGING.contains(part[start]) or OPENING.contains(part[start - 1]):
				split -= 1
		if split < start:
			while split > prior + 1 and (HANGING.contains(part[split]) or OPENING.contains(part[split - 1])):
				split -= 1
			part = part.insert(split, "\n")
			paragraph.clear()
			paragraph.add_string(part, font, px, "zh")
		line += 1
	return part


# Prefer a whole closing clause over an isolated word on a new line.
static func _tail_break(part: String, prior: int, start: int) -> int:
	var end := part.length()
	var best := start
	var score := end - prior
	for i in range(prior + 5, mini(start, end - 4)):
		if HANGING.contains(part[i]) or not HANGING.contains(part[i - 1]):
			continue
		var weight := absi((i - prior) - (end - i))
		if weight < score:
			best = i
			score = weight
	return best


func display(index: int) -> void:
	sheet = clampi(index, 0, pages.size() - 1)
	queue_redraw()


func get_content_height() -> float:
	if pages.is_empty() or pages[sheet].is_empty():
		return 0.0
	var line: Array = pages[sheet].back()
	return line[2] + line[3]


func _draw() -> void:
	if pages.is_empty():
		return
	for row in pages[sheet]:
		var paragraph: TextParagraph = row[0]
		paragraph.draw_line(get_canvas_item(), Vector2(0, row[2]), row[1], PAPER_INK)
