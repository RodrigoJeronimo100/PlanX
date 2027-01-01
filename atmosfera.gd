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
	centro = normalize(centro);
	if (dot(d, centro) < 0.8) return fundo;
	vec3 u = normalize(cross(centro, vec3(0.0, 1.0, 0.0)));
	vec3 v = cross(u, centro);
	vec2 p = vec2(dot(d, u), dot(d, v)) / raio;
	float r = length(p);
	// halo
	fundo += cor_b * 0.12 * exp(-max(r - 1.0, 0.0) * 5.0) * step(1.0, r);
	if (r < 1.0) {
		vec3 n = vec3(p, sqrt(1.0 - r * r));
		float luz = smoothstep(-0.15, 0.85, dot(n, normalize(vec3(-0.6, 0.45, 0.6))));
		float faixa = sin(p.y * 11.0 + nuvem(n * 4.0) * 5.0) * 0.5 + 0.5;
		fundo = mix(cor_a, cor_b, faixa) * (0.04 + luz * 0.9);
	}
	if (anel > 0.0) {
		vec2 q = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * p;
		float e = length(vec2(q.x, q.y / 0.28));
		float faixa = smoothstep(1.35, 1.45, e) * smoothstep(2.25, 2.1, e);
		if (q.y < 0.0 || r > 1.0) {
			float riscas = 0.55 + 0.45 * sin(e * 38.0);
			fundo = mix(fundo, vec3(0.75, 0.62, 0.8) * 0.6, faixa * riscas * anel);
		}
	}
	return fundo;
}

void sky() {
	vec3 d = EYEDIR;
	// quase preto em cima, um pouco de roxo no horizonte
	vec3 cor = mix(vec3(0.022, 0.012, 0.045), vec3(0.002, 0.002, 0.008), smoothstep(0.0, 0.45, d.y));

	// Via Láctea e nebulosas
	float banda = exp(-pow(dot(d, normalize(vec3(0.55, 0.65, 0.5))) * 4.0, 2.0));
	float po = nuvem(d * 7.0);
	cor += vec3(0.13, 0.1, 0.24) * banda * smoothstep(0.25, 0.8, po);
	cor += vec3(0.11, 0.015, 0.09) * pow(nuvem(d * 2.3 + 4.0), 5.0) * 11.0;
	cor += vec3(0.0, 0.055, 0.08) * pow(nuvem(d * 3.1 + 11.0), 5.0) * 10.0;

	cor += estrelas(d, 260.0, 0.985) * 0.7;
	cor += estrelas(d, 140.0, 0.993) * 1.4;
	cor += estrelas(d, 60.0, 0.997) * 2.6;
	cor += estrelas(d, 330.0, 0.97) * banda;

	cor = planeta(cor, d, vec3(-0.45, 0.4, -0.8), 0.13, vec3(0.35, 0.16, 0.4), vec3(0.8, 0.5, 0.45), 1.0);
	cor = planeta(cor, d, vec3(0.6, 0.62, -0.5), 0.045, vec3(0.1, 0.35, 0.45), vec3(0.35, 0.7, 0.65), 0.0);
	cor = planeta(cor, d, vec3(0.75, 0.22, 0.62), 0.07, vec3(0.5, 0.14, 0.1), vec3(0.85, 0.45, 0.2), 0.0);
	cor = planeta(cor, d, vec3(-0.6, 0.65, 0.45), 0.028, vec3(0.6, 0.6, 0.7), vec3(0.9, 0.9, 1.0), 0.0);

	// estrela cadente de vez em quando
	float ciclo = floor(TIME / 7.0);
	float t = fract(TIME / 7.0) * 7.0;
	if (t < 1.2) {
		vec3 a = normalize(vec3(h(vec3(ciclo)) * 2.0 - 1.0, 0.45 + h(vec3(ciclo + 5.0)) * 0.4, -0.7));
		vec3 rumo = normalize(cross(a, vec3(0.3, 0.2, 1.0)));
		vec3 cabeca = a + rumo * t * 0.35;
		vec3 rel = d - cabeca;
		float atras = clamp(-dot(rel, rumo), 0.0, 0.14);
		float risco = smoothstep(0.0035, 0.0, length(rel + rumo * atras)) * (1.0 - atras / 0.14);
		cor += vec3(0.9, 0.9, 1.0) * risco * sin(t / 1.2 * PI) * 2.0;
	}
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
	env.fog_light_color = Color("1c1433")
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
