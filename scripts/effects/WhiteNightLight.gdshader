shader_type canvas_item;
render_mode blend_add;

uniform vec2 source;
uniform vec3 hue;
uniform float strength;
uniform float age;

// Borrow the grain of the snowfields to break the shafts up into spindrift.
// The ice reflects the light below the actual source, not at screen centre.
void fragment() {
	vec2 world = UV*vec2(1856.0,1080.0)-vec2(928.0,820.0);
	vec2 d = world - source;
	float r = length(d);
	vec2 dir = d/max(r,0.01);
	vec2 rays = vec2(0.50,0.42) + dir*(0.29+0.023*sin(3.0*age)) + 0.07*dir.yx;
	float veil = texture(TEXTURE,rays).g;
	float beam = pow(veil,2.2) * (1.0-smoothstep(0.0,640.0,r));
	float width = abs(d.x) + 0.21*abs(d.y);
	float shaft = (0.22+beam)*exp(-width*0.008) * smoothstep(-380.0,80.0,d.y);
	float shine = 0.93*beam + shaft;
	vec2 glints = vec2(0.5+d.x/1350.0,0.27+world.y*0.007+0.02*age);
	float shine_ice = texture(TEXTURE,clamp(glints,vec2(0.02),vec2(0.98))).b;
	float snow = exp(-abs(d.x)*0.0045)*(0.12+shine_ice)*exp(-abs(world.y)*0.016);
	shine = mix(shine,snow,smoothstep(-50.0,0.0,world.y));
	COLOR = vec4(hue*shine*strength,1.0);
}
