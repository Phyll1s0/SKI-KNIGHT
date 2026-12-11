shader_type canvas_item;
uniform vec2 left_foot;
uniform vec2 right_foot;
uniform vec4 snow : source_color = vec4(0.81,0.89,0.97,1.0);
varying vec2 pos;
void vertex() { pos = VERTEX; }

void fragment() {
	float t = clamp((pos.x-left_foot.x)/(right_foot.x-left_foot.x),0.0,1.0);
	float bed = mix(left_foot.y,right_foot.y,t);
	float grain = 1.8*sin(pos.x*0.31)+1.3*sin(pos.x*0.83);
	float depth = bed-pos.y-grain;
	// The last few painted texels catch reflected snow light before being buried.
	COLOR.rgb = mix(COLOR.rgb,snow.rgb,0.58*(1.0-smoothstep(0.0,14.0,depth)));
	COLOR.a *= smoothstep(-3.0,2.0,depth);
}
