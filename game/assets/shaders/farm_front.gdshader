shader_type canvas_item;
// Plantas grandes da frente do Sítio: o pé fica parado e as pontas vão com o vento. Vermelho da cor = 1 nasce do chão, 0 pende.
#include "res://assets/shaders/park_wind.gdshaderinc"

void vertex() {
	vec4 base = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float x = (base.x - room_view.x) / room_view.z * 2.0 - 1200.0;
	bool grows = COLOR.r > 0.5;
	// só dois cantos do desenho se mexem: os de cima (planta) ou os da ponta de baixo (galho)
	float loose = grows ? (VERTEX.y < -1.0 ? 1.0 : 0.0) : clamp(VERTEX.y / 300.0, 0.0, 1.0);
	float sway = wind_at(x) - 0.3;
	VERTEX.x += loose * (sway * 26.0 + 5.0 * sin(clock * 1.3 + base.x * 0.01));
	VERTEX.y += loose * (grows ? 0.0 : 4.0 * sin(clock * 1.1 + 1.0));
	COLOR = vec4(1.0);
}
