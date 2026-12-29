shader_type canvas_item;

uniform sampler2D valley : source_color, filter_linear_mipmap;
uniform vec2 lenses = vec2(0.0);
uniform float alignment = 0.0;
uniform float exposure = 0.0;
uniform float flash = 0.0;
uniform bool earthshine = false;
uniform vec3 lamplight = vec3(0.0);

// Use the warm pigment of the painted windows, keeping the mullions dark.
float cottage(vec2 pane, vec2 center, vec2 size) {
	float distance_to_window = length((pane - center) / size);
	return 1.0 - smoothstep(0.39, 1.24, distance_to_window);
}

void fragment() {
	// Work in the optical disk, not the surrounding gold mount.
	vec2 p = (UV * vec2(textureSize(TEXTURE, 0)) - vec2(1270.0, 755.0)) / 191.0;
	float rim = 1.0 - smoothstep(0.955, 1.0, length(p));
	float width = sqrt(max(0.0, 1.0 - p.y * p.y));
	float terminator = mix(0.59, 0.29, alignment) - 0.38 * exposure;
	float east = smoothstep(-0.028, 0.028, p.x - width * terminator) * lenses.x;
	float west = smoothstep(-0.028, 0.028, -p.x - width * terminator) * lenses.y;
	vec3 glass = COLOR.rgb * vec3(0.112, 0.183, 0.298);
	vec3 sunlight = mix(vec3(1.25, 0.97, 0.64), vec3(1.08, 1.0, 0.94), exposure);
	vec3 reflected = mix(glass, COLOR.rgb * sunlight, east);
	reflected = mix(reflected, COLOR.rgb * vec3(0.80, 0.95, 1.16), west);
	if (earthshine) {
		// Compress the outer sky and snow into the lens. Clamping the
		// panorama here used to stretch its first and last pixel rows.
		float height = p.y * (1.0 - 0.265 * smoothstep(0.18, 1.0, abs(p.y)));
		vec2 pane = vec2(0.597, 0.48) + vec2(0.214 * p.x, 0.642 * height);
		vec3 home = texture(valley, pane).rgb;
		vec3 houses = vec3(
			cottage(pane, vec2(0.441, 0.522), vec2(0.032, 0.106)),
			cottage(pane, vec2(0.650, 0.515), vec2(0.022, 0.086)),
			cottage(pane, vec2(0.769, 0.449), vec2(0.056, 0.118)));
		float lit = dot(houses, lamplight);
		float fire = smoothstep(0.07, 0.46, home.r - home.b);
		float arch = cottage(pane, vec2(0.560, 0.553), vec2(0.029, 0.100));
		vec3 snow = home * vec3(0.68, 0.78, 0.97);
		vec3 dusk = mix(snow, vec3(0.15, 0.19, 0.30) * home.r, fire);
		vec3 evening = mix(dusk, home * vec3(1.22, 1.09, 0.89), arch);
		float flame = fire * smoothstep(0.23, 0.78, home.r);
		vec3 panes = home * vec3(1.46, 1.23, 0.87) + flame * vec3(0.22, 0.19, 0.049);
		evening = mix(evening, panes, lit);
		reflected = mix(reflected, evening, smoothstep(0.36, 1.0, exposure));
	}
	float glint = 1.0 - smoothstep(0.0, 0.23, abs(p.x - 0.33 * p.y - mix(1.45, -1.45, flash)));
	reflected += vec3(0.36, 0.45, 0.56) * glint * flash;
	COLOR.rgb = mix(COLOR.rgb, reflected, rim);
}
