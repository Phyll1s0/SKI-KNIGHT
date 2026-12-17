shader_type canvas_item;

uniform vec4 cell;
uniform float charge = 0.0;
uniform float impact = 0.0;
uniform float answer = 0.0;
uniform float gust = 0.0;
uniform float shed = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Only the loose end of the pennant moves. Keep the bindings pinned to the snow.
	vec2 p = (UV - cell.xy) / cell.zw;
	float cloth = (1.0 - smoothstep(0.12, 0.55, p.x)) * (1.0 - smoothstep(0.36, 0.57, p.y));
	p.y += sin(16.0 * p.x + gust) * cloth * 0.028;
	vec4 ink = texture(TEXTURE, cell.xy + clamp(p, vec2(0.001), vec2(0.999)) * cell.zw);
	float rim = max(0.0, ink.a - texture(TEXTURE, UV + TEXTURE_PIXEL_SIZE * vec2(0.0,-5.0)).a);
	// Pick the painted bronze out of the ice; the blade and scarf stay cool.
	float brass = smoothstep(0.012,0.11,ink.r-ink.b) * smoothstep(0.42,0.64,p.x);
	ink.rgb += answer * (1.0-smoothstep(0.41,0.64,p.y)) * brass * vec3(0.68,0.38,0.085);
	ink.rgb = mix(ink.rgb, vec3(0.98,0.99,1.0), impact * 0.85);
	ink.rgb += vec3(0.36,0.84,1.0) * (0.25 * rim + charge * (0.22 + 0.48 * rim));
	if (shed > 0.0) {
		float torn = 0.053*sin(32.0*p.x+gust) + 0.021*sin(98.0*p.x-2.0*gust);
		float lift = 1.10 - 1.28*shed - p.y + torn;
		ink.rgb += vec3(0.32,0.79,1.0)*(1.0-smoothstep(0.0,0.19,abs(lift)));
		ink.a *= smoothstep(-0.07,0.06,lift);
	}
	COLOR = ink * tint;
}
