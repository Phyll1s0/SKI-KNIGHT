extends Sprite2D

const Sheet := preload("res://assets/generated/foregrounds/glacier_quartz.png")
const Vein := preload("res://scripts/effects/QuartzVein.gdshader")
const CUTS := [
	Rect2(31, 3, 708, 526), Rect2(849, 18, 592, 508),
	Rect2(2, 618, 778, 373), Rect2(782, 566, 743, 405)
]
enum { SHELL, SUN, ICE, AMETHYST }
var _sheen := ShaderMaterial.new()


static func mineral(parent: Node2D, kind: int, anchor: Vector2, width: float, depth: int) -> Sprite2D:
	var rock := new()
	rock.texture = Sheet
	rock.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rock.region_rect = CUTS[kind]
	rock.region_enabled = true
	rock.region_filter_clip_enabled = true
	rock.centered = false
	rock.position = anchor
	rock.z_index = depth
	var size := rock.region_rect.size
	rock.offset = Vector2(-size.x * 0.5, -21 if kind == ICE else -size.y + 17)
	rock.scale = Vector2.ONE * width / size.x
	rock._sheen.shader = Vein
	var uv := rock.region_rect.position / Sheet.get_size()
	var span := size / Sheet.get_size()
	rock._sheen.set_shader_parameter("bank", Vector4(uv.x, uv.y, span.x, span.y))
	rock.material = rock._sheen
	parent.add_child(rock)
	return rock


func shine(clock: float, light: float, growth := 1.0) -> void:
	_sheen.set_shader_parameter("elapsed", clock)
	_sheen.set_shader_parameter("warm", light)
	_sheen.set_shader_parameter("rise", growth)
	visible = growth > 0.0
