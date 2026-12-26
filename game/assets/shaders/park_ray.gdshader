shader_type canvas_item;
render_mode blend_add;
// Raios de sol entre as copas da trilha.
uniform float clock = 0.0;
varying float beat;

void vertex() {
	beat = COLOR.r * 6.283;
	VERTEX.x += sin(clock * 0.23 + beat) * 11.0;
}

void fragment() {
	float a = pow(sin(UV.x * PI), 1.6) * smoothstep(0.0, 0.35, 1.0 - UV.y) * (1.0 - smoothstep(0.62, 1.0, 1.0 - UV.y));
	COLOR = vec4(1.0, 0.80, 0.42, a * (0.17 + 0.09 * sin(clock * 0.5 + beat * 2.0)));
}
