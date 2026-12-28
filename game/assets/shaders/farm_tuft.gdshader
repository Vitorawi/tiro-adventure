shader_type canvas_item;
// Tudo o que nasce do chão do Sítio e não esconde ninguém (tufos, flores, pedras): um desenho repetido por faixa.
// COLOR = luz / 1,5, fase, quanto balança, tipo (0,2 tufo, 0,5 mato, 0,8 peça); INSTANCE_CUSTOM = pedaço do atlas.
#include "res://assets/shaders/park_wind.gdshaderinc"

uniform vec4 pokes[3]; // quem passou por cima: lugar na sala, há quanto tempo, força

varying vec4 look; // luz, altura no desenho, quanto é tufo, rajada

void vertex() {
	float up = 1.0 - VERTEX.y;
	vec4 base = MODEL_MATRIX * vec4(0.5, 0.87, 0.0, 1.0);
	vec2 room = (base.xy - room_view.xy) / room_view.z;
	float x = room.x * 2.0 - 1200.0;
	float gust = calm * gust_at(x);
	float push = wind_at(x) - 0.3 + 0.18 * sin(clock * 2.4 + COLOR.g * 6.283);
	for (int i = 0; i < 3; i++) {
		vec2 away = (room - pokes[i].xy) * vec2(1.0, 1.7);
		float near = max(0.0, 1.0 - length(away) / 46.0) * pokes[i].w;
		push += near * sign(away.x + 0.01) * exp(-pokes[i].z * 2.6) * (1.6 + 2.4 * sin(pokes[i].z * 11.0));
	}
	vec4 axis = vec4(MODEL_MATRIX[0].xy, MODEL_MATRIX[1].xy);
	float lean = push * COLOR.b * pow(up, 1.6) * length(axis.zw) / max(length(axis.xy), 0.001) * 0.22;
	VERTEX.x += lean;
	if (COLOR.a < 0.65) { // com o mapa inteiro à vista o capim solto nem aparece: ele encolhe até sumir
		VERTEX = mix(vec2(0.5, 0.87), VERTEX, smoothstep(0.24, 0.42, room_view.z));
	}
	UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	look = vec4(COLOR.r * 1.5, up, 1.0 - step(0.65, COLOR.a), gust);
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float foot = look.y;
	// o pé do tufo some no gramado e pega um pouco da cor dele
	vec3 blade = mix(ink.rgb, vec3(0.66, 0.60, 0.17), mix(0.62, 0.26, smoothstep(0.1, 0.8, foot))) * vec3(1.06, 0.99, 0.88);
	vec3 lit = mix(ink.rgb, blade * (1.0 + look.w * 0.16 * foot), look.z) * look.x;
	COLOR = vec4(lit, ink.a * mix(1.0, smoothstep(0.02, 0.42, foot), look.z));
}
