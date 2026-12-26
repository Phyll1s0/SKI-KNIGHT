shader_type canvas_item;

// First and last solid contacts, pressure point, remaining cold.
uniform vec4 flow = vec4(0.0);
uniform float hearth = 0.0;
varying vec3 survey;

void vertex() {
	survey = vec3(VERTEX.x, vec2(VERTEX.y) - UV);
}

void fragment() {
	float x = survey.x;
	float top = survey.y;
	float water = survey.z;
	float ripple = sin(0.081*x + 2.0*TIME) + 0.6*sin(0.23*x - 3.0*TIME);
	float reflected = water - (top - water)*0.5 + ripple;
	float heat = 1.0 - smoothstep(85.0, 116.0, abs(x - hearth));
	vec3 frost = vec3(0.59, 0.96, 1.0);
	vec3 copper = vec3(1.0, 0.52, 0.19);
	vec3 tint = mix(frost, copper, heat);
	float u = abs(fract(x/704.0)*2.0 - 1.0);
	vec3 grain = texture(TEXTURE, vec2(u, 0.39 + clamp(-reflected, 0.0, 16.0)*0.011)).rgb;
	float echo = smoothstep(-16.0, -2.0, reflected) * (1.0 - smoothstep(0.0, 3.0, reflected));
	float fleck = smoothstep(-0.9, 0.3, ripple + 0.4*sin(water*2.1 + TIME));
	float lip = 1.0 - smoothstep(0.0, 2.7, abs(water + ripple));
	vec4 paint = vec4(tint * (0.62 + grain*0.65), (0.27 + fleck*0.53)*echo + lip*0.53);
	if (flow.w > 0.0) {
		// The rim stops at the exact collision edge. The spray beyond it
		// follows the skier continuously, even between two frozen faces.
		float edge = max(flow.x - x, x - flow.y);
		float rise = smoothstep(0.0, 86.0, min(edge, abs(x - flow.z) - 244.0 + ripple*4.0));
		float head = mix(top, reflected, rise);
		float depth = 24.0 + 3.0*sin(x*0.13) + 2.1*sin(x*0.41);
		vec3 grain_ice = texture(TEXTURE, vec2(u, 0.39 + clamp(head/depth, 0.0, 1.0)*0.18)).rgb;
		float face = smoothstep(-2.5, 0.0, head) * (1.0 - smoothstep(depth-6.0, depth, head));
		float rim = (1.0 - smoothstep(0.0, 4.2, abs(head))) * (1.0 - step(0.01, edge));
		float melt = 1.0 - smoothstep(0.0, 0.64, flow.w);
		vec3 ice = mix(grain_ice * vec3(0.79, 1.08, 1.13), copper, melt*0.83);
		ice += rim * vec3(0.61, 0.66, 0.61);
		float cold = smoothstep(0.0, 0.19, flow.w);
		float spray = 0.18 + 0.30*fleck;
		float crust = mix(0.96, spray, step(0.01, edge)) * (1.0 - rise);
		float shine = 1.0 - smoothstep(0.0, 81.0, abs(x - flow.z));
		paint = mix(paint, vec4(ice + 0.21*shine, 1.0), max(face*crust, rim)*cold);
	}
	COLOR = paint;
}
