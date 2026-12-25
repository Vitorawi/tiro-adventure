shader_type canvas_item;
// A coisa à venda no lugar dela (BuyGhost): clara, um pouco transparente, com contorno creme que respira e um brilho que
// passa. `ghost` 1 = ainda não é sua, 0 = o desenho de verdade.

uniform float ghost : hint_range(0.0, 1.0) = 1.0;
uniform float edge = 5.0; // espessura do contorno em pixels do desenho
uniform float glow : hint_range(0.0, 1.0) = 0.8;
uniform float sweep = -1.0; // posição do brilho, de -0.4 a 1.6
uniform vec4 line_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR; // no fragment o COLOR já vem multiplicado pelo desenho
	// Folga em volta do desenho para o contorno caber.
	vec2 side = UV * 2.0 - 1.0;
	VERTEX += side * edge * 1.5;
	UV += side * edge * 1.5 * TEXTURE_PIXEL_SIZE;
}

// 1 dentro do desenho, 0 na folga em volta (a borda da textura não pode se repetir ali).
float inside(vec2 uv) {
	vec2 box = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return box.x * box.y;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * edge;
	vec4 own = texture(TEXTURE, UV);
	own.a *= inside(UV);
	float around = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = 0.7854 * float(i);
		vec2 near = UV + vec2(cos(a), sin(a)) * px;
		around = max(around, texture(TEXTURE, near).a * inside(near));
	}
	vec3 paint = mix(own.rgb, vec3(1.0, 0.97, 0.88), 0.22 * ghost);
	float band = smoothstep(0.13, 0.0, abs(UV.x + UV.y * 0.45 - sweep));
	paint += band * 0.32 * vec3(1.0, 0.95, 0.8);
	float line = around * (1.0 - own.a) * glow * ghost;
	float body = own.a * mix(1.0, 0.92, ghost);
	COLOR = vec4(mix(line_color.rgb, paint, own.a), max(line, body)) * tint;
}
