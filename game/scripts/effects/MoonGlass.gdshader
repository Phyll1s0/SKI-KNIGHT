shader_type canvas_item;

uniform sampler2D valley : source_color, filter_linear_mipmap;
uniform vec2 lenses = vec2(0.0);
uniform float alignment = 0.0;
uniform float exposure = 0.0;
uniform float flash = 0.0;
uniform bool earthshine = false;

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
		vec2 pane = vec2(0.602, 0.437) + p * vec2(0.17, 0.51);
		vec3 home = texture(valley, pane).rgb;
		reflected = mix(reflected, home * vec3(1.12, 1.01, 0.90), smoothstep(0.36, 1.0, exposure));
	}
	float glint = 1.0 - smoothstep(0.0, 0.23, abs(p.x - 0.33 * p.y - mix(1.45, -1.45, flash)));
	reflected += vec3(0.36, 0.45, 0.56) * glint * flash;
	COLOR.rgb = mix(COLOR.rgb, reflected, rim);
}
