shader_type spatial;
// Vegetação opaca (troncos, grama em lâminas, cogumelos): textura + normal map opcional + vento.

render_mode cull_disabled, diffuse_burley;

#include "res://assets/shaders/wind.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
// Grama gerada: cor vem do vértice (sem textura).
uniform bool use_vertex_color = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 variation_a : source_color = vec3(1.0);
uniform vec3 variation_b : source_color = vec3(1.0);
// Grama: escurece a base (oclusão barata) e clareia a ponta.
uniform float base_darkening = 0.0;
uniform float roughness = 0.9;
// Oclusão em cinza na cor do vértice (modelos da Quaternius). 0 = ignora.
uniform float vertex_ao = 1.0;
uniform vec3 backlight_color : source_color = vec3(0.0);

varying vec3 instance_color;
varying float height01;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	height01 = clamp(VERTEX.y / max(wind_model_height, 0.01), 0.0, 1.0);
	VERTEX = apply_wind(VERTEX, MODEL_MATRIX, TIME);
	VERTEX = apply_distance_shrink(VERTEX, MODEL_MATRIX, CAMERA_POSITION_WORLD);
	instance_color = mix(variation_a, variation_b, hash12(MODEL_MATRIX[3].xz));
}

void fragment() {
	vec3 base = use_vertex_color ? COLOR.rgb : texture(albedo_texture, UV).rgb;
	vec3 col = base * tint * instance_color;
	if (!use_vertex_color) {
		col *= mix(1.0, COLOR.r, vertex_ao);
	}
	col *= mix(1.0 - base_darkening, 1.0 + base_darkening * 0.3, height01);
	ALBEDO = col;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
	}
	ROUGHNESS = roughness;
	BACKLIGHT = backlight_color;
}
