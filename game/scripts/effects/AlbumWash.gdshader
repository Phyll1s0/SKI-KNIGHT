shader_type canvas_item;
varying vec2 paper_uv;

void vertex() {
	paper_uv = VERTEX / vec2(519.0, 227.0);
}

void fragment() {
	// Irregular emulsion edge in page space, independent of source panorama ratio.
	vec2 edge = min(paper_uv,1.0-paper_uv);
	float grain = 0.5 + 0.5*sin(dot(paper_uv,vec2(473.0,121.0))) * cos(dot(paper_uv,vec2(71.0,327.0)));
	float alpha = smoothstep(0.0,0.13,min(edge.x*1.9,edge.y)-0.019*grain);
	COLOR *= vec4(1.09,1.03,0.98,alpha);
}
