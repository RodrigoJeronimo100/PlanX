@tool
extends EditorScript

# Abre a cena PlanX e corre com File > Run. Pode correr várias vezes.
# Não mexe no terreno. Modelos (.glb ou .gltf) em res://natureza

const PASTAS_MODELOS := ["res://nature", "res://natureza"]
const PLANETARIO := Vector2(0, -100)
const RAIO_CASA := 18.0

var raiz: Node
var terreno
var sorte := RandomNumberGenerator.new()
var materiais := {}

func _run():
	decorar(get_scene())

func caminho_x(z: float) -> float:
	return sin(z * 0.08) * 5.0 * smoothstep(0.0, 15.0, -z)

func chao(x: float, z: float) -> float:
	var h: float = terreno.data.get_height(Vector3(x, 0, z))
	return 0.0 if is_nan(h) else h

func decorar(cena: Node):
	raiz = cena
	terreno = raiz.get_node_or_null("Terrain3D")
	if terreno == null:
		push_error("Abre a cena PlanX: falta o nó Terrain3D.")
		return
	sorte.seed = 11
	rugosidade()
	calcada()
	candeeiros()
	vegetacao()
	print("Decoração feita. Guarda com Ctrl+S.")

func grupo(nome: String) -> Node3D:
	var antigo = raiz.get_node_or_null(nome)
	if antigo:
		raiz.remove_child(antigo)
		antigo.queue_free()
	var n := Node3D.new()
	n.name = nome
	juntar(raiz, n)
	return n

func juntar(pai: Node, filho: Node):
	pai.add_child(filho, true)
	filho.owner = raiz

func material(cor: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(cor)
	m.roughness = 1.0
	return m

# ---------- Chão com grão ----------
func rugosidade():
	var ruido := FastNoiseLite.new()
	ruido.seed = 5
	ruido.frequency = 0.06
	var base := ruido.get_seamless_image(256, 256)
	var cor := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var relevo := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v: float = base.get_pixel(x, y).r
			var tom := 0.83 + v * 0.22 + sorte.randf_range(-0.03, 0.03)
			cor.set_pixel(x, y, Color(tom, tom, tom, v))
			relevo.set_pixel(x, y, Color(v, v, v, 1))
	relevo.bump_map_to_normal_map(1.5)
	for y in 256:
		for x in 256:
			var n := relevo.get_pixel(x, y)
			n.a = 1.0 # roughness no máximo: sem reflexos
			relevo.set_pixel(x, y, n)
	cor.generate_mipmaps()
	relevo.generate_mipmaps()
	var tex_c := ImageTexture.create_from_image(cor)
	var tex_n := ImageTexture.create_from_image(relevo)
	ResourceSaver.save(tex_c, "res://terrain/grao_cor.res", ResourceSaver.FLAG_CHANGE_PATH)
	ResourceSaver.save(tex_n, "res://terrain/grao_normal.res", ResourceSaver.FLAG_CHANGE_PATH)
	var textura := Terrain3DTextureAsset.new()
	textura.name = "Grao"
	textura.albedo_texture = tex_c
	textura.normal_texture = tex_n
	textura.uv_scale = 0.3
	textura.normal_depth = 1.0
	terreno.assets.set_texture_asset(0, textura)
	ResourceSaver.save(terreno.assets, "res://terrain/assets.tres", ResourceSaver.FLAG_CHANGE_PATH)

# ---------- Calçada ----------
func forma_de_pedra(mat: Material) -> ArrayMesh:
	# contorno irregular, com o topo gasto e torto
	var lados := sorte.randi_range(7, 10)
	var baixo := []
	var cima := []
	for i in lados:
		var a := TAU * (i + sorte.randf_range(-0.35, 0.35)) / lados
		var r := sorte.randf_range(0.65, 1.2)
		if sorte.randf() < 0.15:
			r *= 0.7 # lasca
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		baixo.append(p + Vector3(0, -0.5, 0))
		cima.append(p * sorte.randf_range(0.75, 0.92) + Vector3(0, sorte.randf_range(0.3, 0.5), 0))
	var meio := Vector3(sorte.randf_range(-0.25, 0.25), sorte.randf_range(0.4, 0.55), sorte.randf_range(-0.25, 0.25))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in lados:
		var j := (i + 1) % lados
		for v in [meio, cima[i], cima[j], baixo[i], baixo[j], cima[j], baixo[i], cima[j], cima[i]]:
			st.add_vertex(v)
	st.generate_normals()
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func calcada():
	var pai := grupo("Caminho")
	var mat := material("ffffff")
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var listas := []
	for i in 8:
		listas.append([])
	var z := -0.5
	var fila := 0
	var fim := PLANETARIO.y + RAIO_CASA + 0.3
	while z > fim:
		var x := -1.0 + sorte.randf_range(-0.2, 0.2)
		while x < 1.1:
			var largura := sorte.randf_range(0.11, 0.23)
			if sorte.randf() < 0.18: # falta uma pedra
				x += largura * 2.0
				continue
			var px := caminho_x(z) + x + largura
			var pz := z + sorte.randf_range(-0.12, 0.12)
			var cima: Vector3 = terreno.data.get_normal(Vector3(px, 0, pz))
			if is_nan(cima.x):
				cima = Vector3.UP
			var base := Basis(Quaternion(Vector3.UP, cima.normalized()))
			base = base * Basis(Vector3.UP, sorte.randf_range(-0.6, 0.6))
			base = base * Basis.from_scale(Vector3(largura, sorte.randf_range(0.03, 0.05), sorte.randf_range(0.13, 0.22)))
			var cor := Color("6b6078").lerp(Color("453d55"), sorte.randf())
			listas[sorte.randi() % 8].append([Transform3D(base, Vector3(px, chao(px, pz) + 0.012, pz)), cor])
			x += largura * 2.0 + sorte.randf_range(0.08, 0.2)
		z -= 0.46
		fila += 1

	for f in 8:
		var varias := MultiMesh.new()
		varias.transform_format = MultiMesh.TRANSFORM_3D
		varias.use_colors = true
		varias.mesh = forma_de_pedra(mat)
		varias.instance_count = listas[f].size()
		for i in listas[f].size():
			varias.set_instance_transform(i, listas[f][i][0])
			varias.set_instance_color(i, listas[f][i][1])
		var no := MultiMeshInstance3D.new()
		no.name = "Pedras%d" % (f + 1)
		no.multimesh = varias
		juntar(pai, no)

# ---------- Candeeiros ----------
func tubo(pontos: Array, r: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var aneis := []
	for i in pontos.size():
		var dir: Vector3 = (pontos[mini(i + 1, pontos.size() - 1)] - pontos[maxi(i - 1, 0)]).normalized()
		var a := dir.cross(Vector3.BACK)
		if a.length() < 0.01:
			a = dir.cross(Vector3.RIGHT)
		a = a.normalized()
		var b := dir.cross(a)
		var anel := []
		for k in 8:
			var ang := TAU * k / 8.0
			anel.append(a * cos(ang) + b * sin(ang))
		aneis.append(anel)
	for i in pontos.size() - 1:
		for k in 8:
			var j := (k + 1) % 8
			for v in [[i, k], [i + 1, k], [i + 1, j], [i, k], [i + 1, j], [i, j]]:
				var n: Vector3 = aneis[v[0]][v[1]]
				st.set_normal(n)
				st.add_vertex(pontos[v[0]] + n * r)
	var malha := st.commit()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	malha.surface_set_material(0, mat)
	return malha

func cone(cima: float, baixo: float, alt: float, mat: Material) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = cima
	m.bottom_radius = baixo
	m.height = alt
	m.radial_segments = 4
	m.rings = 0
	m.material = mat
	return m

func peca(pai: Node, malha: Mesh, pos: Vector3, sombra := true):
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position = pos
	if not sombra:
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	juntar(pai, no)

func candeeiros():
	var pai := grupo("Postes")
	var ferro := material("2c2153")
	ferro.metallic = 0.3
	ferro.roughness = 0.5
	var vidro := material("ff9a35")
	vidro.emission_enabled = true
	vidro.emission = Color("ff8a1f")
	vidro.emission_energy_multiplier = 1.3

	# Haste com o gancho em arco e o caracol na ponta
	var pontos := [Vector3(0, 0, 0), Vector3(0, 3.3, 0)]
	for i in range(1, 17):
		var a := PI * i / 16.0
		pontos.append(Vector3(-0.38 + cos(a) * 0.38, 3.3 + sin(a) * 0.38, 0))
	pontos.append(Vector3(-0.76, 3.15, 0))
	for i in range(1, 13):
		var a := PI + PI * 1.5 * i / 12.0
		var r := 0.13 - 0.005 * i
		pontos.append(Vector3(-0.76 + r + cos(a) * r, 3.15 + sin(a) * r, 0))
	var haste := tubo(pontos, 0.028, ferro)
	var pe := tubo([Vector3(0, 0, 0), Vector3(0, 0.45, 0)], 0.075, ferro)

	# Lanterna de quatro lados, pendurada no gancho
	var lanterna := Vector3(-0.76, 2.68, 0)
	var vidros := cone(0.24, 0.15, 0.42, vidro)
	var barras := []
	for k in 4:
		var a := TAU * k / 4.0
		var dir := Vector3(sin(a), 0, cos(a))
		barras.append(tubo([dir * 0.152 + Vector3(0, -0.21, 0), dir * 0.243 + Vector3(0, 0.21, 0)], 0.014, ferro))
	var aba := cone(0.27, 0.29, 0.03, ferro)
	var telhado := cone(0.05, 0.27, 0.14, ferro)
	var fundo := cone(0.17, 0.10, 0.05, ferro)
	var ponta := cone(0.07, 0.0, 0.14, ferro)
	var fio := tubo([Vector3(0, 0.38, 0), Vector3(0, 0.52, 0)], 0.015, ferro)

	for i in 7:
		var z := -4.0 - i * 11.0
		var lado := -1.9 if i % 2 == 0 else 1.9
		var x := caminho_x(z) + lado
		var poste := Node3D.new()
		poste.name = "Poste%d" % (i + 1)
		poste.position = Vector3(x, chao(x, z), z)
		# o gancho fica sempre virado para o caminho
		poste.rotation.y = PI if lado < 0 else 0.0
		juntar(pai, poste)
		peca(poste, haste, Vector3.ZERO)
		peca(poste, pe, Vector3.ZERO)
		var caixa := Node3D.new()
		caixa.name = "Lanterna"
		caixa.position = lanterna
		juntar(poste, caixa)
		peca(caixa, vidros, Vector3.ZERO, false)
		for barra in barras:
			peca(caixa, barra, Vector3.ZERO, false)
		peca(caixa, aba, Vector3(0, 0.22, 0), false)
		peca(caixa, telhado, Vector3(0, 0.3, 0), false)
		peca(caixa, fundo, Vector3(0, -0.23, 0), false)
		peca(caixa, ponta, Vector3(0, -0.32, 0), false)
		peca(caixa, fio, Vector3.ZERO, false)
		var luz := OmniLight3D.new()
		luz.light_color = Color("ff9b4a")
		luz.light_energy = 2.5
		luz.omni_range = 8.0
		juntar(caixa, luz)
		colisao(poste, 0.08, 3.0)

func colisao(pai: Node, raio: float, alt: float):
	var corpo := StaticBody3D.new()
	juntar(pai, corpo)
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = raio
	cil.height = alt
	forma.shape = cil
	forma.position.y = alt / 2.0
	juntar(corpo, forma)

# ---------- Árvores, arbustos, relva e rochas ----------
func procurar(pasta: String, lista: Array):
	for f in DirAccess.get_files_at(pasta):
		if f.get_extension().to_lower() in ["glb", "gltf"]:
			lista.append(pasta.path_join(f))
	for d in DirAccess.get_directories_at(pasta):
		procurar(pasta.path_join(d), lista)

func filtrar(todos: Array, sim: Array, nao: Array) -> Array:
	var res := []
	for caminho in todos:
		var nome: String = caminho.get_file().to_lower()
		if sim.any(func(p): return p in nome) and not nao.any(func(p): return p in nome):
			var cena = load(caminho)
			if cena is PackedScene:
				res.append(cena)
	return res

func medidas(no: Node, t: Transform3D, caixas: Array):
	if no is Node3D:
		t = t * no.transform
	if no is MeshInstance3D and no.mesh:
		caixas.append(t * no.mesh.get_aabb())
	for filho in no.get_children():
		medidas(filho, t, caixas)

func espalhar(pai: Node, modelos: Array, quantos: int, perto: float, longe: float, alt_min: float, alt_max: float, solido := false):
	if modelos.is_empty():
		return
	var feitos := 0
	var tentativas := 0
	while feitos < quantos and tentativas < quantos * 20:
		tentativas += 1
		var z := sorte.randf_range(-145.0, 25.0)
		var lado := -1.0 if sorte.randf() < 0.5 else 1.0
		var x := caminho_x(z) + lado * sorte.randf_range(perto, longe)
		var p := Vector2(x, z)
		if p.distance_to(PLANETARIO) < RAIO_CASA + 4.0 or p.length() < 4.0:
			continue
		var modelo: PackedScene = modelos[sorte.randi() % modelos.size()]
		var no: Node3D = modelo.instantiate()
		var caixas := []
		medidas(no, Transform3D.IDENTITY, caixas)
		if caixas.is_empty():
			no.free()
			continue
		var caixa: AABB = caixas[0]
		for c in caixas:
			caixa = caixa.merge(c)
		# ajusta a escala, seja qual for o tamanho original do modelo
		var tamanho: float = maxf(caixa.size.y, maxf(caixa.size.x, caixa.size.z) * 0.6)
		var escala := sorte.randf_range(alt_min, alt_max) / maxf(tamanho, 0.001)
		var suporte := Node3D.new()
		suporte.position = Vector3(x, chao(x, z) - 0.05, z)
		suporte.rotation.y = sorte.randf() * TAU
		juntar(pai, suporte)
		no.scale *= escala
		no.position.y -= caixa.position.y * escala
		juntar(suporte, no)
		raiz.set_editable_instance(no, true)
		sem_metal(no)
		if solido:
			colisao(suporte, 0.3, 2.0)
		feitos += 1

# os modelos vêm "metálicos" e ficam quase pretos: usa cópias foscas
func sem_metal(no: Node):
	if no is MeshInstance3D and no.mesh:
		for i in no.mesh.get_surface_count():
			var original = no.mesh.surface_get_material(i)
			if original is BaseMaterial3D:
				var nome: String = original.resource_name
				if not materiais.has(nome):
					var copia: BaseMaterial3D = original.duplicate()
					copia.metallic = 0.0
					copia.albedo_color = original.albedo_color.darkened(0.2)
					materiais[nome] = copia
				no.set_surface_override_material(i, materiais[nome])
	for filho in no.get_children():
		sem_metal(filho)

func vegetacao():
	var todos := []
	for pasta in PASTAS_MODELOS:
		if DirAccess.dir_exists_absolute(pasta):
			procurar(pasta, todos)
	if todos.is_empty():
		push_warning("Sem modelos em res://nature: fiz só a calçada e os candeeiros.")
		return
	var pai := grupo("Vegetacao")
	var excluir := ["palm", "cactus", "ground", "path", "cliff", "platform", "fall", "flower_red"]
	var arvores := filtrar(todos, ["tree", "pine"], excluir + ["stump", "log", "pineapple"])
	var arbustos := filtrar(todos, ["bush", "shrub", "fern"], excluir)
	var relva := filtrar(todos, ["grass", "flower"], excluir)
	var rochas := filtrar(todos, ["rock"], excluir)
	espalhar(pai, arvores, 220, 6.0, 55.0, 4.0, 7.5, true)
	espalhar(pai, arbustos, 160, 2.3, 16.0, 0.5, 1.1)
	espalhar(pai, relva, 350, 1.6, 14.0, 0.2, 0.45)
	espalhar(pai, rochas, 50, 3.0, 30.0, 0.4, 1.2)
	print("Modelos usados: %d árvores, %d arbustos, %d relva, %d rochas" % [arvores.size(), arbustos.size(), relva.size(), rochas.size()])
