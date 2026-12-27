shader_type canvas_item;
// Cena do menu de passeios num retângulo só, sem recorte de filhos: três camadas sem emenda que passam em velocidades
// diferentes (o longe, o fundo do meio e o chão), com cantos redondos, troca macia para a próxima cena e lápis (mesma
// conta do sketch.gdshader) enquanto o caminho está fechado.
// Passeio com o cenário da corrida (`layered` = 1): `mid` e `ground` são desenhos soltos. Os outros têm um desenho só:
// dali para baixo de `split` é o chão, que passa mais depressa que o resto.
uniform sampler2D scene : repeat_enable, filter_linear_mipmap, source_color;
uniform sampler2D mid : repeat_enable, filter_linear_mipmap, source_color;
uniform sampler2D ground : repeat_enable, filter_linear_mipmap, source_color;
uniform float layered = 0.0;
uniform float split = 0.7;
uniform vec3 span = vec3(1.0);   // quanto de cada camada cabe na largura da caixa (longe, meio, chão)
uniform vec3 roll = vec3(0.0);   // quanto cada camada já andou
uniform float pencil = 0.0;

uniform sampler2D before : repeat_enable, filter_linear_mipmap, source_color;
uniform sampler2D before_mid : repeat_enable, filter_linear_mipmap, source_color;
uniform sampler2D before_ground : repeat_enable, filter_linear_mipmap, source_color;
uniform float before_layered = 0.0;
uniform float before_split = 0.7;
uniform vec3 before_span = vec3(1.0);
uniform vec3 before_roll = vec3(0.0);
uniform float before_pencil = 0.0;

uniform float fresh = 1.0;       // 0 = ainda a cena anterior, 1 = a nova
uniform vec2 box = vec2(328.0, 140.0);
uniform float radius = 16.0;

const vec2 MID = vec2(0.20, 0.83);      // topo e pé do fundo do meio na caixa
const vec2 GROUND = vec2(0.795, 1.03);  // topo e pé do chão

vec3 over(vec3 base, sampler2D tex, vec2 at, vec2 rows, float wide, float moved) {
	float v = (at.y - rows.x) / (rows.y - rows.x);
	if (v < 0.0 || v > 1.0) {
		return base;
	}
	vec4 top = texture(tex, vec2(at.x * wide + moved, clamp(v, 0.012, 0.988)));
	return mix(base, top.rgb, top.a);
}

vec3 place(sampler2D far_tex, sampler2D mid_tex, sampler2D ground_tex, vec2 at, float loose, float line, vec3 wide, vec3 moved) {
	vec3 color = texture(far_tex, vec2(at.x * wide.x + moved.x, at.y)).rgb;
	if (loose > 0.5) {
		color = over(color, mid_tex, at, MID, wide.y, moved.y);
		return over(color, ground_tex, at, GROUND, wide.z, moved.z);
	}
	vec3 grass = texture(far_tex, vec2(at.x * wide.x + moved.z, at.y)).rgb;
	return mix(color, grass, smoothstep(line - 0.012, line + 0.03, at.y));
}

vec3 drawn(sampler2D far_tex, sampler2D mid_tex, sampler2D ground_tex, vec2 at, float loose, float line, vec3 wide, vec3 moved, float amount) {
	vec3 base = place(far_tex, mid_tex, ground_tex, at, loose, line, wide, moved);
	if (amount < 0.004) {
		return base;
	}
	const vec3 LUMA = vec3(0.299, 0.587, 0.114);
	const vec3 PAPER = vec3(1.0, 0.965, 0.878);
	const vec3 INK = vec3(0.408, 0.306, 0.220);
	vec2 px = vec2(0.55) / box;
	vec3 gx = place(far_tex, mid_tex, ground_tex, at + vec2(px.x, 0.0), loose, line, wide, moved)
			- place(far_tex, mid_tex, ground_tex, at - vec2(px.x, 0.0), loose, line, wide, moved);
	vec3 gy = place(far_tex, mid_tex, ground_tex, at + vec2(0.0, px.y), loose, line, wide, moved)
			- place(far_tex, mid_tex, ground_tex, at - vec2(0.0, px.y), loose, line, wide, moved);
	float gray = dot(base, LUMA);
	float edge = clamp(length(vec2(dot(gx, LUMA), dot(gy, LUMA))) * 2.6, 0.0, 1.0);
	float dark = clamp((0.36 - gray) / 0.30, 0.0, 1.0);
	vec3 sketch = mix(PAPER, INK, clamp(max(edge * 0.8, dark * 0.6), 0.0, 1.0));
	return mix(base, sketch, amount);
}

void fragment() {
	vec3 color = drawn(scene, mid, ground, UV, layered, split, span, roll, pencil);
	if (fresh < 0.996) {
		vec3 old = drawn(before, before_mid, before_ground, UV, before_layered, before_split, before_span, before_roll, before_pencil);
		color = mix(old, color, smoothstep(0.0, 1.0, fresh));
	}
	vec2 far = abs((UV - 0.5) * box) - box * 0.5 + radius;
	float outside = length(max(far, 0.0)) - radius;
	COLOR = vec4(color, clamp(0.5 - outside, 0.0, 1.0)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
