shader_type canvas_item;
render_mode blend_add;

uniform vec2 source;
uniform float air;
uniform float strength;
uniform float warmth;
uniform float drift;

// World space measured from the middle of the court at ski level.
void fragment() {
	vec2 p = (UV-vec2(0.5))*vec2(1856.0,800.0) - vec2(0.0,200.0);
	vec2 d = p-source;
	float r = length(d);
	vec2 v = d/max(r,0.1);
	vec2 grain_uv = vec2(0.42,0.39) + v*vec2(0.31,0.32)
		+ 0.038*sin(v.yx*6.0+air*1.54);
	float ice = texture(TEXTURE,grain_uv).g;
	float beam = (0.27+1.42*ice*ice) * exp(-r*0.012);
	float echo = exp(-abs(d.x)*0.008) * exp(-abs(p.y)*0.023);
	float water = texture(TEXTURE,vec2(0.42,0.33) + p*vec2(0.00024,0.0035)).b;
	vec3 light = mix(vec3(0.34,0.76,1.0),vec3(1.0,0.72,0.24),warmth);
	float power = strength*(beam+echo*(0.18+0.83*water));
	if (drift > 0.0) {
		float crest = smoothstep(0.0,0.26,drift)*(1.0-smoothstep(0.26,0.83,drift));
		float path = smoothstep(0.12,1.3,drift)*(1.0-smoothstep(1.3,2.37,drift));
		float rising = exp(-abs(d.x+0.15*d.y)*0.009)*(0.20+ice*ice);
		light = mix(light,vec3(0.33,1.0,0.75),smoothstep(0.43,1.5,drift));
		power += crest*(rising+beam+0.65*echo);
		power += path*(0.4+water)*exp(-abs(p.y)*0.012)*0.37;
	}
	// Let the bed absorb the shafts before the sprite ends below the snow.
	power *= 1.0-smoothstep(8.0,172.0,p.y);
	power *= smoothstep(-600.0,-394.0,p.y);
	COLOR = vec4(light*(power/(1.0+0.36*power)),1.0);
}
