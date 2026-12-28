// Chão do Sítio: a pintura (caminhos, manchas e sombras) manda a cor, e duas texturas que se repetem dão o detalhe da
// grama e da terra. As contas largas (manchas, nuvens, rajadas) são feitas nos cantos da malha, não em cada pixel.
// São dois efeitos: `farm_grass`, onde só tem grama, e `farm_ground` (WITH_EARTH), onde passa caminho ou é a horta.
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform sampler2D grass : repeat_enable, filter_linear_mipmap;

const vec3 SUNSET = vec3(1.01, 0.885, 0.42); // a grama no fim da tarde: oliva dourado, nunca verde-limão (igual em farm_tuft)

varying vec4 wide; // mancha de grama, nuvem, rajada, faixa da foice
varying float near; // o alto do Sítio se desfaz na pintura do vale
varying vec4 tiles; // onde ler a grama, nos dois jeitos em que ela se repete
#ifdef WITH_EARTH
uniform sampler2D earth : repeat_enable, filter_linear_mipmap;
uniform vec4 lawn = vec4(950.0, 996.0, 262.0, 152.0); // o gramado aparado da horta: centro e meia medida do losango
uniform vec2 field = vec2(2320.0, 1480.0); // tamanho da pintura, em unidades da sala
varying vec4 bed; // onde ler a terra e o lugar no losango da horta
varying vec2 crooked; // quanto a beirada do caminho entorta aqui

// Um passo na planta do Sítio (x, z) em pedacinho da pintura.
vec2 on_paint(vec2 plan) {
	return vec2((plan.x - plan.y) * 0.35355, (plan.x + plan.y) * 0.20413) / field;
}

// Quanto o chão é de terra neste ponto da pintura (0 = grama, 1 = caminho).
#define DRYNESS(at) ((texture(TEXTURE, at).a * 255.0 - 64.0) / 191.0)
#endif

float waves(vec2 q) {
	return sin(q.x + 1.7 * sin(q.y * 0.83 + 0.6)) * sin(q.y * 1.13 + 1.3 * sin(q.x * 0.71 + 2.1));
}

void vertex() {
	near = smoothstep(-78.0, -8.0, VERTEX.y);
	vec2 g = vec2(VERTEX.x * 2.0 - 1900.0, VERTEX.y * 2.0 - 1750.0);
	vec2 p = vec2(g.y / 0.40825 + g.x * 1.41421, g.y / 0.40825 - g.x * 1.41421) * 0.5;
	vec2 sky = g * 0.0026 - vec2(clock * 0.028, clock * 0.009);
	float patch = (waves(p * 0.0061) + 0.5 * waves(p * 0.017 + 3.0)) * 4.17 + 0.5;
	float cloud = 0.86 - 0.146 * smoothstep(0.12, 0.75, waves(sky) + 0.28 * waves(sky * 2.3 + 4.0));
	wide = vec4(patch, cloud, 0.5 * calm * gust_at(VERTEX.x * 2.0 - 1200.0), p.x * 0.0331 + 0.3);
	tiles = vec4(g / 410.0, vec2(-g.x, g.y) / 447.0 + vec2(0.37, 0.61));
#ifdef WITH_EARTH
	bed = vec4(g / 430.0, (VERTEX.xy - lawn.xy) / lawn.zw);
	crooked = 9.0 * vec2(waves(p * 0.021), waves(p.yx * 0.024 + 2.0)) + 4.0 * vec2(waves(p * 0.063 + 1.0), waves(p.yx * 0.057));
#endif
}

void fragment() {
	vec3 a = texture(grass, tiles.xy).rgb;
	vec3 b = texture(grass, tiles.zw).rgb;
	vec4 paint = texture(TEXTURE, UV);
	vec3 blade = mix(a, b, clamp(wide.x + (b.g - a.g) * 2.3, 0.0, 1.0));
	// a ponta da grama clareia quando a rajada passa
	float shine = 1.0 + wide.z * clamp(blade.g - 0.45, 0.0, 0.35);
#ifndef WITH_EARTH
	COLOR = vec4((vec3(0.274, 0.281, 0.090) + blade * vec3(1.043, 1.069, 1.023)) * (0.2 + paint.rgb * vec3(1.035, 1.097, 2.083)) * SUNSET * (shine * wide.y), near);
#else
	// o capim da beira entra por cima do caminho (que nunca é uma linha reta) e faz um risquinho de sombra na terra
	float dry = DRYNESS(UV + on_paint(crooked));
	dry = min(dry, DRYNESS(UV + on_paint(crooked + (blade.g - 0.38) * 30.0)));
	float shaded = 1.0 - DRYNESS(UV + on_paint(crooked - vec2(7.0, 4.0)));
	float mown = smoothstep(0.03, -0.03, abs(bed.z) + abs(bed.w) - 1.0 + (blade.g - 0.4) * 0.12) * (1.0 - smoothstep(0.2, 0.6, dry));
	vec3 tone = paint.rgb * (1.0 + mown * vec3(0.20, 0.06, -0.02));
	vec3 green = mix(vec3(0.51, 0.51, 0.17), blade, 0.66 - 0.26 * mown) * vec3(1.58, 1.62, 1.55);
	green *= 1.0 + mown * 0.05 * smoothstep(-0.35, 0.35, sin(wide.w));
	green *= (0.2 + tone * vec3(1.035, 1.097, 2.083)) * SUNSET * shine;
	vec3 brown = tone * (vec3(0.38) + texture(earth, bed.xy).rgb * vec3(0.886, 1.319, 2.340)) * vec3(1.03, 0.82, 0.60) * (1.0 - 0.30 * smoothstep(0.35, 0.65, shaded));
	COLOR = vec4(mix(green, brown, smoothstep(0.30, 0.70, dry)) * wide.y, near);
#endif
}
