shader_type canvas_item;
render_mode unshaded;

// G follows the weft. The top edge is pinned to the surveyed ski contact.
uniform float beat;
uniform float stroke = -2000.0;
uniform float tension;
uniform vec4 dye : source_color = vec4(0.72,0.09,0.075,1.0);
uniform float width_px;
varying vec2 weave;

void vertex(){
	float x = VERTEX.x;
	float v = COLOR.g;
	float flutter = sin(x*.023-beat*4.3) + .5*cos(x*.047+beat*2.3);
	float dart = exp(-abs(x-stroke)*.008);
	float lobes = .5 + .5*cos(x*.071);
	VERTEX.y += v * (flutter*4.0 + lobes*5.0 + tension*dart*8.0);
	weave = vec2(x, v);
	COLOR = vec4(1.0);
}

void fragment(){
	float x = weave.x;
	float v = weave.y;
	float fold = .85 + .13*cos(x*.07+v*.9-beat*2.0)+.12*cos(x*.04+beat);
	float shine = pow(max(0.0,cos(x*.038+beat*1.2+v*.6)),6.0);
	float thread = .026*(sin(x*2.17)*cos(v*75.0)+sin(x*.97+v*79.0));
	vec3 shadow = vec3(.145,.042,.128);
	vec3 cloth = mix(shadow,dye.rgb,clamp(1.05-.5*v,0.0,1.0))*fold;
	cloth += vec3(.18,.091,.04)*shine + thread;
	float dart = exp(-abs(x-stroke)*.008)*tension;
	vec3 gold = vec3(1.0,.72,.36)*(.72+.25*fold+shine*.34);
	vec2 p = abs(vec2(fract(x/92.0)-.5,v-.51));
	float d = p.x*1.28+p.y;
	float selvedge = min(abs(v-.19),abs(v-.83));
	float pattern = min(abs(d-.22), abs(d-.14));
	float binding = min(abs(min(x,width_px-x)-6.),abs(min(x,width_px-x)-11.));
	float line = max(1.0-smoothstep(.018,.053,selvedge),1.0-smoothstep(.01,.041,pattern));
	line = max(line,1.0-smoothstep(.4,1.6,binding));
	cloth = mix(cloth,gold,max(line,1.0-smoothstep(.02,.064,d)));
	cloth = mix(vec3(.18,.07,.13),cloth,smoothstep(.03,.11,v)*smoothstep(.0,.09,1.0-v));
	COLOR = vec4(cloth + dart*vec3(.52,.24,.05),1.0);
}
