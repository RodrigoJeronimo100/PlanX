@tool
extends EditorScript

# Abre a cena PlanX e corre com File > Run. Pode correr várias vezes.
# Não mexe no terreno. Modelos (.glb ou .gltf) em res://natureza

const PASTAS_MODELOS := ["res://nature", "res://natureza"]
const PLANETARIO := Vector2(0, -100)
const RAIO_CASA := 8.5

var raiz: Node
var terreno
var sorte := RandomNumberGenerator.new()
var troncos := [] # onde há árvores, para não nascer relva lá dentro

func _run():
	decorar(get_scene())

func caminho_x(z: float) -> float:
	if z > 0.0:
		return sin(z * 0.032) * 8.0 * smoothstep(0.0, 50.0, z)
	return sin(z * 0.08) * 5.0 * smoothstep(0.0, 15.0, -z) * (1.0 - smoothstep(60.0, 85.0, -z))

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
	DirAccess.make_dir_recursive_absolute("res://gerado")
	rugosidade()
	repintar()
	preparar_trilhos()
	moldar_terreno()
	prolongar_terreno()
	calcada()
	candeeiros()
	var antiga = raiz.get_node_or_null("Vegetacao")
	if antiga:
		raiz.remove_child(antiga)
		antiga.queue_free()
	arvores()
	relva()
	flores()
	lago()
	arbustos()
	rochas()
	observatorio()
	pirilampos()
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
	guardar(tex_c, "res://terrain/grao_cor.res")
	guardar(tex_n, "res://terrain/grao_normal.res")
	var textura := Terrain3DTextureAsset.new()
	textura.name = "Grao"
	textura.albedo_texture = tex_c
	textura.normal_texture = tex_n
	textura.uv_scale = 0.3
	textura.normal_depth = 1.0
	terreno.assets.set_texture_asset(0, textura)
	guardar(terreno.assets, "res://terrain/assets.tres")

# ---------- Pedra slate ----------
# grava num ficheiro à parte, para a cena ficar leve
func guardar(recurso: Resource, nome: String) -> Resource:
	var caminho := nome if nome.begins_with("res://") else "res://gerado/%s.res" % nome
	var opcoes := ResourceSaver.FLAG_COMPRESS if caminho.ends_with(".res") else ResourceSaver.FLAG_NONE
	ResourceSaver.save(recurso, caminho, opcoes)
	recurso.take_over_path(caminho)
	return recurso

# lajes em filas, com juntas escuras (ou rocha lisa, se filas = 0)
func slate(nome: String, filas: int, tom: String) -> StandardMaterial3D:
	var lado := 512
	var ruido := FastNoiseLite.new()
	ruido.seed = 31
	ruido.frequency = 0.02
	var grao := ruido.get_seamless_image(lado, lado)
	var cor := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var relevo := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var cortes := []
	var brilhos := []
	for f in maxi(filas, 1):
		var x := 0
		var linha := []
		var tons := []
		while x < lado - 90:
			linha.append(x)
			tons.append(sorte.randf_range(0.7, 1.0))
			x += sorte.randi_range(100, 200)
		cortes.append(linha)
		brilhos.append(tons)
	for y in lado:
		for x in lado:
			var v: float = grao.get_pixel(x, y).r
			var luz := 0.6 + v * 0.45
			var alto := v
			if filas > 0:
				var alt_fila := float(lado) / filas
				var ondulado := fposmod(y + (v - 0.5) * 22.0, lado)
				var f := int(ondulado / alt_fila)
				var px := fposmod(x + (v - 0.5) * 18.0 + f * 67.0, lado)
				var linha: Array = cortes[f]
				var i := linha.size() - 1
				while i > 0 and linha[i] > px:
					i -= 1
				var fim: float = linha[i + 1] if i + 1 < linha.size() else float(lado)
				var borda := minf(minf(px - linha[i], fim - px), minf(fmod(ondulado, alt_fila), alt_fila - fmod(ondulado, alt_fila)))
				var junta := smoothstep(2.0, 9.0, borda)
				luz = lerpf(0.3, luz * brilhos[f][i] * 1.15, junta)
				alto = junta * 0.8 + v * 0.3
			cor.set_pixel(x, y, Color(luz, luz, luz, 1))
			relevo.set_pixel(x, y, Color(alto, alto, alto, 1))
	relevo.bump_map_to_normal_map(2.5)
	cor.generate_mipmaps()
	relevo.generate_mipmaps()
	var m := material(tom)
	m.albedo_texture = guardar(ImageTexture.create_from_image(cor), nome + "_cor")
	m.normal_enabled = true
	m.normal_texture = guardar(ImageTexture.create_from_image(relevo), nome + "_normal")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# ---------- Blocos de pedra arredondados ----------
func pedra_redonda(tam: Vector3, mat: Material, semente: int) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 1.3
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	esfera.radial_segments = 24
	esfera.rings = 14
	var dados := esfera.get_mesh_arrays()
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in dados[Mesh.ARRAY_INDEX]:
		var p: Vector3 = pontos[i]
		# de esfera para bloco de cantos gastos
		var q := Vector3(signf(p.x) * pow(absf(p.x), 0.35), signf(p.y) * pow(absf(p.y), 0.35), signf(p.z) * pow(absf(p.z), 0.35))
		q *= 1.0 + ruido.get_noise_3dv(q) * 0.12
		st.add_vertex((q * tam * 0.5).snapped(Vector3.ONE * 0.001))
	st.index()
	st.generate_normals()
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func pedra_sem_esticar(nome: String, tom: String) -> StandardMaterial3D:
	var m := slate(nome, 0, tom)
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.8
	return m

# ---------- Caminho de lajes com mureta ----------
func altura_caminho(z: float) -> float:
	var h := -100.0
	for dz in [-0.8, 0.0, 0.8]:
		var soma := -100.0
		for dx in [-1.4, -0.7, 0.0, 0.7, 1.4]:
			soma = maxf(soma, chao(caminho_x(z + dz) + dx, z + dz))
		h = soma if h < -99.0 else (h + soma) * 0.5
	return h + 0.05 + 0.18 * smoothstep(PLANETARIO.y + 9.5, PLANETARIO.y + 8.0, z)

func lado_do_caminho(z: float) -> Vector2:
	var frente := Vector2(caminho_x(z - 0.1) - caminho_x(z + 0.1), -0.2).normalized()
	return Vector2(-frente.y, frente.x)

func calcada():
	var pai := grupo("Caminho")
	var lajes := material("231c30")
	lajes.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perfil := [[-1.25, -0.4], [-1.2, 0.0], [-0.6, 0.0], [0.0, 0.0], [0.6, 0.0], [1.2, 0.0], [1.25, -0.4]]
	var z := FIM_ESTRADA
	var fim := PLANETARIO.y + 7.1
	var antes := []
	var andado := 0.0
	while z >= fim - 0.01:
		var lado := lado_do_caminho(z)
		var h := altura_caminho(z)
		var agora := []
		for p in perfil:
			agora.append([Vector3(caminho_x(z) + lado.x * p[0], h + p[1], z + lado.y * p[0]), Vector2(p[0] / 2.4, andado / 2.4)])
		if not antes.is_empty():
			for i in perfil.size() - 1:
				for v in [antes[i], agora[i], agora[i + 1], antes[i], agora[i + 1], antes[i + 1]]:
					st.set_uv(v[1])
					st.add_vertex(v[0])
		antes = agora
		andado += 0.3
		z -= 0.3
	st.generate_normals()
	st.generate_tangents()
	var malha := st.commit()
	malha.surface_set_material(0, lajes)
	var no := MeshInstance3D.new()
	no.name = "Lajes"
	no.mesh = guardar(malha, "caminho")
	juntar(pai, no)

	lajes_soltas(pai)

	# mureta baixa dos dois lados, bloco a bloco, a acompanhar as curvas
	var pedra := pedra_pintada("musgo", "6a6284", "2f6358", 0.02, 0.7, 44)
	pedra.vertex_color_use_as_albedo = false
	var listas := [[], [], []]
	for d: float in [-1.36, 1.36]:
		var s := 0.0
		var ultimo := Vector2(caminho_x(FIM_ESTRADA) + d, FIM_ESTRADA)
		var pz := FIM_ESTRADA
		while pz > PLANETARIO.y + 8.2:
			pz -= 0.02
			var aqui := Vector2(caminho_x(pz), pz) + lado_do_caminho(pz) * d
			s += aqui.distance_to(ultimo)
			if s >= 0.56:
				var meio := (aqui + ultimo) * 0.5
				var frente := Vector2(caminho_x(pz - 0.3) - caminho_x(pz + 0.3), -0.6)
				var base := Basis(Vector3.UP, atan2(frente.x, frente.y) + sorte.randf_range(-0.04, 0.04))
				base = base.scaled_local(Vector3(1, sorte.randf_range(0.85, 1.15), 1))
				var meio_z := pz + 0.28
				listas[0 if sorte.randf() < 0.18 else 1 + sorte.randi() % 2].append(Transform3D(base, Vector3(meio.x, altura_caminho(meio_z) - 0.02, meio_z + lado_do_caminho(meio_z).y * d)))
				s = 0.0
				ultimo = aqui
			elif s == 0.0:
				ultimo = aqui
			else:
				s -= aqui.distance_to(ultimo)
	var pilarete := guardar(pedra_redonda(Vector3(0.5, 0.74, 0.62), pedra_pintada("pilar", "746a90", "524870", 0.05, 0.6, 49), 63), "pilarete")
	for d: float in [-1.56, 1.56]:
		var remate := MeshInstance3D.new()
		remate.name = "Pilarete"
		remate.mesh = pilarete
		remate.position = Vector3(d, altura_caminho(PLANETARIO.y + 7.6) + 0.1, PLANETARIO.y + 7.6)
		juntar(pai, remate)
	var lisas := [pedra, pedra_pintada("mureta_granito", "716a8e", "4e4870", 0.07, 0.4, 47), pedra_pintada("mureta_xisto", "5b5a7e", "40385c", 0.02, 1.0, 48)]
	lisas[1].vertex_color_use_as_albedo = false
	lisas[2].vertex_color_use_as_albedo = false
	for f in 3:
		var varias := MultiMesh.new()
		varias.transform_format = MultiMesh.TRANSFORM_3D
		varias.mesh = guardar(pedra_redonda(Vector3(0.3, 0.38, 0.55), lisas[f], 60 + f), "mureta_%d" % f)
		varias.instance_count = listas[f].size()
		for i in listas[f].size():
			varias.set_instance_transform(i, listas[f][i])
		var blocos := MultiMeshInstance3D.new()
		blocos.name = "Mureta%d" % (f + 1)
		blocos.multimesh = guardar(varias, "mureta_blocos_%d" % f)
		juntar(pai, blocos)

# ---------- Rochas espalhadas ----------
func rochedo(mat: Material, semente: int, tipo: int) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = [0.9, 0.7, 1.2, 1.5][tipo]
	# bojuda, em pé, laje deitada ou angulosa
	var estica: Vector3 = [Vector3(1, 0.75, 1), Vector3(0.65, 1.5, 0.7), Vector3(1.35, 0.4, 1.0), Vector3(1.05, 0.85, 0.75)][tipo]
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	esfera.radial_segments = 9 if tipo == 3 else 28
	esfera.rings = 5 if tipo == 3 else 18
	var dados := esfera.get_mesh_arrays()
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if tipo == 3 else 0)
	for i in dados[Mesh.ARRAY_INDEX]:
		var p: Vector3 = pontos[i]
		p *= 1.0 + ruido.get_noise_3dv(p) * 0.85 + ruido.get_noise_3dv(p * 3.0) * 0.2
		p *= estica
		p.y = maxf(p.y, -0.4)
		st.add_vertex(p.snapped(Vector3.ONE * 0.001))
	if tipo != 3:
		st.index()
	st.generate_normals()
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func rochas():
	var pai := grupo("Rochas")
	var mats := [
		pedra_pintada("rocha_granito", "655f85", "45406a", 0.08, 0.5, 401),
		pedra_pintada("rocha_musgo", "5c5878", "27584c", 0.01, 0.6, 411),
		pedra_pintada("rocha_ardosia", "4a5478", "2e3456", 0.02, 1.0, 421)]
	for m in mats:
		m.vertex_color_use_as_albedo = false
		m.uv1_scale = Vector3.ONE * 0.5
	var modelos := []
	for i in 10:
		modelos.append(guardar(rochedo(mats[i % 3], 40 + i, i % 4), "rocha_%d" % i))
	var total := 0
	for monte in 340:
		var z := sorte.randf_range(-200.0, 530.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(3.5, 75.0)
		var grande := sorte.randf_range(0.25, 1.6)
		# uma pedra maior com algumas pequenas à volta
		for i in sorte.randi_range(1, 4):
			var tam := grande if i == 0 else grande * sorte.randf_range(0.2, 0.45)
			var px := x + (0.0 if i == 0 else sorte.randf_range(-1.6, 1.6) * grande)
			var pz := z + (0.0 if i == 0 else sorte.randf_range(-1.6, 1.6) * grande)
			if not sitio_livre(px, pz, 2.0 + tam * 1.3) or Vector2(px, pz).length() < 4.0 or Vector2(px, pz).distance_to(PLANETARIO) < RAIO_CASA + 4.0:
				continue
			if troncos.any(func(a): return a.distance_to(Vector2(px, pz)) < tam * 1.5 + 1.6):
				continue
			total += 1
			var no := MeshInstance3D.new()
			no.name = "Rocha%d" % total
			no.mesh = modelos[sorte.randi() % modelos.size()]
			no.position = Vector3(px, chao(px, pz) + tam * 0.1, pz)
			no.rotation = Vector3(sorte.randf_range(-0.15, 0.15), sorte.randf() * TAU, sorte.randf_range(-0.15, 0.15))
			no.scale = Vector3.ONE * tam
			juntar(pai, no)
			if tam > 0.6:
				colisao(no, 0.85, 1.6)

# ---------- Observatório ----------
func forma(pai: Node, malha: Mesh, mat: Material, pos: Vector3, nome := "") -> MeshInstance3D:
	var no := MeshInstance3D.new()
	if nome != "":
		no.name = nome
	no.mesh = malha
	no.material_override = mat
	no.position = pos
	juntar(pai, no)
	return no

func cilindro(cima: float, baixo: float, alt: float, lados := 32) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = cima
	m.bottom_radius = baixo
	m.height = alt
	m.radial_segments = lados
	return m

func brilhante(cor: String, forca: float) -> StandardMaterial3D:
	var m := material(cor)
	m.emission_enabled = true
	m.emission = Color(cor)
	m.emission_energy_multiplier = forca
	return m

func candeia(pai: Node, pos: Vector3, forca: float, alcance: float):
	var luz := OmniLight3D.new()
	luz.position = pos
	luz.light_color = Color("ffa552")
	luz.light_energy = forca
	luz.omni_range = alcance
	juntar(pai, luz)

func observatorio():
	var casa := grupo("Planetario")
	casa.position = Vector3(PLANETARIO.x, chao(PLANETARIO.x, PLANETARIO.y), PLANETARIO.y)
	var pedra := slate("parede", 8, "6a618a")
	var blocos_mat := pedra_pintada("cantaria", "8a7890", "5e4762", 0.03, 1.0, 21)
	var telha := slate("telha", 6, "4a4372")
	telha.uv1_scale = Vector3(14, 4, 1)
	var metal := material("6f5a72")
	metal.metallic = 0.5
	metal.roughness = 0.45
	var latao := material("a8794f")
	latao.metallic = 0.6
	latao.roughness = 0.35
	var madeira := madeira_escura("vigas", "4d2c28")
	madeira.uv1_triplanar = true
	madeira.uv1_scale = Vector3.ONE * 1.2
	var janela := brilhante("ff9a35", 1.4)
	var vidro := brilhante("8fa8ff", 0.6)

	forma(casa, cilindro(7.35, 7.5, 0.9), blocos_mat, Vector3(0, -0.23, 0))
	forma(casa, guardar(parede_curva(7.0, -0.6, 5.0, pedra), "parede_curva"), pedra, Vector3.ZERO)
	# rodapé de pedras a toda a volta, menos na porta
	var rodape := guardar(pedra_redonda(Vector3(1.12, 0.75, 0.5), blocos_mat, 90), "rodape")
	for i in 40:
		var a := TAU * i / 40.0
		if absf(wrapf(a, -PI, PI)) > 0.28:
			var b := forma(casa, rodape, blocos_mat, Vector3(sin(a), 0, cos(a)) * 7.08 + Vector3(0, 0.25, 0))
			b.rotation.y = a
	forma(casa, cilindro(7.4, 7.4, 0.35), metal, Vector3(0, 5.1, 0))
	colisao(casa, 7.2, 5.0)

	cupula_de_vidro(casa, latao, metal)
	forma(casa, cilindro(2.5, 2.7, 0.5), latao, Vector3(0, 9.7, 0))

	# pilares e janelas redondas
	for i in 10:
		var a := TAU * i / 10.0 + PI / 10.0
		var pilar := BoxMesh.new()
		pilar.size = Vector3(0.45, 4.8, 0.45)
		forma(casa, pilar, madeira, Vector3(sin(a), 0, cos(a)) * 7.12 + Vector3(0, 2.6, 0)).rotation.y = a
		if i != 0:
			janela_detalhada(casa, TAU * i / 10.0, blocos_mat, latao, madeira)
	relevo_observatorio(casa)
	enfeites(casa, blocos_mat, madeira, latao)
	entrada(casa)

	porta_de_madeira(casa, blocos_mat)
	candeia(casa, Vector3(0, 4.4, 8.2), 2.0, 7.0)

	telescopio(casa, latao, metal)
	# escoras até ao chão
	for z in [-2.6, 3.0]:
		forma(casa, tubo([Vector3(10.6, 0, z), Vector3(8.6, 9.2, z * 0.3 + 0.5)], 0.16, madeira), madeira, Vector3.ZERO)
	candeia(casa, Vector3(9.0, 2.0, 2.0), 1.2, 9.0)

# ---------- Arbustos ----------
func arbustos():
	var pai := grupo("Arbustos")
	var shader := Shader.new()
	shader.code = SHADER_FOLHAS
	var folhagem := ShaderMaterial.new()
	folhagem.shader = shader
	folhagem.set_shader_parameter("folhas", textura_folhas())
	var cores := [Color("34867a"), Color("6557a6"), Color("40739a")]
	var modelos := []
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		copa(st, Vector3(0, 0.3, 0), 0.65, cores[i])
		copa(st, Vector3(0.45, 0.15, 0.2), 0.45, cores[i])
		var malha := st.commit()
		malha.surface_set_material(0, folhagem)
		modelos.append(guardar(malha, "arbusto_%d" % i))
	var total := 0
	while total < 850:
		var z := sorte.randf_range(-190.0, 530.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(2.6, 55.0)
		if not sitio_livre(x, z, 2.5) or Vector2(x, z).length() < 4.0:
			continue
		if troncos.any(func(a): return a.distance_to(Vector2(x, z)) < 1.6):
			continue
		total += 1
		var no := MeshInstance3D.new()
		no.name = "Arbusto%d" % total
		no.mesh = modelos[sorte.randi() % 3]
		no.position = Vector3(x, chao(x, z), z)
		no.rotation.y = sorte.randf() * TAU
		no.scale = Vector3.ONE * sorte.randf_range(0.6, 1.3)
		no.visibility_range_end = 120.0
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
	var pontos := [Vector3(0, 0, 0), Vector3(0, 4.5, 0)]
	for i in range(1, 17):
		var a := PI * i / 16.0
		pontos.append(Vector3(-0.38 + cos(a) * 0.38, 4.5 + sin(a) * 0.38, 0))
	pontos.append(Vector3(-0.76, 4.35, 0))
	for i in range(1, 13):
		var a := PI + PI * 1.5 * i / 12.0
		var r := 0.13 - 0.005 * i
		pontos.append(Vector3(-0.76 + r + cos(a) * r, 4.35 + sin(a) * r, 0))
	var haste := tubo(pontos, 0.028, ferro)
	var pe := tubo([Vector3(0, 0, 0), Vector3(0, 0.7, 0)], 0.085, ferro)

	# Lanterna de quatro lados, pendurada no gancho
	var lanterna := Vector3(-0.76, 3.88, 0)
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

	for i in 40:
		var z := -4.0 - i * 11.0 if i < 7 else 12.0 + (i - 7) * 15.5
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
		luz.light_energy = 3.2
		luz.omni_range = 10.0
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 55.0
		luz.distance_fade_length = 20.0
		juntar(caixa, luz)
		colisao(poste, 0.08, 4.0)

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

# ---------- Sítios livres ----------
func sitio_livre(x: float, z: float, margem: float) -> bool:
	if dentro_do_lago(x, z, minf(margem, 5.0)):
		return false
	if longe_do_trilho(x, z) < minf(margem - 0.6, 3.0):
		return false
	return absf(x - caminho_x(z)) > margem and Vector2(x, z).distance_to(PLANETARIO) > RAIO_CASA + 1.0

# ---------- Relva alta que ondula ----------
const SHADER_RELVA := """
shader_type spatial;
render_mode cull_disabled;
varying float altura;
void vertex() {
	altura = UV.y;
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float vento = sin(TIME * 1.6 + mundo.x * 0.7 + mundo.z * 0.5);
	VERTEX.x += vento * 0.09 * altura * altura;
	VERTEX.z += cos(TIME * 1.1 + mundo.x * 0.4) * 0.05 * altura * altura;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 base = vec3(0.012, 0.035, 0.045);
	ALBEDO = mix(base, COLOR.rgb, altura);
	EMISSION = COLOR.rgb * pow(altura, 4.0) * 0.06;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

func tufo(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var pe := Vector3(sorte.randf_range(-0.16, 0.16), 0, sorte.randf_range(-0.16, 0.16))
		var lado := Vector3(1, 0, 0).rotated(Vector3.UP, sorte.randf() * TAU) * 0.022
		var alt := sorte.randf_range(0.22, 0.46)
		var tomba := Vector3(sorte.randf_range(-0.12, 0.12), 0, sorte.randf_range(-0.12, 0.12))
		var meio := pe + Vector3(0, alt * 0.6, 0) + tomba * 0.35
		var ponta := pe + Vector3(0, alt, 0) + tomba
		for v in [[pe - lado, 0.0], [pe + lado, 0.0], [meio + lado * 0.6, 0.6], [pe - lado, 0.0], [meio + lado * 0.6, 0.6], [meio - lado * 0.6, 0.6], [meio - lado * 0.6, 0.6], [meio + lado * 0.6, 0.6], [ponta, 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func relva():
	var pai := grupo("Relva")
	var shader := Shader.new()
	shader.code = SHADER_RELVA
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var malha := tufo(mat)
	guardar(malha, "res://gerado/tufo.res")
	var tons := [Color("2f7d78"), Color("3f8f7a"), Color("456a9c"), Color("6a5f9e")]
	var manchas := FastNoiseLite.new()
	manchas.seed = 21
	manchas.frequency = 0.07

	# dividida em quadrados, para o Godot só desenhar o que está perto
	var quadrados := {}
	var ao_longo := amostras_lago + amostras_flores
	for i in 190000:
		var z := sorte.randf_range(-150.0, 20.0)
		var x := caminho_x(z) + sorte.randf_range(-32.0, 32.0)
		if i >= 58000:
			z = sorte.randf_range(-170.0, 530.0)
			x = caminho_x(z) + sorte.randf_range(-42.0, 42.0)
		elif i >= 42000:
			var p: Vector2 = ao_longo[sorte.randi() % ao_longo.size()]
			if i >= 55000:
				p = margem_em(sorte.randf() * TAU, sorte.randf_range(1.0, 14.0))
			x = p.x + sorte.randf_range(-9.0, 9.0)
			z = p.y + sorte.randf_range(-9.0, 9.0)
		if not sitio_livre(x, z, 1.75):
			continue
		if longe_do_trilho(x, z) < 1.4 and sorte.randf() < 0.9:
			continue
		if troncos.any(func(t): return absf(t.x - x) < 1.1 and absf(t.y - z) < 1.1):
			continue
		var tom := clampf(manchas.get_noise_2d(x, z) * 1.6 + 0.5, 0.0, 0.999)
		var esc := sorte.randf_range(0.7, 1.3) * (0.7 + tom * 0.6)
		if absf(x - caminho_x(z)) < 2.2:
			esc *= 0.6
		var t := Transform3D(Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3(1, esc, 1)), Vector3(x, chao(x, z) - 0.02, z))
		var chave := Vector2i(floori(x / 24.0), floori(z / 24.0))
		if not quadrados.has(chave):
			quadrados[chave] = []
		quadrados[chave].append([t, tons[int(tom * tons.size())]])

	var n := 0
	for chave in quadrados:
		var lista: Array = quadrados[chave]
		var centro := Vector3((chave.x + 0.5) * 24.0, 0, (chave.y + 0.5) * 24.0)
		var varias := MultiMesh.new()
		varias.transform_format = MultiMesh.TRANSFORM_3D
		varias.use_colors = true
		varias.mesh = malha
		varias.instance_count = lista.size()
		for i in lista.size():
			var t: Transform3D = lista[i][0]
			t.origin -= centro
			varias.set_instance_transform(i, t)
			varias.set_instance_color(i, lista[i][1])
		guardar(varias, "res://gerado/relva_%d.res" % n)
		var no := MultiMeshInstance3D.new()
		no.name = "Relva%d" % n
		no.position = centro
		no.multimesh = varias
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.visibility_range_end = 75.0
		juntar(pai, no)
		n += 1

# ---------- Árvores com copas cheias de folhas ----------
var folhas_feitas: ImageTexture

func textura_folhas() -> ImageTexture:
	if folhas_feitas:
		return folhas_feitas
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.6, 0.6, 0))
	for i in 46:
		var c := Vector2.from_angle(sorte.randf() * TAU) * sqrt(sorte.randf()) * 50.0 + Vector2(64, 64)
		var eixo := Vector2.from_angle(sorte.randf() * TAU)
		var tom := sorte.randf_range(0.6, 1.0)
		for y in range(-12, 13):
			for x in range(-12, 13):
				var q := Vector2(x, y)
				if pow(q.dot(eixo) / 11.0, 2) + pow(q.dot(eixo.orthogonal()) / 5.0, 2) <= 1.0:
					var px := int(c.x) + x
					var py := int(c.y) + y
					if px >= 0 and px < 128 and py >= 0 and py < 128:
						img.set_pixel(px, py, Color(tom, tom, tom, 1))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	guardar(tex, "res://gerado/folhas.res")
	folhas_feitas = tex
	return tex

func textura_casca() -> ImageTexture:
	var ruido := FastNoiseLite.new()
	ruido.seed = 9
	ruido.frequency = 0.08
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var v := 0.65 + ruido.get_noise_2d(x * 3.0, y * 0.35) * 0.55
			img.set_pixel(x, y, Color(v, v, v, 1))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	guardar(tex, "res://gerado/casca.res")
	return tex

const SHADER_FOLHAS := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D folhas : source_color, filter_linear_mipmap;
void vertex() {
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.2 + mundo.y * 1.3 + mundo.x) * 0.04;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec4 t = texture(folhas, UV);
	ALBEDO = COLOR.rgb * t.rgb;
	EMISSION = ALBEDO * 0.07;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

func ramo(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float):
	var dir := (b - a).normalized()
	var u := dir.cross(Vector3.BACK).normalized()
	var v := dir.cross(u)
	for k in 9:
		var a0 := TAU * k / 9.0
		var a1 := TAU * (k + 1) / 9.0
		var n0 := u * cos(a0) + v * sin(a0)
		var n1 := u * cos(a1) + v * sin(a1)
		for p in [[a, n0, ra, k, 0.0], [b, n0, rb, k, 1.0], [b, n1, rb, k + 1, 1.0], [a, n0, ra, k, 0.0], [b, n1, rb, k + 1, 1.0], [a, n1, ra, k + 1, 0.0]]:
			st.set_normal(p[1])
			st.set_uv(Vector2(p[3] / 9.0 * 2.0, p[4] * 2.0))
			st.add_vertex(p[0] + p[1] * p[2])

func copa(st: SurfaceTool, centro: Vector3, raio: float, cor: Color):
	for i in int(raio * 180):
		var dir := Vector3(sorte.randfn(), sorte.randfn(), sorte.randfn()).normalized()
		var p := centro + dir * raio * sorte.randf_range(0.05, 1.0) * Vector3(1, 0.8, 1)
		var frente := (dir + Vector3(sorte.randfn(), sorte.randfn(), sorte.randfn()) * 0.5).normalized()
		var u := frente.cross(Vector3.UP).normalized().rotated(frente, sorte.randf() * TAU)
		var v := frente.cross(u)
		var meio := sorte.randf_range(0.2, 0.32)
		# mais escuro em baixo, mais claro em cima
		var tom := cor.darkened(clampf(0.35 - dir.y * 0.35, 0.0, 0.6))
		for canto in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			st.set_normal((dir + Vector3.UP * 0.4).normalized())
			st.set_color(tom)
			st.set_uv(Vector2(canto[0], canto[1]) * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(p + (u * canto[0] + v * canto[1]) * meio)

func arvore(cor: Color, casca: Material, folhagem: Material) -> ArrayMesh:
	var tronco := SurfaceTool.new()
	tronco.begin(Mesh.PRIMITIVE_TRIANGLES)
	var folhas := SurfaceTool.new()
	folhas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alto := sorte.randf_range(1.2, 2.3)
	var grossa := sorte.randf_range(0.75, 1.3)
	var meio := Vector3(sorte.randf_range(-0.45, 0.45), alto, sorte.randf_range(-0.45, 0.45))
	var topo := meio + Vector3(sorte.randf_range(-0.55, 0.55), sorte.randf_range(1.2, 2.1), sorte.randf_range(-0.55, 0.55))
	ramo(tronco, Vector3(0, -0.9, 0), Vector3(0, 0.35, 0), 0.46 * grossa, 0.25 * grossa)
	# raízes: número, comprimento e grossura ao acaso
	var raizes := sorte.randi_range(3, 8)
	for i in raizes:
		var r := TAU * i / raizes + sorte.randf_range(-0.5, 0.5)
		var longe := sorte.randf_range(0.45, 1.35)
		var joelho := Vector3(cos(r) * longe * 0.55, sorte.randf_range(0.0, 0.22), sin(r) * longe * 0.55)
		var espessa := sorte.randf_range(0.09, 0.2) * grossa
		ramo(tronco, Vector3(0, sorte.randf_range(0.25, 0.75), 0), joelho, espessa, espessa * 0.65)
		var virar := r + sorte.randf_range(-0.7, 0.7)
		ramo(tronco, joelho, joelho + Vector3(cos(virar) * longe * 0.6, -0.4, sin(virar) * longe * 0.6), espessa * 0.65, 0.03)
	ramo(tronco, Vector3(0, 0.35, 0), meio, 0.25 * grossa, 0.18 * grossa)
	ramo(tronco, meio, topo, 0.18 * grossa, 0.08)
	copa(folhas, topo + Vector3(0, 0.5, 0), sorte.randf_range(1.0, 1.7), cor)
	# massa central que liga os ramos à copa
	copa(folhas, meio.lerp(topo, 0.75), 0.9, cor)
	var ramos := sorte.randi_range(4, 6)
	for i in ramos:
		var ang := TAU * i / ramos + sorte.randf_range(-0.6, 0.6)
		var saida := meio.lerp(topo, sorte.randf_range(0.0, 0.75))
		var comp := sorte.randf_range(0.8, 1.9)
		var ponta := saida + Vector3(cos(ang) * comp, sorte.randf_range(0.2, 1.2), sin(ang) * comp)
		ramo(tronco, saida, ponta, 0.11 * grossa, 0.045)
		ramo(tronco, ponta, ponta + Vector3(0, 0.4, 0), 0.045, 0.02)
		copa(folhas, ponta + Vector3(0, 0.2, 0), sorte.randf_range(0.75, 1.15), cor)
		copa(folhas, ponta.lerp(meio.lerp(topo, 0.75), 0.5) + Vector3(0, 0.15, 0), 0.65, cor)
	var malha := tronco.commit()
	folhas.commit(malha)
	malha.surface_set_material(0, casca)
	malha.surface_set_material(1, folhagem)
	return malha

func arvores():
	var pai := grupo("Arvores")
	var casca := material("5a3f52")
	casca.albedo_texture = textura_casca()
	var shader := Shader.new()
	shader.code = SHADER_FOLHAS
	var folhagem := ShaderMaterial.new()
	folhagem.shader = shader
	folhagem.set_shader_parameter("folhas", textura_folhas())
	var modelos := []
	var cores := [Color("2f8078"), Color("5b4f9c"), Color("366a8c"), Color("8a5a93")]
	for i in 10:
		var malha := arvore(cores[i % cores.size()], casca, folhagem)
		guardar(malha, "res://gerado/arvore_%d.res" % i)
		modelos.append(malha)

	troncos.clear()
	var postas := []
	var tentativas := 0
	var junto := amostras_lago + amostras_flores
	while postas.size() < 850 and tentativas < 30000:
		tentativas += 1
		var z := sorte.randf_range(-140.0, 25.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(6.0, 45.0)
		if postas.size() >= 120:
			var s: Vector2 = junto[sorte.randi() % junto.size()]
			x = s.x + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(3.0, 22.0)
			z = s.y + sorte.randf_range(-14.0, 14.0)
		if postas.size() >= 240:
			z = sorte.randf_range(-220.0, 540.0)
			x = caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(6.0, 95.0)
		if longe_do_trilho(x, z) < 5.0:
			continue
		var p := Vector2(x, z)
		if not sitio_livre(x, z, 5.5) or p.distance_to(PLANETARIO) < RAIO_CASA + 9.0 or (absf(x - caminho_x(z)) < 11.0 and z < -68.0 and z > PLANETARIO.y) or p.length() < 7.0:
			continue
		if postas.any(func(o): return p.distance_to(o) < 4.5):
			continue
		postas.append(p)
		troncos.append(p)
		var no := MeshInstance3D.new()
		no.name = "Arvore%d" % postas.size()
		no.mesh = modelos[sorte.randi() % modelos.size()]
		no.position = Vector3(x, chao(x, z), z)
		no.rotation.y = sorte.randf() * TAU
		no.scale = Vector3.ONE * sorte.randf_range(0.9, 1.5)
		no.visibility_range_end = 190.0
		juntar(pai, no)
		colisao(no, 0.3, 2.5)

# ---------- Pirilampos ----------
func pirilampos():
	var no := grupo("Pirilampos")
	no.set_script(load("res://pirilampos.gd"))

# ---------- Terra por baixo do caminho ----------
func repintar():
	var relva_cor := Color("2f4a3c")
	var terra := Color("5a4650")
	for z in range(-96, -54):
		for x in range(-12, 13):
			var cor := relva_cor.lerp(terra, 1.0 - smoothstep(1.5, 3.0, absf(x - caminho_x(z))))
			cor.a = 0.5
			terreno.data.set_color(Vector3(x, 0, z), cor)
	terreno.data.update_maps()
	terreno.data.save_directory(terreno.data_directory)

# ---------- Parede, porta e madeira ----------
func parede_curva(raio: float, baixo: float, topo: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 72:
		var q := []
		for k: int in [i, i + 1]:
			var a := TAU * k / 72.0
			for y in [baixo, topo]:
				q.append([Vector3(sin(a), 0, cos(a)), y, a * raio / 2.6])
		for j in [0, 1, 3, 0, 3, 2]:
			var v: Array = q[j]
			st.set_normal(v[0])
			st.set_uv(Vector2(v[2], -v[1] / 2.6))
			st.add_vertex(v[0] * raio + Vector3(0, v[1], 0))
	st.generate_tangents()
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

# tábuas com veios e nós
func madeira_escura(nome: String, tom: String) -> StandardMaterial3D:
	var lado := 512
	var ruido := FastNoiseLite.new()
	ruido.seed = 77
	ruido.frequency = 0.01
	var nos := []
	for i in 9:
		nos.append(Vector2(sorte.randf() * lado, sorte.randf() * lado))
	var cor := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var relevo := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var largura := lado / 6.0
	for y in lado:
		for x in lado:
			var tabua := int(x / largura)
			var torce := ruido.get_noise_2d(x * 2.0 + tabua * 300.0, y * 0.5) * 18.0
			var perto_do_no := 0.0
			for n in nos:
				var d := Vector2((x - n.x) * 2.5, y - n.y).length()
				if d < 60.0:
					torce += (60.0 - d) * 0.25
					perto_do_no = maxf(perto_do_no, smoothstep(22.0, 6.0, d))
			var veio := pow(sin((x + torce) * 0.33) * 0.5 + 0.5, 3.0)
			var fibra := ruido.get_noise_2d(x * 40.0, y * 1.5) * 0.12
			var luz := 0.72 + fibra - veio * 0.28 - perto_do_no * 0.35 + (tabua % 3) * 0.07
			var borda := minf(fmod(x, largura), largura - fmod(x, largura))
			var junta := smoothstep(1.0, 5.0, borda)
			luz = lerpf(0.18, luz, junta)
			var alto := junta * 0.75 + veio * 0.15 + fibra
			cor.set_pixel(x, y, Color(luz, luz, luz, 1))
			relevo.set_pixel(x, y, Color(alto, alto, alto, 1))
	relevo.bump_map_to_normal_map(3.0)
	cor.generate_mipmaps()
	relevo.generate_mipmaps()
	var m := material(tom)
	m.albedo_texture = guardar(ImageTexture.create_from_image(cor), nome + "_cor")
	m.normal_enabled = true
	m.normal_texture = guardar(ImageTexture.create_from_image(relevo), nome + "_normal")
	m.roughness = 0.7
	return m

# peça maciça com topo em arco (sem frestas)
func peca_em_arco(meia: float, alto: float, arco: float, esp: float, mat: Material) -> ArrayMesh:
	var contorno := [Vector2(-meia, 0), Vector2(meia, 0)]
	for i in 25:
		var a := PI * i / 24.0
		contorno.append(Vector2(cos(a) * meia, alto + sin(a) * arco))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var centro := Vector2(0, alto * 0.6)
	var total := alto + arco
	var ponto := func(p: Vector2, z: float):
		st.set_uv(Vector2(p.x / (meia * 2.0) + 0.5, -p.y / total))
		st.add_vertex(Vector3(p.x, p.y, z))
	for i in contorno.size():
		var a: Vector2 = contorno[i]
		var b: Vector2 = contorno[(i + 1) % contorno.size()]
		ponto.call(centro, esp / 2.0)
		ponto.call(b, esp / 2.0)
		ponto.call(a, esp / 2.0)
		ponto.call(centro, -esp / 2.0)
		ponto.call(a, -esp / 2.0)
		ponto.call(b, -esp / 2.0)
		for v in [[a, esp], [b, esp], [b, -esp], [a, esp], [b, -esp], [a, -esp]]:
			ponto.call(v[0], v[1] / 2.0)
	st.generate_normals()
	st.generate_tangents()
	var malha := st.commit()
	if mat is BaseMaterial3D:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	malha.surface_set_material(0, mat)
	return malha

func caixa(pai: Node, tam: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = tam
	return forma(pai, m, mat, pos)

func bola(pai: Node, raio: float, mat: Material, pos: Vector3):
	var m := SphereMesh.new()
	m.radius = raio
	m.height = raio * 2.0
	forma(pai, m, mat, pos)

func porta_de_madeira(casa: Node3D, pedra: Material):
	var madeira := madeira_velha()
	var latao := material("b08a4a")
	latao.metallic = 0.7
	latao.roughness = 0.35
	var ferro := material("34303f")
	ferro.metallic = 0.75
	ferro.roughness = 0.4

	# ombreiras em blocos e arco de aduelas
	var blocos := []
	for i in 3:
		blocos.append(guardar(pedra_redonda(Vector3(0.5, 0.5, 0.62), pedra, 80 + i), "ombreira_%d" % i))
	for lado in [-1.0, 1.0]:
		for i in 5:
			var larg := 1.15 if i % 2 else 0.9
			var b := forma(casa, blocos[(i + int(lado) + 1) % 3], pedra, Vector3(lado * (1.12 + 0.25 * larg), 0.44 + i * 0.48, 7.05))
			b.scale = Vector3(larg, 0.98, 1)
	for i in 11:
		var a := PI * (i + 0.5) / 11.0
		var p := Vector3(cos(a) * 1.37, 2.62 + sin(a) * 1.1, 7.05)
		var b := forma(casa, blocos[i % 3], pedra, p)
		b.rotation.z = atan2(sin(a) * 1.37, cos(a) * 1.1) - PI / 2.0
		b.scale = Vector3(0.84 if i != 5 else 0.95, 0.95 if i != 5 else 1.2, 1.02)

	var porta := Node3D.new()
	porta.name = "Porta"
	porta.position = Vector3(-1.12, 0.22, 7.46)
	juntar(casa, porta)
	forma(porta, guardar(peca_em_arco(1.12, 2.4, 0.86, 0.16, madeira), "folha_porta"), madeira, Vector3(1.12, 0, 0))
	# dobradiças compridas presas à borda esquerda
	for y in [0.55, 2.2]:
		caixa(porta, Vector3(1.75, 0.13, 0.05), ferro, Vector3(0.875, y, 0.09))
		caixa(porta, Vector3(0.18, 0.18, 0.05), ferro, Vector3(1.75, y, 0.09)).rotation.z = PI / 4.0
		caixa(porta, Vector3(0.14, 0.34, 0.24), ferro, Vector3(0.03, y, 0.0))
		for i in 5:
			bola(porta, 0.04, ferro, Vector3(0.15 + i * 0.36, y, 0.115))
	# cercadura de ferro com pregos e um emblema de lua
	var borda := [Vector3(-1.04, 0.06, 0.1), Vector3(-1.04, 2.4, 0.1)]
	for i in range(1, 16):
		var a := PI - PI * i / 16.0
		borda.append(Vector3(cos(a) * 1.04, 2.4 + sin(a) * 0.78, 0.1))
	borda.append(Vector3(1.04, 2.4, 0.1))
	borda.append(Vector3(1.04, 0.06, 0.1))
	forma(porta, tubo(borda, 0.035, ferro), ferro, Vector3(1.12, 0, 0))
	for i in range(1, borda.size() - 1):
		bola(porta, 0.055, ferro, borda[i] + Vector3(1.12, 0, 0))
	var lua := []
	for i in 21:
		var a := 0.9 + 4.5 * i / 20.0
		lua.append(Vector3(1.12 + cos(a) * 0.27, 2.75 + sin(a) * 0.27, 0.11))
	forma(porta, tubo(lua, 0.04, latao), latao, Vector3.ZERO)
	bola(porta, 0.07, latao, Vector3(1.2, 2.75, 0.11))
	# ferragens também por dentro
	for y in [0.55, 2.2]:
		caixa(porta, Vector3(1.75, 0.13, 0.05), ferro, Vector3(0.875, y, -0.09))
	# argola pendurada numa chapa
	var chapa := forma(porta, cilindro(0.13, 0.13, 0.05), ferro, Vector3(1.88, 1.42, 0.095))
	chapa.rotation.x = PI / 2.0
	var argola := TorusMesh.new()
	argola.inner_radius = 0.11
	argola.outer_radius = 0.15
	forma(porta, argola, ferro, Vector3(1.88, 1.31, 0.135)).rotation.x = PI / 2.0
	bola(porta, 0.05, ferro, Vector3(1.88, 1.44, 0.13))

# ---------- Flores ----------
const SHADER_FLOR := """
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.5 + mundo.x * 2.0 + mundo.z) * 0.03 * VERTEX.y * 2.0;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * UV.x;
	ROUGHNESS = 0.9;
}
"""

func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, cores: Array, brilho: float):
	var n := (c - a).cross(b - a).normalized()
	if n.y < 0:
		n = -n
	var pontos := [a, b, c]
	for i in 3:
		st.set_normal(n)
		st.set_color(cores[i])
		st.set_uv(Vector2(brilho, 0))
		st.add_vertex(pontos[i])

func flor(petala: Color, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verde := Color("1d4a45")
	var topo := Vector3(0.03, 0.4, 0.01)
	for lado in [Vector3(0.012, 0, 0), Vector3(0, 0, 0.012)]:
		tri(st, -lado, lado, topo + lado, [verde, verde, verde], 0.0)
		tri(st, -lado, topo + lado, topo - lado, [verde, verde, verde], 0.0)
	for a in [0.6, 3.5]:
		var d := Vector3(cos(a), 0, sin(a))
		var l := d.cross(Vector3.UP) * 0.04
		var m := d * 0.08 + Vector3(0, 0.14, 0)
		var pe := Vector3(0, 0.08, 0)
		tri(st, pe, m + l, m - l, [verde, verde, verde], 0.0)
		tri(st, m + l, d * 0.18 + Vector3(0, 0.13, 0), m - l, [verde, verde, verde], 0.0)
	var claro := petala.lightened(0.45)
	for camada in [[7, 0.13, 0.04, 0.0], [5, 0.08, 0.075, 0.45]]:
		for i in camada[0]:
			var a: float = TAU * i / camada[0] + camada[3]
			var d := Vector3(cos(a), 0, sin(a))
			var l: Vector3 = d.cross(Vector3.UP) * camada[1] * 0.35
			var meio: Vector3 = topo + d * camada[1] * 0.6 + Vector3(0, camada[2] * 0.7, 0)
			var ponta: Vector3 = topo + d * camada[1] + Vector3(0, camada[2], 0)
			tri(st, topo, meio + l, meio - l, [claro, petala, petala], 0.15)
			tri(st, meio + l, ponta, meio - l, [petala, petala.darkened(0.15), petala], 0.15)
	var ouro := Color("ffc45e")
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		tri(st, topo + Vector3(0, 0.05, 0), topo + Vector3(cos(a) * 0.028, 0.02, sin(a) * 0.028), topo + Vector3(cos(b) * 0.028, 0.02, sin(b) * 0.028), [ouro, ouro, ouro], 1.6)
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func flores():
	var pai := grupo("Flores")
	var shader := Shader.new()
	shader.code = SHADER_FLOR
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var cores := [Color("8f5fd6"), Color("4f78d8"), Color("d06aa8"), Color("d9d2ff")]
	var listas := [[], [], [], []]
	for monte in 620:
		var z := sorte.randf_range(-180.0, 520.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(2.0, 22.0)
		var qual := sorte.randi() % 4
		for i in sorte.randi_range(3, 9):
			var px := x + sorte.randfn(0.0, 0.5)
			var pz := z + sorte.randfn(0.0, 0.5)
			if not sitio_livre(px, pz, 1.7):
				continue
			var esc := sorte.randf_range(0.75, 1.35)
			var base := Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * esc)
			listas[qual].append(Transform3D(base, Vector3(px, chao(px, pz), pz)))
	flores_do_trilho(listas)
	for f in 4:
		var varias := MultiMesh.new()
		varias.transform_format = MultiMesh.TRANSFORM_3D
		varias.mesh = guardar(flor(cores[f], mat), "flor_%d" % f)
		varias.instance_count = listas[f].size()
		for i in listas[f].size():
			varias.set_instance_transform(i, listas[f][i])
		var no := MultiMeshInstance3D.new()
		no.name = "Flores%d" % (f + 1)
		no.multimesh = guardar(varias, "flores_%d" % f)
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		juntar(pai, no)

# ---------- Relevo e pormenores do observatório ----------
func varios_blocos(casa: Node3D, nome: String, malha: ArrayMesh, lista: Array):
	var varias := MultiMesh.new()
	varias.transform_format = MultiMesh.TRANSFORM_3D
	varias.use_colors = true
	varias.mesh = guardar(malha, nome + "_malha")
	varias.instance_count = lista.size()
	for i in lista.size():
		varias.set_instance_transform(i, lista[i])
		var t := sorte.randf_range(0.68, 1.0)
		varias.set_instance_color(i, Color(t, t, t * 1.03))
	var no := MultiMeshInstance3D.new()
	no.name = nome
	no.multimesh = guardar(varias, nome)
	juntar(casa, no)

func relevo_observatorio(casa: Node3D):
	var pedra := pedra_pintada("granito", "716c9a", "4b4672", 0.09, 0.4, 33)
	var telha := pedra_sem_esticar("telhas", "4d4480")
	telha.vertex_color_use_as_albedo = true

	# paredes feitas de pedras salientes, deixando livres a porta e as janelas
	var parede := []
	for fila in 10:
		var y := 0.85 + fila * 0.43
		var a := fila * 0.07
		var fim := a + TAU
		while a < fim - 0.04:
			var larg := minf(sorte.randf_range(0.6, 1.15), (fim - a) * 7.0)
			var meio := a + larg / 14.0
			a += larg / 7.0
			var livre := not (absf(wrapf(meio, -PI, PI)) * 7.0 < 1.7 + larg / 2.0 and y < 4.15)
			for i in range(1, 10):
				if Vector2(wrapf(meio - TAU * i / 10.0, -PI, PI) * 7.0, y - 2.8).length() < 1.15 + larg * 0.35:
					livre = false
			if livre:
				var base := Basis(Vector3.UP, meio).scaled_local(Vector3(larg - 0.05, 0.38, sorte.randf_range(0.2, 0.34)))
				parede.append(Transform3D(base, Vector3(sin(meio) * 7.0, y, cos(meio) * 7.0)))
	var tipos := [pedra, pedra_pintada("arenito", "8d7480", "66506a", 0.02, 0.6, 301), pedra_pintada("ardosia", "55618a", "38436a", 0.04, 1.0, 311)]
	var partes := [[], [], []]
	for bloco in parede:
		partes[0 if sorte.randf() < 0.5 else 1 + sorte.randi() % 2].append(bloco)
	for i in 3:
		varios_blocos(casa, "PedrasParede%d" % i, pedra_redonda(Vector3.ONE, tipos[i], 101 + i * 7), partes[i])

	# cornija com dentes
	var cornija := []
	for i in 56:
		var a := TAU * i / 56.0
		var fora := Vector3(sin(a), 0, cos(a))
		cornija.append(Transform3D(Basis(Vector3.UP, a).scaled_local(Vector3(0.82, 0.3, 0.75)), fora * 7.3 + Vector3(0, 5.18, 0)))
		cornija.append(Transform3D(Basis(Vector3.UP, a).scaled_local(Vector3(0.3, 0.28, 0.4)), fora * 7.2 + Vector3(0, 4.9, 0)))
	varios_blocos(casa, "Cornija", pedra_redonda(Vector3.ONE, pedra, 103), cornija)

func janela_detalhada(casa: Node3D, angulo: float, pedra: Material, latao: Material, madeira: Material):
	var j := Node3D.new()
	j.name = "Janela"
	j.position = Vector3(sin(angulo) * 7.06, 2.8, cos(angulo) * 7.06)
	j.rotation.y = angulo
	juntar(casa, j)
	# reta em baixo, meio círculo em cima
	var vidro := brilhante("e8862c", 0.9)
	var centro := brilhante("ffd27a", 1.2)
	forma(j, guardar(peca_em_arco(0.7, 0.95, 0.7, 0.08, vidro), "vidro_janela"), vidro, Vector3(0, -0.8, 0))
	forma(j, guardar(peca_em_arco(0.4, 0.78, 0.4, 0.02, centro), "luz_janela"), centro, Vector3(0, -0.62, 0.05))
	caixa(j, Vector3(0.06, 1.63, 0.06), madeira, Vector3(0, 0.02, 0.09))
	for y in [-0.33, 0.15]:
		caixa(j, Vector3(1.4, 0.055, 0.06), madeira, Vector3(0, y, 0.09))
	for a in [PI / 4.0, PI * 0.75]:
		caixa(j, Vector3(0.7, 0.05, 0.06), madeira, Vector3(cos(a) * 0.35, 0.15 + sin(a) * 0.35, 0.09)).rotation.z = a
	# aro de latão
	var arco := []
	arco.append(Vector3(0.73, -0.8, 0.11))
	for i in 17:
		var a := PI * i / 16.0
		arco.append(Vector3(cos(a) * 0.73, 0.15 + sin(a) * 0.73, 0.11))
	arco.append(Vector3(-0.73, -0.8, 0.11))
	forma(j, tubo(arco, 0.06, latao), latao, Vector3.ZERO)
	# moldura de pedra
	var aduela := guardar(pedra_redonda(Vector3(0.38, 0.32, 0.42), pedra, 104), "aduela_janela")
	for i in 9:
		var a := PI * (i + 0.5) / 9.0
		forma(j, aduela, pedra, Vector3(cos(a) * 0.96, 0.15 + sin(a) * 0.96, 0.05)).rotation.z = a - PI / 2.0
	for lado in [-0.96, 0.96]:
		for i in 3:
			forma(j, aduela, pedra, Vector3(lado, -0.65 + i * 0.32, 0.05)).rotation.z = PI / 2.0
	forma(j, guardar(pedra_redonda(Vector3(2.3, 0.22, 0.64), pedra, 105), "peitoril"), pedra, Vector3(0, -0.93, 0.16))
	candeia(j, Vector3(0, -0.1, 0.9), 0.7, 3.5)

# ---------- Entrada: o vazio atrás da porta ----------
func entrada(casa: Node3D):
	var shader := Shader.new()
	shader.code = SHADER_VAZIO
	var mat := ShaderMaterial.new()
	mat.shader = shader
	forma(casa, guardar(peca_em_arco(1.12, 2.4, 0.86, 0.02, mat), "vazio"), mat, Vector3(0, 0.22, 7.04), "Vazio")
	var no := Node3D.new()
	no.name = "Entrada"
	juntar(casa, no)
	no.set_script(load("res://porta.gd"))

func enfeites(casa: Node3D, pedra: Material, madeira: Material, latao: Material):
	# alpendre de duas águas por cima da porta
	var telha := escamas()
	for lado in [-1.0, 1.0]:
		var agua := forma(casa, guardar(pedra_redonda(Vector3(2.3, 0.16, 1.35), telha, 106), "agua"), telha, Vector3(lado * 1.0, 4.47, 7.65))
		agua.rotation.z = -lado * 0.42
		caixa(casa, Vector3(0.16, 0.16, 1.2), madeira, Vector3(lado * 1.95, 3.9, 7.55))
		caixa(casa, Vector3(0.12, 0.12, 1.25), madeira, Vector3(lado * 1.95, 3.5, 7.45)).rotation.x = -0.75
		# lanternas ao lado da porta
		caixa(casa, Vector3(0.08, 0.08, 0.5), latao, Vector3(lado * 2.05, 2.75, 7.35))
		caixa(casa, Vector3(0.24, 0.36, 0.24), brilhante("ff9a35", 1.6), Vector3(lado * 2.05, 2.5, 7.56))
		forma(casa, cilindro(0.02, 0.24, 0.16, 4), latao, Vector3(lado * 2.05, 2.76, 7.56))
		candeia(casa, Vector3(lado * 2.05, 2.5, 7.9), 0.9, 4.0)
	forma(casa, tubo([Vector3(0, 4.9, 7.0), Vector3(0, 4.95, 8.35)], 0.09, madeira), madeira, Vector3.ZERO)

	# antena mágica (a animação está em antena.gd)
	forma(casa, cilindro(0.05, 0.09, 2.4), latao, Vector3(0, 11.2, 0))
	var antena := Node3D.new()
	antena.name = "Antena"
	antena.position = Vector3(0, 13.2, 0)
	juntar(casa, antena)
	forma(antena, SphereMesh.new(), brilhante("c9a2ff", 1.8), Vector3.ZERO, "Orbe").mesh.radius = 0.32
	antena.get_node("Orbe").mesh.height = 0.64
	for i in 3:
		var anel := TorusMesh.new()
		anel.inner_radius = 0.6 + i * 0.22
		anel.outer_radius = anel.inner_radius + 0.06
		forma(antena, anel, latao, Vector3.ZERO, "Anel%d" % (i + 1)).rotation = Vector3(i * 0.9, 0, i * 0.6)
	antena.set_script(load("res://antena.gd"))

	# hera a trepar pela parede
	var shader := Shader.new()
	shader.code = SHADER_FOLHAS
	var folhagem := ShaderMaterial.new()
	folhagem.shader = shader
	folhagem.set_shader_parameter("folhas", textura_folhas())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pe in [0.75, 2.25, -1.25, -2.6]:
		var a: float = pe
		var y := 0.5
		while y < 4.6:
			copa(st, Vector3(sin(a) * 7.22, y, cos(a) * 7.22), sorte.randf_range(0.2, 0.42) * (1.1 - y / 9.0), Color("2f6f66"))
			y += 0.28
			a += sorte.randf_range(-0.04, 0.05)
	var hera := st.commit()
	hera.surface_set_material(0, folhagem)
	forma(casa, guardar(hera, "hera"), folhagem, Vector3.ZERO, "Hera")

	# gola onde o telescópio sai da cúpula
	var gola := TorusMesh.new()
	gola.inner_radius = 1.3
	gola.outer_radius = 1.85
	var g := forma(casa, gola, pedra, Vector3(5.5, 7.8, 0.85))
	g.basis = Basis(Vector3.UP, -0.25) * Basis(Vector3.BACK, deg_to_rad(-52))

# ---------- Texturas de pedra, cada uma diferente ----------
func acabar(nome: String, cor: Image, relevo: Image, forca: float, escala: float) -> StandardMaterial3D:
	relevo.bump_map_to_normal_map(forca)
	cor.generate_mipmaps()
	relevo.generate_mipmaps()
	var m := material("ffffff")
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = guardar(ImageTexture.create_from_image(cor), nome + "_cor")
	m.normal_enabled = true
	m.normal_texture = guardar(ImageTexture.create_from_image(relevo), nome + "_normal")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * escala
	return m

# pedra com manchas, salpicos e fendas
func pedra_pintada(nome: String, base: String, mancha: String, salpico: float, fendas: float, semente: int) -> StandardMaterial3D:
	var grande := FastNoiseLite.new()
	grande.seed = semente
	grande.frequency = 0.012
	var fino := FastNoiseLite.new()
	fino.seed = semente + 1
	fino.frequency = 0.09
	var a := grande.get_seamless_image(256, 256)
	var b := fino.get_seamless_image(256, 256)
	var cor := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var relevo := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var g: float = a.get_pixel(x, y).r
			var f: float = b.get_pixel(x, y).r
			var c := Color(base).lerp(Color(mancha), smoothstep(0.45, 0.68, g + (f - 0.5) * 0.4))
			c = c.darkened((1.0 - f) * 0.2)
			if sorte.randf() < salpico:
				c = c.lightened(sorte.randf_range(0.15, 0.4))
			var risco := (1.0 - smoothstep(0.0, 0.03, absf(g + (f - 0.5) * 0.12 - 0.5))) * fendas
			c = c.darkened(risco * 0.55)
			var alto := f * 0.6 + g * 0.4 - risco * 0.35
			cor.set_pixel(x, y, c)
			relevo.set_pixel(x, y, Color(alto, alto, alto, 1))
	return acabar(nome, cor, relevo, 2.5, 0.9)

# escamas de madeira para o alpendre
func escamas() -> StandardMaterial3D:
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.05
	var cor := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var relevo := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var fila := int(y / 42.7)
			var px := fposmod(x + (fila % 2) * 32.0, 64.0) - 32.0
			var py := fmod(y, 42.7)
			var limite := 24.0 + sqrt(maxf(0.0, 1.0 - px * px / 1024.0)) * 18.0
			var sombra := smoothstep(limite - 6.0, limite, py)
			var veio := ruido.get_noise_2d(x * 6.0, y * 0.6) * 0.15
			var c := Color("7a3f3a").lerp(Color("553048"), float((int((x + (fila % 2) * 32) / 64) + fila) % 3) / 2.0)
			c = c.lightened(maxf(veio, 0.0)).darkened(sombra * 0.6 + smoothstep(29.0, 32.0, absf(px)) * 0.5)
			var alto := 0.3 + py / 60.0 - sombra * 0.5
			cor.set_pixel(x, y, c)
			relevo.set_pixel(x, y, Color(alto, alto, alto, 1))
	var m := acabar("escamas", cor, relevo, 4.0, 0.8)
	m.vertex_color_use_as_albedo = false
	return m

# ---------- Cúpula de vidro ----------
func no_domo(a: float, b: float, folga := 1.0) -> Vector3:
	return Vector3(sin(a) * cos(b) * 7.1 * folga, 5.25 + sin(b) * 4.6 * folga, cos(a) * cos(b) * 7.1 * folga)

func cupula_de_vidro(casa: Node3D, latao: Material, metal: Material):
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tons := [Color(0.55, 0.65, 1.0, 0.2), Color(0.75, 0.6, 1.0, 0.24), Color(0.5, 0.8, 0.95, 0.17)]
	for i in 16:
		for j in 4:
			var tom: Color = tons[(i + j * 2) % 3]
			for u in 3:
				var a0 := TAU * (i + u / 3.0) / 16.0
				var a1 := TAU * (i + (u + 1) / 3.0) / 16.0
				for v in 3:
					var b0 := 1.21 * (j + v / 3.0) / 4.0
					var b1 := 1.21 * (j + (v + 1) / 3.0) / 4.0
					for p in [[a0, b0], [a1, b0], [a1, b1], [a0, b0], [a1, b1], [a0, b1]]:
						st.set_color(tom)
						st.set_normal(no_domo(p[0], p[1]) - Vector3(0, 5.25, 0))
						st.add_vertex(no_domo(p[0], p[1]))
	var vidro := material("ffffff")
	vidro.vertex_color_use_as_albedo = true
	vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidro.cull_mode = BaseMaterial3D.CULL_DISABLED
	vidro.roughness = 0.05
	vidro.metallic = 0.4
	vidro.emission_enabled = true
	vidro.emission = Color("2a2360")
	vidro.emission_energy_multiplier = 0.35
	var malha := st.commit()
	malha.surface_set_material(0, vidro)
	forma(casa, guardar(malha, "cupula_vidro"), vidro, Vector3.ZERO, "CupulaVidro")
	# caixilhos dos painéis
	for i in 16:
		var arco := []
		for k in 13:
			arco.append(no_domo(TAU * i / 16.0, 1.21 * k / 12.0, 1.006))
		forma(casa, tubo(arco, 0.07 if i % 2 == 0 else 0.045, latao), latao, Vector3.ZERO)
	for j in 4:
		var aro := []
		for k in 49:
			aro.append(no_domo(TAU * k / 48.0, 1.21 * j / 4.0 + 0.005, 1.006))
		forma(casa, tubo(aro, 0.055, metal), metal, Vector3.ZERO)
	# lá dentro: soalho quente e um planetário de mesa
	var soalho := madeira_escura("soalho", "7a4a32")
	soalho.uv1_triplanar = true
	soalho.uv1_scale = Vector3.ONE * 0.35
	forma(casa, cilindro(6.9, 6.9, 0.1), soalho, Vector3(0, 5.32, 0))
	forma(casa, cilindro(0.25, 0.4, 1.6), latao, Vector3(0, 6.1, 0))
	bola(casa, 0.6, brilhante("ffc45e", 1.4), Vector3(0, 7.2, 0))
	for p in [[1.5, "6f9cff", 0.22, 0.5], [2.4, "d98a6a", 0.3, 2.9], [3.4, "8fd0b0", 0.26, 4.6]]:
		var orbita := TorusMesh.new()
		orbita.inner_radius = p[0] - 0.025
		orbita.outer_radius = p[0] + 0.025
		forma(casa, orbita, latao, Vector3(0, 7.2, 0))
		bola(casa, p[2], brilhante(p[1], 0.7), Vector3(sin(p[3]) * p[0], 7.2, cos(p[3]) * p[0]))
	candeia(casa, Vector3(0, 8.3, 0), 2.2, 9.0)

# ---------- Telescópio ----------
func telescopio(casa: Node3D, latao: StandardMaterial3D, metal: Material):
	var bronze := pedra_pintada("latao", "b0824a", "5f7f6a", 0.02, 0.0, 51)
	bronze.metallic = 0.65
	bronze.roughness = 0.35
	bronze.vertex_color_use_as_albedo = false
	var esmalte := pedra_pintada("esmalte", "2b2a66", "1b1740", 0.006, 0.0, 61)
	esmalte.roughness = 0.25
	esmalte.metallic = 0.3
	esmalte.vertex_color_use_as_albedo = false

	var t := Node3D.new()
	t.name = "Telescopio"
	t.position = Vector3(4.2, 6.8, 0.5)
	t.basis = Basis(Vector3.UP, -0.25) * Basis(Vector3.BACK, deg_to_rad(-52))
	juntar(casa, t)
	forma(t, cilindro(1.3, 1.3, 5.0), bronze, Vector3(0, 2.0, 0))
	forma(t, cilindro(1.55, 1.55, 4.5), esmalte, Vector3(0, 6.5, 0))
	forma(t, cilindro(1.95, 1.65, 2.4), bronze, Vector3(0, 9.7, 0))
	forma(t, cilindro(1.72, 1.72, 0.05), material("0b0a1c"), Vector3(0, 10.91, 0))
	var lente := brilhante("8fa8ff", 0.5)
	forma(t, cilindro(1.35, 1.35, 0.08), lente, Vector3(0, 10.93, 0))
	# anéis com rebites
	var rebite := SphereMesh.new()
	rebite.radius = 0.08
	rebite.height = 0.16
	for aro in [[0.6, 1.38], [4.4, 1.6], [5.1, 1.6], [7.9, 1.6], [8.6, 1.7], [10.85, 1.96]]:
		var anel := TorusMesh.new()
		anel.inner_radius = aro[1] - 0.13
		anel.outer_radius = aro[1] + 0.11
		forma(t, anel, latao, Vector3(0, aro[0], 0))
		for i in 18:
			var a := TAU * i / 18.0
			forma(t, rebite, metal, Vector3(cos(a) * (aro[1] + 0.09), aro[0], sin(a) * (aro[1] + 0.09)))
	# réguas longitudinais
	for i in 6:
		var a := TAU * i / 6.0
		caixa(t, Vector3(0.12, 3.3, 0.12), latao, Vector3(cos(a) * 1.57, 6.5, sin(a) * 1.57))
	# luneta auxiliar
	forma(t, cilindro(0.28, 0.28, 3.4), esmalte, Vector3(0, 6.8, 2.05))
	forma(t, cilindro(0.38, 0.3, 0.5), latao, Vector3(0, 8.7, 2.05))
	forma(t, cilindro(0.3, 0.3, 0.06), lente, Vector3(0, 8.96, 2.05))
	for y in [5.8, 7.6]:
		caixa(t, Vector3(0.14, 0.14, 0.6), latao, Vector3(0, y, 1.75))
	# roda de focagem
	var roda := TorusMesh.new()
	roda.inner_radius = 0.5
	roda.outer_radius = 0.64
	forma(t, roda, latao, Vector3(1.85, 5.6, 0)).rotation.z = PI / 2.0
	for i in 3:
		caixa(t, Vector3(0.08, 1.1, 0.08), latao, Vector3(1.85, 5.6, 0)).rotation.x = PI * i / 3.0
	forma(t, cilindro(0.1, 0.1, 0.6), metal, Vector3(1.6, 5.6, 0)).rotation.z = PI / 2.0


# ---------- Lajes do caminho, uma a uma ----------
func forma_laje(mat: Material) -> ArrayMesh:
	var cantos := [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]
	var cima := []
	var baixo := []
	for c in cantos:
		var p: Vector2 = c * 0.5
		if c.x != 0 and c.y != 0:
			p *= sorte.randf_range(0.8, 0.98) # cantos gastos
		else:
			p *= sorte.randf_range(0.9, 1.08)
		cima.append(Vector3(p.x * 0.93, 0.03 + sorte.randf_range(-0.006, 0.006), p.y * 0.93))
		baixo.append(Vector3(p.x, -0.06, p.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 8:
		var j := (i + 1) % 8
		for v in [Vector3(0, 0.035, 0), cima[i], cima[j], baixo[i], baixo[j], cima[j], baixo[i], cima[j], cima[i]]:
			st.add_vertex(v)
	st.generate_normals()
	var malha := st.commit()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	malha.surface_set_material(0, mat)
	return malha

func lajes_soltas(pai: Node3D):
	var mats := [
		pedra_pintada("laje_a", "6d628a", "4d456a", 0.04, 0.8, 201),
		pedra_pintada("laje_b", "83708a", "5c4a68", 0.02, 0.3, 211),
		pedra_pintada("laje_c", "5a6486", "3e4a66", 0.1, 0.5, 221),
		pedra_pintada("laje_d", "746a80", "55486a", 0.02, 1.0, 231)]
	var listas := []
	for i in 12:
		listas.append([])
	var z := FIM_ESTRADA
	var fim := PLANETARIO.y + 7.15
	while z > fim + 0.1:
		var fundo := minf(sorte.randf_range(0.42, 0.72), z - fim)
		var meio_z := z - fundo * 0.5
		var lado := lado_do_caminho(meio_z)
		var frente := Vector2(caminho_x(meio_z - 0.3) - caminho_x(meio_z + 0.3), -0.6)
		var rumo := atan2(frente.x, frente.y)
		var d := -1.2
		while d < 1.15:
			var larg := sorte.randf_range(0.45, 1.05)
			if 1.2 - (d + larg) < 0.35:
				larg = 1.2 - d
			var c := d + larg * 0.5
			var p := Vector2(caminho_x(meio_z), meio_z) + lado * c
			var base := Basis(Vector3.UP, rumo + sorte.randf_range(-0.07, 0.07))
			base = base.scaled_local(Vector3(larg - 0.03, sorte.randf_range(0.8, 1.2), fundo - 0.02))
			listas[sorte.randi() % 12].append(Transform3D(base, Vector3(p.x, altura_caminho(meio_z) + 0.012, p.y)))
			d += larg
		z -= fundo
	for i in 12:
		var varias := MultiMesh.new()
		varias.transform_format = MultiMesh.TRANSFORM_3D
		varias.use_colors = true
		varias.mesh = guardar(forma_laje(mats[i % 4]), "laje_%d" % i)
		varias.instance_count = listas[i].size()
		for k in listas[i].size():
			varias.set_instance_transform(k, listas[i][k])
			var t := sorte.randf_range(0.72, 1.05)
			varias.set_instance_color(k, Color(t, t, t))
		var no := MultiMeshInstance3D.new()
		no.name = "Laje%d" % (i + 1)
		no.multimesh = guardar(varias, "lajes_%d" % i)
		juntar(pai, no)
	passadeira_de_tras(pai, mats)

# ---------- Madeira da porta, gasta pelo tempo ----------
func madeira_velha() -> StandardMaterial3D:
	var ruido := FastNoiseLite.new()
	ruido.seed = 91
	ruido.frequency = 0.012
	var cor := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var relevo := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var largura := 512.0 / 6.0
	var tabuas := [Color("6a3a26"), Color("57301f"), Color("74442b"), Color("4d2a22"), Color("663722"), Color("5c3528")]
	for y in 512:
		for x in 512:
			var i := mini(int(x / largura), 5)
			var torce := ruido.get_noise_2d(x * 2.0 + i * 400.0, y * 0.6) * 26.0
			var veio := pow(sin((x + torce) * 0.42) * 0.5 + 0.5, 4.0)
			var fibra := ruido.get_noise_2d(x * 35.0, y * 1.6)
			var mancha := ruido.get_noise_2d(x * 1.5 + 900.0, y * 1.5)
			var c: Color = tabuas[i]
			c = c.darkened(veio * 0.45).lightened(maxf(fibra, 0.0) * 0.18)
			c = c.darkened(smoothstep(0.1, 0.45, mancha) * 0.4)
			# humidade e musgo junto ao chão
			c = c.lerp(Color("2c3a30"), smoothstep(390.0, 512.0, y + mancha * 90.0) * 0.75)
			var borda := minf(fmod(x, largura), largura - fmod(x, largura))
			var junta := smoothstep(1.0, 7.0, borda)
			c = Color("150c0a").lerp(c, junta)
			var alto := junta * 0.75 + veio * 0.2 + fibra * 0.15
			cor.set_pixel(x, y, c)
			relevo.set_pixel(x, y, Color(alto, alto, alto, 1))
	var m := acabar("porta_velha", cor, relevo, 4.0, 1.0)
	m.uv1_triplanar = false
	m.uv1_scale = Vector3.ONE
	m.vertex_color_use_as_albedo = false
	m.roughness = 0.65
	return m

# ---------- Interior visto pela porta (profundidade falsa) ----------
const SHADER_VAZIO := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 ponto;
varying vec3 olho;

void vertex() {
	ponto = VERTEX;
	olho = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// brilho de um candeeiro visto ao longo do raio
float brilho(vec3 o, vec3 d, vec3 luz, float alcance) {
	float t = max(dot(luz - o, d), 0.0);
	return exp(-length(o + d * t - luz) * alcance);
}

void fragment() {
	vec3 o = vec3(ponto.xy, 0.0);
	vec3 d = normalize(ponto - olho);
	d.z = min(d.z, -0.05);
	// sala: paredes em x = +-3.2, chão y = 0, teto y = 5, fundo z = -7
	float tx = (sign(d.x) * 3.2 - o.x) / d.x;
	float ty = ((d.y > 0.0 ? 5.0 : 0.0) - o.y) / d.y;
	float tz = (-7.0 - o.z) / d.z;
	float t = min(min(tx, ty), tz);
	vec3 p = o + d * t;
	vec3 cor;
	if (t == ty && d.y < 0.0) {
		// soalho e tapete redondo
		float tabua = floor(p.x * 2.6);
		cor = vec3(0.23, 0.12, 0.075) * (0.75 + 0.35 * h(vec2(tabua, floor(p.z * 0.7 + h(vec2(tabua, 0.0)) * 5.0))));
		cor *= 0.5 + 0.5 * smoothstep(0.0, 0.08, abs(fract(p.x * 2.6) - 0.5) - 0.0);
		float r = length(p.xz - vec2(0.0, -3.4));
		if (r < 1.7) cor = mix(vec3(0.2, 0.06, 0.16), vec3(0.34, 0.2, 0.1), step(0.75, fract(r * 2.4)));
	} else if (t == ty) {
		cor = vec3(0.05, 0.03, 0.08);
	} else if (t == tx) {
		// estantes de livros
		vec2 q = vec2(p.z * 7.0, p.y * 1.7);
		float livro = h(floor(q) + sign(d.x));
		cor = mix(vec3(0.16, 0.05, 0.07), vec3(0.06, 0.13, 0.17), livro) * (0.6 + livro);
		cor *= step(0.12, fract(q.x));
		if (fract(q.y) < 0.12 || p.y > 3.6) cor = vec3(0.11, 0.06, 0.05);
	} else {
		// parede do fundo com uma escada para o segundo andar
		cor = vec3(0.09, 0.07, 0.15);
		float degrau = floor((p.x + 0.4) * 2.6);
		if (p.x > -0.4 && p.y < degrau * 0.36 && p.y > degrau * 0.36 - 0.75) cor = vec3(0.2, 0.11, 0.07) * (p.y > degrau * 0.36 - 0.09 ? 1.6 : 0.7);
		vec2 j = p.xy - vec2(-1.6, 3.1);
		if (length(j) < 0.75) cor = vec3(0.03, 0.05, 0.16) + vec3(0.8) * step(0.975, h(floor(j * 18.0)));
		if (abs(length(j) - 0.8) < 0.07) cor = vec3(0.4, 0.26, 0.1);
	}
	vec3 l1 = vec3(-2.2, 2.0, -5.0);
	vec3 l2 = vec3(2.4, 2.8, -3.0);
	cor *= 0.35 + 1.6 * exp(-length(p - l1) * 0.5) + 1.3 * exp(-length(p - l2) * 0.6);
	cor += vec3(1.0, 0.55, 0.2) * (brilho(o, d, l1, 6.0) + brilho(o, d, l2, 6.0) * 0.7);
	// penumbra: escurece com a distância e nas margens da porta
	cor *= exp(-t * 0.08) * 1.05;
	float margem = smoothstep(1.12, 0.6, abs(ponto.x)) * smoothstep(0.0, 0.35, ponto.y);
	ALBEDO = cor * (0.25 + 0.75 * margem);
}
"""


# ---------- Trilhos de terra e lago ----------
const LAGO := Vector2(-222, -104)
const RAIO_LAGO := 14.0
const NIVEL_LAGO := 11.0
const TRILHO_LAGO := [Vector2(-3, -30), Vector2(-34, -46), Vector2(-62, -22), Vector2(-96, -50), Vector2(-126, -30), Vector2(-152, -66), Vector2(-182, -58), Vector2(-194, -90), Vector2(-207, -97)]
const TRILHO_FLORES := [Vector2(-1.5, -90), Vector2(-8, -93), Vector2(-12, -101), Vector2(-9, -114), Vector2(4, -127), Vector2(-7, -143), Vector2(6, -160), Vector2(0, -180)]

var pontos_trilho := {} # grelha de 4 m para procurar depressa
var amostras_lago := []
var amostras_flores := []

func amostrar(pontos: Array) -> Array:
	var res := []
	for i in pontos.size() - 1:
		var a: Vector2 = pontos[maxi(i - 1, 0)]
		var b: Vector2 = pontos[i]
		var c: Vector2 = pontos[i + 1]
		var d: Vector2 = pontos[mini(i + 2, pontos.size() - 1)]
		var n := int(b.distance_to(c))
		for k in n:
			res.append(b.cubic_interpolate(c, a, d, float(k) / n))
	return res

func preparar_trilhos():
	pontos_trilho.clear()
	amostras_lago = amostrar(TRILHO_LAGO)
	amostras_flores = amostrar(TRILHO_FLORES)
	for p: Vector2 in amostras_lago + amostras_flores:
		var c := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
		if not pontos_trilho.has(c):
			pontos_trilho[c] = []
		pontos_trilho[c].append(p)

func longe_do_trilho(x: float, z: float) -> float:
	var melhor := 99.0
	var c := Vector2i(floori(x / 4.0), floori(z / 4.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for p: Vector2 in pontos_trilho.get(c + Vector2i(i, j), []):
				melhor = minf(melhor, p.distance_to(Vector2(x, z)))
	return melhor

func moldar_terreno():
	# cova do lago
	var ruido := ruido_terreno()
	for ix in range(-44, 45):
		for iz in range(-44, 45):
			var p := Vector3(LAGO.x + ix, 0, LAGO.y + iz)
			var v := Vector2(ix, iz)
			var d := v.length() - (raio_lago(v.angle()) - RAIO_LAGO)
			var h := altura_natural(p.x, p.z, ruido)
			if d <= RAIO_LAGO + 2.0:
				h = NIVEL_LAGO + 0.2 - 1.8 * (1.0 - smoothstep(RAIO_LAGO - 5.0, RAIO_LAGO + 1.0, d))
			else:
				h = lerpf(NIVEL_LAGO + 0.2, h, smoothstep(RAIO_LAGO + 2.0, 32.0, d))
			terreno.data.set_height(p, h)
	# terra batida, quase impercetível
	for p: Vector2 in amostras_lago + amostras_flores:
		for i in range(-1, 2):
			for j in range(-1, 2):
				var q := Vector3(p.x + i, 0, p.y + j)
				var cor := Color("2f4a3c").lerp(Color("5a4650"), 0.65 if i == 0 and j == 0 else 0.25)
				cor.a = 0.5
				terreno.data.set_color(q, cor)
	terreno.data.update_maps()
	terreno.data.save_directory(terreno.data_directory)

const SHADER_AGUA := """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 mundo;
void vertex() { mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = mundo.xz;
	float a = sin(p.x * 1.3 + TIME * 0.7 + sin(p.y * 0.9)) + sin(p.y * 1.7 - TIME * 0.5 + sin(p.x * 0.6));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(cos(p.x * 1.3 + TIME * 0.7) * 0.07, 0.0, cos(p.y * 1.7 - TIME * 0.5) * 0.07, 0.0)).xyz);
	ALBEDO = vec3(0.03, 0.09, 0.16);
	// reflexos de estrelas
	vec2 c = floor(p * 2.0);
	float estrela = step(0.975, h(c)) * smoothstep(0.16, 0.02, length(fract(p * 2.0) - 0.5));
	EMISSION = vec3(0.5, 0.6, 0.9) * estrela * (0.6 + 0.4 * sin(TIME + h(c) * 40.0)) + vec3(0.04, 0.07, 0.16) * smoothstep(0.9, 2.0, a) + vec3(0.006, 0.014, 0.034);
	ROUGHNESS = 0.08;
	METALLIC = 0.3;
	ALPHA = 0.9;
}
"""

func nenufar(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, 18):
		for v in [Vector3.ZERO, Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0)), Vector3(cos(TAU * (i + 1) / 20.0), 0, sin(TAU * (i + 1) / 20.0))]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func cana(pai: Node, pe: Vector3, ponta: Vector3, madeira: Material, ferro: Material):
	var meio := pe.lerp(ponta, 0.55) + Vector3(0, 0.08, 0)
	forma(pai, tubo([pe, pe.lerp(ponta, 0.18)], 0.035, madeira), madeira, Vector3.ZERO)
	forma(pai, tubo([pe.lerp(ponta, 0.18), meio, ponta], 0.02, madeira), madeira, Vector3.ZERO)
	forma(pai, cilindro(0.07, 0.07, 0.06), ferro, pe.lerp(ponta, 0.2) + Vector3(0, -0.07, 0)).rotation.x = PI / 2.0

func lago():
	var pai := grupo("Lago")
	var shader := Shader.new()
	shader.code = SHADER_AGUA
	var agua := ShaderMaterial.new()
	agua.shader = shader
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		for v in [LAGO, margem_em(TAU * i / 96.0, 1.2), margem_em(TAU * (i + 1) / 96.0, 1.2)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x, NIVEL_LAGO, v.y))
	forma(pai, guardar(st.commit(), "agua"), agua, Vector3.ZERO, "Agua")

	var verde := material("1f5a4a")
	verde.cull_mode = BaseMaterial3D.CULL_DISABLED
	var folha := guardar(nenufar(verde), "nenufar")
	var petala := brilhante("c678c0", 0.35)
	for i in 34:
		var a := sorte.randf() * TAU
		var r := sorte.randf_range(3.0, raio_lago(a) - 1.2)
		var pos := Vector3(LAGO.x + cos(a) * r, NIVEL_LAGO + 0.03, LAGO.y + sin(a) * r)
		var no := forma(pai, folha, verde, pos)
		no.scale = Vector3.ONE * sorte.randf_range(0.25, 0.7)
		no.rotation.y = sorte.randf() * TAU
		if i % 5 == 0:
			for k in 6:
				var ang := TAU * k / 6.0
				var p := forma(pai, cilindro(0.0, 0.07, 0.22, 6), petala, pos + Vector3(cos(ang) * 0.09, 0.1, sin(ang) * 0.09))
				p.rotation = Vector3(sin(ang) * 0.7, 0, -cos(ang) * 0.7)
			bola(pai, 0.06, brilhante("ffc45e", 1.0), pos + Vector3(0, 0.1, 0))
	# pedras na margem
	var pedra := pedra_pintada("margem", "5c5878", "27584c", 0.02, 0.6, 501)
	pedra.vertex_color_use_as_albedo = false
	var margem := guardar(pedra_redonda(Vector3(1.4, 0.7, 1.0), pedra, 120), "pedra_margem")
	var para_o_trilho: Vector2 = (TRILHO_LAGO[-1] - LAGO).normalized()
	for i in 46:
		var a := TAU * i / 46.0
		if Vector2(cos(a), sin(a)).dot(para_o_trilho) > 0.96:
			continue
		var r := raio_lago(a) + sorte.randf_range(-0.2, 0.9)
		var no := forma(pai, margem, pedra, Vector3(LAGO.x + cos(a) * r, NIVEL_LAGO + 0.05, LAGO.y + sin(a) * r))
		no.scale = Vector3.ONE * sorte.randf_range(0.4, 1.1)
		no.rotation.y = sorte.randf() * TAU
	# parede invisível: não se entra na água
	var corpo := StaticBody3D.new()
	juntar(pai, corpo)
	for i in 64:
		var p0 := margem_em(TAU * i / 64.0, -0.1)
		var p1 := margem_em(TAU * (i + 1) / 64.0, -0.1)
		var meio := (p0 + p1) * 0.5
		var f := CollisionShape3D.new()
		var caixa_c := BoxShape3D.new()
		caixa_c.size = Vector3(p0.distance_to(p1) + 0.4, 4.0, 0.4)
		f.shape = caixa_c
		f.position = Vector3(meio.x, NIVEL_LAGO + 1.5, meio.y)
		f.rotation.y = -(p1 - p0).angle()
		juntar(corpo, f)
	pesqueiro(pai, para_o_trilho)

func pesqueiro(pai: Node3D, dir: Vector2):
	var spot := Node3D.new()
	spot.name = "Pesca"
	var borda := margem_em(dir.angle(), 0.0)
	spot.position = Vector3(borda.x, NIVEL_LAGO + 0.22, borda.y)
	spot.rotation.y = atan2(dir.x, dir.y) # +Z aponta para terra, -Z para a água
	juntar(pai, spot)
	var madeira := madeira_escura("cais", "7a4e34")
	madeira.uv1_triplanar = true
	var ferro := material("34303f")
	ferro.metallic = 0.7
	var cortica := material("a8794f")
	for i in 11:
		var t := caixa(spot, Vector3(3.4, 0.1, 0.36), madeira, Vector3(0, sorte.randf_range(-0.01, 0.01), -1.6 + i * 0.4))
		t.rotation.y = sorte.randf_range(-0.03, 0.03)
	for x in [-1.6, 1.6]:
		for z in [-1.6, 0.4, 2.3]:
			forma(spot, cilindro(0.11, 0.13, 1.8), madeira, Vector3(x, -0.6, z))
	# balde com duas canas lá dentro
	var balde := cilindro(0.34, 0.26, 0.55)
	balde.cap_top = false
	var zinco := material("6b7590")
	zinco.metallic = 0.6
	zinco.roughness = 0.4
	zinco.cull_mode = BaseMaterial3D.CULL_DISABLED
	forma(spot, balde, zinco, Vector3(1.0, 0.33, 0.6))
	var aro := TorusMesh.new()
	aro.inner_radius = 0.32
	aro.outer_radius = 0.37
	forma(spot, aro, ferro, Vector3(1.0, 0.6, 0.6))
	cana(spot, Vector3(0.92, 0.12, 0.62), Vector3(0.4, 2.5, 0.2), cortica, ferro)
	cana(spot, Vector3(1.08, 0.12, 0.56), Vector3(1.8, 2.35, 0.1), cortica, ferro)
	# banco e lanterna
	forma(spot, cilindro(0.3, 0.3, 0.1), madeira, Vector3(-0.9, 0.5, 0.5))
	for a in 3:
		forma(spot, cilindro(0.045, 0.06, 0.45), madeira, Vector3(-0.9 + cos(a * 2.09) * 0.18, 0.25, 0.5 + sin(a * 2.09) * 0.18))
	caixa(spot, Vector3(0.22, 0.34, 0.22), brilhante("ff9a35", 1.5), Vector3(-1.4, 0.24, -0.9))
	forma(spot, cilindro(0.02, 0.22, 0.14, 4), ferro, Vector3(-1.4, 0.48, -0.9))
	candeia(spot, Vector3(-1.4, 0.7, -0.9), 2.2, 9.0)
	# cana apoiada, com a linha na água
	forma(spot, tubo([Vector3(-0.2, 0.05, -1.35), Vector3(-0.2, 0.6, -1.5)], 0.03, madeira), madeira, Vector3.ZERO)
	cana(spot, Vector3(0.0, 0.12, -0.4), Vector3(-0.5, 1.35, -3.3), cortica, ferro)
	var ponta := Node3D.new()
	ponta.name = "Ponta"
	ponta.position = Vector3(-0.5, 1.35, -3.3)
	juntar(spot, ponta)
	var boia := Node3D.new()
	boia.name = "Boia"
	boia.position = Vector3(-0.8, -0.2, -5.4)
	juntar(spot, boia)
	bola(boia, 0.09, brilhante("ff5a4a", 0.8), Vector3.ZERO)
	bola(boia, 0.055, brilhante("f0e8ff", 0.6), Vector3(0, 0.09, 0))
	var linha := MeshInstance3D.new()
	linha.name = "Linha"
	var fio := material("b8b4d0")
	fio.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	linha.material_override = fio
	juntar(spot, linha)
	spot.set_script(load("res://pesca.gd"))

# ---------- Vegetação ao longo dos trilhos ----------
func flores_do_trilho(listas: Array):
	for i in range(0, amostras_flores.size()):
		var p: Vector2 = amostras_flores[i]
		var q: Vector2 = amostras_flores[mini(i + 1, amostras_flores.size() - 1)]
		var lado := (q - p).orthogonal().normalized()
		for s: float in [-1.0, 1.0]:
			for k in 2:
				var f := p + lado * s * sorte.randf_range(0.6, 1.7) + Vector2(sorte.randfn(0.0, 0.25), sorte.randfn(0.0, 0.25))
				if f.distance_to(PLANETARIO) < RAIO_CASA + 1.5:
					continue
				var base := Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * sorte.randf_range(0.7, 1.2))
				listas[sorte.randi() % 4].append(Transform3D(base, Vector3(f.x, chao(f.x, f.y), f.y)))


# ---------- Forma irregular do lago ----------
func raio_lago(a: float) -> float:
	return RAIO_LAGO * (1.0 + 0.28 * sin(2.0 * a + 1.0) + 0.17 * sin(3.0 * a + 4.0) + 0.07 * sin(5.0 * a))

func margem_em(a: float, extra: float) -> Vector2:
	return LAGO + Vector2(cos(a), sin(a)) * (raio_lago(a) + extra)

func dentro_do_lago(x: float, z: float, folga: float) -> bool:
	var v := Vector2(x, z) - LAGO
	return v.length() < raio_lago(v.angle()) + folga

# ---------- Terreno para a estrada comprida ----------
const FIM_ESTRADA := 520.0

func ruido_terreno() -> FastNoiseLite:
	var r := FastNoiseLite.new()
	r.seed = 7
	r.frequency = 0.018
	return r

# altura original do terreno (a mesma conta do criar_terreno)
func altura_natural(x: float, z: float, ruido: FastNoiseLite) -> float:
	var h := ruido.get_noise_2d(x, z) * 1.2 + 0.3 + 7.0 * smoothstep(12.0, 68.0, -z) * 0.55
	return h + smoothstep(70.0, 140.0, Vector2(x, z + 40.0).length()) * 8.0

func altura_estrada(x: float, z: float, ruido: FastNoiseLite) -> float:
	var h := ruido.get_noise_2d(x, z) * 1.2 + 0.3
	return h + smoothstep(85.0, 160.0, absf(x)) * 8.0 + smoothstep(550.0, 640.0, z) * 12.0

func cor_do_chao(x: float, z: float) -> Color:
	var cor := Color("2f4a3c").lerp(Color("5a4650"), 0.0 if z > FIM_ESTRADA else 1.0 - smoothstep(1.5, 3.0, absf(x - caminho_x(z))))
	cor.a = 0.5
	return cor

func prolongar_terreno():
	var ruido := ruido_terreno()
	# parte que já existe: baixa os montes à volta da estrada
	for z in range(16, 256):
		var t := smoothstep(16.0, 55.0, float(z))
		for x in range(-256, 256):
			var p := Vector3(x, 0, z)
			terreno.data.set_height(p, lerpf(altura_natural(x, z, ruido), altura_estrada(x, z, ruido), t))
			if absi(x) < 16:
				terreno.data.set_color(p, cor_do_chao(x, z))
	# parte nova
	var alturas := Image.create(512, 512, false, Image.FORMAT_RF)
	var cores := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	for py in 512:
		for px in 512:
			var x := float(px - 256)
			var z := float(py + 256)
			alturas.set_pixel(px, py, Color(altura_estrada(x, z, ruido), 0, 0))
			cores.set_pixel(px, py, cor_do_chao(x, z))
	terreno.data.import_images([alturas, null, cores], Vector3(-256, 0, 256), 0.0, 1.0)
	terreno.data.update_maps()
	terreno.data.save_directory(terreno.data_directory)

# ---------- Lajes que continuam para trás do planetário ----------
func passadeira_de_tras(pai: Node3D, mats: Array):
	var listas := [[], [], []]
	var i := 0.0
	var total := amostras_flores.size()
	while i < total - 1:
		var k := int(i)
		var p: Vector2 = amostras_flores[k]
		var q: Vector2 = amostras_flores[k + 1]
		var rumo := atan2(q.x - p.x, q.y - p.y)
		var gasto := float(k) / total
		var lado := (q - p).orthogonal().normalized()
		for s: float in [-0.5, 0.5]:
			if sorte.randf() < gasto * 0.7:
				continue # as lajes vão rareando
			var c := p + lado * (s + sorte.randf_range(-0.15, 0.15))
			if c.distance_to(PLANETARIO) < RAIO_CASA + 0.8:
				continue
			var base := Basis(Vector3.UP, rumo + sorte.randf_range(-0.25, 0.25))
			base = base.scaled_local(Vector3(sorte.randf_range(0.6, 0.95), 1.0, sorte.randf_range(0.55, 0.85)))
			listas[sorte.randi() % 3].append(Transform3D(base, Vector3(c.x, chao(c.x, c.y) + 0.03, c.y)))
		i += 0.85 + gasto * 0.8
	for f in 3:
		var varias := MultiMesh.new()
		varias.transform_format = MultiMesh.TRANSFORM_3D
		varias.mesh = guardar(forma_laje(mats[f]), "laje_tras_%d" % f)
		varias.instance_count = listas[f].size()
		for k in listas[f].size():
			varias.set_instance_transform(k, listas[f][k])
		var no := MultiMeshInstance3D.new()
		no.name = "LajeTras%d" % (f + 1)
		no.multimesh = guardar(varias, "lajes_tras_%d" % f)
		juntar(pai, no)
