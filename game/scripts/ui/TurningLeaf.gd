extends TextureRect

# Print both spreads once per turn. The shader only bends the paper, with no
# GPU readback or input on the facsimiles, and never pauses the reader.
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Spread := preload("res://scripts/ui/BoundStory.gd")
const Fold := preload("res://scripts/effects/TurnLeaf.gdshader")

var _press: SubViewport
var _pages: Array[Spread] = []
var _sweep: Tween


func _ready() -> void:
	hide()
	size = Book.SIZE
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	var paper := ShaderMaterial.new()
	paper.shader = Fold
	material = paper
	_press = SubViewport.new()
	_press.disable_3d = true
	_press.gui_disable_input = true
	_press.size = Vector2i(Book.SIZE * Vector2(1, 2))
	_press.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_press)
	texture = _press.get_texture()
	for i in 2:
		var leaf := Control.new()
		leaf.position.y = Book.SIZE.y * i
		leaf.size = Book.SIZE
		_press.add_child(leaf)
		Book.image(leaf, Book.BOOK, Rect2(Vector2.ZERO, Book.SIZE)).stretch_mode = STRETCH_SCALE
		var printed := Spread.new()
		leaf.add_child(printed)
		_pages.append(printed)


func flip(previous: int, next: int) -> void:
	finish()
	_pages[0].present(previous)
	_pages[1].present(next)
	_press.render_target_update_mode = SubViewport.UPDATE_ONCE
	material.set_shader_parameter("backwards", next < previous)
	_phase(0.0)
	show()
	_sweep = create_tween()
	_sweep.tween_method(_phase, 0.0, 1.0, 0.42)
	_sweep.tween_callback(hide)


func _phase(value: float) -> void:
	material.set_shader_parameter("phase", value)


func finish() -> void:
	if _sweep:
		_sweep.kill()
	hide()
