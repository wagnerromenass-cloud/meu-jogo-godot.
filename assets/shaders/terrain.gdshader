shader_type spatial;
// Terreno: mistura grama, chão de floresta, rocha e areia por altura, inclinação e ruído.
// UV da malha = coordenadas do mundo (x, z). Anti-repetição: duas escalas + variação de cor.
// 8 texturas (albedo + normal por camada) + 1 ruído; sem ARM (rugosidade por camada).

render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// Ruído contínuo (NoiseTexture2D sem emenda) para manchas e variação de cor.
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;

uniform float grass_scale = 0.25;
uniform float forest_scale = 0.3;
uniform float rock_scale = 0.12;
uniform float sand_scale = 0.35;
uniform float macro_scale = 0.012;

uniform vec3 grass_tint : source_color = vec3(0.86, 1.0, 0.72);
uniform vec3 forest_tint : source_color = vec3(0.72, 0.68, 0.55);
uniform vec3 rock_tint : source_color = vec3(0.9, 0.9, 0.92);
uniform vec3 sand_tint : source_color = vec3(0.86, 0.84, 0.74);
// Saturação final (estilizado: um pouco mais viva que a foto).
uniform float saturation = 1.1;

uniform float water_level = -0.4;
uniform float shore_height = 0.6;
// Inclinação (normal.y) em que começa e termina a transição para rocha.
uniform float rock_slope_start = 0.82;
uniform float rock_slope_end = 0.68;
// Altura em que a rocha domina (cumes).
uniform float rock_height = 38.0;
uniform float forest_amount = 0.45;
uniform float normal_strength = 0.8;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 sample_layer(sampler2D tex, vec2 uv, float scale) {
	// Duas escalas misturadas quebram a repetição visível.
	vec3 a = texture(tex, uv * scale).rgb;
	vec3 b = texture(tex, uv * scale * 0.27 + vec2(0.37, 0.11)).rgb;
	return mix(a, b, 0.35);
}

void fragment() {
	vec2 uv = world_pos.xz;
	float macro = texture(macro_noise, uv * macro_scale).r;
	float macro2 = texture(macro_noise, uv * macro_scale * 4.1 + vec2(0.5)).r;

	// Pesos das camadas.
	float slope = world_normal.y;
	float rock_w = smoothstep(rock_slope_start, rock_slope_end, slope);
	rock_w = max(rock_w, smoothstep(rock_height - 8.0, rock_height + 8.0, world_pos.y + macro * 10.0));
	float sand_w = 1.0 - smoothstep(water_level + shore_height * 0.4, water_level + shore_height, world_pos.y + macro2 * 0.3);
	float forest_w = smoothstep(1.0 - forest_amount - 0.08, 1.0 - forest_amount + 0.08, macro * 0.7 + macro2 * 0.3);

	vec3 grass = sample_layer(grass_albedo, uv, grass_scale) * grass_tint;
	vec3 forest = sample_layer(forest_albedo, uv, forest_scale) * forest_tint;
	vec3 rock;
	vec3 rock_n;
	// Rocha em paredes: projeção do eixo dominante (um só sample, sem triplanar completo).
	vec3 an = abs(world_normal);
	vec2 rock_uv = an.y > 0.7 ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
	rock = texture(rock_albedo, rock_uv * rock_scale).rgb * rock_tint;
	rock_n = texture(rock_normal, rock_uv * rock_scale).rgb;
	vec3 sand = texture(sand_albedo, uv * sand_scale).rgb * sand_tint;

	vec3 ground = mix(grass, forest, forest_w);
	vec3 ground_n = mix(texture(grass_normal, uv * grass_scale).rgb,
			texture(forest_normal, uv * forest_scale).rgb, forest_w);
	vec3 col = mix(ground, sand, sand_w);
	vec3 nrm = mix(ground_n, texture(sand_normal, uv * sand_scale).rgb, sand_w);
	col = mix(col, rock, rock_w);
	nrm = mix(nrm, rock_n, rock_w);

	// Variação de cor em grande escala (manchas mais secas/úmidas).
	col *= mix(0.85, 1.12, macro2);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(mix(0.95, 0.9, forest_w), 0.8, rock_w);
	SPECULAR = 0.3;
}
