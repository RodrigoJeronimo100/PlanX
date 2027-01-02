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
	float pisca = 0.93 + 0.07 * sin(TIME * (1.0 + h(c + 3.0) * 2.0) + sorte * 90.0);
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
	if (r < 1.0) {
		vec3 n = vec3(p, sqrt(1.0 - r * r));
		float luz = smoothstep(-0.15, 0.85, dot(n, normalize(vec3(-0.6, 0.45, 0.6))));
		float faixa = sin(p.y * 11.0 + nuvem(n * 4.0 + vec3(TIME * 0.03, 0.0, 0.0)) * 5.0) * 0.5 + 0.5;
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

// planetas exóticos: 0 donut, 1 oval, 2 partido, 3 cristal
vec3 exotico(vec3 fundo, vec3 d, vec3 centro, float raio, vec3 cor_a, vec3 cor_b, int tipo) {
	centro = normalize(centro);
	if (dot(d, centro) < 0.9) return fundo;
	vec3 u = normalize(cross(centro, vec3(0.0, 1.0, 0.0)));
	vec3 v = cross(u, centro);
	vec2 p = mat2(vec2(0.9, 0.43), vec2(-0.43, 0.9)) * (vec2(dot(d, u), dot(d, v)) / raio);
	vec3 sol = normalize(vec3(-0.6, 0.45, 0.6));
	vec3 n = vec3(0.0);
	float brasa = 0.0;
	float faixa = 0.0;
	if (tipo == 0) {
		vec2 q = vec2(p.x, p.y / 0.62);
		float e = length(q);
		float t = (e - 0.68) / 0.33;
		if (abs(t) >= 1.0) return fundo;
		n = normalize(vec3(q / e * t, sqrt(1.0 - t * t)));
		faixa = sin(atan(q.y, q.x) * 9.0 + nuvem(vec3(q * 3.0, TIME * 0.05)) * 4.0) * 0.5 + 0.5;
	} else if (tipo == 1) {
		vec2 q = vec2(p.x / 1.7, p.y / 0.75);
		if (length(q) >= 1.0) return fundo;
		n = vec3(q, sqrt(1.0 - dot(q, q)));
		faixa = sin(q.y * 14.0 + nuvem(n * 3.0) * 4.0) * 0.5 + 0.5;
	} else if (tipo == 2) {
		// duas metades afastadas, com o núcleo em brasa e destroços
		float fenda = (nuvem(vec3(p.y * 3.0, 0.0, 1.0)) - 0.45) * 0.5;
		float lado = sign(p.x - fenda);
		vec2 q = p - vec2(lado * 0.17, lado * 0.07);
		bool metade = length(q) < 1.0 && (q.x - fenda) * lado > 0.0;
		if (!metade) {
			float nucleo = exp(-length(p * vec2(3.5, 1.6)) * 2.0);
			float pedra = step(0.72, nuvem(vec3(p * 9.0, TIME * 0.08))) * smoothstep(1.7, 0.4, length(p));
			return fundo + vec3(0.9, 0.3, 0.08) * nucleo + cor_b * pedra * 0.5;
		}
		n = vec3(q, sqrt(1.0 - dot(q, q)));
		brasa = exp(-abs(q.x - fenda) * 14.0);
		faixa = nuvem(n * 5.0);
	} else {
		float m = abs(p.x) / 0.75 + abs(p.y) / 1.35;
		if (m >= 1.0) return fundo;
		n = normalize(vec3(sign(p.x) * 0.8, sign(p.y) * 0.5, p.x * p.y > 0.0 ? 0.7 : 0.35));
		faixa = step(0.5, fract(m * 2.0 - TIME * 0.06));
	}
	float luz = smoothstep(-0.15, 0.85, dot(n, sol));
	return mix(cor_a, cor_b, faixa) * (0.08 + luz * 0.85) + vec3(0.8, 0.28, 0.06) * brasa;
}

// cada planeta segue o seu rumo: 0 para a direita, 1 para a esquerda, 2 para cima
vec3 mover(vec3 c, int rumo, float vel) {
	c = normalize(c);
	float a = TIME * vel;
	if (rumo == 2) {
		vec3 eixo = normalize(cross(c, vec3(0.0, 1.0, 0.0)));
		return c * cos(a) + cross(eixo, c) * sin(a);
	}
	if (rumo == 0) a = -a;
	c.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * c.xz;
	return c;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 cor = vec3(0.0);
	// o céu inteiro roda muito devagar
	float roda = TIME * 0.0012;
	vec3 e = d;
	e.xz = mat2(vec2(cos(roda), sin(roda)), vec2(-sin(roda), cos(roda))) * e.xz;
	cor += estrelas(e, 260.0, 0.985) * 0.5;
	cor += estrelas(e, 140.0, 0.993) * 1.0;

	// grandes = perto, pequenos e apagados = muito longe
	cor = planeta(cor, d, mover(vec3(0.3, 0.2, -0.93), 2, 0.001), 0.007, vec3(0.06, 0.06, 0.09), vec3(0.12, 0.12, 0.16), 0.0);
	cor = planeta(cor, d, mover(vec3(-0.1, 0.85, -0.3), 0, 0.002), 0.012, vec3(0.02, 0.07, 0.1), vec3(0.07, 0.15, 0.15), 0.0);
	cor = planeta(cor, d, mover(vec3(-0.5, 0.45, -0.75), 1, 0.005), 0.038, vec3(0.16, 0.06, 0.16), vec3(0.28, 0.17, 0.16), 0.8);
	cor = planeta(cor, d, mover(vec3(-0.55, 0.22, 0.8), 2, 0.004), 0.05, vec3(0.14, 0.04, 0.03), vec3(0.27, 0.13, 0.06), 0.0);
	cor = exotico(cor, d, mover(vec3(0.75, 0.3, -0.55), 0, 0.006), 0.085, vec3(0.3, 0.13, 0.2), vec3(0.3, 0.13, 0.2), 0);
	cor = exotico(cor, d, mover(vec3(-0.92, 0.22, 0.25), 2, 0.005), 0.026, vec3(0.03, 0.09, 0.1), vec3(0.11, 0.2, 0.16), 1);
	cor = exotico(cor, d, mover(vec3(0.25, 0.55, 0.8), 1, 0.004), 0.062, vec3(0.1, 0.07, 0.14), vec3(0.26, 0.2, 0.3), 2);
	cor = exotico(cor, d, mover(vec3(0.85, 0.55, 0.35), 2, 0.002), 0.017, vec3(0.03, 0.05, 0.12), vec3(0.11, 0.2, 0.28), 3);

	// uma estrela cadente, só de vez em quando
	float ciclo = floor(TIME / 25.0);
	float t = mod(TIME, 25.0);
	if (t < 1.2) {
		float ang = h(vec3(ciclo)) * 6.283;
		vec3 a = normalize(vec3(sin(ang), 0.4 + h(vec3(ciclo + 5.0)) * 0.6, cos(ang)));
		vec3 rumo = normalize(cross(a, vec3(0.3, 0.9, 0.2)));
		vec3 rel = d - (a + rumo * t * 0.35);
		float atras = clamp(-dot(rel, rumo), 0.0, 0.14);
		cor += vec3(0.8, 0.8, 0.9) * smoothstep(0.003, 0.0, length(rel + rumo * atras)) * (1.0 - atras / 0.14) * sin(t / 1.2 * PI);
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
