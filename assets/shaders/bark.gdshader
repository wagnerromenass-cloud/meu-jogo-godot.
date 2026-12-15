shader_type spatial;
// Madeira realista (troncos e galhos cozidos do original por tools/art/): cor, normal e oclusão.
// Cor de vértice: R = oclusão, G = peso do vento (galhos finos balançam mais).

render_mode cull_back, diffuse_burley;

#include "res://assets/shaders/wind.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float ao_strength = 1.0;
uniform float roughness = 0.9;

void vertex() {
	VERTEX = apply_wind_weighted(VERTEX, MODEL_MATRIX, TIME, COLOR.g * 0.4);
}

void fragment() {
	float ao = mix(1.0, COLOR.r, ao_strength);
	ALBEDO = texture(albedo_texture, UV).rgb * tint * ao;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = roughness;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
}
