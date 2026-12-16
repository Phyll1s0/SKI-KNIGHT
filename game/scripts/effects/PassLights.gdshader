shader_type canvas_item;
uniform float reply = -0.1;

void fragment() {
	// Relight the amber paint from the peak down to the bell, not the entire sky.
	vec4 ink = texture(TEXTURE, UV);
	float warmth = smoothstep(0.07, 0.4, ink.r - ink.b) * smoothstep(0.42, 0.54, UV.x);
	float t = reply - UV.y;
	float light = smoothstep(-0.06, 0.04, t) + 0.55 * (1.0 - smoothstep(0.0, 0.12, abs(t)));
	vec3 night = ink.bgr * vec3(0.4, 0.51, 0.57);
	ink.rgb = mix(ink.rgb, mix(night, ink.rgb, light), warmth);
	COLOR *= ink;
}
