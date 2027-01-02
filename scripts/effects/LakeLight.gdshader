shader_type canvas_item;
render_mode unshaded;

// The paper globe and its reflection are both painted on the lower
// panorama of lamp_hollows. Keep the fire on the paper as the camera moves.
uniform float flame : hint_range(0.0, 1.0);
void fragment() {
	vec2 p = UV * vec2(1536.0, 1024.0);
	vec2 wick = p - vec2(1039.0, 730.0);
	float globe = 1.0 - smoothstep(0.87, 1.23, length(wick / vec2(63., 80.)));
	float lake = smoothstep(823., 854., p.y) * (1.0 - smoothstep(22., 107., abs(wick.x)));
	float amber = max(smoothstep(0.054, 0.32, COLOR.r - COLOR.b), smoothstep(0.46, 0.64, COLOR.r));
	float fire = smoothstep(-0.1, 0.085, flame - (793.0 - p.y) / 119.);
	float shade = amber * (globe * (1.0 - fire) + lake * (1.0 - flame));
	vec3 cold = vec3(0.23, 0.21, 0.25) * COLOR.r + vec3(0.107, 0.081, 0.152);
	vec3 ink = mix(COLOR.rgb, cold, shade);
	float halo = 1.0 - smoothstep(0., 155., length(wick));
	ink += vec3(0.26, 0.18, 0.048) * flame * (halo * (0.7 + fire) + lake * amber);
	COLOR.rgb = ink;
}
