shader_type canvas_item;
render_mode unshaded;
// Chão da corrida do quintal: a textura vista de cima (terra no meio, grama dos lados) deitada até o horizonte.
// A conta é a mesma do `yard_run_stage.gd` (`spot`): s = z0 / z, e a curva cresce com (1 - s)^2.
uniform sampler2D ground : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 area = vec2(360.0, 500.0);   // tamanho do retângulo (px de uma tela de 360)
uniform float depth = 296.0;              // do horizonte às patas do Tiro
uniform float z0 = 520.0;
uniform float travel = 0.0;               // distância andada, já dobrada em voltas da textura
uniform float cam = 0.0;
uniform float curve = 0.0;
uniform float wide = 611.0;
uniform vec4 grass : source_color = vec4(0.55, 0.57, 0.19, 0.0);   // cor da grama neste canto; alfa = quanto ela muda
uniform vec3 road : source_color = vec3(1.0);                       // tom da estrada neste canto
uniform vec4 haze : source_color = vec4(0.62, 0.72, 0.42, 1.0);

void fragment() {
	vec2 at = UV * area;
	float s = max(at.y, 0.6) / depth;
	float back = 1.0 - min(s, 1.0);
	float x = (at.x - area.x * 0.5 - curve * back * back) / s + cam;
	float u = 0.5 + x / wide;
	// fora da textura, a grama da beirada se repete espelhada
	float out_left = clamp(-u, 0.0, 40.0);
	float out_right = clamp(u - 1.0, 0.0, 40.0);
	float band = 0.19;
	float fold = abs(mod(max(out_left, out_right) + band, band * 2.0) - band);
	float uu = u < 0.0 ? fold : (u > 1.0 ? 1.0 - fold : u);
	float v = -(z0 / s + travel) / wide;
	vec2 dx = dFdx(vec2(u, v));
	vec2 dy = dFdy(vec2(u, v));
	vec3 c = textureGrad(ground, vec2(uu, v), dx, dy * 0.7).rgb;
	float green = smoothstep(-0.10, -0.01, c.g - c.r);   // só a grama puxa para o verde
	float light = dot(c, vec3(0.35, 0.50, 0.15)) / 0.525;
	c = mix(c * road, mix(c, grass.rgb * light, grass.a), green);
	float far = smoothstep(0.30, 0.02, s);
	COLOR = vec4(mix(c, haze.rgb, far * far * 0.85), smoothstep(0.0, 9.0, at.y)) * COLOR;  // o começo do campo se junta às árvores do fundo
}
