shader_type spatial;
// Plantas realistas em cartões (grama fotográfica, samambaias, arbustos, urtigas, flores):
// albedo + alfa, normal e ORM (oclusão, rugosidade). Alpha scissor + alpha to coverage.
// Vento: pela cor de vértice G (tufos gerados) ou pela altura (modelos do Poly Haven, sem cor).

render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

#include "res://assets/shaders/wind.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_texture : filter_linear_mipmap, repeat_disable;
uniform bool use_orm = true;
uniform bool use_normal_map = true;
// true: peso do vento e oclusão vêm da cor de vértice (G e R); false: da altura.
uniform bool weights_from_color = false;
uniform float alpha_cut = 0.5;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 variation_a : source_color = vec3(1.0);
uniform vec3 variation_b : source_color = vec3(0.88, 0.92, 0.78);
uniform float roughness_scale = 1.0;
uniform vec3 translucency : source_color = vec3(0.18, 0.22, 0.08);
// Normal puxada para cima (grama iluminada como um tapete, sem faces escuras).
uniform float up_normal = 0.0;

global uniform float foliage_fill;

varying vec3 instance_color;
varying float ao_vertex;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	if (weights_from_color) {
		VERTEX = apply_wind_weighted(VERTEX, MODEL_MATRIX, TIME, COLOR.g);
		ao_vertex = COLOR.r;
	} else {
		VERTEX = apply_wind(VERTEX, MODEL_MATRIX, TIME);
		ao_vertex = 1.0;
	}
	VERTEX = apply_distance_shrink(VERTEX, MODEL_MATRIX, CAMERA_POSITION_WORLD);
	instance_color = mix(variation_a, variation_b, hash12(MODEL_MATRIX[3].xz));
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 orm = use_orm ? texture(orm_texture, UV).rgb : vec3(1.0, 0.85, 0.0);
	float ao = orm.r * ao_vertex;
	ALBEDO = tex.rgb * tint * instance_color;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = alpha_cut;
	// A borda suavizada usa a derivada em texels: sem isto o alfa degenera.
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_texture, 0));
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
	}
	vec3 up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL, up_view, up_normal));
	ROUGHNESS = clamp(orm.g * roughness_scale, 0.0, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
	BACKLIGHT = translucency * ao;
	EMISSION = ALBEDO * foliage_fill * 0.4;
}
