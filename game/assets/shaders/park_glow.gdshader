shader_type canvas_item;
render_mode blend_add;
// Luz dourada que abre no chão embaixo do que dá para tocar.
uniform float clock = 0.0;
uniform float strength = 1.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = 0.0;
	for (int i = 0; i < 2; i++) {
		float p = fract(clock / 3.6 + float(i) * 0.5);
		float d = (r - (0.42 + 0.55 * p)) / 0.055;
		a += exp(-d * d) * smoothstep(0.0, 0.15, p) * (1.0 - smoothstep(0.45, 1.0, p));
	}
	a = a * 0.55 + 0.24 * exp(-r * r * 3.4) * (0.75 + 0.25 * sin(clock * 1.75));
	COLOR = vec4(1.0, 0.78, 0.34, a * strength * (1.0 - smoothstep(0.93, 1.0, r)));
}
