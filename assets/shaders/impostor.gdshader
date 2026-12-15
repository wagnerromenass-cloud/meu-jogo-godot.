shader_type spatial;
// Impostor de árvore: um cartão que gira em volta do eixo Y para a câmera e mostra a vista
// pré-renderizada (8 ângulos) mais próxima da direção de quem olha. Usado de longe (LOD final).
// Atlas: uma linha por variante, `views` quadros por linha. Por instância (MultiMesh custom data):
// r = linha da variante, g = giro da árvore (rad). A escala do transform dá largura × altura.

// Espaço do modelo: a instância só tem escala (largura, altura, largura), então o quadro é montado em unidades.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
// O normal map cozido escurecia o impostor (como nos cartões); sem ele, a normal aponta para a
// câmera puxada para cima, que dá a luz macia de uma copa vista de longe.
uniform bool use_normal_map = false;
uniform float up_normal = 0.8;
uniform int views = 8;
uniform int rows = 4;
uniform float alpha_cut = 0.5;
// Fração do quadro abaixo da base da árvore (o render deixa uma folga sob a raiz).
uniform float base_offset = 0.0192;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 variation_a : source_color = vec3(1.0);
uniform vec3 variation_b : source_color = vec3(0.86, 0.92, 0.8);
uniform vec3 translucency : source_color = vec3(0.12, 0.15, 0.06);

global uniform float foliage_fill;

varying flat float frame_u;
varying flat float row_v;
varying vec3 instance_color;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	to_cam.y = 0.0;
	to_cam = length(to_cam) > 0.001 ? normalize(to_cam) : vec3(0.0, 0.0, 1.0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	// O quadro é reconstruído pela UV (0..1): base no chão; a escala da instância dá o tamanho.
	vec3 local = vec3(right.x * (UV.x - 0.5), 1.0 - UV.y - base_offset, right.z * (UV.x - 0.5));
	// Ângulo da câmera no espaço da árvore (giro da instância em INSTANCE_CUSTOM.g).
	float angle = atan(to_cam.x, to_cam.z) - INSTANCE_CUSTOM.g;
	float step = 6.2831853 / float(views);
	float frame = mod(round(angle / step), float(views));
	frame_u = frame / float(views);
	row_v = INSTANCE_CUSTOM.r / float(rows);
	VERTEX = local;
	// Vetores em unidades do modelo: o Godot aplica a inversa da escala às normais (e a escala
	// às tangentes), então pré-compensamos para chegarem certos no mundo.
	vec3 n = normalize(mix(to_cam, vec3(0.0, 1.0, 0.0), up_normal));
	NORMAL = normalize(n * vec3(width, height, width));
	TANGENT = normalize(right / vec3(width, height, width));
	BINORMAL = vec3(0.0, 1.0, 0.0);
	instance_color = mix(variation_a, variation_b, hash12(origin.xz));
}

void fragment() {
	vec2 uv = vec2(frame_u + UV.x / float(views), row_v + UV.y / float(rows));
	vec4 tex = texture(albedo_texture, uv);
	ALBEDO = tex.rgb * tint * instance_color;
	// Recorte com discard (material opaco): com ALPHA + alpha scissor, o Godot 4.8 Mobile deixava
	// o impostor preto quando o reflexo vinha do céu (radiance), como na Atmosphere real.
	if (tex.a < alpha_cut) {
		discard;
	}
	// Com cull_disabled o Godot inverte a normal da face de trás; o quadro gira para a câmera,
	// então o lado visto pode ser o "de trás" e a normal acabava apontando para baixo (preto).
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_texture, uv).rgb;
	}
	ROUGHNESS = 0.9;
	BACKLIGHT = translucency;
	EMISSION = ALBEDO * foliage_fill * 0.5;
}
