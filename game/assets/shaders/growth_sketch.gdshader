shader_type canvas_item;
// O próximo Tiro na tela de crescimento: começa só no lápis e vai ganhando cor dos pés às orelhas.
uniform sampler2D pencil : filter_linear_mipmap;
uniform float level : hint_range(0.0, 1.0) = 0.0;  // 0 = só o lápis, 1 = pintado inteiro
uniform float gleam = 0.0;                          // brilho da beirada enquanto a cor sobe
uniform vec4 shine : source_color = vec4(1.0, 0.86, 0.42, 1.0);

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec4 line = texture(pencil, UV);
	// a beirada da tinta ondula como pincelada; some nas pontas para o vazio e o cheio ficarem exatos
	float wave = (sin(UV.x * 19.0) * 0.012 + sin(UV.x * 43.0 + 1.7) * 0.007) * smoothstep(0.0, 0.06, level) * smoothstep(1.0, 0.94, level);
	float far = mix(-0.05, 1.05, level) + wave - (1.0 - UV.y);
	vec4 result = mix(line, art, smoothstep(-0.018, 0.018, far));
	float edge = (1.0 - smoothstep(0.0, 0.045, abs(far))) * step(0.001, level) * step(level, 0.999);
	result.rgb = mix(result.rgb, shine.rgb, edge * (0.35 + 0.6 * gleam));
	COLOR = result;
}
