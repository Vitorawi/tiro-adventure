shader_type canvas_item;
// Cor atrás de quem fala na faixa (o mesmo degradê do protótipo): claro em cima, escuro embaixo, com um brilho redondo.
uniform vec4 light_color : source_color = vec4(1.0);
uniform vec4 dark_color : source_color = vec4(1.0);

void fragment() {
	vec2 size = vec2(93.0, 52.0);
	vec2 centre = vec2(0.46, 0.16) * size;
	float radius = length(max(centre, size - centre)) * 0.58;
	float shine = 0.75 * clamp(1.0 - distance(UV * size, centre) / radius, 0.0, 1.0);
	COLOR = vec4(mix(mix(light_color.rgb, dark_color.rgb, UV.y), vec3(1.0), shine), COLOR.a);
}
