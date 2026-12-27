shader_type canvas_item;
// Chão do Sítio: a pintura (caminhos, manchas e sombras) manda a cor, e duas texturas que se repetem dão o detalhe da
// grama e da terra. As contas largas (manchas, nuvens, rajadas) são feitas nos cantos da malha, não em cada pixel.
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform sampler2D grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D earth : repeat_enable, filter_linear_mipmap;
uniform vec4 lawn = vec4(950.0, 996.0, 262.0, 152.0); // o gramado aparado da horta: centro e meia medida do losango

varying vec2 spot; // lugar na sala
varying vec4 wide; // mancha de grama, nuvem, rajada, faixa da foice

float waves(vec2 q) {
	return sin(q.x + 1.7 * sin(q.y * 0.83 + 0.6)) * sin(q.y * 1.13 + 1.3 * sin(q.x * 0.71 + 2.1));
}

void vertex() {
	spot = VERTEX;
	vec2 g = vec2(VERTEX.x * 2.0 - 1900.0, VERTEX.y * 2.0 - 1750.0);
	vec2 p = vec2(g.y / 0.40825 + g.x * 1.41421, g.y / 0.40825 - g.x * 1.41421) * 0.5;
	vec2 sky = g * 0.0026 - vec2(clock * 0.028, clock * 0.009);
	wide.x = waves(p * 0.0061) + 0.5 * waves(p * 0.017 + 3.0);
	wide.y = 1.0 - 0.17 * smoothstep(0.12, 0.75, waves(sky) + 0.28 * waves(sky * 2.3 + 4.0));
	wide.z = calm * gust_at(VERTEX.x * 2.0 - 1200.0);
	wide.w = p.x;
}

void fragment() {
	vec2 g = vec2(spot.x * 2.0 - 1900.0, spot.y * 2.0 - 1750.0);
	vec3 a = texture(grass, g / 410.0).rgb;
	vec3 b = texture(grass, vec2(-g.x, g.y) / 447.0 + vec2(0.37, 0.61)).rgb;
	float blend = smoothstep(-0.12, 0.12, wide.x + (b.g - a.g) * 0.55);
	float high = mix(a.g, b.g, blend);
	vec4 paint = texture(TEXTURE, UV);
	// a grama entra um pouquinho na terra onde ela é mais alta: a beirada do caminho sai recortada
	vec4 near = texture(TEXTURE, UV + vec2(0.0, (high - 0.38) * 11.0) * TEXTURE_PIXEL_SIZE);
	float dry = (min(paint.a, near.a) * 255.0 - 64.0) / 191.0;
	vec2 bed = abs(spot - lawn.xy) / lawn.zw;
	float mown = smoothstep(0.03, -0.03, bed.x + bed.y - 1.0 + (high - 0.4) * 0.12) * (1.0 - smoothstep(0.2, 0.6, dry));
	vec3 tone = mix(paint.rgb, paint.rgb * vec3(1.20, 1.06, 0.98), mown);
	vec3 green = mix(vec3(0.51, 0.51, 0.17), mix(a, b, blend), 0.66 - 0.26 * mown);
	green *= 1.0 + mown * 0.05 * smoothstep(-0.35, 0.35, sin(wide.w * 0.0331 + 0.3));
	green *= vec3(1.58, 1.62, 1.55) * mix(vec3(1.0), tone / vec3(0.773, 0.729, 0.384), 0.8);
	green *= 1.0 + wide.z * 0.18 * smoothstep(0.45, 0.8, high);
	vec3 brown = tone * mix(vec3(1.0), texture(earth, g / 430.0).rgb / vec3(0.70, 0.47, 0.265), 0.62) * vec3(1.0, 0.85, 0.71);
	COLOR = vec4(mix(green, brown, smoothstep(0.30, 0.70, dry)) * wide.y * 0.86, 1.0);
}
