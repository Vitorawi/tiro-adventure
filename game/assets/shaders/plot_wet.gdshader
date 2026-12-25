// Terra molhada abrindo em círculo a partir de onde a água bateu (o clip-path do protótipo).
shader_type canvas_item;

uniform vec2 center = vec2(0.5, 0.5); // em UV da arte
uniform float radius = 0.0; // em px da arte
uniform vec2 tex_px = vec2(486.0, 306.0);

void fragment() {
	float d = distance(UV * tex_px, center * tex_px);
	COLOR.a *= radius <= 0.0 ? 0.0 : 1.0 - smoothstep(radius - 4.0, radius + 4.0, d);
}
