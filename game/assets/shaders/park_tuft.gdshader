shader_type canvas_item;
// Matinhos do chão da Praça: um desenho só com todos eles. Cor do vértice: r = luz, g = fase, b = quanto anda, a = ponta.
#include "res://assets/shaders/park_wind.gdshaderinc"

varying float light;

void vertex() {
	float x = VERTEX.x * 2.0 - 1200.0;
	float reach = COLOR.b * 20.0;
	VERTEX.x += COLOR.a * reach * (wind_at(x) * 0.8 + 0.18 * sin(clock * 2.4 + COLOR.g * 6.283));
	light = COLOR.r;
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	COLOR = vec4(ink.rgb * light, ink.a);
}
