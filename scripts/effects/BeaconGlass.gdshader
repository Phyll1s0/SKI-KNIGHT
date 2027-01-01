shader_type canvas_item;
render_mode unshaded;

// An image carried by the aurora above the flag, not another building on
// the snow. The beam reaches the sill before the light fills the windows.
uniform vec4 bounds;
uniform float light;
uniform float sweep;

void fragment() {
	vec2 uv = (UV-bounds.xy)/bounds.zw;
	float edge = smoothstep(00.05,0.34,1.-uv.y);
	float ripple = sin(uv.x*13. + uv.y*9. + sweep*1.4)*.07;
	float lit = smoothstep(-.28,.08,light*1.63-1.29+uv.y+ripple);
	float ray = pow(max(0.,sin(sweep+uv.x*28.+uv.y*4.)),6.);
	vec4 glass = COLOR;
	float v = dot(glass.rgb,vec3(.28, .58, .14));
	vec3 cold = vec3(.29,.56,.72)+v*vec3(.35,.53,.59);
	vec3 amber = (glass.rgb * vec3(1.23,1.18,1.13) + vec3(.091,.075,.109));
	glass.rgb = mix(cold,amber,lit)+.083*ray;
	glass.a *= edge * (.17+lit*.62);
	COLOR = glass;
}
