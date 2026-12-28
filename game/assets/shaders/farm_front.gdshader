shader_type canvas_item;
// O galho que pende na frente do Sítio: o alto fica parado e a ponta vai com o vento.
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform float near = 1.0; // some quando a câmera chega perto, para não tampar a vista

void vertex() {
	vec4 base = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float x = (base.x - room_view.x) / room_view.z * 2.0 - 1200.0;
	float loose = clamp(VERTEX.y / 300.0, 0.0, 1.0);
	float sway = wind_at(x) - 0.3;
	VERTEX.x += loose * (sway * 26.0 + 5.0 * sin(clock * 1.3 + base.x * 0.01));
	VERTEX.y += loose * 4.0 * sin(clock * 1.1 + 1.0);
	COLOR = vec4(1.0, 1.0, 1.0, near);
}
