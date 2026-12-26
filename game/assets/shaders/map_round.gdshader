shader_type canvas_item;
// Recorta um retrato em círculo.
uniform vec2 middle = vec2(0.5, 0.49);
uniform float radius = 0.476;

void fragment() {
	float edge = fwidth(UV.x) * 1.2;
	COLOR.a *= 1.0 - smoothstep(radius - edge, radius, distance(UV, middle));
}
