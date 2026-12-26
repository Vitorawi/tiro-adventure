// Vento da Praça, igual para tudo o que balança: brisa sempre ligada e rajadas que atravessam a tela da esquerda
// para a direita. Quem manda os números é o ParkWind (scripts/world/park/park_wind.gd).
uniform vec4 room_view = vec4(0.0, 0.0, 1.0, 0.0); // canto da sala na tela (xy) e zoom (z)
uniform float clock = 0.0;
uniform vec2 gusts[3]; // x = segundos desde que começou, y = força
uniform float calm = 1.0; // 0,35 com "Menos animação"

// Unidades do desenho: X cresce para a direita, Y cresce para o fundo da praça.
vec2 to_scene(vec2 screen) {
	vec2 room = (screen - room_view.xy) / room_view.z;
	return vec2(room.x * 2.0 - 1200.0, 2950.0 - room.y * 2.0);
}

float gust_at(float x) {
	float total = 0.0;
	for (int i = 0; i < 3; i++) {
		float d = gusts[i].x - (x + 700.0) / 430.0;
		total += gusts[i].y * (d < 0.0 ? exp(d * 3.2) : exp(-d * 0.95));
	}
	return total;
}

float wind_at(float x) {
	return calm * (0.34 + 0.20 * sin(clock * 0.7 - x * 0.006) + 0.14 * sin(clock * 1.7 - x * 0.013 + 1.0) + gust_at(x));
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + 1.0), f.x), f.y);
}
