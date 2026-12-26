shader_type canvas_item;
// A mesma peça desenhada a lápis num papel creme, com a cor subindo de baixo para cima (docs/plans/oficina_natureza).
// `part` 0 = só lápis, 1 = pronta. Regra da oficina: lápis é o que falta, cor é o que já tem.
uniform float part : hint_range(0.0, 1.0) = 0.0;
uniform float light : hint_range(0.0, 1.0) = 0.0; // desenho em pixel tem contorno grosso: o lápis fica mais claro
uniform vec2 span = vec2(0.0, 1.0); // onde o desenho começa e termina na altura da textura

varying vec4 tint;

void vertex() {
	tint = COLOR; // no fragment, COLOR já vem com a textura
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
	const vec3 LUMA = vec3(0.299, 0.587, 0.114);
	const vec3 PAPER = vec3(1.0, 0.965, 0.878);
	const vec3 INK = vec3(0.408, 0.306, 0.220);
	// fora da peça vale o papel: o contorno também vira traço
	vec4 a = texture(TEXTURE, UV + vec2(px.x, 0.0));
	vec4 b = texture(TEXTURE, UV - vec2(px.x, 0.0));
	vec4 c = texture(TEXTURE, UV + vec2(0.0, px.y));
	vec4 d = texture(TEXTURE, UV - vec2(0.0, px.y));
	float gx = dot(mix(PAPER, a.rgb, a.a), LUMA) - dot(mix(PAPER, b.rgb, b.a), LUMA);
	float gy = dot(mix(PAPER, c.rgb, c.a), LUMA) - dot(mix(PAPER, d.rgb, d.a), LUMA);
	float gray = dot(base.rgb, LUMA);
	float edge = clamp(length(vec2(gx, gy)) * 3.4, 0.0, 1.0);
	float dark = clamp((0.40 - gray) / 0.24, 0.0, 1.0);
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	float hatch = step(0.35, sin((at.x + at.y) * 0.62)) * clamp((0.65 - gray) / 0.65, 0.0, 1.0) * 0.42;
	vec3 sketch = mix(PAPER, INK, clamp(max(max(edge * 0.85, dark * 0.95), hatch), 0.0, 1.0) * (1.0 - light));
	float up = 1.0 - (UV.y - span.x) / max(0.001, span.y - span.x);
	float wave = sin(UV.x * 21.0 + TIME * 5.0) * 0.012 * step(0.001, part) * step(part, 0.999);
	float filled = 1.0 - smoothstep(part - 0.012, part + 0.012, up + wave);
	filled = mix(filled, 1.0, step(0.999, part));
	filled *= step(0.001, part);
	COLOR = vec4(mix(sketch, base.rgb, filled), base.a) * tint;
}
