shader_type canvas_item;
// O Tiro sentado com as patas pregadas no chão: respirar, achatar e esticar só mexem acima delas, e o rabo abana sozinho.
// Medidas em alturas dele sentado (1 = do chão ao topo da cabeça), a partir do ponto `foot` do desenho.
uniform vec2 foot = vec2(0.0);   // px do desenho
uniform float unit = 0.002;      // quanto 1 px vale
uniform float tall = 1.0;        // estica o corpo para cima
uniform float wide = 1.0;        // engorda o corpo
uniform float wag = 0.0;         // giro do rabo (radianos)
const float PLANTED = 0.14;      // até aqui são patas: nunca mexem
const float PAD = 0.2;           // folga em volta do desenho para o rabo e a cabeça
const vec2 TAIL = vec2(-0.30, 0.09);

void vertex() {
	VERTEX += (UV - 0.5) * 2.0 * PAD / TEXTURE_PIXEL_SIZE;
	UV = (UV - 0.5) * (1.0 + 2.0 * PAD) + 0.5;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec2 q = vec2(p.x - foot.x, foot.y - p.y) * unit;
	if (q.y > PLANTED) q.y = PLANTED + (q.y - PLANTED) / tall;
	q.x /= mix(1.0, wide, smoothstep(PLANTED, 0.55, q.y));
	vec2 d = q - TAIL;
	float a = wag * (1.0 - smoothstep(-0.27, -0.19, q.x)) * (1.0 - smoothstep(0.50, 0.62, q.y)) * smoothstep(0.0, 0.3, length(d));
	q = TAIL + vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
	vec2 uv = (vec2(q.x, -q.y) / unit + foot) * TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, uv);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) c.a = 0.0;
	COLOR = c;  // o COLOR que chega já traz o desenho
}
