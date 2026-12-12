extends RefCounted

const SHADER := preload("res://scripts/effects/Enamel.gdshader")
const KEEPER := {
	"IceLynx":["#294279","#83fff3"], "FrozenGuard":["#6e2039","#ffd49c"],
	"AvalancheGiant":["#603451","#ffa560"], "SnowKing":["#382672","#d1b5ff"]
}
const PATROL := [["#21415a","#cce5ff"],["#35335b","#74dbec"],["#582233","#f6be80"],
	["#164557","#72ffce"],["#442754","#e9bcff"]]

static func apply(body: Node, chapter := 0) -> void:
	var sprite := body.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null or sprite.material != null: return
	var kind := body.scene_file_path.get_file().get_basename()
	var colors: Array = KEEPER[kind] if KEEPER.has(kind) else PATROL[clampi(chapter-1,0,4)]
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("enamel",Color(colors[0]))
	paint.set_shader_parameter("rim",Color(colors[1]))
	paint.set_shader_parameter("weight",0.72 if KEEPER.has(kind) else 0.48)
	sprite.material = paint
