shader_type canvas_item;
// Plantas em pé (e cipós pendurados) da Praça. Todas usam este mesmo material, então a tela desenha muitas de uma vez:
// o que muda de uma para outra viaja na cor (r = luz, g = quanto tomba, b = sacudida, a = altura do pé).
#include "res://assets/shaders/park_wind.gdshaderinc"

varying vec3 leaf; // luz, tremor, fase

void vertex() {
	float light = COLOR.r;
	float tilt = COLOR.g * 20.0;
	float shake = (COLOR.b - 0.5) * 2.0;
	float pivot = (COLOR.a - 0.5) * 300.0;
	vec2 scene = to_scene((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy);
	float free_end = step(1.0, abs(VERTEX.y - pivot)); // só a ponta solta anda; o pé fica preso no chão
	float push = wind_at(scene.x) + shake * 1.5;
	float phase = scene.x * 0.035 + scene.y * 0.02;
	float sway = (push - 0.3) * tilt * 0.5 + tilt * 0.05 * sin(clock * 1.9 + phase);
	VERTEX.x += free_end * sway;
	VERTEX.y += free_end * abs(sway) * 0.12;
	leaf = vec3(light, free_end * step(0.5, tilt) * (0.5 + wind_at(scene.x)), phase);
	COLOR = vec4(1.0);
}

void fragment() {
	vec2 spot = UV / TEXTURE_PIXEL_SIZE;
	// folhas tremem um tiquinho dentro do próprio desenho (nunca mais que a margem do atlas)
	vec2 shiver = leaf.y * vec2(sin(clock * 3.3 + spot.y * 0.06 + leaf.z), 0.7 * cos(clock * 2.6 + spot.x * 0.07 + leaf.z)) * 1.5;
	vec4 ink = texture(TEXTURE, UV + clamp(shiver, vec2(-3.0), vec2(3.0)) * TEXTURE_PIXEL_SIZE);
	vec3 lit = ink.rgb * leaf.x;
	COLOR = vec4(mix(lit * vec3(0.96, 0.93, 1.04), lit, smoothstep(0.8, 1.0, leaf.x)), ink.a);
}
