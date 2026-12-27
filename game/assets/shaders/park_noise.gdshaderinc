// Ruído macio da Praça lido de uma imagem de 64 x 64 (ParkLife.noise_texture): no celular custa muito menos do que
// sortear quatro números com seno a cada pixel. Quem usa recebe `noise_map` de ParkLife.wind_material.
uniform sampler2D noise_map : filter_linear, repeat_enable;

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_map, (i + f + 0.5) / 64.0, 0.0).r;
}
