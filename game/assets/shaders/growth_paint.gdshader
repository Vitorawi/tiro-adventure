shader_type canvas_item;
// O Tiro de amanhã na tela de crescimento: silhueta lisa que vai sendo pintada dos pés às orelhas.
// O `IsoFigure` desenha com a origem nos pés e a altura em `tall`: dá para saber a altura de cada ponto pelo vértice.
uniform float level = 0.0;  // 0 = só a silhueta, 1 = inteiro
uniform float tall = 150.0;
uniform vec4 shade : source_color = vec4(0.79, 0.61, 0.42, 1.0);
uniform vec4 shine : source_color = vec4(1.0, 0.86, 0.42, 1.0);
varying float up;

void vertex() {
	up = -VERTEX.y / tall;
}

void fragment() {
	vec4 art = COLOR;
	float painted = smoothstep(-0.008, 0.008, level * 1.04 - up);
	vec4 result = mix(vec4(shade.rgb, art.a), art, painted);
	float edge = (1.0 - smoothstep(0.0, 0.03, abs(level * 1.04 - up))) * step(0.001, level) * step(level, 0.999);
	result.rgb = mix(result.rgb, shine.rgb, edge * 0.9);
	COLOR = result;
}
