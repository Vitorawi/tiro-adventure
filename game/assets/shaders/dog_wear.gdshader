shader_type canvas_item;
// Roupa do Tiro da home: some onde o queixo, a língua ou a pata passam na frente (máscara do quadro, `tiro_roupas_art.py`).
uniform sampler2D over : filter_linear, repeat_disable;
uniform bool masked = false;
uniform vec4 place = vec4(0.0);      // onde a peça está no quadro virtual: x, y e o eixo (cosseno e seno já com o tamanho)
uniform vec2 hub = vec2(0.0);        // ponto da peça que fica em `place`
uniform vec4 area = vec4(0.0);       // parte do quadro que a máscara cobre: x, y, largura, altura
uniform vec4 cell = vec4(0.0);       // coluna, linha, colunas, linhas
varying vec2 at;

void vertex() {
	vec2 p = VERTEX - hub;
	at = place.xy + vec2(place.z * p.x - place.w * p.y, place.w * p.x + place.z * p.y);
}

void fragment() {
	if (masked) {
		vec2 uv = (at - area.xy) / area.zw;
		if (uv.x > 0.01 && uv.y > 0.01 && uv.x < 0.99 && uv.y < 0.99) {
			COLOR.a *= 1.0 - texture(over, (cell.xy + uv) / cell.zw).r;
		} else if (uv.y <= 0.01) {
			COLOR.a = 0.0;
		}
	}
}
