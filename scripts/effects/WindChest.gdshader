shader_type canvas_item;

uniform float pipes[5];
uniform float reed;
uniform float pressure;
uniform int key = -1;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	// Only the pleats move. Leave the legs and the brass keyboard at rest.
	vec2 folds = vec2(1.0) - smoothstep(vec2(83.0, 34.0), vec2(100.0, 48.0), abs(p - vec2(948.0, 1128.0)));
	vec2 uv = UV + vec2(0.0, pressure * (p.y - 1128.0) * 0.34 * folds.x * folds.y) * TEXTURE_PIXEL_SIZE;
	COLOR = texture(TEXTURE, uv) * tint;
	float val = floor((p.x - 808.0) / 55.0);
	if (val >= 0.0 && val <= 4.0 && p.y < 941.0) {
		int i = int(val);
		float x = 836.0 + val * 55.0;
		float brass = smoothstep(0.02, 0.2, COLOR.r - COLOR.b);
		float tube = (1.0 - smoothstep(21.0, 29.0, abs(p.x - x))) * brass;
		vec3 cold = vec3(dot(COLOR.rgb, vec3(0.21,0.63,0.16))) * vec3(0.44,0.62,0.73);
		COLOR.rgb = mix(COLOR.rgb, cold, tube * (1.0 - pipes[i]));
		if (key == i) {
			COLOR.rgb += vec3(0.56,0.36,0.13) * tube * pressure * pipes[i];
		}
	}
	// Ivory stops and a small brass reed in the middle of the wind chest.
	for (int i=0; i<5; i++) {
		float dist = length(p - vec2(872.0 + float(i)*37.6, 996.0));
		float button = 1.0 - smoothstep(8.0,12.0,dist);
		vec3 light = mix(vec3(0.13,0.19,0.23), vec3(0.98,0.65,0.24), pipes[i]);
		if (key == i) {
			light += pressure * mix(vec3(0.28,0.49,0.64),vec3(0.69,0.68,0.52),pipes[i]);
		}
		COLOR.rgb = mix(COLOR.rgb, light, button);
	}
	float badge = 1.0 - smoothstep(9.0,23.0,length(p-vec2(947.0,944.0)));
	COLOR.rgb += badge * reed * vec3(0.72,0.48,0.21);
}
