shader_type sky;
// Céu estilizado: degradê, sol, lua, estrelas e nuvens em até duas camadas.
// Direções do sol/lua e cores vêm de Atmosphere (DayNightCurve). No passe de radiância
// (AT_CUBEMAP_PASS) as nuvens são simplificadas para custar menos.

uniform vec3 top_color : source_color = vec3(0.24, 0.45, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.82, 0.9);
uniform vec3 ground_color : source_color = vec3(0.3, 0.33, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform float sun_size = 0.9995;
uniform float sun_glow = 0.35;
uniform float night_amount = 0.0;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform int cloud_layers = 2;
uniform float cloud_coverage = 0.45;
uniform vec3 cloud_light : source_color = vec3(1.0);
uniform vec3 cloud_shadow : source_color = vec3(0.55, 0.6, 0.7);
uniform vec2 cloud_wind = vec2(0.004, 0.0015);

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float cloud_density(vec2 uv, float coverage) {
	float n = texture(cloud_noise, uv).r;
	return smoothstep(1.0 - coverage, 1.0 - coverage + 0.25, n);
}

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(0.0, -0.12, h));

	// Brilho em volta do sol (pôr do sol fica mais quente perto do horizonte).
	float sun_dot = dot(dir, normalize(sun_direction));
	col += sun_color * pow(max(sun_dot, 0.0), 8.0) * sun_glow;
	if (sun_dot > sun_size && h > -0.02) {
		col = mix(col, sun_color * 4.0, smoothstep(sun_size, sun_size + 0.0003, sun_dot));
	}

	// Noite: estrelas e lua.
	if (night_amount > 0.01 && h > 0.0) {
		vec3 cell = floor(dir * 180.0);
		float star = step(0.9965, hash13(cell)) * hash13(cell + 7.0);
		col += vec3(star) * night_amount * smoothstep(0.0, 0.25, h) * 1.5;
		float moon_dot = dot(dir, normalize(moon_direction));
		col += vec3(0.85, 0.9, 1.0) * smoothstep(0.9993, 0.9996, moon_dot) * night_amount * 2.0;
		col += vec3(0.25, 0.3, 0.45) * pow(max(moon_dot, 0.0), 30.0) * night_amount * 0.3;
	}

	// Nuvens projetadas num plano acima da câmera.
	if (h > 0.0) {
		vec2 plane = dir.xz / (h + 0.12);
		float fade = smoothstep(0.0, 0.18, h);
		float d = 0.0;
		if (AT_CUBEMAP_PASS) {
			d = cloud_density(plane * 0.08, cloud_coverage);
		} else {
			vec2 drift = cloud_layers > 0 ? TIME * cloud_wind : vec2(0.0);
			d = cloud_density(plane * 0.08 + drift, cloud_coverage);
			if (cloud_layers > 1) {
				d = max(d, cloud_density(plane * 0.17 + drift * 1.8 + 0.3, cloud_coverage * 0.8) * 0.7);
			}
		}
		float lit = clamp(dot(normalize(sun_direction), vec3(0.0, 1.0, 0.0)) * 0.5 + 0.6, 0.0, 1.0);
		vec3 cloud = mix(cloud_shadow, cloud_light, lit);
		cloud += sun_color * pow(max(sun_dot, 0.0), 6.0) * 0.4;
		col = mix(col, cloud, d * fade * 0.9);
	}
	COLOR = col;
}
