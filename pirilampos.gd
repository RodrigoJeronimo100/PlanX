extends Node3D

const QUANTOS := 80
const MEDO := 3.5      # distância a que começam a fugir
const ENERGIA := 1.0

var lista := []
var tempo := 0.0

@onready var terreno = get_node("../Terrain3D")
@onready var jogador: Node3D = get_node("../CharacterBody3D")

func chao(x: float, z: float) -> float:
	var h: float = terreno.data.get_height(Vector3(x, 0, z))
	return 0.0 if is_nan(h) else h

func caminho_x(z: float) -> float:
	return sin(z * 0.08) * 5.0 * smoothstep(0.0, 15.0, -z) * (1.0 - smoothstep(60.0, 85.0, -z))

func _ready():
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(3.0, 2.3, 0.9)
	var esfera := SphereMesh.new()
	esfera.radius = 0.04
	esfera.height = 0.08
	esfera.radial_segments = 8
	esfera.rings = 4
	esfera.material = mat
	for i in QUANTOS:
		var z := randf_range(-78.0, -3.0)
		var casa := Vector3(caminho_x(z) + (1.0 if i % 2 else -1.0) * randf_range(1.0, 12.0), 0, z)
		var bola := MeshInstance3D.new()
		bola.mesh = esfera
		bola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bola)
		var luz := OmniLight3D.new()
		luz.light_color = Color("ffd36b")
		luz.omni_range = 2.2
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 30.0
		bola.add_child(luz)
		lista.append({"no": bola, "luz": luz, "casa": casa, "pos": casa,
			"brilho": 1.0, "fase": randf() * TAU, "altura": randf_range(0.35, 0.9), "fuga": false})

func _process(delta):
	tempo += delta
	var eu := Vector2(jogador.global_position.x, jogador.global_position.z)
	for p in lista:
		var pos: Vector3 = p.pos
		var aqui := Vector2(pos.x, pos.z)
		if not p.fuga and aqui.distance_to(eu) < MEDO:
			p.fuga = true
		if p.fuga:
			var longe := (aqui - eu).normalized()
			pos += Vector3(longe.x, 0, longe.y) * 2.8 * delta
			p.brilho = move_toward(p.brilho, 0.0, delta * 1.3)
			# só volta quando já não estás por perto
			if p.brilho == 0.0 and eu.distance_to(Vector2(p.casa.x, p.casa.z)) > 9.0:
				p.fuga = false
				pos = p.casa
		else:
			p.brilho = move_toward(p.brilho, 1.0, delta * 0.4)
			var alvo: Vector3 = p.casa + Vector3(sin(tempo * 0.5 + p.fase), 0, cos(tempo * 0.37 + p.fase * 2.0)) * 1.2
			pos = pos.lerp(alvo, delta)
		# sempre a pouca altura do chão
		pos.y = chao(pos.x, pos.z) + p.altura + sin(tempo * 1.8 + p.fase) * 0.12
		p.pos = pos
		var pisca: float = 0.8 + 0.2 * sin(tempo * 3.0 + p.fase * 3.0)
		p.no.position = pos
		p.no.visible = p.brilho > 0.01
		p.no.scale = Vector3.ONE * p.brilho
		p.luz.light_energy = ENERGIA * p.brilho * pisca
