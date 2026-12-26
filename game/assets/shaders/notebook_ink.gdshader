shader_type canvas_item;
// Caderno do Tiro: o que falta fica a lápis, na própria folha, e a cor entra em pinceladas (docs/plans/codex/README.md).
// O lápis é a mesma receita do Álbum (claro sobre escuro), feita na hora: tinta marrom com transparência, o papel aparece.
uniform sampler2D brush : filter_linear, repeat_disable; // ordem em que o pincel cobre a folha
uniform float part : hint_range(0.0, 1.0) = 0.0; // 0 = só lápis, 1 = pintado
uniform float turn = 0.0; // 0 a 3: o mesmo pincel entrando por outro lado
uniform float faint = 1.0; // força do lápis
uniform vec4 window = vec4(-9.0, -9.0, 9.0, 9.0); // pedaço à vista (UV): as beiradas somem no papel
uniform vec2 soft = vec2(0.03); // largura do esfumado (UV)
uniform float cols = 1.0; // quadros lado a lado na textura (fita de animação)

const vec3 LUMA = vec3(0.299, 0.587, 0.114);
const vec3 INK = vec3(0.525, 0.329, 0.180);

varying vec4 tint;

void vertex() {
	tint = COLOR; // no fragment, COLOR já vem com a textura
}

float gray(vec4 c) {
	return mix(1.0, dot(c.rgb, LUMA), c.a);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	// o raio acompanha o tamanho do desenho, então o traço é igual num cartão e na página
	vec2 span = 1.0 / TEXTURE_PIXEL_SIZE;
	float wide = max(span.x / cols, span.y) * 0.034;
	vec2 r = TEXTURE_PIXEL_SIZE * wide;
	float lod = max(0.0, log2(wide * 0.9));
	vec2 e = TEXTURE_PIXEL_SIZE * max(1.0, wide * 0.36);
	float far = 0.0;
	float low = 1.0;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		vec2 d = vec2(cos(a), sin(a));
		far += gray(textureLod(TEXTURE, UV + d * r, lod));
		vec2 at = UV + d * e;
		float inside = step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
		low = min(low, texture(TEXTURE, at).a * inside);
	}
	float near = gray(base);
	float line = (1.0 - min(near / max(far / 6.0, 0.004), 1.0)) * 1.9 - 0.06;
	float shade = max(0.0, 0.659 - near) * 0.36;
	float rim = max(0.0, base.a - low) * 0.72;
	float ink = clamp(max(max(line, shade) * 0.86, rim), 0.0, 1.0) * base.a * faint;

	vec2 at = UV;
	if (turn > 2.5) at = vec2(at.x, 1.0 - at.y);
	else if (turn > 1.5) at = 1.0 - at;
	else if (turn > 0.5) at = vec2(1.0 - at.x, at.y);
	float order = texture(brush, at).r;
	float wet = clamp((part * 1.09 - order) / 0.09, 0.0, 1.0) * step(0.001, part);

	float alpha = mix(ink, base.a, wet);
	vec3 color = mix(INK * ink, base.rgb * base.a, wet) / max(alpha, 0.001);
	vec2 edge = smoothstep(vec2(0.0), soft, UV - window.xy) * smoothstep(vec2(0.0), soft, window.zw - UV);
	COLOR = vec4(color, alpha * edge.x * edge.y) * tint;
}
