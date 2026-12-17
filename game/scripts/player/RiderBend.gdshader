shader_type canvas_item;

// Work in the painted pose, before reflection. Keep both boot bindings fixed.
uniform vec2 shoulder;
uniform vec2 wrist;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 cell = vec2(256.0, 208.0);
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec2 origin = floor(pixel / cell) * cell;
	vec2 p = pixel - origin;
	p -= shoulder * (1.0 - smoothstep(88.0, 178.0, p.y));
	// The free arm is on the right of the painted work poses.
	float sleeve = smoothstep(112.0, 160.0, p.x) * smoothstep(76.0, 103.0, p.y);
	p -= wrist * sleeve * (1.0 - smoothstep(123.0, 147.0, p.y));
	// Use the original UV gradients even at a cell boundary.
	vec2 uv = (origin + clamp(p, vec2(0.5), cell - 0.5)) * TEXTURE_PIXEL_SIZE;
	vec4 paint = textureGrad(TEXTURE, uv, dFdx(UV), dFdy(UV));
	COLOR = paint * tint * float(all(greaterThanEqual(p, vec2(0.0))) && all(lessThan(p, cell)));
}
