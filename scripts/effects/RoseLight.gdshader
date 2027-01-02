shader_type canvas_item;
render_mode unshaded;

uniform vec2 center;
uniform float sweep;
uniform float warm;
uniform float pulse;

void fragment() {
	vec2 q = (UV / TEXTURE_PIXEL_SIZE - center) / 240.;
	float rad = length(q);
	// The brass ears sit just outside the ring. Leave room for the
	// suspension joints, cutting off any halo from the other two panes.
	float rim = min(abs(q.x),abs(q.y)) < .078 ? 1.03 : 1.0;
	vec4 glass = COLOR;
	float lum = dot(glass.rgb,vec3(.24,.60,.16));
	float sun = smoothstep(-.13,.13,warm*1.3 - rad - .14);
	float dim = smoothstep(.81,.96,rad);
	float line = smoothstep(.75,1.,cos(dot(q,vec2(3.3,1.8)) - 5.3*sweep));
	vec3 frost = mix(vec3(.08,.13,.21) + vec3(.52,.64,.76) * lum, glass.rgb, .27 + .43*dim);
	vec3 lit = glass.rgb * (1.05+.26*line+.34*pulse) + vec3(.048,.052,.047);
	glass.rgb = mix(frost,lit,sun);
	glass.a *= 1.0 - smoothstep(rim-.004,rim+.005,rad);
	COLOR = glass;
}
