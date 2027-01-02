shader_type canvas_item;
// A foto do cartão de truque (PlayCard). `front` = 0: o fundo pintado, recortado para cobrir a área, com cantos redondos.
// `front` = 1: o que passa na frente do Tiro: o brilho que atravessa.
uniform bool front = false;
uniform vec2 area = vec2(154.0, 118.0);      // tamanho do miolo, em pontos
uniform vec2 picture = vec2(560.0, 372.0);
uniform float radius = 17.0;
uniform float closeness = 1.05;              // quanto o fundo chega perto (nunca mostra a beirada)
uniform float shift = 0.0;                   // balanço, em pontos
uniform float glint = -1.0;                  // 0 a 1 = o brilho atravessando
uniform float locked = 0.0;

float inside(vec2 p) {
	vec2 q = abs(p - area * 0.5) - area * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	return clamp(0.5 - d / max(fwidth(p.x), 0.0001), 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * area;
	float mask = inside(p);
	if (front) {
		vec4 shown = vec4(1.0, 1.0, 1.0, 0.0);
		float along = (p.x + (p.y - area.y * 0.5) * 0.42) - mix(-40.0, area.x + 40.0, glint);
		float shine = glint < 0.0 ? 0.0 : (1.0 - smoothstep(8.0, 11.0, abs(along))) * 0.28;
		shown = mix(shown, vec4(1.0), shine);
		COLOR = vec4(shown.rgb, shown.a * mask);
	} else {
		vec2 whole = picture * max(area.x / picture.x, area.y / picture.y) * closeness;
		vec2 at = vec2((p.x + (whole.x - area.x) * 0.5 - shift) / whole.x, 1.0 - (area.y - p.y) / whole.y);
		vec3 paint = texture(TEXTURE, at).rgb;
		// trancado: uma foto apagada, quase só o papel
		paint = mix(paint, mix(vec3(0.72, 0.60, 0.46) * (0.55 + dot(paint, vec3(0.3, 0.59, 0.11))), vec3(0.98, 0.94, 0.85), 0.62), locked);
		COLOR = vec4(paint, mask);
	}
}
