extends Node3D

const SHADER_CEU := """
shader_type sky;

float h(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float ruido(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}

float nuvem(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

vec3 estrelas(vec3 d, float escala, float raras) {
	vec3 p = d * escala;
	vec3 c = floor(p);
	float sorte = h(c);
	if (sorte < raras) return vec3(0.0);
	float dist = length(fract(p) - 0.5);
	float pisca = 0.75 + 0.25 * sin(TIME * (1.0 + h(c + 3.0) * 2.0) + sorte * 90.0);
	vec3 cor = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.65), h(c + 7.0));
	return cor * smoothstep(0.35, 0.05, dist) * pisca * (0.5 + h(c + 1.0));
}

// planeta iluminado de lado, com faixas e anel opcional
vec3 planeta(vec3 fundo, vec3 d, vec3 centro, float raio, vec3 cor_a, vec3 cor_b, float anel) {
	float giro = TIME * (0.002 + raio * 0.08);
	centro.xz = mat2(vec2(cos(giro), sin(giro)), vec2(-sin(giro), cos(giro))) * centro.xz;
	centro = normalize(centro);
	if (dot(d, centro) < 0.8) return fundo;
	vec3 u = normalize(cross(centro, vec3(0.0, 1.0, 0.0)));
	vec3 v = cross(u, centro);
	vec2 p = vec2(dot(d, u), dot(d, v)) / raio;
	float r = length(p);
	if (r < 1.0) {
		vec3 n = vec3(p, sqrt(1.0 - r * r));
		float luz = smoothstep(-0.15, 0.85, dot(n, normalize(vec3(-0.6, 0.45, 0.6))));
		float faixa = sin(p.y * 11.0 + nuvem(n * 4.0 + vec3(TIME * 0.06, 0.0, 0.0)) * 5.0) * 0.5 + 0.5;
		fundo = mix(cor_a, cor_b, faixa) * (0.04 + luz * 0.9);
	}
	if (anel > 0.0) {
		vec2 q = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * p;
		float e = length(vec2(q.x, q.y / 0.28));
		float faixa = smoothstep(1.35, 1.45, e) * smoothstep(2.25, 2.1, e);
		if (q.y < 0.0 || r > 1.0) {
			float riscas = 0.55 + 0.45 * sin(e * 38.0);
			fundo = mix(fundo, vec3(0.75, 0.62, 0.8) * 0.2, faixa * riscas * anel);
		}
	}
	return fundo;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 cor = vec3(0.0);
	// o céu inteiro roda muito devagar
	float roda = TIME * 0.004;
	vec3 e = d;
	e.xz = mat2(vec2(cos(roda), sin(roda)), vec2(-sin(roda), cos(roda))) * e.xz;
	cor += estrelas(e, 260.0, 0.985) * 0.5;
	cor += estrelas(e, 140.0, 0.993) * 1.0;
	cor += estrelas(e, 60.0, 0.997) * 2.0;

	cor = planeta(cor, d, vec3(0.6, 0.62, -0.5), 0.035, vec3(0.03, 0.11, 0.15), vec3(0.12, 0.24, 0.23), 0.0);
	cor = planeta(cor, d, vec3(-0.5, 0.45, -0.75), 0.04, vec3(0.16, 0.06, 0.16), vec3(0.28, 0.17, 0.16), 0.8);
	cor = planeta(cor, d, vec3(0.75, 0.3, 0.6), 0.045, vec3(0.14, 0.04, 0.03), vec3(0.27, 0.13, 0.06), 0.0);
	cor = planeta(cor, d, vec3(-0.6, 0.65, 0.45), 0.018, vec3(0.2, 0.2, 0.24), vec3(0.34, 0.34, 0.4), 0.0);

	// duas séries de estrelas cadentes
	for (int s = 0; s < 2; s++) {
		float periodo = s == 0 ? 4.0 : 6.5;
		float ciclo = floor(TIME / periodo) + float(s) * 31.0;
		float t = mod(TIME, periodo);
		if (t < 1.2) {
			float ang = h(vec3(ciclo)) * 6.283;
			vec3 a = normalize(vec3(sin(ang), 0.4 + h(vec3(ciclo + 5.0)) * 0.6, cos(ang)));
			vec3 rumo = normalize(cross(a, vec3(0.3, 0.9, 0.2)));
			vec3 rel = d - (a + rumo * t * 0.35);
			float atras = clamp(-dot(rel, rumo), 0.0, 0.14);
			cor += vec3(0.9, 0.9, 1.0) * smoothstep(0.0035, 0.0, length(rel + rumo * atras)) * (1.0 - atras / 0.14) * sin(t / 1.2 * PI) * 2.0;
		}
	}

	// um cometa lento com cauda
	float c = TIME * 0.012 + 2.6;
	vec3 cabeca = normalize(vec3(sin(c), 0.5 + 0.12 * sin(c * 2.0), cos(c)));
	vec3 rumo = normalize(vec3(cos(c), 0.1, -sin(c)));
	vec3 rel = d - cabeca;
	float atras = clamp(-dot(rel, rumo), 0.0, 0.18);
	float cauda = smoothstep(0.002 + atras * 0.09, 0.0, length(rel + rumo * atras)) * pow(1.0 - atras / 0.18, 2.0);
	cor += vec3(0.35, 0.6, 0.8) * cauda * 0.7 + vec3(1.0) * smoothstep(0.005, 0.0, length(rel));

	// pequenos satélites a piscar
	for (int s = 0; s < 3; s++) {
		float v = TIME * (0.03 + float(s) * 0.012) + float(s) * 2.1;
		vec3 p = normalize(vec3(sin(v), 0.35 + float(s) * 0.25, cos(v)));
		cor += vec3(1.0, 0.75, 0.5) * smoothstep(0.0028, 0.0, length(d - p)) * step(0.5, fract(TIME * 0.8 + float(s) * 0.33));
	}

	// uma lua em órbita de um dos planetas
	float o = TIME * 0.09;
	cor = planeta(cor, d, vec3(-0.5 + cos(o) * 0.1, 0.45 + sin(o) * 0.035, -0.75), 0.011, vec3(0.18, 0.18, 0.22), vec3(0.3, 0.3, 0.36), 0.0);
	COLOR = cor;
}
"""

func _ready():
	var shader = Shader.new()
	shader.code = SHADER_CEU
	var mat = ShaderMaterial.new()
	mat.shader = shader
	var ceu = Sky.new()
	ceu.sky_material = mat
	ceu.radiance_size = Sky.RADIANCE_SIZE_32

	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6a5a9a")
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("05040a")
	env.fog_density = 0.008
	env.fog_sky_affect = 0.0 # o nevoeiro não tapa as estrelas
	var mundo = WorldEnvironment.new()
	mundo.environment = env
	add_child(mundo)

	var lua = DirectionalLight3D.new()
	lua.light_color = Color("9a8cff")
	lua.light_energy = 0.4
	lua.rotation_degrees = Vector3(-50, 30, 0)
	lua.shadow_enabled = true
	add_child(lua)
