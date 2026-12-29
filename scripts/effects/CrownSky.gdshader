shader_type canvas_item;

// A very slow drift in the painted aurora. The ridgeline and moon stay registered.
void fragment() {
	float t = TIME * 0.43;
	float curtain = smoothstep(0.185, 0.39, UV.x) * (1.0 - smoothstep(0.14,0.264,UV.y));
	float fold = sin(UV.x*31.0 + t) + 0.32*sin(UV.x*81.0 - t*1.5);
	vec2 uv = UV + vec2(0.001,0.0042) * fold * curtain;
	vec3 scene = texture(TEXTURE, clamp(uv,vec2(0.001),vec2(0.999))).rgb;
	float lights = smoothstep(0.03,0.40,scene.g-scene.r);
	scene.g += curtain * lights * (0.04*fold + 0.035);
	scene.b += curtain * lights * 0.09 * cos(t+uv.x*23.0);
	COLOR = vec4(scene,1.0);
}
