shader_type canvas_item;
varying vec2 paper_uv;
varying vec4 tint;
uniform float develop : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	paper_uv = VERTEX / vec2(519.0, 227.0);
	tint = COLOR;
}

void fragment() {
	// Irregular emulsion edge in page space, independent of source panorama ratio.
	vec2 edge = min(paper_uv,1.0-paper_uv);
	float grain = 0.5 + 0.5*sin(dot(paper_uv,vec2(473.0,121.0))) * cos(dot(paper_uv,vec2(71.0,327.0)));
	float alpha = smoothstep(0.0,0.13,min(edge.x*1.9,edge.y)-0.019*grain);
	if (develop > 0.0) {
		// A paired atlas keeps the second exposure exactly half a sheet away.
		float wash = 0.65 * paper_uv.x + 0.25 * paper_uv.y + 0.1 * grain;
		float blend = smoothstep(wash - 0.18, wash + 0.18, develop * 1.4 - 0.2);
		COLOR = mix(COLOR, texture(TEXTURE, UV + vec2(0.5, 0.0)) * tint, blend);
	}
	COLOR *= vec4(1.09,1.03,0.98,alpha);
}
