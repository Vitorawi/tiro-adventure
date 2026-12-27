shader_type canvas_item;
// Pétalas e folhinhas soltas da Praça: um desenho só. INSTANCE_CUSTOM.r = qual delas; a cor da instância traz luz e alfa.
uniform vec4 regions[16];

void vertex() {
	vec4 region = regions[int(INSTANCE_CUSTOM.r + 0.5)];
	UV = region.xy + UV * region.zw;
}
