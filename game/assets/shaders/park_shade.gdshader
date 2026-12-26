shader_type canvas_item;
render_mode blend_mul;
// Sombra da copa do ipê no chão: a imagem é branca onde tem sombra, e ela anda junto com o vento.
#include "res://assets/shaders/park_wind.gdshaderinc"

void fragment() {
	float v = wind_at(-277.0);
	vec2 drift = vec2(v * 0.012 + 0.0035 * sin(clock * 1.9 + UV.y * 9.0), 0.004 * sin(clock * 1.4 + UV.x * 8.0));
	float s = texture(TEXTURE, UV + drift).r;
	COLOR = vec4(mix(vec3(1.0), vec3(0.76, 0.64, 0.72), s), 1.0);
}
