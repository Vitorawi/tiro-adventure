shader_type canvas_item;
render_mode blend_mix;
// Fumaça das chaminés e névoa da cachoeira. INSTANCE_CUSTOM: fase, segundos de vida, deriva e subida (em tamanhos).
uniform float clock = 0.0;
varying float haze;
varying vec2 at;

void vertex() {
	float k = fract(clock / INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
	at = VERTEX * 2.0;
	float drift = INSTANCE_CUSTOM.z * k * k + sin(clock * 0.7 + INSTANCE_CUSTOM.x * 19.0) * 0.15 * k;
	VERTEX = VERTEX * (0.28 + 0.72 * k) + vec2(drift, -INSTANCE_CUSTOM.w * k);
	haze = COLOR.a * sin(min(1.0, k * 1.12) * PI) * (1.0 - k * 0.4);
}

void fragment() {
	COLOR = vec4(1.0, 0.95, 0.88, haze * (1.0 - smoothstep(0.1, 1.0, length(at))));
}
