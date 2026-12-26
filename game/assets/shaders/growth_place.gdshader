shader_type canvas_item;
// Peça de um lugar da tela do crescer (fundo, chão, cortininha): aparece só dentro do painel de cantos redondos e
// balança de leve. `spot` é onde a peça está no painel; `zoom` recorta o desenho para cobrir sem esticar.
uniform vec2 panel = vec2(100.0);
uniform vec4 spot = vec4(0.0, 0.0, 100.0, 100.0);
uniform float radius = 20.0;
uniform vec2 zoom = vec2(1.0);
uniform vec2 focus = vec2(0.5);
uniform float drift = 0.0;  // o fundo passeia de um lado para o outro
uniform float sway = 0.0;   // o pano balança: parado em cima, solto embaixo

void fragment() {
	vec2 uv = focus + (UV - focus) * zoom;
	uv.x += sin(TIME * 0.4) * drift + sin(TIME * 1.5 + UV.x * 11.0) * sway * UV.y;
	uv.y -= sin(TIME * 1.1 + UV.x * 7.0) * sway * 3.0 * UV.y;
	vec4 art = texture(TEXTURE, uv);
	vec2 q = abs(spot.xy + UV * spot.zw - panel * 0.5) - panel * 0.5 + radius;
	float away = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	art.a *= 1.0 - smoothstep(-0.7, 0.3, away);
	COLOR = art;
}
