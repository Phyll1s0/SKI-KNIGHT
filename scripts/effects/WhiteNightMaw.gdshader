shader_type canvas_item;

uniform float breath;
uniform float strain;
uniform float gust;
uniform vec2 heart;
uniform float bond;
uniform vec2 origin;
uniform float elapsed;
uniform float pulse;
uniform float fury;
uniform float clearing;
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
	vec2 offset = (UV-origin)*vec2(3.013,1.0);
	float radius = length(offset);
	float recoil = radius-1.85*elapsed;
	float wave = pulse * exp(-16.0*recoil*recoil);
	uv += vec2(offset.x*0.012,offset.y*0.026)*wave;
	uv.y += 0.018*strain*gust*sin(UV.x*6.1-2.0*breath)*(1.0-UV.y);
	float lift = smoothstep(0.16,1.83,clearing);
	uv += (offset*vec2(-0.043,-0.17)+vec2(0.0,0.13))*lift;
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
	// The existing blue-white veins reflect each blow. Do not project a
	// circle or a second warning over the rider and the incoming edges.
	float veins = smoothstep(0.06,0.27,rock.b-rock.r*1.27);
	rock += veins*(0.48*wave*vec3(0.56,0.88,1.0)
		+ fury*(0.40+0.33*strain)*vec3(0.23,0.012,0.14));
	float opacity = 1.0;
	if (clearing > 0.0) {
		float dust = dot(snow,vec3(0.23,0.51,0.26));
		float rough = 0.24*dust+0.24*rock.b+0.13*veins;
		float gap = radius+rough - lift*3.50;
		float rim = 1.0-smoothstep(0.0,0.48,abs(gap));
		float glint = smoothstep(0.0,0.18,clearing);
		rock += rim*glint*(0.18+0.66*veins+0.32*rock.b)*mix(vec3(1.0,0.77,0.37),vec3(0.36,1.0,0.82),min(1.0,lift*1.5));
		opacity = mix(1.0,smoothstep(-0.36,0.37,gap),glint)*(1.0-smoothstep(1.42,1.92,clearing));
	}
	COLOR = light * vec4(rock,opacity);
}
