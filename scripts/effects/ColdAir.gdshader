shader_type canvas_item;
render_mode unshaded;

uniform vec4 cell;
uniform vec4 mist : source_color = vec4(0.40, 0.53, 0.73, 0.34);
uniform bool mine;
uniform bool pools;
uniform bool summit;
// In the cirque the lit socket and the ribs belong to the parallax
// plate. The wave stays on the bones as the camera climbs or drops.
uniform bool fossil;
uniform vec2 echo;
uniform vec2 rider;
varying vec2 ridge;
uniform float firelight = 0.0;

void vertex() {
	ridge = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 at = (UV - cell.xy) / cell.zw;
	// The skirt of each cliff is lost in spindrift. Keep the broken
	// skyline readable even when a white cloud passes behind the ridge.
	float edge = smoothstep(0.61, 0.99, at.y);
	float fade = smoothstep(0.72, 0.994, at.y);
	vec3 stone = COLOR.rgb;
	float warm = smoothstep(0.10, 0.57, stone.r - stone.b);
	float windows = warm * smoothstep(0.55, 0.87, stone.r);
	float depth = clamp(mist.a + edge * 0.28 - 0.16 * warm, 0.0, 0.87);
	stone = mix(stone, mist.rgb, depth);
	if (mine) {
		// Blue light holds the silhouettes back. The same spill of
		// copper warms up along its course as the casting progresses.
		stone *= vec3(0.74, 0.84, 0.92);
		float pulse = sin(at.y * 44.0 - TIME * 2.6 + sin(12.0 * at.x));
		stone = mix(stone, stone * vec3(0.63, 0.69, 0.86), windows * (1.0 - firelight));
		stone += windows * vec3(0.59, 0.38, 0.16) * firelight * (1.0 + 0.16 * pulse);
		if (pools) {
			// A small moving glint on the water, confined to the blue
			// mineral terraces. Keep the dark rocks and skyline still.
			float run = sin(at.y * 123.0 - 4.7 * TIME + sin(at.x * 36.0) * 3.5);
			float spring = smoothstep(0.11, 0.28, COLOR.g - COLOR.r) * smoothstep(0.38, 0.73, COLOR.g);
			stone += vec3(0.11, 0.25, 0.28) * spring * smoothstep(0.38, 1.0, run) * (0.4 + 0.6 * firelight);
		}
	} else if (summit) {
		stone *= vec3(0.87, 0.91, 0.994);
		stone += vec3(0.61, 0.38, 0.07) * firelight * windows * smoothstep(0.48, 0.67, warm);
	} else {
		stone += windows * vec3(0.46, 0.27, 0.07) * firelight;
	}
	if (fossil) {
		vec2 socket = (at - vec2(0.323, 0.482)) * vec2(1.3, 1.0);
		float eye = 1.0 - smoothstep(0.0, 0.067, length(socket));
		float band = abs(at.x + 0.22 * (at.y - 0.40) - echo.y);
		float ridge_light = (1.0 - smoothstep(0.0, 0.115, band)) * smoothstep(0.29, 0.78, COLOR.r);
		stone += vec3(1.0, 0.66, 0.19) * echo.x * (eye * 1.8 + ridge_light * 0.61);
	}
	if (mine || summit || fossil) {
		// The white rim of the rock and the copper pour must not cut
		// across the skier's silhouette when the parallax layers cross.
		vec2 gap = (ridge - rider + vec2(0.0, 12.0)) / vec2(113.0, 91.0);
		float shade = 1.0 - smoothstep(0.24, 1.12, length(gap));
		stone = mix(stone, mist.rgb * 0.53, shade * (0.25 + 0.32 * windows));
	}
	float side = smoothstep(0.0, 0.083, min(at.x, 1.0 - at.x));
	COLOR = vec4(stone, COLOR.a * (1.0 - fade) * side);
}
