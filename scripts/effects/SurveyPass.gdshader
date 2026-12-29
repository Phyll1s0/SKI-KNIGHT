shader_type canvas_item;

uniform sampler2D mountain : source_color, filter_linear, repeat_disable;
uniform sampler2D shutter : source_color, filter_linear, repeat_disable;
uniform vec2 summit;
uniform float open : hint_range(0,1);
uniform vec2 lamps;

void fragment() {
	vec2 pixel = UV * vec2(1536.0, 1024.0);
	// This corner of the atlas belongs to the separate brass disk.
	if (pixel.x > 920.0 && pixel.y < 700.0) discard;
	vec2 hole = (pixel - vec2(490.0,672.0)) / vec2(213.0,285.0);
	float darkness = 1.0 - smoothstep(0.025,0.15,dot(COLOR.rgb,vec3(0.28,0.55,0.17)));
	float rim = max(length(vec2(hole.x,min(0.0,hole.y))),hole.y);
	float gate = darkness * (1.0-smoothstep(0.90,1.02,rim));
	vec2 ray = summit + (hole + vec2(0.0,0.42)) * vec2(0.091,0.189);
	ray.y = clamp(ray.y, floor(summit.y*2.0)*0.5+0.004, ceil(summit.y*2.0)*0.5-0.004);
	vec3 view = texture(mountain,ray).rgb;
	vec2 grille = hole*0.5+vec2(0.5,0.5+open);
	vec4 bars = texture(shutter,(vec2(86.0,671.0)+grille*vec2(472.0,551.0))/vec2(textureSize(shutter,0)));
	float mask = smoothstep(0.35,0.8,bars.a)*(1.0-smoothstep(0.97,1.0,grille.y));
	vec3 vista = view*mix(0.21,0.86,open);
	COLOR.rgb = mix(COLOR.rgb, mix(vista,bars.rgb*0.89,mask),gate);
	COLOR.a = max(COLOR.a,gate);
	vec2 lights = vec2(length(pixel-vec2(171,489)),length(pixel-vec2(813,489)));
	vec2 glow = lamps * exp(-0.00021*lights*lights);
	COLOR.rgb += vec3(1.0,0.58,0.19)*glow.x + vec3(0.41,0.85,1.0)*glow.y;
}
