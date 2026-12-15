shader_type spatial;
// Folhagem realista em cartões (abetos e pinheiros convertidos por tools/art/fir_trees.py).
// Atlas de ramos fotográficos: cor + alfa e normal em espaço tangente. Cor de vértice:
// R = oclusão (profundidade na copa), G = peso do vento. Alpha scissor + alpha to coverage
// (com MSAA as bordas das agulhas ficam suaves sem transparência real).

render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

#include "res://assets/shaders/wind.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
// O normal map cozido dos cartões brigava com as normais radiais e escurecia a copa; o
// sombreado das agulhas já vem no albedo. Fica opcional para um atlas futuro.
uniform bool use_normal_map = false;
uniform float alpha_cut = 0.5;
uniform float normal_strength = 0.8;
uniform vec3 tint : source_color = vec3(1.0);
// Variação entre árvores (escolhida pela posição da instância).
uniform vec3 variation_a : source_color = vec3(1.0);
uniform vec3 variation_b : source_color = vec3(0.86, 0.92, 0.8);
// Quanto a oclusão da cor de vértice escurece (0 = ignora).
uniform float ao_strength = 1.0;
uniform float roughness = 0.82;
uniform float specular = 0.35;
// Luz atravessando as agulhas contra o sol.
uniform vec3 translucency : source_color = vec3(0.16, 0.2, 0.08);

global uniform float foliage_fill;

varying vec3 instance_color;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	VERTEX = apply_wind_weighted(VERTEX, MODEL_MATRIX, TIME, COLOR.g);
	instance_color = mix(variation_a, variation_b, hash12(MODEL_MATRIX[3].xz));
}

void fragment() {
	// Normais dos cartões são radiais (da copa para fora) e valem para os dois lados: desfaz a
	// inversão automática do Godot nas faces de trás, senão metade da copa fica no escuro.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 tex = texture(albedo_texture, UV);
	float ao = mix(1.0, COLOR.r, ao_strength);
	ALBEDO = tex.rgb * tint * instance_color * ao;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = alpha_cut;
	// A borda suavizada usa a derivada em texels: sem isto o alfa degenera.
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_texture, 0));
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = roughness;
	SPECULAR = specular;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
	BACKLIGHT = translucency * ao;
	EMISSION = ALBEDO * foliage_fill * 0.5;
}
