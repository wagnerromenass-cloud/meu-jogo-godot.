// Vento compartilhado pela vegetação. Uniformes globais (project.godot → shader_globals),
// atualizados por Atmosphere: um único lugar controla o vento do mundo inteiro.
global uniform vec2 wind_direction;
global uniform float wind_strength;

// Altura do modelo (m, espaço do modelo) usada para o peso do balanço: base parada, topo solto.
uniform float wind_model_height = 6.0;
// Balanço do conjunto (m no topo com vento 1).
uniform float wind_sway = 0.25;
// Tremor rápido de folhas (m).
uniform float wind_flutter = 0.03;

// Desloca o vértice (espaço do modelo). Instâncias de MultiMesh só giram em Y e têm escala
// uniforme, então a direção do mundo vai para o modelo com a transposta / escala².
vec3 apply_wind(vec3 vertex, mat4 model, float time) {
	vec3 origin = model[3].xyz;
	float phase = dot(origin.xz, vec2(0.173, 0.291));
	float h = clamp(vertex.y / max(wind_model_height, 0.01), 0.0, 1.0);
	float weight = h * h;
	vec2 dir = normalize(wind_direction + vec2(0.0001));
	float gust = sin(time * 1.3 + phase + dot(origin.xz, dir) * 0.04) * 0.6
			+ sin(time * 2.7 + phase * 1.7) * 0.25 + 0.35;
	vec3 offset_world = vec3(dir.x, 0.0, dir.y) * gust * wind_sway * weight * wind_strength;
	float flutter = sin(time * 9.0 + phase * 13.0 + vertex.x * 4.0 + vertex.z * 3.0);
	offset_world.y += flutter * wind_flutter * h * wind_strength;
	float scale_sq = max(dot(model[0].xyz, model[0].xyz), 0.0001);
	vec3 offset_local = (vec4(offset_world, 0.0) * model).xyz / scale_sq;
	return vertex + offset_local;
}

// Vento com peso vindo do asset (cor de vértice G: 0 = rígido, 1 = ponta solta; ART_STANDARDS §2).
// `height` é a altura do vértice (m) usada para a curvatura do tronco.
vec3 apply_wind_weighted(vec3 vertex, mat4 model, float time, float weight) {
	vec3 origin = model[3].xyz;
	float phase = dot(origin.xz, vec2(0.173, 0.291));
	vec2 dir = normalize(wind_direction + vec2(0.0001));
	float gust = sin(time * 0.9 + phase + dot(origin.xz, dir) * 0.035) * 0.55
			+ sin(time * 2.1 + phase * 1.7) * 0.2 + 0.4;
	// Tronco: curva suave com a altura; ramos: oscilação própria pelo peso.
	float h = clamp(vertex.y / max(wind_model_height, 0.01), 0.0, 1.0);
	vec3 offset_world = vec3(dir.x, 0.0, dir.y) * gust * wind_sway * h * h * wind_strength;
	float branch = sin(time * 2.3 + phase * 3.1 + vertex.y * 0.7) * 0.5 + 0.5;
	offset_world += vec3(dir.x, -0.35, dir.y) * branch * weight * wind_flutter * 4.0 * wind_strength;
	float flutter = sin(time * 8.0 + phase * 11.0 + vertex.x * 3.0 + vertex.z * 2.0);
	offset_world.y += flutter * wind_flutter * weight * wind_strength;
	float scale_sq = max(dot(model[0].xyz, model[0].xyz), 0.0001);
	vec3 offset_local = (vec4(offset_world, 0.0) * model).xyz / scale_sq;
	return vertex + offset_local;
}

// Encolhe a planta perto da distância máxima (some sem "estalo" e sem transparência).
uniform float shrink_start = 1000.0;
uniform float shrink_end = 1100.0;

vec3 apply_distance_shrink(vec3 vertex, mat4 model, vec3 camera_pos) {
	float d = distance(model[3].xyz, camera_pos);
	float s = 1.0 - smoothstep(shrink_start, shrink_end, d);
	return vertex * s;
}
