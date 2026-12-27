shader_type canvas_item;
// O ipê da Praça: a copa e os cachos dobram com o vento, o tronco fica. Medidas em unidades do desenho (500 de lado).
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform bool clusters = false; // cachos pendurados: CUSTOM0 = de onde pendem (xy), fase (z)
uniform float shake = 0.0; // o dedo na árvore

varying float shine;

vec2 bend(vec2 at, float v) {
	float q = clamp((at.y - 40.0) / 380.0, 0.0, 1.1);
	float m = smoothstep(70.0, 190.0, at.y);
	float f = 0.45 + v;
	float dx = v * pow(q, 1.6) * 20.0 + m * f * (sin(clock * 1.9 + at.x * 0.021 + at.y * 0.013) * 2.4 + sin(clock * 3.3 - at.x * 0.037 + at.y * 0.031) * 1.2);
	dx += shake * q * 11.0 * sin(clock * 17.0 + at.y * 0.012);
	float dy = m * f * (cos(clock * 1.6 + at.x * 0.027 - at.y * 0.018) * 1.8 + sin(clock * 2.9 + at.x * 0.05) * 0.8) - v * q * 3.0;
	return vec2(dx, dy);
}

void vertex() {
	float tree_x = to_scene((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy).x;
	float v = wind_at(tree_x + 60.0);
	vec2 at = vec2(VERTEX.x * 2.0, -VERTEX.y * 2.0);
	if (clusters) {
		vec2 hook = CUSTOM0.xy;
		float phase = CUSTOM0.z;
		vec2 hang = at - hook;
		float swing = v * 0.16 + sin(clock * 1.4 + phase * 3.0) * 0.05 * (0.5 + v) + gust_at(tree_x + hook.x) * 0.07 * sin(clock * 5.4 + phase);
		swing += shake * 0.34 * sin(clock * 9.0 + phase);
		hang = vec2(hang.x * cos(swing) - hang.y * sin(swing), hang.x * sin(swing) + hang.y * cos(swing));
		at = hook + bend(hook, v) + hang;
	} else {
		at += bend(at, v);
	}
	VERTEX = vec2(at.x, -at.y) * 0.5;
	shine = 1.0 + min(0.16, gust_at(tree_x + at.x) * 0.16) + 0.03 * sin(clock * 2.2 + at.x * 0.03 - at.y * 0.02);
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	vec3 c = ink.rgb;
	if (!clusters) {
		float up = 1.0 - UV.y;
		float crown = smoothstep(0.30, 0.48, up);
		float side = clamp((UV.x - 0.12) * 0.55 + (0.86 - up) * 0.75, 0.0, 1.0);
		c *= mix(vec3(1.0), mix(vec3(1.05, 1.05, 1.02), vec3(0.93, 0.80, 0.80), smoothstep(0.15, 0.85, side)), crown);
		c = mix(c, mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.90), crown);
	}
	COLOR = vec4(c * vec3(0.98, 0.93, 1.0) * shine, ink.a);
}
