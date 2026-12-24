shader_type canvas_item;
// Peixe que nada: a imagem ondula da cabeça (parada) até a cauda. A peça tem margem transparente para a onda caber.
// A arte olha para a DIREITA: UV.x 1 = boca, 0 = ponta da cauda.
uniform float phase = 0.0;        // avança com a velocidade (rad)
uniform float amp = 0.035;        // quanto a cauda balança (fração da altura)
uniform float bend = 0.0;         // corpo curvado (aviso de corrida): -1..1
uniform float head = 0.72;        // de onde para a frente o corpo quase não mexe
uniform float dark : hint_range(0.0, 1.0) = 0.0;   // 1 = silhueta de peixe desconhecido
uniform vec4 dark_color : source_color = vec4(0.05, 0.16, 0.30, 0.92);
uniform float water : hint_range(0.0, 1.0) = 0.0;  // tinta da água (peixe longe)
uniform vec4 water_color : source_color = vec4(0.10, 0.45, 0.65, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.2, 0.0); // alfa = força (choque, lenda)
uniform float rim : hint_range(0.0, 1.0) = 0.0;    // contorno claro da silhueta
uniform float marks : hint_range(0.0, 1.0) = 0.0;  // 1 = o brilho só nas marcas claras

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float back = clamp((head - UV.x) / head, 0.0, 1.0);
	float k = back * back;
	float dy = sin(phase - back * 3.2) * amp * k + bend * 0.10 * k;
	vec2 uv = vec2(UV.x, UV.y + dy);
	vec4 c = vec4(0.0);
	if (uv.y >= 0.0 && uv.y <= 1.0) {
		c = texture(TEXTURE, uv);
	}
	c.rgb = mix(c.rgb, water_color.rgb, water * 0.55);
	c.rgb = mix(c.rgb, dark_color.rgb, dark);
	c.a *= mix(1.0, dark_color.a, dark);
	float light = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	float where = mix(1.0, smoothstep(0.38, 0.72, light), marks);
	if (rim > 0.0 && c.a < 0.45) {
		vec2 px = TEXTURE_PIXEL_SIZE * 5.0;
		float around = max(max(texture(TEXTURE, uv + vec2(px.x, 0.0)).a, texture(TEXTURE, uv - vec2(px.x, 0.0)).a),
				max(texture(TEXTURE, uv + vec2(0.0, px.y)).a, texture(TEXTURE, uv - vec2(0.0, px.y)).a));
		if (around > 0.5) {
			c = vec4(0.64, 0.86, 0.98, rim);
		}
	}
	c.rgb += glow_color.rgb * glow_color.a * c.a * where;
	COLOR = c * tint;
}
