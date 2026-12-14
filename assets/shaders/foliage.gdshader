shader_type spatial;
// Folhagem recortada (folhas de árvore, arbustos, samambaias, flores): alpha scissor, vento,
// luz atravessando as folhas (backlight), normais "esféricas" para copas macias e
// variação de cor por instância.

// Copas não recebem sombra de si mesmas (escureceria tudo); o volume vem das normais esféricas.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://assets/shaders/wind.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
// Variação entre instâncias (duas cores multiplicadas, escolhidas pela posição).
uniform vec3 variation_a : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 variation_b : source_color = vec3(0.85, 0.95, 0.7);
uniform float alpha_cut = 0.35;
uniform vec3 backlight_color : source_color = vec3(0.35, 0.45, 0.12);
// 0 = normal da malha; 1 = normal apontando para fora do centro da copa.
uniform float normal_spherize = 0.0;
uniform float crown_center_y = 4.0;
uniform float roughness = 0.85;
// Os modelos da Quaternius trazem oclusão em cinza na cor do vértice (base escura).
uniform float vertex_ao = 1.0;

// Luz que "atravessa" a copa no lado da sombra (definida por Atmosphere conforme a hora).
global uniform float foliage_fill;

varying vec3 instance_color;
varying vec3 sphere_normal;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 crown = VERTEX - vec3(0.0, crown_center_y, 0.0);
	sphere_normal = normalize((MODELVIEW_MATRIX * vec4(crown, 0.0)).xyz);
	VERTEX = apply_wind(VERTEX, MODEL_MATRIX, TIME);
	VERTEX = apply_distance_shrink(VERTEX, MODEL_MATRIX, CAMERA_POSITION_WORLD);
	instance_color = mix(variation_a, variation_b, hash12(MODEL_MATRIX[3].xz));
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	ALBEDO = tex.rgb * tint * instance_color * mix(1.0, COLOR.r, vertex_ao);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	// Com cull_disabled o Godot já inverte NORMAL nas faces de trás.
	vec3 sphere = FRONT_FACING ? sphere_normal : -sphere_normal;
	NORMAL = normalize(mix(NORMAL, sphere, normal_spherize));
	ROUGHNESS = roughness;
	BACKLIGHT = backlight_color;
	EMISSION = ALBEDO * foliage_fill;
}
