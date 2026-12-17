shader_type canvas_item;

uniform float age = 0.0;

float tooth(float y) {
	return sin(19.0*y) + 0.54*sin(51.0*y+0.8) + 0.20*sin(134.0*y) + 0.12*cos(331.0*y);
}

void fragment() {
	// The summit comes up through the far snowbank. Hold the peak in the
	// frame while the two shoulders rise at different speeds.
	float lift = smoothstep(0.58, 3.25, age);
	float rip = smoothstep(3.61, 4.55, age);
	float blow = smoothstep(4.5, 4.85, age);
	float spill = smoothstep(4.76, 5.83, age);
	float x = UV.x - 0.502;
	float y = UV.y - 0.079 - (1.0-lift)*(0.55-0.40*abs(x));
	float centre = x - 0.0035*tooth(y) * (0.08+rip);
	float side = sign(centre);
	float v = (y-0.47)*2.0;
	float wedge = max(0.0, 1.0 - v*v);
	float flank = 0.5 + 0.5*side;
	float edge = 0.013*tooth(y*1.39+flank*2.7) + 0.012*sin(y*16.5+side);
	float slide = rip*0.043 + blow*0.161 + spill*0.42;
	float opening = slide + rip*(0.029*wedge + edge) + blow*(0.041*wedge - 0.026);
	float cut = abs(centre)-opening;
	// The fracture is irregular, not the two slabs moving past one another.
	float slip = side*(0.012*rip + 0.036*blow) + spill*0.22;
	vec2 p = vec2(UV.x-side*(slide+0.038*rip*v), y+slip);
	vec3 rock = texture(TEXTURE, clamp(p, vec2(0.001),vec2(0.999))).rgb;
	// Pull fresh sky from the cloud bank, even above the painting's top row.
	vec2 cloud = vec2(0.172 + 0.135*sin(UV.x*8.4 + y*4.9 + 0.12*age),
					  0.072 + 0.063*sin(y*21.0 - UV.x*4.6 + 0.13*age));
	rock = mix(texture(TEXTURE,cloud).rgb*0.68, rock, smoothstep(0.0,0.034,p.y));

	// A darker, freshly exposed cross section breaks the brilliant edge.
	vec2 strata = vec2(0.52+x*0.37+0.008*tooth(y*1.42),0.26+p.y*0.44);
	vec3 ice = texture(TEXTURE,strata).rgb;
	float crust = 0.038+0.015*tooth(y*1.74)+0.013*edge;
	float sidewall = (1.0-smoothstep(0.001,crust,max(0.0,cut))) * rip;
	rock = mix(rock,ice*vec3(0.49,1.02,1.23),sidewall);

	// Use the ice in the painting as the light mask. Fractures run uphill
	// first. Only the rock right next to the new edge catches the hot light.
	float fork = max(0.0, rock.b - rock.r*1.42);
	float blue = smoothstep(0.12,0.69,fork);
	float waking = smoothstep(2.14, 3.82, age+0.92*y-abs(x)*0.88);
	float trace = smoothstep(0.02,0.17,y)*(1.0-smoothstep(0.76,0.94,y));
	float seam = trace * waking * exp(-max(0.0,cut)*74.0);
	float pulse = smoothstep(4.26,4.5,age) * (1.0-smoothstep(4.5,5.02,age));
	float close = 1.0-smoothstep(3.95,4.37,age);
	rock *= vec3(0.71,0.78,0.91)*(0.43+0.53*lift)*(0.57+0.43*close+0.49*pulse);
	rock += vec3(0.10,0.58,0.96) * blue*blue*waking*(0.39+close);
	rock += mix(vec3(0.27,0.82,1.0),vec3(1.0,0.71,0.29),pulse) * seam * (0.38+0.68*blue);
	rock += vec3(1.0,0.93,0.76)*seam*exp(-max(0.0,cut)*458.0)*(0.37+1.1*pulse)*(0.36+ice.g);
	rock *= 1.0-0.54*smoothstep(0.74,1.0,UV.y);
	float sky = smoothstep(-0.12, 0.06, p.y);
	float alpha = smoothstep(0.5,1.65,age)*mix(sky,1.0,smoothstep(0.64,1.62,age));
	alpha *= mix(1.0,smoothstep(-0.001,0.0006,cut),smoothstep(3.6,3.85,age));
	COLOR = vec4(rock,alpha * (1.0 - smoothstep(0.59,1.0,spill)));
}
