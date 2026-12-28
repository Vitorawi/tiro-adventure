shader_type canvas_item;
// O vale atrás do Sítio: nuvens que passam, copas que ondulam, rio que corre, névoa e raios de sol. O desenho não muda:
// cada pedaço só é empurrado de leve. Mapa: r = rio, g = copas, b = céu. Quem está longe acompanha um pouco a câmera
// (`eye`), e é isso que dá a profundidade. Como na Praça (park_valley), o que muda devagar é feito nos cantos da malha,
// e as imagens são lidas com textureLod.
#include "res://assets/shaders/park_wind.gdshaderinc"
#include "res://assets/shaders/park_noise.gdshaderinc"

uniform vec4 piece; // onde a pintura fica na sala (xy) e o tamanho dela (zw)
uniform vec2 strip = vec2(0.0, 1.0); // que parte da largura está nesta imagem: começo e tamanho
uniform vec2 sun;
uniform float eye = 0.0; // quanto a câmera andou de lado, em unidades da sala
uniform sampler2D map_mask : filter_linear, repeat_disable;
uniform sampler2D clear_sky : filter_linear, repeat_disable;
uniform sampler2D clouds : filter_linear, repeat_disable; // só as nuvens: 0,5 = nada (tools/sitio_vale_art.py)

const float SKY = 423.6; // altura do pedaço com céu, em unidades da sala

varying vec2 spot;
varying vec2 push;
varying vec4 light; // copa que clareia, sombra das nuvens, névoa, luz do sol
varying vec4 drift; // nuvem de perto e de longe

float far_of(float y) { // 0 encostado no Sítio, 1 na serra
	return smoothstep(-60.0, -1040.0, y);
}

void vertex() {
	vec2 P = piece.xy + UV * piece.zw;
	spot = P;
	float up = P.y - piece.y;
	float distant = far_of(P.y);
	VERTEX.x += eye * 0.085 * distant;
	float swell = 0.5 + 0.5 * sin(P.x * 0.009 + P.y * 0.004 - clock * 0.62 + sin(P.x * 0.0031) * 2.0);
	swell = swell * swell * swell;
	float gust = calm * gust_at(P.x * 2.0 - 1200.0);
	push = (1.0 - distant * 0.75) * (0.5 + gust * 1.1 + swell * 1.1) * vec2(1.0 * sin(clock * 1.5 - P.x * 0.027 + P.y * 0.043) + 0.5 * sin(clock * 3.1 + P.x * 0.087 - P.y * 0.071), 0.5 * sin(clock * 1.9 + P.x * 0.061));
	light.x = (1.0 - distant * 0.6) * (0.05 * sin(clock * 1.6 - P.x * 0.024) + 0.12 * min(gust, 1.0) + 0.13 * swell);
	light.y = smoothstep(0.46, 0.74, soft_noise(vec2(P.x / 420.0 - clock * 0.045, P.y / 190.0 + 3.0))) * smoothstep(60.0, -160.0, P.y) * 0.7;
	light.z = smoothstep(-860.0, -1000.0, P.y) * (1.0 - smoothstep(-1060.0, -1180.0, P.y)) * 0.55;
	light.w = smoothstep(-150.0, -500.0, P.y);
	drift.xy = vec2((P.x - piece.x) / piece.z - clock * 0.0032, up / SKY + 0.006 * sin(clock * 0.27 + P.x * 0.011));
	drift.zw = vec2((P.x - piece.x) / piece.z * 0.8 + 0.37 - clock * 0.0019, up / SKY * 1.5);
}

vec3 cloud_at(vec2 uv) {
	float x = 1.0 - abs(mod(uv.x, 2.0) - 1.0); // o desenho vai e volta, sem emenda
	return (textureLod(clouds, vec2(x, uv.y), 0.0).rgb - 0.50196) * 0.743;
}

void fragment() {
	vec4 m = textureLod(map_mask, UV, 0.0);
	vec2 flow = m.r * vec2(1.1 * sin(clock * 2.1 + spot.y * 0.10), 0.7 * sin(clock * 1.7 + spot.x * 0.09));
	vec2 place = UV + (m.g * push + flow) / piece.zw;
	vec3 c = textureLod(TEXTURE, vec2((place.x - strip.x) / strip.y, place.y), 0.0).rgb;
	if (m.r > 0.02) {
		// quanto mais perto, maiores as ondinhas; a água vem dos morros da direita e sai pela esquerda
		float grain = mix(1.0, 0.45, far_of(spot.y));
		vec2 q = spot / grain + vec2(clock * 17.0, spot.x * 0.12 - clock * 3.0);
		float w = soft_noise(vec2(q.x / 26.0, q.y / 5.0));
		float glint = pow(soft_noise(vec2(q.x / 7.0 + clock * 0.8, q.y / 3.2)), 9.0);
		c = mix(c, c * vec3(1.02, 0.94, 0.76), m.r * (1.0 - far_of(spot.y) * 0.6)); // o mesmo verde-água do rio do Sítio
		c += m.r * (vec3(0.42, 0.52, 0.44) * smoothstep(0.60, 0.86, w) * 0.5 + vec3(1.0, 0.86, 0.55) * glint * 1.1);
	}
	c *= 1.0 + m.g * light.x;
	c *= mix(vec3(1.0), vec3(0.76, 0.73, 0.88), light.y * (1.0 - m.b));
	vec2 S = spot - sun;
	float ds = length(S);
	if (m.b > 0.01) {
		vec3 clean = textureLod(clear_sky, vec2(UV.x, (spot.y - piece.y) / SKY), 0.0).rgb + (hash21(floor(spot * 2.0)) - 0.5) * 0.008;
		float disc = smoothstep(41.0, 38.5, ds);
		clean = mix(clean, vec3(1.0, 0.96, 0.72), disc);
		vec3 near = cloud_at(drift.xy);
		vec3 high = drift.w < 1.0 ? cloud_at(drift.zw) : vec3(0.0);
		clean += (near + high * 0.5 * (1.0 - min(1.0, length(near) * 5.0))) * (1.0 - disc * 0.6);
		c = mix(c, clean, m.b);
	}
	if (light.z > 0.0) {
		float z = soft_noise(vec2(spot.x / 170.0 - clock * 0.075, spot.y / 48.0 + 0.3 * sin(clock * 0.1))) * 0.6 + soft_noise(vec2(spot.x / 70.0 + clock * 0.1, spot.y / 30.0 + 9.0)) * 0.4;
		c = mix(c, vec3(1.0, 0.80, 0.66), light.z * smoothstep(0.36, 0.82, z) * (1.0 - m.b));
	}
	float a = atan(S.y, S.x);
	float ray = soft_noise(vec2(a * 5.0 + clock * 0.09, 1.0)) * 0.6 + soft_noise(vec2(a * 11.0 - clock * 0.13, 4.0)) * 0.4;
	float far = exp(-ds / 330.0);
	c += light.w * (vec3(1.0, 0.66, 0.26) * far * far * (0.20 + 0.05 * sin(clock * 0.8)) + vec3(1.0, 0.72, 0.34) * smoothstep(0.42, 0.85, ray) * far * smoothstep(38.0, 85.0, ds) * 0.30);
	COLOR = vec4(c, 1.0);
}
