shader_type canvas_item;
// O campo da frente do Sítio: uma pintura só, perto de quem olha. A grama e as folhas ondulam, o rio corre e a sombra das
// nuvens passa, como no chão de verdade. Mapa: r = rio, g = folha, b = quanto a pintura já aparece por cima do chão.
#include "res://assets/shaders/park_wind.gdshaderinc"
#include "res://assets/shaders/park_noise.gdshaderinc"

uniform vec4 piece; // onde a pintura fica na sala (xy) e o tamanho dela (zw)
uniform vec2 strip = vec2(0.0, 1.0); // que parte da largura está nesta imagem: começo e tamanho
uniform sampler2D map_mask : filter_linear, repeat_disable;
uniform sampler2D grass : repeat_enable, filter_linear_mipmap;

varying vec2 spot;
varying vec2 push;
varying vec2 light; // folha que clareia e sombra das nuvens

float waves(vec2 q) { // a mesma conta das nuvens do chão (farm_ground)
	return sin(q.x + 1.7 * sin(q.y * 0.83 + 0.6)) * sin(q.y * 1.13 + 1.3 * sin(q.x * 0.71 + 2.1));
}

void vertex() {
	vec2 P = piece.xy + UV * piece.zw;
	spot = P;
	float close = smoothstep(1330.0, 1900.0, P.y);
	float gust = calm * gust_at(P.x * 2.0 - 1200.0);
	float swell = 0.5 + 0.5 * sin(P.x * 0.009 + P.y * 0.004 - clock * 0.62 + sin(P.x * 0.0031) * 2.0);
	swell = swell * swell * swell;
	push = (0.55 + close * 1.5) * (0.6 + gust * 1.3 + swell * 0.8) * vec2(1.0 * sin(clock * 1.5 - P.x * 0.027 + P.y * 0.043) + 0.5 * sin(clock * 3.1 + P.x * 0.087 - P.y * 0.071), 0.5 * sin(clock * 1.9 + P.x * 0.061));
	vec2 sky = (P * 2.0 - vec2(1900.0, 1750.0)) * 0.0026 - vec2(clock * 0.028, clock * 0.009);
	light = vec2(0.10 * min(gust, 1.0) + 0.07 * swell, 1.0 - 0.17 * smoothstep(0.12, 0.75, waves(sky) + 0.28 * waves(sky * 2.3 + 4.0)));
}

void fragment() {
	vec4 m = textureLod(map_mask, UV, 0.0);
	vec2 flow = m.r * vec2(1.1 * sin(clock * 2.1 + spot.y * 0.10), 0.7 * sin(clock * 1.7 + spot.x * 0.09));
	vec2 place = UV + (m.g * push + flow) / piece.zw;
	vec3 c = texture(TEXTURE, vec2((place.x - strip.x) / strip.y, place.y)).rgb;
	if (m.r > 0.02) {
		vec2 q = vec2(spot.x + spot.y * 0.35, spot.y - clock * 21.0);
		float w = soft_noise(vec2(q.x / 24.0, q.y / 9.0));
		float glint = soft_noise(vec2(spot.x / 15.0 + clock * 0.25, spot.y / 2.6 - clock * 0.5)) * soft_noise(vec2(spot.x / 45.0 - clock * 0.1, spot.y / 15.0 + clock * 0.07));
		c += m.r * (vec3(0.20, 0.25, 0.20) * smoothstep(0.58, 0.86, w) + vec3(1.0, 0.90, 0.66) * smoothstep(0.50, 0.70, glint) * 0.5);
	}
	// de perto a grama ganha os fiapos do chão do Sítio
	float blade = texture(grass, (spot * 2.0 - vec2(1900.0, 1750.0)) / 410.0).g;
	c *= 1.0 + m.g * ((blade - 0.42) * 0.55 + light.x);
	COLOR = vec4(c * light.y, m.b);
}
