shader_type canvas_item;
// O rio do Sítio visto de cima do barranco. UV = (caminho do rio, de lado a lado: -1 a 1), COLOR = (largura / 400, -, -, beirada).
#include "res://assets/shaders/park_wind.gdshaderinc"
#include "res://assets/shaders/park_noise.gdshaderinc"

uniform vec4 pokes[3]; // onde o dedo tocou na água: lugar na sala, há quanto tempo, força

varying vec2 spot;
varying float wide;
varying float edge;

void vertex() {
	spot = VERTEX;
	wide = COLOR.r * 400.0;
	edge = COLOR.a;
	COLOR = vec4(1.0);
}

void fragment() {
	float d = wide * (1.0 - abs(UV.y));
	float calm_water = smoothstep(95.0, 190.0, wide);
	vec2 q = vec2(UV.x - clock * mix(34.0, 9.0, calm_water), UV.y * wide);
	float n = soft_noise(q * 0.021);
	float m = soft_noise(q * 0.047 + vec2(3.0 - clock * 0.22, 9.0));
	vec3 water = mix(vec3(0.60, 0.91, 0.84), vec3(0.27, 0.71, 0.76), smoothstep(4.0, 58.0, d + n * 14.0));
	water = mix(water, vec3(0.17, 0.58, 0.69), smoothstep(90.0, 230.0, d) * 0.75);
	// malha de luz do fundo
	float web = 1.0 - smoothstep(0.0, 0.13, abs(soft_noise(q * vec2(0.030, 0.036) + m * 1.3) - soft_noise(q * vec2(0.034, 0.030) + vec2(7.0 + clock * 0.13, 2.0))));
	water += vec3(0.16, 0.20, 0.17) * web * (0.75 - 0.35 * calm_water);
	// fios da corrente
	float strand = smoothstep(0.66, 0.86, soft_noise(vec2(q.x * 0.012, q.y * 0.11)));
	water += vec3(0.10, 0.12, 0.11) * strand * (1.0 - calm_water);
	float lap = 4.0 * sin(clock * 1.1 + UV.x * 0.031) + 9.0 * (n - 0.5);
	float foam = 1.0 - smoothstep(3.0 + lap, 9.0 + lap, d);
	foam = max(foam, 0.42 * (1.0 - smoothstep(0.0, 3.2, abs(d - 17.0 - lap * 1.4))) * smoothstep(0.35, 0.6, m));
	water = mix(water, vec3(0.97, 1.0, 0.94), foam * 0.9);
	// brilho do sol baixo
	float glint = smoothstep(0.80, 0.93, soft_noise(q * vec2(0.055, 0.19) + vec2(clock * 0.35, 0.0))) * smoothstep(0.4, 0.7, n);
	water += vec3(1.0, 0.80, 0.46) * glint * 0.55 * smoothstep(12.0, 40.0, d);
	for (int i = 0; i < 3; i++) {
		float r = length((spot - pokes[i].xy) * vec2(1.0, 1.73));
		float ring = r - pokes[i].z * 44.0;
		water += vec3(0.30) * exp(-ring * ring * 0.09) * exp(-pokes[i].z * 1.5) * pokes[i].w;
	}
	COLOR = vec4(water * 0.90, edge);
}
