shader_type canvas_item;
// Lugar ainda trancado no mapa: perde a cor e puxa para o lilás das nuvens.
uniform float pale : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(g), 0.62 * pale);
	c.rgb = mix(c.rgb, vec3(0.871, 0.784, 0.965), 0.46 * pale);
	COLOR = c;
}
