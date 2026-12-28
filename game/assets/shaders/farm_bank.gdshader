shader_type canvas_item;
// O barranco do rio: a terra que aparece do lado de cima da água. UV = (caminho, altura: 0 em cima, 1 na água).
uniform sampler2D earth : repeat_enable, filter_linear_mipmap;

varying vec2 spot;
varying float edge;

void vertex() {
	spot = VERTEX;
	edge = COLOR.a * smoothstep(-62.0, -14.0, VERTEX.y); // no alto ele se desfaz na pintura do vale
	COLOR = vec4(1.0);
}

void fragment() {
	vec3 rough = texture(earth, spot / 110.0).rgb / vec3(0.70, 0.47, 0.265);
	vec3 tone = mix(vec3(0.60, 0.40, 0.25), vec3(0.47, 0.30, 0.19), smoothstep(0.10, 0.75, UV.y));
	tone = mix(tone, vec3(0.34, 0.24, 0.16), smoothstep(0.78, 1.0, UV.y));
	tone = mix(tone, vec3(0.46, 0.33, 0.18), smoothstep(0.10, 0.32, fwidth(UV.y))); // de longe ele tem um ponto só de altura: uma cor só, sem tracinhos
	tone *= 1.0 - 0.28 * smoothstep(0.16, 0.0, UV.y); // a quina onde o chão acaba
	COLOR = vec4(tone * mix(vec3(1.0), rough, 0.7), edge);
}
