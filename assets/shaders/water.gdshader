shader_type spatial;
// Água do lago: ondas leves no vértice, dois normal maps rolando, cor por profundidade (lê o
// depth buffer), espuma na margem, reflexo do céu via especular/radiância.
// quality: 0 = cor e ondas; 1 = + espuma; 2+ = + cor por profundidade e transparência real.

render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;

uniform int quality = 2;
uniform vec3 shallow_color : source_color = vec3(0.22, 0.42, 0.38);
uniform vec3 deep_color : source_color = vec3(0.04, 0.13, 0.17);
uniform vec3 foam_color : source_color = vec3(0.85, 0.9, 0.88);
uniform float depth_fade = 2.2;
uniform float foam_width = 0.45;
uniform float normal_depth = 0.55;
uniform float wave_height = 0.04;
uniform vec2 flow = vec2(0.02, 0.012);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(world_pos.x * 0.6 + TIME * 1.1) * cos(world_pos.z * 0.5 + TIME * 0.9);
	VERTEX.y += w * wave_height;
}

void fragment() {
	vec2 uv = world_pos.xz;
	vec3 n1 = texture(normal_a, uv * 0.07 + TIME * flow).rgb;
	vec3 n2 = texture(normal_b, uv * 0.11 - TIME * flow.yx * 1.3).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_depth;

	float water_depth = 10.0;
	if (quality >= 1) {
		float raw = texture(depth_texture, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
		behind.xyz /= behind.w;
		water_depth = max(VERTEX.z - behind.z, 0.0);
	}
	float t = quality >= 2 ? clamp(water_depth / depth_fade, 0.0, 1.0) : 0.8;
	vec3 col = mix(shallow_color, deep_color, t);
	float alpha = quality >= 2 ? mix(0.45, 0.94, t) : 0.9;
	if (quality >= 1) {
		float n = texture(foam_noise, uv * 0.35 + TIME * flow * 2.0).r;
		float foam = (1.0 - smoothstep(0.0, foam_width, water_depth)) * smoothstep(0.35, 0.65, n);
		col = mix(col, foam_color, foam);
		alpha = max(alpha, foam);
	}
	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
