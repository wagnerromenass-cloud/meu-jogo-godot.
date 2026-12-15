shader_type spatial;
// Terreno realista da floresta de coníferas (ADR-0004). Camadas PBR do Poly Haven empacotadas por
// tools/art/terrain_textures.py: albedo + NRAO (normal XY, rugosidade, oclusão) — 2 amostras
// por camada. Pesos por inclinação, altura, ruído e pela máscara de copas pré-calculada
// (GroundMaskBuilder): sob as árvores o chão vira agulhas e escurece (oclusão "cozida").
// UV da malha = coordenadas do mundo (x, z).

render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nrao : filter_linear_mipmap, repeat_enable;
uniform sampler2D needles_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needles_nrao : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrao : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrao : filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_nrao : filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
// Máscara de copas (R = cobertura das árvores, 0..1) sobre `mask_rect` (x, z, largura, profundidade).
uniform sampler2D canopy_mask : filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(-64.0, -64.0, 128.0, 128.0);

// Tamanho de uma repetição da textura (m).
uniform float ground_size = 3.0;
uniform float needles_size = 2.5;
uniform float grass_size = 3.0;
uniform float rock_size = 6.0;
uniform float mud_size = 3.0;
uniform float macro_scale = 0.012;

uniform vec3 ground_tint : source_color = vec3(1.0);
uniform vec3 needles_tint : source_color = vec3(0.92, 0.9, 0.88);
uniform vec3 grass_tint : source_color = vec3(0.9, 0.98, 0.8);
uniform vec3 rock_tint : source_color = vec3(0.82, 0.84, 0.86);
uniform vec3 mud_tint : source_color = vec3(1.0);

uniform float water_level = -0.4;
uniform float shore_height = 0.7;
uniform float rock_slope_start = 0.82;
uniform float rock_slope_end = 0.66;
uniform float rock_height = 38.0;
// Grama nas áreas abertas (longe das copas) com manchas pelo ruído.
uniform float grass_amount = 0.55;
// Escurecimento sob as copas (oclusão pré-calculada).
uniform float canopy_ao = 0.3;
uniform float normal_strength = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Anti-repetição: segunda amostra em escala menor só para a cor (barata e quebra o padrão).
vec3 albedo_2scale(sampler2D tex, vec2 uv) {
	return mix(texture(tex, uv).rgb, texture(tex, uv * 0.23 + vec2(0.37, 0.11)).rgb, 0.3);
}

void fragment() {
	vec2 uv = world_pos.xz;
	float macro = texture(macro_noise, uv * macro_scale).r;
	float macro2 = texture(macro_noise, uv * macro_scale * 4.1 + vec2(0.5)).r;
	vec2 mask_uv = (uv - mask_rect.xy) / mask_rect.zw;
	float inside = step(0.0, mask_uv.x) * step(mask_uv.x, 1.0) * step(0.0, mask_uv.y) * step(mask_uv.y, 1.0);
	float canopy = texture(canopy_mask, clamp(mask_uv, 0.0, 1.0)).r * inside;

	// Pesos.
	float slope = world_normal.y;
	float rock_w = smoothstep(rock_slope_start, rock_slope_end, slope);
	rock_w = max(rock_w, smoothstep(rock_height - 8.0, rock_height + 8.0, world_pos.y + macro * 10.0));
	float mud_w = 1.0 - smoothstep(water_level + shore_height * 0.3, water_level + shore_height,
			world_pos.y + macro2 * 0.3);
	// Borda das agulhas quebrada por ruído em duas escalas (sem discos de contorno liso).
	float fine = texture(macro_noise, uv * macro_scale * 17.0 + vec2(0.21, 0.73)).r;
	float needles_w = smoothstep(0.1, 0.85, canopy + (macro2 - 0.5) * 0.5 + (fine - 0.5) * 0.35);
	float open_area = (1.0 - canopy) * smoothstep(1.0 - grass_amount - 0.1, 1.0 - grass_amount + 0.1,
			macro * 0.6 + macro2 * 0.4 + (1.0 - canopy) * 0.25);
	float grass_w = open_area * (1.0 - needles_w);

	// Base: solo de floresta.
	vec3 col = albedo_2scale(ground_albedo, uv / ground_size) * ground_tint;
	vec4 nrao = texture(ground_nrao, uv / ground_size);
	if (grass_w > 0.01) {
		col = mix(col, albedo_2scale(grass_albedo, uv / grass_size) * grass_tint, grass_w);
		nrao = mix(nrao, texture(grass_nrao, uv / grass_size), grass_w);
	}
	if (needles_w > 0.01) {
		col = mix(col, albedo_2scale(needles_albedo, uv / needles_size) * needles_tint, needles_w);
		nrao = mix(nrao, texture(needles_nrao, uv / needles_size), needles_w);
	}
	if (mud_w > 0.01) {
		col = mix(col, texture(mud_albedo, uv / mud_size).rgb * mud_tint, mud_w);
		nrao = mix(nrao, texture(mud_nrao, uv / mud_size), mud_w);
	}
	if (rock_w > 0.01) {
		// Paredes: projeção pelo eixo dominante (uma amostra, sem triplanar completo).
		vec3 an = abs(world_normal);
		vec2 ruv = an.y > 0.7 ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
		col = mix(col, texture(rock_albedo, ruv / rock_size).rgb * rock_tint, rock_w);
		nrao = mix(nrao, texture(rock_nrao, ruv / rock_size), rock_w);
	}

	// Variação em grande escala (manchas úmidas/secas) e oclusão sob as copas.
	col *= mix(0.88, 1.08, macro2);
	float ao = nrao.a * (1.0 - canopy * canopy_ao);
	vec2 nxy = nrao.rg * 2.0 - 1.0;
	vec3 n = vec3(nxy, sqrt(max(1.0 - dot(nxy, nxy), 0.0)));

	ALBEDO = col;
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = nrao.b;
	AO = ao;
	AO_LIGHT_AFFECT = canopy * 0.5;
	SPECULAR = 0.35;
}
