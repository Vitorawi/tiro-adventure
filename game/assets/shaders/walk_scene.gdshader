shader_type canvas_item;
// Cena do menu de passeios: um rolo sem emenda que anda, com cantos redondos, troca macia para a próxima e lápis
// (mesma conta do sketch.gdshader) enquanto o caminho está fechado. Um retângulo só, sem recorte de filhos.
uniform sampler2D scene : repeat_enable, filter_linear_mipmap, source_color;
uniform sampler2D before : repeat_enable, filter_linear_mipmap, source_color;
uniform vec2 box = vec2(328.0, 146.0);
uniform float radius = 16.0;
uniform float span = 1.0;      // quanto da largura do desenho cabe na caixa
uniform float roll = 0.0;
uniform float fresh = 1.0;     // 0 = ainda a cena anterior, 1 = a nova
uniform float pencil = 0.0;
uniform float pencil_before = 0.0;

vec3 drawn(sampler2D tex, vec2 uv, float amount) {
	vec3 base = texture(tex, uv).rgb;
	if (amount < 0.004) {
		return base;
	}
	const vec3 LUMA = vec3(0.299, 0.587, 0.114);
	const vec3 PAPER = vec3(1.0, 0.965, 0.878);
	const vec3 INK = vec3(0.408, 0.306, 0.220);
	vec2 px = vec2(span / box.x, 1.0 / box.y) * 0.55;
	float gx = dot(texture(tex, uv + vec2(px.x, 0.0)).rgb - texture(tex, uv - vec2(px.x, 0.0)).rgb, LUMA);
	float gy = dot(texture(tex, uv + vec2(0.0, px.y)).rgb - texture(tex, uv - vec2(0.0, px.y)).rgb, LUMA);
	float gray = dot(base, LUMA);
	float edge = clamp(length(vec2(gx, gy)) * 2.6, 0.0, 1.0);
	float dark = clamp((0.36 - gray) / 0.30, 0.0, 1.0);
	vec3 sketch = mix(PAPER, INK, clamp(max(edge * 0.8, dark * 0.6), 0.0, 1.0));
	return mix(base, sketch, amount);
}

void fragment() {
	vec2 uv = vec2(UV.x * span + roll, UV.y);
	vec3 color = drawn(scene, uv, pencil);
	if (fresh < 0.996) {
		color = mix(drawn(before, uv, pencil_before), color, smoothstep(0.0, 1.0, fresh));
	}
	vec2 far = abs((UV - 0.5) * box) - box * 0.5 + radius;
	float outside = length(max(far, 0.0)) - radius;
	COLOR = vec4(color, clamp(0.5 - outside, 0.0, 1.0)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
