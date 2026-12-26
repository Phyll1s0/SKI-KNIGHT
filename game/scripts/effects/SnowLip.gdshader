shader_type canvas_item;

// AlpineExposure maps each exposed top to v=0.008, independently of slope.
uniform vec4 rock_tint : source_color = vec4(1.0);
uniform sampler2D firn : source_color, filter_linear;
uniform float blend;
uniform bool anchored_strata = false;
uniform sampler2D district_strata : source_color, filter_linear;
// Atlas cell and snow profile. Interpolate the two samples, not the cell IDs.
uniform vec4 district = vec4(-1.0, -1.0, 0.064, 0.008);
uniform vec4 next_district = vec4(0.0);
uniform vec2 divide = vec2(0.0);
uniform float strength = 0.87;
uniform sampler2D roadbed : source_color, filter_linear, repeat_disable;
uniform vec2 footing = vec2(0.0); // density and exposure
uniform vec2 underpass = vec2(-512.0);
varying float east;
varying float behind;
varying vec2 rock_edge;
varying vec2 gallery; // underside opacity and ambient light
void vertex() {
	rock_edge = vec2(COLOR.r, VERTEX.y);
	east = 0.0;
	if (divide.y > divide.x) {
		east = smoothstep(divide.x, divide.y, VERTEX.x);
	}
	gallery = COLOR.gb;
	// Recede only where a raised lip would cross the rider's silhouette.
	// When riding on the lip, both skis stay on unshaded snow.
	behind = 0.0;
	if (COLOR.a < 0.75) {
		vec2 delta = underpass - VERTEX;
		behind = (1.0 - smoothstep(40.0, 192.0, abs(delta.x)))
			* smoothstep(-12.0, 21.0, delta.y - 0.22 * abs(delta.x))
			* (1.0 - smoothstep(78.0, 142.0, delta.y));
	}
}

// Each atlas cell has a painted overlap. Blend it on both axes so ridges
// and mineral seams can continue through valleys of any depth.
vec3 strata_row(vec2 p, vec2 tile) {
	vec2 uv = (tile + 0.016 + 0.8 * p) * vec2(0.5, 1.0 / 3.0);
	vec3 face = texture(district_strata, uv).rgb;
	if (p.x < 0.2) {
		vec3 west = texture(district_strata, uv + vec2(0.4, 0.0)).rgb;
		face = mix(west, face, smoothstep(0.0, 0.2, p.x));
	}
	return face;
}

vec3 strata(vec2 cell, vec2 tile) {
	vec3 face = strata_row(cell, tile);
	if (cell.y < 0.2) {
		vec3 above = strata_row(cell + vec2(0.0, 1.0), tile);
		face = mix(above, face, smoothstep(0.0, 0.2, cell.y));
	}
	return face;
}

void fragment() {
	// Stagger the mirrored faces so the strata don't form a chevron at tile edges.
	float join = abs(fract(UV.x + 0.5) - 0.5);
	vec2 inset = UV + vec2(0.46 + 0.022 * sin(UV.y * 16.0), 0.0);
	vec4 stone = mix(texture(TEXTURE, inset), texture(TEXTURE, UV),
		smoothstep(0.03, 0.24, join)) * rock_tint;
	float d = max(0.0, UV.y - 0.008);
	float u = abs(mod(UV.x * 1.86, 2.0) - 1.0);
	vec2 sample_at = vec2(u, min(0.99, d * (1.0 + 1.45 * exp(-d * 3.8))));
	vec4 section = texture(firn, sample_at);
	if (anchored_strata) {
		// Powder follows the run; buried rock cuts across it. Keep the same
		// geological coordinates on both banks, even at a sharp valley bend.
		float below = smoothstep(0.075, 0.41, d);
		vec2 bed_uv = vec2(UV.x * 0.83, rock_edge.y / 780.0 + UV.x * 0.14);
		bed_uv.y += 0.045 * sin(bed_uv.x * 9.0);
		vec2 face = bed_uv + vec2(0.24, 0.31);
		vec2 turn = abs(fract(face + 0.5) - 0.5);
		vec4 bed = mix(texture(TEXTURE, face + vec2(0.45, 0.42)), texture(TEXTURE, face),
			smoothstep(0.025, 0.22, min(turn.x, turn.y)));
		stone = mix(stone, bed * rock_tint, below);
		float other = abs(mod(UV.x * 1.86 + 0.63, 2.0) - 1.0);
		section = mix(texture(firn, vec2(other,sample_at.y)), section, smoothstep(0.015,0.22,min(u,1.0-u)));
	}
	float layer = mix(blend, min(blend, 0.44), smoothstep(0.38, 0.95, d));
	if (anchored_strata) { layer *= 1.0 - 0.82 * smoothstep(0.13, 0.54, d); }
	stone = mix(stone, section * rock_tint, layer);
	float x = UV.x * 895.0;
	vec2 crust = mix(district.zw, next_district.zw, east);
	float melt = crust.x + crust.y * (sin(x * 0.053) + 0.5 * cos(x * 0.13));
	if (district.x >= 0.0) {
		// Keep the safety shoulders snowy. Below that edge the same rock
		// traverses the entire district, including the ground below a bridge.
		float along = UV.x * 1.03 - 0.012 * sin(rock_edge.y * 0.009);
		float cut = d + 0.022 * sin(along * 8.1) + 0.013 * sin(along * 22.4);
		// d is a compressed depth for the snowcap, not a distance below it.
		float vertical = rock_edge.y / 385.0 + 0.09 * sin(UV.x * 4.9) + 0.037 * UV.x;
		vec2 cell = fract(vec2(along, vertical));
		vec3 face = strata(cell, east >= 1.0 ? next_district.xy : district.xy);
		if (east > 0.0 && east < 1.0) {
			face = mix(face, strata(cell, next_district.xy), east);
		}
		// Break up the snowpack on the exposed side of the pass. The first
		// centimetres always stay white until a real riding surface takes over.
		melt = max(0.031, melt + 0.44 * crust.y * sin(along * 36.0));
		float buried = smoothstep(melt + 0.012, melt + 0.13, cut);
		if (footing.x > 0.0) {
			// The first row of each support atlas sits below the safe white shoulder.
			float span = abs(mod(UV.x * 0.76 * footing.x, 2.0) - 1.0);
			float depth = (d - 0.078) * footing.x;
			vec2 support_uv = vec2(0.007 + 0.986 * span, clamp(depth * 0.51, 0.016, 0.327));
			vec3 works = texture(roadbed, support_uv).rgb;
			float show = smoothstep(0.0, 0.092, depth) * (1.0 - smoothstep(0.34, 0.64, depth + cut - d));
			face = mix(face, works * footing.y, 0.88 * show);
		}
		stone.rgb = mix(stone.rgb, face * rock_tint.rgb, strength * buried);
	}
	float shade = smoothstep(0.002, 0.009, d) * (1.0 - smoothstep(0.009, 0.024, d));
	// A wind-cut snowpack over the rock, not a second ledge.
	float ice = 1.0 - smoothstep(0.012, melt, d);
	vec3 powder = mix(stone.rgb, vec3(0.81, 0.91, 0.99), ice * 0.66);
	vec3 packed = mix(powder, vec3(0.30, 0.49, 0.65), 0.46 * shade);
	vec3 crest = mix(packed, vec3(0.96, 0.99, 1.0), 1.0 - smoothstep(0.003, 0.009, d));
	float y = rock_edge.y;
	float seam = 0.42 + 0.15*sin(y*0.035) + 0.095*sin(y*0.097) + 0.04*cos(y*0.43);
	float edge = smoothstep(0.0,0.28,d)*seam;
	float coverage = smoothstep(edge-0.06,edge+0.03,rock_edge.x+0.04);
	float bevel = smoothstep(edge,edge+0.18,rock_edge.x);
	crest = mix(crest, vec3(0.14,0.32,0.48), behind * 0.71);
	COLOR = vec4(crest*mix(0.73,1.0,max(bevel,ice))*gallery.y,stone.a*coverage*gallery.x);
}
