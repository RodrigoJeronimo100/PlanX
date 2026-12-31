@tool
extends EditorScript

# Abre a cena PlanX e corre com Ficheiro > Executar (Ctrl+Shift+X).

const LADO := 512
const PASTA := "res://terrain"
const PLANALTO := Vector2(0, -100)
const RAIO := 30.0
const RAIO_CASA := 18.0
const ALTURA := 7.0

func _run():
	construir(get_scene())

func caminho_x(z: float) -> float:
	return sin(z * 0.08) * 5.0 * smoothstep(0.0, 15.0, -z)

func caminho_y(z: float) -> float:
	return ALTURA * smoothstep(12.0, 68.0, -z)

func altura(x: float, z: float, ruido: FastNoiseLite) -> float:
	var h := ruido.get_noise_2d(x, z) * 1.2 + 0.3
	# o terreno sobe suavemente com o caminho, para não ficar uma crista
	h += caminho_y(z) * 0.55
	# colinas grandes a fechar o mapa
	h += smoothstep(70.0, 140.0, Vector2(x, z + 40).length()) * 8.0
	# zona plana onde o jogador começa
	h = lerpf(h, 0.0, 1.0 - smoothstep(5.0, 18.0, Vector2(x, z).length()))
	# planalto redondo
	var d := Vector2(x, z).distance_to(PLANALTO)
	h = lerpf(h, ALTURA, 1.0 - smoothstep(RAIO, RAIO + 16.0, d))
	# rampa do caminho
	if z <= 0.0 and z >= PLANALTO.y:
		var dx := absf(x - caminho_x(z))
		h = lerpf(h, caminho_y(z), 1.0 - smoothstep(2.5, 18.0, dx))
	return h

func preparar(terreno):
	DirAccess.make_dir_recursive_absolute(PASTA)
	terreno.data_directory = PASTA

	# Uma textura branca lisa: as cores vêm do mapa de cor (estilo simples)
	var albedo := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	albedo.fill(Color(1, 1, 1, 0.5))
	albedo.generate_mipmaps()
	var normal := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	normal.fill(Color(0.5, 0.5, 1.0, 1.0))
	normal.generate_mipmaps()
	var textura := Terrain3DTextureAsset.new()
	textura.name = "Liso"
	var tex_a := ImageTexture.create_from_image(albedo)
	var tex_n := ImageTexture.create_from_image(normal)
	ResourceSaver.save(tex_a, PASTA + "/liso_cor.res", ResourceSaver.FLAG_CHANGE_PATH)
	ResourceSaver.save(tex_n, PASTA + "/liso_normal.res", ResourceSaver.FLAG_CHANGE_PATH)
	textura.albedo_texture = tex_a
	textura.normal_texture = tex_n
	terreno.assets.set_texture_asset(0, textura)
	terreno.material.show_checkered = false
	ResourceSaver.save(terreno.assets, PASTA + "/assets.tres", ResourceSaver.FLAG_CHANGE_PATH)

func construir(raiz: Node):
	var terreno = raiz.get_node_or_null("Terrain3D")
	if terreno == null:
		push_error("Abre a cena PlanX: falta o nó Terrain3D.")
		return
	terreno.visible = true
	if terreno.data_directory != PASTA:
		if FileAccess.file_exists(PASTA + "/assets.tres"):
			push_warning("Há uma pasta terrain antiga. Fecha o Godot, apaga-a e tenta de novo.")
			return
		preparar(terreno)

	var ruido := FastNoiseLite.new()
	ruido.seed = 7
	ruido.frequency = 0.018
	var alturas := Image.create(LADO, LADO, false, Image.FORMAT_RF)
	var cores := Image.create(LADO, LADO, false, Image.FORMAT_RGBA8)
	var relva := Color("2f4a3c")
	var relva2 := Color("3b4f4a")
	var terra := Color("5a4650")
	for py in LADO:
		for px in LADO:
			var x := float(px - LADO / 2)
			var z := float(py - LADO / 2)
			alturas.set_pixel(px, py, Color(altura(x, z, ruido), 0, 0))
			var cor := relva.lerp(relva2, clampf(ruido.get_noise_2d(z * 3, x * 3) + 0.5, 0, 1))
			if z <= 2.0 and z >= PLANALTO.y:
				cor = cor.lerp(terra, 1.0 - smoothstep(1.5, 3.0, absf(x - caminho_x(z))))
			cor.a = 0.5
			cores.set_pixel(px, py, cor)
	terreno.data.import_images([alturas, null, cores], Vector3(-LADO / 2, 0, -LADO / 2), 0.0, 1.0)
	terreno.data.save_directory(PASTA)

	# O chão antigo deixa de ser preciso
	var chao = raiz.get_node_or_null("CSGBox3D")
	if chao:
		chao.visible = false
		chao.use_collision = false

	# Pedras ao longo do caminho, a seguir a subida
	var pedras = raiz.get_node_or_null("Caminho")
	if pedras:
		for p in pedras.get_children():
			pedras.remove_child(p)
			p.queue_free()
		pedras.transform = Transform3D.IDENTITY
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("6b6078")
		var sorte := RandomNumberGenerator.new()
		sorte.seed = 3
		var z := -1.0
		while z > PLANALTO.y + RAIO_CASA + 1.0:
			for lado in [-0.5 if sorte.randf() < 0.5 else 0.5]:
				var pedra := CSGCylinder3D.new()
				pedra.radius = sorte.randf_range(0.35, 0.55)
				pedra.height = 0.16
				pedra.sides = 7
				pedra.material = mat
				var x: float = caminho_x(z) + lado + sorte.randf_range(-0.15, 0.15)
				pedra.position = Vector3(x, caminho_y(z), z + sorte.randf_range(-0.2, 0.2))
				pedra.rotation.y = sorte.randf() * TAU
				pedras.add_child(pedra)
				pedra.owner = raiz
			z -= 2.4

	# Planetário provisório e postes: apaga os antigos e volta a criar
	for nome in ["Planetario", "Postes"]:
		var antigo = raiz.get_node_or_null(nome)
		if antigo:
			raiz.remove_child(antigo)
			antigo.queue_free()

	var casa := Node3D.new()
	casa.name = "Planetario"
	casa.position = Vector3(PLANALTO.x, ALTURA, PLANALTO.y)
	juntar(raiz, raiz, casa)
	var roxo := material_liso("3b2d55")
	var parede := CSGCylinder3D.new()
	parede.radius = RAIO_CASA
	parede.height = 10.0
	parede.sides = 24
	parede.position.y = 5.0
	parede.use_collision = true
	parede.material = roxo
	juntar(raiz, casa, parede)
	var cupula := CSGSphere3D.new()
	cupula.radius = RAIO_CASA
	cupula.radial_segments = 24
	cupula.rings = 12
	cupula.position.y = 10.0
	cupula.material = roxo
	juntar(raiz, casa, cupula)

	var postes := Node3D.new()
	postes.name = "Postes"
	juntar(raiz, raiz, postes)
	var madeira := material_liso("2b2030")
	var brilho := material_liso("ff9b4a")
	brilho.emission_enabled = true
	brilho.emission = Color("ff9b4a")
	brilho.emission_energy_multiplier = 3.0
	for i in 7:
		var z := -4.0 - i * 11.0
		var lado := -2.2 if i % 2 == 0 else 2.2
		var poste := Node3D.new()
		poste.name = "Poste%d" % (i + 1)
		poste.position = Vector3(caminho_x(z) + lado, altura(caminho_x(z) + lado, z, ruido), z)
		juntar(raiz, postes, poste)
		var pau := CSGCylinder3D.new()
		pau.radius = 0.08
		pau.height = 3.0
		pau.position.y = 1.4
		pau.material = madeira
		pau.use_collision = true
		juntar(raiz, poste, pau)
		var lanterna := CSGBox3D.new()
		lanterna.size = Vector3(0.3, 0.4, 0.3)
		lanterna.position.y = 3.1
		lanterna.material = brilho
		juntar(raiz, poste, lanterna)
		var luz := OmniLight3D.new()
		luz.position.y = 3.1
		luz.light_color = Color("ff9b4a")
		luz.light_energy = 2.5
		luz.omni_range = 8.0
		juntar(raiz, poste, luz)
	print("Terreno criado. Guarda a cena com Ctrl+S.")

func juntar(raiz: Node, pai: Node, filho: Node):
	pai.add_child(filho, true)
	filho.owner = raiz

func material_liso(cor: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(cor)
	return m
