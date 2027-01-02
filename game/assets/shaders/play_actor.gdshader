shader_type canvas_item;
// O Tiro e as peças do cartão: ficam dentro do miolo redondo, menos a cabeça, que pode sair por cima.
// `origin` e `zoom` dizem onde o miolo está na tela (o cartão cresce e balança).
uniform vec2 origin = vec2(0.0);
uniform float zoom = 1.0;
uniform vec2 area = vec2(154.0, 118.0);
uniform float radius = 17.0;
uniform float locked = 0.0;
varying vec2 spot;

void vertex() {
	spot = ((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - origin) / zoom;
}

void fragment() {
	vec2 q = abs(spot - area * 0.5) - area * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float mask = clamp(0.5 - d * zoom, 0.0, 1.0);
	if (locked < 0.5 && spot.y < radius && spot.y > -19.0 && spot.x > 9.0 && spot.x < area.x - 9.0) {
		mask = 1.0;
	}
	COLOR.rgb = mix(COLOR.rgb, mix(vec3(0.72, 0.60, 0.46) * (0.45 + dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), vec3(0.98, 0.94, 0.85), 0.5), locked);
	COLOR.a *= mask;
}
