shader_type canvas_item;
// Pintura do Caminho do quintal com vento: cada mancha (árvore, moita, varal, flor) balança a partir do pé dela,
// e a lagoa ondula. Medidas em 700 x 1400, as mesmas de `YardPath.PART`.
const int MANY = 14;
uniform vec4 spots[MANY];        // meio x, meio y, meia largura, meia altura (negativa = pendurado por cima)
uniform vec4 pond = vec4(620.0, 1130.0, 120.0, 130.0);
uniform float clock = 0.0;

void fragment() {
	vec2 at = UV * vec2(700.0, 1400.0);
	vec2 off = vec2(0.0);
	float gust = 0.75 + 0.25 * sin(clock * 0.45 + at.y * 0.003);
	for (int i = 0; i < MANY; i++) {
		vec4 s = spots[i];
		float tall = abs(s.w);
		vec2 d = (at - s.xy) / vec2(max(s.z, 1.0), max(tall, 1.0));
		float r = dot(d, d);
		if (r < 1.0) {
			float up = s.w > 0.0 ? 0.5 - d.y * 0.5 : 0.5 + d.y * 0.5;
			float w = (1.0 - r) * (1.0 - r) * up;
			off.x += w * gust * 7.0 * sin(clock * 1.5 + float(i) * 1.7 + at.y * 0.012);
			off.y += w * 2.0 * sin(clock * 1.9 + float(i) * 2.3 + at.x * 0.02);
		}
	}
	vec3 here = texture(TEXTURE, UV).rgb;
	vec2 p = (at - pond.xy) / pond.zw;
	float wet = smoothstep(1.0, 0.7, dot(p, p)) * smoothstep(0.03, 0.15, here.b - here.r);
	off += wet * vec2(2.6 * sin(at.y * 0.11 + clock * 1.8), 1.6 * sin(at.x * 0.09 + clock * 1.4));
	COLOR = texture(TEXTURE, UV + off / vec2(700.0, 1400.0));
	COLOR.rgb += wet * 0.10 * pow(max(0.0, sin(at.x * 0.10 + at.y * 0.16 + clock * 1.6)), 6.0);
}
