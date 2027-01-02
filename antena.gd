extends Node3D
# animação "idle" mágica da antena

var tempo := 0.0
var aneis: Array[Node3D] = []
var faiscas: Array[MeshInstance3D] = []
var luz: OmniLight3D
@onready var orbe: Node3D = $Orbe

func _ready():
	for n in ["Anel1", "Anel2", "Anel3"]:
		aneis.append(get_node(n))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.2, 1.7, 3.0)
	var esfera := SphereMesh.new()
	esfera.radius = 0.06
	esfera.height = 0.12
	esfera.material = mat
	for i in 14:
		var f := MeshInstance3D.new()
		f.mesh = esfera
		add_child(f)
		faiscas.append(f)
	luz = OmniLight3D.new()
	luz.light_color = Color("c9a2ff")
	luz.omni_range = 7.0
	orbe.add_child(luz)

func _process(delta):
	tempo += delta
	var sobe := sin(tempo * 1.1) * 0.12
	orbe.position.y = sobe
	orbe.scale = Vector3.ONE * (1.0 + 0.08 * sin(tempo * 2.3))
	luz.light_energy = 1.4 + 0.6 * sin(tempo * 2.3)
	# cada anel roda no seu eixo
	for i in aneis.size():
		aneis[i].position.y = sobe
		aneis[i].rotate_object_local(Vector3(1, 0, 0), delta * (0.35 + i * 0.22))
		aneis[i].rotate_y(delta * (0.2 - i * 0.17))
	# faíscas a subir em espiral
	for i in faiscas.size():
		var t := fmod(tempo * 0.18 + i / 14.0, 1.0)
		var ang := i * 2.4 + tempo * 0.9
		var raio := 1.2 * (1.0 - t * 0.7)
		faiscas[i].position = Vector3(cos(ang) * raio, -1.6 + t * 3.0, sin(ang) * raio)
		faiscas[i].scale = Vector3.ONE * sin(t * PI)
