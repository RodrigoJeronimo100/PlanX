extends Node3D
# Sala provisória, só para testar a passagem

func bloco(tam: Vector3, pos: Vector3, cor: String):
	var caixa := CSGBox3D.new()
	caixa.size = tam
	caixa.position = pos
	caixa.use_collision = true
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(cor)
	caixa.material = m
	add_child(caixa)

func _ready():
	bloco(Vector3(20, 0.2, 20), Vector3(0, -0.1, 0), "2a1c28")
	for lado in [-10.0, 10.0]:
		bloco(Vector3(0.4, 8, 20), Vector3(lado, 4, 0), "3a3358")
		bloco(Vector3(20, 8, 0.4), Vector3(0, 4, lado), "332d4d")
	for x in [-6.0, 6.0]:
		var luz := OmniLight3D.new()
		luz.position = Vector3(x, 3.5, -3)
		luz.light_color = Color("ffa552")
		luz.light_energy = 2.0
		luz.omni_range = 14.0
		add_child(luz)

	var jogador := CharacterBody3D.new()
	jogador.set_script(load("res://character_body_3d.gd"))
	var forma := CollisionShape3D.new()
	forma.shape = CapsuleShape3D.new()
	jogador.add_child(forma)
	var camara := Camera3D.new()
	camara.name = "Camera3D"
	camara.position.y = 0.7
	jogador.add_child(camara)
	jogador.position = Vector3(0, 1.1, 8)
	add_child(jogador)
