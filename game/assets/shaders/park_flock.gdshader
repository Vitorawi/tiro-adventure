shader_type canvas_item;
render_mode unshaded;
// Bandos que cruzam o vale. INSTANCE_CUSTOM: lugar na fila (x, y), tamanho e fase; COLOR: demora do bando e velocidade.
uniform float clock = 0.0;

void vertex() {
	float speed = (COLOR.g - 0.5) * 200.0;
	float k = fract(clock * abs(speed) / 3400.0 + COLOR.r);
	float x = sign(speed) * (k * 3400.0 - 1700.0 + INSTANCE_CUSTOM.x);
	float flap = sin(clock * 7.5 + INSTANCE_CUSTOM.w) * smoothstep(-0.35, 0.4, sin(clock * 0.6 + INSTANCE_CUSTOM.w * 0.25 + COLOR.r * 9.0));
	float y = INSTANCE_CUSTOM.y + sin(x * 0.0028 + COLOR.r * 7.0) * 60.0 + sin(clock * 1.1 + INSTANCE_CUSTOM.w) * 4.0;
	vec2 wing = vec2(VERTEX.x * (1.0 - 0.22 * abs(flap)), VERTEX.y * (VERTEX.y > 0.5 ? 0.18 + 0.85 * flap : 1.0) * 0.62) * INSTANCE_CUSTOM.z;
	vec2 scene = vec2(x, y) + wing;
	VERTEX = vec2((scene.x + 1200.0) * 0.5, (2950.0 - scene.y) * 0.5);
	COLOR = vec4(0.36, 0.20, 0.27, 0.82);
}

void fragment() {
	COLOR = vec4(0.36, 0.20, 0.27, 0.82);
}
