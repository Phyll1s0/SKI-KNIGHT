shader_type canvas_item;
uniform vec2 center_uv = vec2(0.5, 0.5);
uniform vec4 gates = vec4(0.0);
uniform float lamplight = 0.0;
uniform float lamp_radius = 97.0;
uniform vec4 chime = vec4(0.0);
uniform vec4 reflected = vec4(0.0);
uniform float rounding = 0.0;
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform vec2 half_size = vec2(160.0, 105.0);
uniform float feather = 155.0;
uniform float time = 0.0;
uniform vec4 darkness_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.34, 0.70, 1.0, 0.20);
uniform float edge_glow = 0.08;
uniform float grain_strength = 0.035;
uniform float breath_amount = 9.0;
uniform float breath_speed = 1.8;

void fragment() {
	vec2 pixel = SCREEN_UV * viewport_size;
	vec2 center = center_uv * viewport_size;
	float breath = sin(time * breath_speed) * breath_amount;
	vec2 active_half_size = half_size + vec2(breath, breath * 0.62);
	float radius = min(active_half_size.x, active_half_size.y) * rounding;
	vec2 box_delta = abs(pixel - center) - active_half_size + vec2(radius);
	float signed_distance = length(max(box_delta, vec2(0.0))) + min(max(box_delta.x, box_delta.y), 0.0) - radius;
	float darkness = smoothstep(0.0, feather, signed_distance);
	// A nearby attack or a focused lift lamp can pierce the soft falloff.
	if (chime.w > 0.0) {
		vec2 shaft = chime.xy - center;
		float t = clamp(dot(pixel - center, shaft) / max(1.0, dot(shaft, shaft)), 0.0, 1.0);
		float d = length(pixel - center - shaft * t);
		darkness *= 1.0 - chime.w * (1.0 - smoothstep(chime.z * 0.42, chime.z, d));
	}
	// A close brass face catches the lamp above the skier. Spill down
	// the pier to show what holds the bench up, without clearing the sky.
	if (reflected.w > 0.0) {
		vec2 offset = pixel - reflected.xy;
		offset.y *= offset.y > 0.0 ? 0.68 : 1.0;
		float falloff = smoothstep(reflected.z * 0.34, reflected.z, length(offset));
		darkness *= 1.0 - reflected.w * (1.0 - falloff);
	}
	if (lamplight > 0.0) {
		vec2 stretch = vec2(1.0, 0.63);
		float arch = min(length((pixel-gates.xy)*stretch), length((pixel-gates.zw)*stretch));
		// A distant gate cannot reveal an isolated island in the dark.
		float reach = 1.0 - smoothstep(feather * 0.15, feather, signed_distance);
		darkness *= 1.0 - lamplight * reach * (1.0 - smoothstep(lamp_radius * 0.29, lamp_radius, arch));
	}
	float edge = 1.0 - smoothstep(0.0, feather * 0.65, abs(signed_distance));
	float grain = fract(sin(dot(pixel + vec2(time * 17.0, time * 29.0), vec2(12.9898, 78.233))) * 43758.5453);
	float grain_alpha = (grain - 0.5) * grain_strength * darkness * (1.0 - darkness);
	vec3 veil_color = mix(darkness_color.rgb, rim_color.rgb, edge * edge_glow);
	COLOR = vec4(veil_color, clamp(darkness_color.a * darkness + grain_alpha, 0.0, darkness_color.a));
}
