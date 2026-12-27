shader_type canvas_item;
// A fonte da Praça: a pedra é desenho parado, a água é toda feita aqui. Medidas em pontos do desenho original (1280).
// Máscara: r = água do tanque, g = água da taça, b = parte de cima (desenhada de novo na frente dos fios).
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform sampler2D areas : filter_linear, repeat_disable;
uniform bool top = false; // só a parte de cima
uniform float jet = 0.0; // o jato subindo depois do toque
uniform bool stirred = false; // tem onda de toque na água
uniform vec4 touches[4]; // onde o dedo bateu (xy, em unidades da água), quando (z) e força (w)

// Fio d'água mais perto: onde ele cai (xy) e o ângulo dele (z).
vec3 drip_near(vec2 p, float falls, float n) {
	float a = floor(atan(p.y, p.x) / 6.28318 * n + 0.5) / n * 6.28318;
	return vec3(vec2(cos(a), sin(a)) * falls, a);
}

float wave(vec2 p, vec3 drip, float r) {
	float h = 0.30 * sin(p.x * 0.13 + clock * 1.5 + sin(p.y * 0.09 + clock * 0.7) * 1.6)
		+ 0.26 * sin(p.y * 0.17 - clock * 1.2 + sin(p.x * 0.11 - clock * 0.5) * 1.5)
		+ 0.16 * sin((p.x + p.y) * 0.29 + clock * 2.3);
	float d = length(p - drip.xy);
	h += sin(d * 0.62 - clock * 8.5 + drip.z * 3.0) * exp(-d * 0.085) * (0.95 + jet * 0.5);
	if (stirred && r > 60.0) {
		for (int i = 0; i < 4; i++) {
			float e = clock - touches[i].z;
			if (e < 3.0) {
				float f = length(p - touches[i].xy) - e * 62.0;
				h += sin(f * 0.42) * exp(-f * f * 0.006) * exp(-e * 1.1) * 4.2 * touches[i].w;
			}
		}
	}
	return h;
}

float sun_net(vec2 p) {
	vec2 q = p * 0.052;
	vec2 i = q;
	float c = 0.0;
	for (int n = 0; n < 3; n++) {
		float t = clock * 0.55 * (1.0 - 0.35 / float(n + 1));
		i = q + vec2(cos(t - i.x) + sin(t + i.y), sin(t - i.y) + cos(t + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + t) / 0.0075), q.y / (cos(i.y + t) / 0.0075)) + 1e-4);
	}
	c = 1.17 - pow(c / 3.0, 1.4);
	return clamp(pow(abs(c), 7.0), 0.0, 1.0);
}

vec3 water(vec2 p, float R, float falls, float n, float shade) {
	vec3 drip = drip_near(p, falls, n);
	float here = wave(p, drip, R);
	vec2 g = vec2(wave(p + vec2(1.6, 0.0), drip, R) - here, wave(p + vec2(0.0, 1.6), drip, R) - here) / 1.6;
	float r = length(p) / R;
	float y = p.y / R;
	vec3 c = mix(vec3(0.10, 0.44, 0.50), vec3(0.26, 0.68, 0.68), smoothstep(-1.0, 1.0, y + g.y * 1.2));
	c += vec3(0.95, 0.80, 0.50) * sun_net(p + g * 9.0) * (1.0 - shade * 0.8) * 0.42;
	c *= mix(1.0, 0.72, shade);
	float glow = smoothstep(0.06, 0.52, g.x * 0.75 - g.y * 0.65 + 0.18 + 0.16 * y);
	c = mix(c, vec3(1.0, 0.83, 0.58), glow * (0.62 - 0.30 * shade));
	c += vec3(1.0, 0.95, 0.80) * smoothstep(0.42, 0.72, g.x * 0.9 - g.y * 0.6) * (1.0 - shade * 0.7) * 0.75;
	return c * mix(1.0, 0.74, smoothstep(0.80, 1.0, r) * smoothstep(0.35, -0.7, y));
}

void fragment() {
	vec4 stone = texture(TEXTURE, UV);
	vec4 area = texture(areas, UV);
	vec2 P = UV * 1280.0;
	vec3 c = stone.rgb * vec3(1.07, 1.0, 0.94);
	float alpha = stone.a;
	if (top) {
		alpha *= smoothstep(0.35, 0.65, area.b);
		if (area.g > 0.02 && alpha > 0.01) {
			vec3 f = water((P - vec2(640.0, 325.0)) / vec2(235.0, 97.0) * 48.0, 48.0, 48.0 * 0.66, 8.0, 0.0);
			f *= mix(0.66, 1.0, smoothstep(0.0, 16.0, length((P - vec2(640.0, 322.0)) * vec2(1.0, 1.9)) - 62.0));
			c = mix(c, f, area.g);
		}
	} else if (area.r > 0.02) {
		vec3 f = water((P - vec2(640.0, 722.0)) / vec2(466.0, 197.5) * 95.0, 95.0, 95.0 * 0.84, 13.0, 0.0);
		f *= mix(0.62, 1.0, smoothstep(0.0, 26.0, length((P - vec2(640.0, 745.0)) * vec2(1.0, 2.4)) - 148.0));
		c = mix(c, f, area.r);
	}
	COLOR = vec4(c, alpha);
}
