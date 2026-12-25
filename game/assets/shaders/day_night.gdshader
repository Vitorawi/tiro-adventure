shader_type canvas_item;
// A mesma varanda pintada de dia e de noite: `split` diz até onde vai o dia (0 = tudo noite, 1 = tudo dia).
uniform sampler2D night : source_color, filter_linear_mipmap;
uniform float split = 0.5;
uniform float slant = 0.10;
uniform vec2 window = vec2(0.05, 0.95);  // parte da pintura que aparece na tela, na horizontal

void fragment() {
	float x = (UV.x - window.x) / (window.y - window.x);
	float edge = mix(-0.12, 1.12, split) + (0.5 - UV.y) * slant;
	float dark = smoothstep(-0.022, 0.022, x - edge);
	COLOR = mix(texture(TEXTURE, UV), texture(night, UV), dark);
	float glow = 1.0 - smoothstep(0.0, 0.03, abs(x - edge));
	COLOR.rgb += vec3(0.30, 0.20, 0.10) * glow * step(0.001, split) * step(split, 0.999);
}
