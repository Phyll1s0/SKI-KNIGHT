shader_type canvas_item;

uniform float breath;
uniform float strain;
uniform float gust;
uniform vec2 heart;
uniform float bond;
varying vec4 light;

void vertex() {
	light = COLOR;
}

void fragment() {
	vec2 d = (UV - vec2(0.5, 0.47)) * vec2(2.67, 1.0);
	float r = length(d);
	float eye = 1.0 - smoothstep(0.08, 0.60, r);
	// Curl the cloud ribbons inside the fissure. Do not move the play surface.
	float turn = eye * (0.14 * sin(breath * 1.6 - 7.5*r) + 0.16 * strain);
	vec2 p = vec2(cos(turn)*d.x - sin(turn)*d.y, sin(turn)*d.x + cos(turn)*d.y);
	vec2 uv = p / vec2(2.67, 1.0) + vec2(0.5,0.47);
	uv.y += 0.007*sin(3.0*UV.x + breath*1.6) * (1.0-UV.y);
	uv.x += 0.004*gust*(1.0-UV.y);
	vec3 rock = texture(TEXTURE, clamp(uv,vec2(0.001),vec2(0.999))).rgb;
	float veil = smoothstep(0.50,0.93,UV.y);
	rock *= mix(vec3(0.65,0.76,0.91),vec3(0.38,0.46,0.58),veil);
	// The fissure breathes, but a charging blade must stay brighter than the sky.
	float crack = smoothstep(0.10,0.29,r) * (1.0-smoothstep(0.38,0.77,r));
	rock += vec3(0.16,0.50,0.61) * (0.42*strain*crack) * max(0.0,rock.b-rock.r);
	// Roll the same snowbank out of the eye, behind the ice. It recedes
	// with the last facet and never extends onto the skier's horizon.
	vec2 flow = (heart - vec2(0.5,0.47)) * vec2(2.67,1.0);
	float span = max(length(flow), 0.04);
	vec2 axis = flow/span;
	float u = dot(axis,d) / span;
	float along = clamp(u,0.0,1.0);
	float bow = sin(along*3.14159) * (-0.125 + 0.033*sin(breath*2.8 + along*3.14159));
	float v = dot(vec2(-axis.y,axis.x),d)-bow*clamp(axis.x*2.0,-1.0,1.0);
	float width = mix(0.23,0.084,along);
	float veil_flow = (1.0-smoothstep(0.10,1.0,abs(v)/width));
	veil_flow *= smoothstep(-0.15,0.22,u)*(1.0-smoothstep(0.92,1.06,u));
	veil_flow *= bond*smoothstep(0.08,0.38,span)*(1.0-smoothstep(0.81,0.91,UV.y));
	vec2 ribbon = vec2(0.24+0.36*along+0.06*sin(breath*2.3-along*5.0),
		0.40+v/width*0.24+0.072*sin(7.0*along-breath*3.4));
	vec3 snow = texture(TEXTURE,clamp(ribbon,vec2(0.02),vec2(0.98))).rgb;
	rock += snow*vec3(0.24,0.46,0.64)*veil_flow;
	COLOR = light * vec4(rock,1.0);
}
