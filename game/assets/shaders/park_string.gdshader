shader_type canvas_item;
// Fios d'água da fonte: fitas que caem da taça (13) e arcos do jato (8). VERTEX = (de.x, de.y), UV = (altura no fio, lado),
// COLOR = tipo e fase; o ponto de chegada vem em CUSTOM0 (xy chegada, z largura, w salto).
#include "res://assets/shaders/park_wind.gdshaderinc"
#include "res://assets/shaders/park_noise.gdshaderinc"

uniform float jet = 0.0;
varying vec3 strand; // lado, altura no fio, fase
varying float falling;

vec2 along(float t, vec2 a, vec2 b, float lift, float phase, float kind, float wind) {
	if (kind > 0.5) {
		return vec2(mix(a.x, b.x, t) + (sin(clock * 1.3 + phase) * 1.1 + wind * 6.5) * t * t, a.y + lift * t + (b.y - a.y - lift) * t * t);
	}
	float up = lift * (1.0 + jet * 4.2 + 0.10 * sin(clock * 5.0 + phase));
	return vec2(mix(a.x, b.x, t) + wind * 3.0 * t * t, mix(a.y, b.y, t * t) + up * 4.0 * t * (1.0 - t) * (1.0 - 0.3 * t));
}

void vertex() {
	float t = UV.x;
	float side = UV.y * 2.0 - 1.0;
	float phase = COLOR.g * 40.0;
	falling = COLOR.r;
	float wind = wind_at(0.0) - 0.34;
	vec2 p = along(t, VERTEX, CUSTOM0.xy, CUSTOM0.w, phase, falling, wind);
	vec2 d = normalize(along(t + 0.02, VERTEX, CUSTOM0.xy, CUSTOM0.w, phase, falling, wind) - along(t - 0.02, VERTEX, CUSTOM0.xy, CUSTOM0.w, phase, falling, wind));
	float w = CUSTOM0.z * 0.5;
	w *= falling > 0.5 ? mix(1.25, 0.72, smoothstep(0.0, 0.35, t)) + 0.35 * smoothstep(0.6, 1.0, t) + jet * 0.14 : 0.9 - 0.25 * t + jet * 0.22;
	p += vec2(-d.y, d.x) * side * w;
	VERTEX = vec2(p.x, -p.y) * 0.5;
	strand = vec3(side, t, phase);
	COLOR = vec4(1.0);
}

void fragment() {
	float x = strand.x;
	float t = strand.y;
	float c = pow(max(t, 0.0001), 0.62);
	float thread = soft_noise(vec2(x * 2.6 + strand.z * 9.0, c * 5.0 - clock * 4.6));
	float fine = soft_noise(vec2(x * 5.0 + strand.z * 3.0, c * 11.0 - clock * 7.5));
	float edge = 1.0 - smoothstep(0.45, 1.0, abs(x) + (fine - 0.5) * 0.45 * smoothstep(0.1, 0.9, t));
	float thin = falling > 0.5 ? mix(0.95, 0.70, t) : mix(0.9, 0.55, t);
	float gap = smoothstep(0.12, 0.42, thread + (1.0 - t) * 0.35);
	vec3 tint = mix(vec3(0.50, 0.80, 0.82), vec3(1.0, 0.97, 0.90), smoothstep(0.40, 0.80, thread * 0.55 + fine * 0.5 + (1.0 - abs(x + 0.25)) * 0.18));
	COLOR = vec4(tint, edge * thin * gap * 0.86);
}
