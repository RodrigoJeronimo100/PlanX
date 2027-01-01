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
var materiais := {}

func _run():
	decorar(get_scene())

func caminho_x(z: float) -> float:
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
	calcada()
	candeeiros()
	vegetacao()
	relva()
	arvores()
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

# ---------- Caminho de lajes ----------
func calcada():
	var pai := grupo("Caminho")
	var lajes := slate("lajes", 4, "776d93")
	# perfil do caminho: [distância ao centro, altura]
	var piso := []
	piso.append([-1.32, -0.05])
	for i in 9:
		piso.append([-1.2 + i * 2.4 / 8.0, 0.05])
	piso.append([1.32, -0.05])
	var malha := fita(piso, lajes, null)
	var no := MeshInstance3D.new()
	no.name = "Lajes"
	no.mesh = guardar(malha, "caminho")
	juntar(pai, no)

func fita(perfil: Array, mat: Material, malha: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := 0.0
	var andado := 0.0
	var fim := PLANETARIO.y + 7.1
	var antes := []
	while z >= fim:
		var frente := Vector2(caminho_x(z - 0.1) - caminho_x(z + 0.1), -0.2).normalized()
		var lado := Vector2(-frente.y, frente.x)
		var agora := []
		for p in perfil:
			var x: float = caminho_x(z) + lado.x * p[0]
			var pz: float = z + lado.y * p[0]
			var soleira := 0.22 * smoothstep(PLANETARIO.y + 9.5, PLANETARIO.y + 8.0, pz)
			agora.append([Vector3(x, chao(x, pz) + p[1] + soleira, pz), Vector2(p[0] / 2.4, andado / 2.4)])
		if not antes.is_empty():
			for i in perfil.size() - 1:
				for v in [antes[i], agora[i], agora[i + 1], antes[i], agora[i + 1], antes[i + 1]]:
					st.set_uv(v[1])
					st.add_vertex(v[0])
		antes = agora
		andado += 0.4
		z -= 0.4
	st.generate_normals()
	st.generate_tangents()
	malha = st.commit(malha)
	malha.surface_set_material(malha.get_surface_count() - 1, mat)
	return malha

# ---------- Rochas espalhadas ----------
func rochedo(mat: Material, semente: int) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 0.9
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	esfera.radial_segments = 28
	esfera.rings = 18
	var dados := esfera.get_mesh_arrays()
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in indices:
		var p: Vector3 = pontos[i]
		p *= 1.0 + ruido.get_noise_3dv(p) * 0.7 + ruido.get_noise_3dv(p * 3.0) * 0.18
		p.y = maxf(p.y * 0.75, -0.4)
		st.add_vertex(p.snapped(Vector3.ONE * 0.001))
	st.index()
	st.generate_normals()
	var malha := st.commit()
	malha.surface_set_material(0, mat)
	return malha

func rochas():
	var pai := grupo("Rochas")
	var mat := slate("rocha", 0, "5d567a")
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.5
	var modelos := []
	for i in 4:
		modelos.append(guardar(rochedo(mat, 40 + i), "rocha_%d" % i))
	var total := 0
	for monte in 80:
		var z := sorte.randf_range(-140.0, 25.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(3.5, 45.0)
		var grande := sorte.randf_range(0.25, 1.6)
		# uma pedra maior com algumas pequenas à volta
		for i in sorte.randi_range(1, 4):
			var tam := grande if i == 0 else grande * sorte.randf_range(0.2, 0.45)
			var px := x + (0.0 if i == 0 else sorte.randf_range(-1.6, 1.6) * grande)
			var pz := z + (0.0 if i == 0 else sorte.randf_range(-1.6, 1.6) * grande)
			if not sitio_livre(px, pz, 2.0 + tam * 1.3) or Vector2(px, pz).length() < 4.0 or Vector2(px, pz).distance_to(PLANETARIO) < RAIO_CASA + 4.0:
				continue
			total += 1
			var no := MeshInstance3D.new()
			no.name = "Rocha%d" % total
			no.mesh = modelos[sorte.randi() % 4]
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
	pedra.uv1_scale = Vector3(8, 2, 1)
	var telha := slate("telha", 6, "4a4372")
	telha.uv1_scale = Vector3(6, 2, 1)
	var metal := material("6f5a72")
	metal.metallic = 0.5
	metal.roughness = 0.45
	var latao := material("a8794f")
	latao.metallic = 0.6
	latao.roughness = 0.35
	var madeira := material("4a2f45")
	var janela := brilhante("ff9a35", 1.4)
	var vidro := brilhante("8fa8ff", 0.6)

	forma(casa, cilindro(7.6, 7.9, 0.25), telha, Vector3(0, 0.125, 0))
	forma(casa, cilindro(7.0, 7.0, 4.4), pedra, Vector3(0, 2.8, 0))
	forma(casa, cilindro(7.4, 7.4, 0.35), metal, Vector3(0, 5.1, 0))
	colisao(casa, 7.2, 5.0)

	# cúpula achatada com claraboia no topo
	var cupula := SphereMesh.new()
	cupula.radius = 7.1
	cupula.height = 4.6
	cupula.is_hemisphere = true
	cupula.radial_segments = 48
	forma(casa, cupula, telha, Vector3(0, 5.25, 0))
	forma(casa, cilindro(2.5, 2.7, 0.5), latao, Vector3(0, 9.7, 0))
	var clara := SphereMesh.new()
	clara.radius = 2.35
	clara.height = 1.5
	clara.is_hemisphere = true
	forma(casa, clara, vidro, Vector3(0, 9.95, 0), "Claraboia")
	for i in 8:
		var a := TAU * i / 8.0
		var lado := Vector3(sin(a), 0, cos(a))
		var arco := []
		for k in 9:
			var b := PI / 2.0 * k / 8.0
			arco.append(lado * cos(b) * 2.38 + Vector3(0, 9.95 + sin(b) * 1.52, 0))
		forma(casa, tubo(arco, 0.06, latao), latao, Vector3.ZERO)
		var nervura := []
		for k in 13:
			var b := 1.21 * k / 12.0
			nervura.append(lado * cos(b) * 7.15 + Vector3(0, 5.25 + sin(b) * 4.64, 0))
		forma(casa, tubo(nervura, 0.11, metal), metal, Vector3.ZERO)
	candeia(casa, Vector3(0, 11.0, 0), 1.5, 8.0)

	# pilares e janelas redondas
	for i in 10:
		var a := TAU * i / 10.0 + PI / 10.0
		var pilar := BoxMesh.new()
		pilar.size = Vector3(0.45, 4.8, 0.45)
		forma(casa, pilar, madeira, Vector3(sin(a), 0, cos(a)) * 7.05 + Vector3(0, 2.6, 0)).rotation.y = a
		if i != 0:
			var b := TAU * i / 10.0
			var fora := Vector3(sin(b), 0, cos(b))
			var aro := forma(casa, cilindro(0.75, 0.75, 0.2), latao, fora * 6.98 + Vector3(0, 3.0, 0))
			aro.rotation = Vector3(PI / 2.0, b, 0)
			forma(casa, cilindro(0.55, 0.55, 0.24), janela, fora * 7.0 + Vector3(0, 3.0, 0)).rotation = aro.rotation

	porta_de_madeira(casa, pedra)
	candeia(casa, Vector3(0, 4.4, 8.2), 2.0, 7.0)

	# telescópio gigante a sair pela lateral, a apontar para o céu
	var tele := Node3D.new()
	tele.name = "Telescopio"
	tele.position = Vector3(4.2, 6.8, 0.5)
	tele.basis = Basis(Vector3.UP, -0.25) * Basis(Vector3.BACK, deg_to_rad(-52))
	juntar(casa, tele)
	forma(tele, cilindro(1.35, 1.35, 5.0), latao, Vector3(0, 2.0, 0))
	forma(tele, cilindro(1.6, 1.6, 4.5), pedra, Vector3(0, 6.5, 0))
	forma(tele, cilindro(1.9, 1.75, 2.2), metal, Vector3(0, 9.6, 0))
	for y in [0.6, 4.4, 6.0, 8.6, 10.7]:
		var anel := TorusMesh.new()
		var r: float = 1.45 if y < 4.5 else (1.72 if y < 8.0 else 1.95)
		anel.inner_radius = r - 0.14
		anel.outer_radius = r + 0.14
		forma(tele, anel, latao, Vector3(0, y, 0))
	forma(tele, cilindro(1.65, 1.65, 0.06), vidro, Vector3(0, 10.72, 0))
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
	while total < 220:
		var z := sorte.randf_range(-130.0, 22.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(2.6, 30.0)
		if not sitio_livre(x, z, 2.5) or Vector2(x, z).length() < 4.0:
			continue
		total += 1
		var no := MeshInstance3D.new()
		no.name = "Arbusto%d" % total
		no.mesh = modelos[sorte.randi() % 3]
		no.position = Vector3(x, chao(x, z), z)
		no.rotation.y = sorte.randf() * TAU
		no.scale = Vector3.ONE * sorte.randf_range(0.6, 1.3)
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
		push_warning("Sem modelos em res://nature: fico sem flores.")
	var pai := grupo("Vegetacao")
	var excluir := ["palm", "cactus", "ground", "path", "cliff", "platform", "fall", "flower_red"]
	var flores := filtrar(todos, ["flower"], excluir)
	espalhar(pai, flores, 300, 1.7, 14.0, 0.2, 0.4)

# ---------- Sítios livres ----------
func sitio_livre(x: float, z: float, margem: float) -> bool:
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
	for i in 42000:
		var z := sorte.randf_range(-125.0, 20.0)
		var x := caminho_x(z) + sorte.randf_range(-32.0, 32.0)
		if not sitio_livre(x, z, 1.45):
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
	for i in int(raio * 110):
		var dir := Vector3(sorte.randfn(), sorte.randfn(), sorte.randfn()).normalized()
		var p := centro + dir * raio * sorte.randf_range(0.55, 1.0) * Vector3(1, 0.75, 1)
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
	var meio := Vector3(sorte.randf_range(-0.25, 0.25), 1.7, sorte.randf_range(-0.25, 0.25))
	var topo := meio + Vector3(sorte.randf_range(-0.3, 0.3), 1.7, sorte.randf_range(-0.3, 0.3))
	ramo(tronco, Vector3(0, -0.1, 0), Vector3(0, 0.35, 0), 0.42, 0.24)
	ramo(tronco, Vector3(0, 0.35, 0), meio, 0.24, 0.18)
	ramo(tronco, meio, topo, 0.18, 0.1)
	copa(folhas, topo + Vector3(0, 0.6, 0), 1.5, cor)
	for i in 4:
		var ang := TAU * i / 4.0 + sorte.randf_range(-0.5, 0.5)
		var saida := meio.lerp(topo, sorte.randf_range(0.0, 0.7))
		var ponta := saida + Vector3(cos(ang) * 1.4, sorte.randf_range(0.4, 1.1), sin(ang) * 1.4)
		ramo(tronco, saida, ponta, 0.11, 0.05)
		copa(folhas, ponta + Vector3(0, 0.2, 0), sorte.randf_range(0.85, 1.15), cor)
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
	for i in cores.size():
		var malha := arvore(cores[i], casca, folhagem)
		guardar(malha, "res://gerado/arvore_%d.res" % i)
		modelos.append(malha)

	var postas := []
	var tentativas := 0
	while postas.size() < 120 and tentativas < 4000:
		tentativas += 1
		var z := sorte.randf_range(-140.0, 25.0)
		var x := caminho_x(z) + (1.0 if sorte.randf() < 0.5 else -1.0) * sorte.randf_range(6.0, 45.0)
		var p := Vector2(x, z)
		if not sitio_livre(x, z, 5.5) or p.distance_to(PLANETARIO) < RAIO_CASA + 9.0 or (absf(x - caminho_x(z)) < 11.0 and z < -68.0 and z > PLANETARIO.y) or p.length() < 7.0:
			continue
		if postas.any(func(o): return p.distance_to(o) < 4.5):
			continue
		postas.append(p)
		var no := MeshInstance3D.new()
		no.name = "Arvore%d" % postas.size()
		no.mesh = modelos[sorte.randi() % modelos.size()]
		no.position = Vector3(x, chao(x, z), z)
		no.rotation.y = sorte.randf() * TAU
		no.scale = Vector3.ONE * sorte.randf_range(0.9, 1.5)
		juntar(pai, no)
		colisao(no, 0.3, 2.5)

# ---------- Pirilampos ----------
func pirilampos():
	var no := grupo("Pirilampos")
	no.set_script(load("res://pirilampos.gd"))

# ---------- Porta de madeira escura ----------
func porta_de_madeira(casa: Node3D, pedra: Material):
	var madeira := material("4a2a1f")
	madeira.albedo_texture = textura_casca()
	madeira.uv1_scale = Vector3(1, 1, 1)
	var escura := material("1f120f")
	var ferro := material("2b2438")
	ferro.metallic = 0.7
	ferro.roughness = 0.45

	# fundo e arco de pedra
	var fundo := BoxMesh.new()
	fundo.size = Vector3(2.3, 2.7, 0.3)
	forma(casa, fundo, escura, Vector3(0, 1.6, 6.95))
	for lado in [-1.28, 1.28]:
		var umbral := BoxMesh.new()
		umbral.size = Vector3(0.36, 2.5, 0.55)
		forma(casa, umbral, pedra, Vector3(lado, 1.5, 7.05))
	for i in 9:
		var a := PI * (i + 0.5) / 9.0
		var bloco := BoxMesh.new()
		bloco.size = Vector3(0.36, 0.48, 0.55)
		var no := forma(casa, bloco, pedra, Vector3(cos(a) * 1.28, 2.75 + sin(a) * 1.0, 7.05))
		no.rotation.z = a - PI / 2.0

	# tábuas verticais, mais altas ao meio para fazer o arco
	var porta := Node3D.new()
	porta.name = "Porta"
	porta.position = Vector3(-1.1, 0.25, 7.18)
	juntar(casa, porta)
	for i in 7:
		var x := (i + 0.5) * 2.2 / 7.0
		var meio := (x - 1.1) / 1.18
		var alto := 2.45 + 0.9 * sqrt(1.0 - meio * meio)
		var tabua := BoxMesh.new()
		tabua.size = Vector3(2.2 / 7.0 - 0.025, alto, 0.14)
		forma(porta, tabua, madeira, Vector3(x, alto / 2.0, 0))
	for y in [0.55, 2.15]:
		var cinta := BoxMesh.new()
		cinta.size = Vector3(2.1, 0.13, 0.04)
		forma(porta, cinta, ferro, Vector3(1.1, y, 0.09))
		for i in 7:
			var prego := SphereMesh.new()
			prego.radius = 0.035
			prego.height = 0.07
			forma(porta, prego, ferro, Vector3((i + 0.5) * 2.2 / 7.0, y, 0.12))
	var argola := TorusMesh.new()
	argola.inner_radius = 0.11
	argola.outer_radius = 0.15
	forma(porta, argola, ferro, Vector3(1.75, 1.35, 0.13)).rotation.x = PI / 2.0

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
