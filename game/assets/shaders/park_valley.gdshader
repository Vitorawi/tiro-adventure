shader_type canvas_item;
// O vale atrás da Praça: nuvens que passam na frente do sol, copas que ondulam, rio que corre e névoa dourada.
// O desenho não muda: cada pedaço só é empurrado de leve. Mapa: r = rio, g = copas, b = céu.
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform vec4 piece; // onde este pedaço fica na sala (xy) e o tamanho dele (zw)
uniform sampler2D paint : filter_linear, repeat_disable; // o próprio desenho, para as nuvens
uniform sampler2D map_mask : filter_linear, repeat_disable;
uniform sampler2D clear_sky : filter_linear, repeat_disable;
uniform float river[50]; // x do meio do rio, a cada 62,6 de altura, começando em 1682
uniform bool sky = true; // falso nos pedaços de baixo: só o rio

varying vec2 room;

void vertex() {
	room = piece.xy + UV * piece.zw;
}

vec3 cloud_at(vec2 p) {
	float x = abs(mod(p.x + 1200.0, 4800.0) - 2400.0);
	vec2 at = vec2((2400.0 - x) * 0.5, (2950.0 - p.y) * 0.5); // em unidades de sala
	vec2 uv = vec2(at.x / 1200.0, at.y / 2504.5);
	float k = smoothstep(0.06, 0.3, texture(map_mask, uv).b) * smoothstep(105.0, 150.0, length(vec2(at.x * 2.0 - 1200.0, p.y) - vec2(-665.0, 2381.0))) * smoothstep(2940.0, 2925.0, p.y);
	return (texture(paint, (at - piece.xy) / piece.zw).rgb - texture(clear_sky, vec2(uv.x, at.y / 339.0)).rgb) * k;
}

void fragment() {
	vec2 P = vec2(room.x * 2.0 - 1200.0, 2950.0 - room.y * 2.0);
	vec4 m = texture(map_mask, vec2(room.x / 1200.0, room.y / 2504.5));
	vec2 S = P - vec2(-665.0, 2381.0);
	float ds = length(S);
	vec3 c;
	if (sky && m.b > 0.02 && P.y > 2200.0) {
		vec3 clean = texture(clear_sky, vec2(room.x / 1200.0, room.y / 339.0)).rgb + (hash21(floor(P)) - 0.5) * 0.008;
		float disc = smoothstep(97.0, 93.0, ds);
		c = mix(clean, vec3(1.0, 0.95, 0.60), disc);
		vec2 wave = vec2(5.0 * sin(clock * 0.21 + P.y * 0.02), 3.0 * sin(clock * 0.27 + P.x * 0.011));
		vec3 near = cloud_at(P + wave + vec2(-clock * 13.0, 0.0));
		vec3 high = cloud_at(vec2(P.x * 1.7 + 900.0 - clock * 9.0, 2950.0 - (2950.0 - P.y) * 1.45 + wave.y));
		c += (near + high * 0.55 * (1.0 - min(1.0, length(near) * 5.0))) * (1.0 - disc * 0.45);
		c = mix(texture(TEXTURE, UV).rgb, c, smoothstep(0.02, 0.14, m.b));
	} else {
		float g = sky ? m.g * smoothstep(1180.0, 1290.0, P.y) : 0.0; // parado onde encosta no pedaço de baixo
		float close = 1.0 - smoothstep(1100.0, 2100.0, P.y) * 0.5;
		float swell = 0.5 + 0.5 * sin(P.x * 0.0052 + P.y * 0.0021 - clock * 0.62 + sin(P.x * 0.0017) * 2.0);
		swell = swell * swell * swell;
		float r = gust_at(P.x);
		vec2 d = g * close * (0.8 + r * 1.6 + swell * 1.7) * vec2(1.7 * sin(clock * 1.5 - P.x * 0.013 + P.y * 0.021) + 0.8 * sin(clock * 3.1 + P.x * 0.043 - P.y * 0.037), 0.8 * sin(clock * 1.9 + P.x * 0.031));
		float at = clamp((1682.2 - P.y) / 62.6, 0.0, 48.99);
		int i = int(at);
		float l = P.x - mix(river[i], river[i + 1], fract(at));
		float fall = m.r * smoothstep(1395.0, 1440.0, P.y) * step(P.y, 1730.0);
		d += m.r * vec2(2.6 * sin(clock * 2.1 + P.y * 0.05 + l * 0.04), 1.6 * sin(clock * 1.7 + l * 0.07));
		c = texture(TEXTURE, UV + vec2(d.x, -d.y) * 0.5 / piece.zw).rgb; // d está em unidades do desenho (2 por unidade de sala)
		if (m.r > 0.01) {
			float v = P.y + clock * mix(62.0, 330.0, fall);
			float e = mix(16.0, 7.0, fall);
			float w = soft_noise(vec2(l / e + sin(v * 0.011) * 1.1, v / mix(74.0, 96.0, fall)));
			float w2 = soft_noise(vec2(l / (e * 0.62) + 7.0, (v + clock * 20.0) / 52.0 + 3.0));
			float streak = smoothstep(0.62, 0.86, w) * 0.6 + smoothstep(0.76, 0.94, w2) * 0.7;
			float glint = pow(soft_noise(vec2(P.x / 6.0 + clock * 0.9, P.y / 4.0 - clock * 0.6)), 14.0);
			c += m.r * (vec3(0.55, 0.62, 0.50) * streak * mix(0.42, 0.75, fall) + vec3(1.0, 0.9, 0.62) * glint * 1.3);
			c *= 1.0 - m.r * 0.1 * smoothstep(0.45, 0.15, w);
		}
		if (sky) {
			c *= 1.0 + g * close * (0.05 * sin(clock * 1.6 - P.x * 0.012) + 0.14 * min(r, 1.0) * (0.5 + 0.5 * sin(clock * 2.3 + P.x * 0.02)) + 0.13 * swell);
			float shadow = smoothstep(0.46, 0.74, soft_noise(vec2(P.x / 520.0 - clock * 0.055, P.y / 240.0 + 3.0)));
			c *= mix(vec3(1.0), vec3(0.74, 0.71, 0.88), shadow * smoothstep(1180.0, 1500.0, P.y) * 0.75);
		}
	}
	if (sky) {
		float band = smoothstep(1880.0, 2060.0, P.y) * (1.0 - smoothstep(2120.0, 2330.0, P.y));
		if (band > 0.0) {
			float z = soft_noise(vec2(P.x / 330.0 - clock * 0.075, P.y / 95.0 + 0.3 * sin(clock * 0.1))) * 0.6 + soft_noise(vec2(P.x / 140.0 + clock * 0.1, P.y / 60.0 + 9.0)) * 0.4;
			c = mix(c, vec3(1.0, 0.83, 0.70), band * smoothstep(0.34, 0.8, z) * 0.72);
		}
		float a = atan(S.y, S.x);
		float ray = soft_noise(vec2(a * 5.0 + clock * 0.09, 1.0)) * 0.6 + soft_noise(vec2(a * 11.0 - clock * 0.13, 4.0)) * 0.4;
		float down = smoothstep(1180.0, 1420.0, P.y); // some antes de encostar no chão da praça
		c += down * (vec3(1.0, 0.66, 0.26) * exp(-ds / 330.0) * (0.30 + 0.05 * sin(clock * 0.8)) + vec3(1.0, 0.72, 0.34) * smoothstep(0.42, 0.85, ray) * exp(-ds / 640.0) * smoothstep(80.0, 170.0, ds) * 0.34);
	}
	COLOR = vec4(c, 1.0);
}
