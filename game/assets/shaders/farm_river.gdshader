shader_type canvas_item;
// O rio do Sítio visto de cima do barranco. UV = (caminho do rio, de lado a lado: -1 a 1), COLOR = (largura / 400, -, -, beirada).
#include "res://assets/shaders/park_wind.gdshaderinc"
#include "res://assets/shaders/park_noise.gdshaderinc"

uniform sampler2D net : filter_linear_mipmap, repeat_enable; // malha de luz do fundo (tools/sitio_vale_art.py)
uniform vec4 pokes[3]; // onde o dedo tocou na água: lugar na sala, há quanto tempo, força

varying vec2 spot;
varying float wide;
varying float edge;

void vertex() {
	spot = VERTEX;
	wide = COLOR.r * 400.0;
	edge = COLOR.a * smoothstep(-62.0, -14.0, VERTEX.y); // no alto ele se desfaz na pintura do vale
	COLOR = vec4(1.0);
}

void fragment() {
	float d = wide * (1.0 - abs(UV.y));
	float calm_water = smoothstep(95.0, 190.0, wide);
	vec2 q = vec2(UV.x - clock * mix(34.0, 9.0, calm_water), UV.y * wide);
	float slow = soft_noise(q / 70.0 + clock * 0.1);
	float other = soft_noise(q / 90.0 + 3.0);
	q += vec2(slow, soft_noise(q / 70.0 - clock * 0.12 + 9.0)) * 26.0;
	vec3 water = mix(vec3(0.60, 0.91, 0.84), vec3(0.27, 0.71, 0.76), smoothstep(4.0, 58.0, d));
	water = mix(water, vec3(0.17, 0.58, 0.69), smoothstep(90.0, 230.0, d) * 0.75) * (0.94 + 0.12 * other);
	// a malha de luz: duas cópias que se cruzam e nunca se repetem do mesmo jeito
	vec2 cell = vec2(q.x * 0.7, q.y) / 320.0;
	float web = max(texture(net, cell + vec2(clock * 0.012, -clock * 0.009)).r, texture(net, cell * vec2(-1.07, 1.07) + vec2(0.31 + clock * 0.010, clock * 0.012)).r * 0.6);
	water += vec3(0.17, 0.21, 0.18) * web * (0.35 + 0.65 * smoothstep(0.3, 0.7, other)) * mix(1.0, 0.7, smoothstep(20.0, 160.0, d));
	// espuma da beira e a segunda linha que vai e volta
	float lap = 2.6 * sin(UV.x * 0.045 + clock * 0.9) + 1.8 * sin(UV.x * 0.13 - clock * 1.3);
	float foam = 1.0 - smoothstep(3.0 + lap, 8.0 + lap, d);
	float line = 15.0 + 5.0 * sin(clock * 0.8 + UV.x * 0.02) + lap;
	foam += 0.6 * (1.0 - smoothstep(0.6, 2.2, abs(d - line))) * smoothstep(0.35, 0.6, soft_noise(vec2(UV.x * 0.05 - clock * 0.3, 3.0)));
	water = mix(water, vec3(0.97, 1.0, 0.94), clamp(foam, 0.0, 1.0) * 0.8 * (1.0 - 0.75 * smoothstep(1.4, 3.0, fwidth(spot.x))));
	// o sol baixo risca a água em faixas deitadas
	vec2 flat_view = spot * 2.0;
	float glint = soft_noise(vec2(flat_view.x / 34.0 + clock * 0.25, flat_view.y / 4.2 - clock * 0.5)) * soft_noise(vec2(flat_view.x / 90.0 - clock * 0.1, flat_view.y / 30.0 + clock * 0.07));
	water *= vec3(1.08, 0.87, 0.72);
	water += vec3(1.0, 0.90, 0.66) * smoothstep(0.50, 0.70, glint) * smoothstep(6.0, 24.0, d) * 0.62;
	for (int i = 0; i < 3; i++) {
		float r = length((spot - pokes[i].xy) * vec2(1.0, 1.73));
		float ring = r - pokes[i].z * 44.0;
		water += vec3(0.30) * exp(-ring * ring * 0.09) * exp(-pokes[i].z * 1.5) * pokes[i].w;
	}
	COLOR = vec4(water, edge);
}
