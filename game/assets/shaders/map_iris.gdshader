shader_type canvas_item;
// Abrir e fechar o mapa: a sala aparece dentro de um círculo que encolhe até o lugar dela.
uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 area = vec2(360.0, 780.0);  // tamanho da tela em pontos da interface
uniform vec2 hole = vec2(180.0, 390.0);
uniform float radius = 400.0;
uniform float zoom = 1.0;
uniform float alpha = 1.0;

void fragment() {
	vec2 at = UV * area;
	vec2 from = clamp((area * 0.5 + (at - hole) / zoom) / area, vec2(0.002), vec2(0.998));
	float inside = 1.0 - smoothstep(radius - 1.2, radius + 1.2, distance(at, hole));
	COLOR = vec4(textureLod(room, from, 0.0).rgb, inside * alpha);
}
