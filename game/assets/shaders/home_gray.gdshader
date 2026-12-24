shader_type canvas_item;
// Desenho de contagem ainda não feito na faixa: cinza claro e apagado.

void fragment() {
	float tone = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(min(tone * 1.25, 1.0)), COLOR.a * 0.42);
}
